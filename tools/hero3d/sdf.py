"""Signed distance field (SDF) sculpting in numpy.

A character is described as a list of smooth shapes (ellipsoids, round cones, curved tapered locks,
cloth shells...) that are blended together like clay ("smooth union") or carved away ("smooth
subtraction"). The field is sampled on a fine voxel grid (only near the surface) and turned into a
dense triangle mesh with marching cubes. That dense mesh is the "sculpt"; the game mesh is a light
copy of it with the detail baked into a normal map (see build_hero.py).

Coordinates: Blender units, Z up, the character looks towards -Y.
"""
from __future__ import annotations

import math
import multiprocessing as mp
import os
import time

import numpy as np

# --------------------------------------------------------------------------- small math helpers


def v3(x):
    return np.asarray(x, dtype=np.float64)


def norm(x):
    x = v3(x)
    return x / np.linalg.norm(x)


def rot(axis: str, deg: float) -> np.ndarray:
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    if axis == "x":
        return np.array([[1, 0, 0], [0, c, -s], [0, s, c]], float)
    if axis == "y":
        return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]], float)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]], float)


def euler(x=0.0, y=0.0, z=0.0) -> np.ndarray:
    """Rotation matrix (local -> world), applied X first, then Y, then Z (degrees)."""
    return rot("z", z) @ rot("y", y) @ rot("x", x)


def frame(forward, up=(0, 0, 1)) -> np.ndarray:
    """Rotation whose local +Z points along `forward` (columns = local axes in world space)."""
    f = norm(forward)
    u = v3(up)
    if abs(np.dot(f, norm(u))) > 0.98:
        u = v3((0, 1, 0)) if abs(f[1]) < 0.9 else v3((1, 0, 0))
    x = norm(np.cross(u, f))
    y = np.cross(f, x)
    return np.stack([x, y, f], axis=1)


def bezier(p0, p1, p2, p3, n=12) -> np.ndarray:
    t = np.linspace(0, 1, n)[:, None]
    p0, p1, p2, p3 = map(v3, (p0, p1, p2, p3))
    return (1 - t) ** 3 * p0 + 3 * (1 - t) ** 2 * t * p1 + 3 * (1 - t) * t**2 * p2 + t**3 * p3


def quad_bezier(p0, p1, p2, n=12) -> np.ndarray:
    t = np.linspace(0, 1, n)[:, None]
    p0, p1, p2 = map(v3, (p0, p1, p2))
    return (1 - t) ** 2 * p0 + 2 * (1 - t) * t * p1 + t**2 * p2


def smin(a, b, k):
    if k <= 0:
        return np.minimum(a, b)
    h = np.maximum(k - np.abs(a - b), 0.0) / k
    return np.minimum(a, b) - h * h * k * 0.25


def smax(a, b, k):
    return -smin(-a, -b, k)


def _len(q):
    return np.sqrt(np.einsum("ij,ij->i", q, q))


# --------------------------------------------------------------------------- shapes


class Shape:
    """A distance function with a bounding sphere (used to skip far away shapes)."""

    def __init__(self, fn, center, radius):
        self.fn = fn
        self.center = v3(center)
        self.radius = float(radius)

    def __call__(self, p):
        return self.fn(p)

    # handy combinators -------------------------------------------------------
    def offset(self, r):
        f = self.fn
        return Shape(lambda p: f(p) - r, self.center, self.radius + max(r, 0))

    def shell(self, thickness):
        f = self.fn
        return Shape(lambda p: np.abs(f(p)) - thickness, self.center, self.radius + thickness)

    def displace(self, fn, amp):
        f = self.fn
        return Shape(lambda p: f(p) - fn(p), self.center, self.radius + amp)


def sphere(c, r):
    c = v3(c)
    return Shape(lambda p: _len(p - c) - r, c, r)


def ellipsoid(c, r, R=None):
    """Ellipsoid with radii r (local x, y, z), rotated by R (local -> world)."""
    c, r = v3(c), v3(r)
    Rm = np.eye(3) if R is None else v3(R)
    r2 = r * r

    def f(p):
        q = (p - c) @ Rm
        k0 = _len(q / r)
        k1 = _len(q / r2)
        return k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)

    return Shape(f, c, float(r.max()))


def round_box(c, half, rad, R=None):
    c, half = v3(c), v3(half)
    Rm = np.eye(3) if R is None else v3(R)
    inner = half - rad

    def f(p):
        q = np.abs((p - c) @ Rm) - inner
        return _len(np.maximum(q, 0.0)) + np.minimum(q.max(axis=1), 0.0) - rad

    return Shape(f, c, float(np.linalg.norm(half)))


def _round_cone_raw(p, a, b, r1, r2):
    ba = b - a
    l2 = float(ba @ ba)
    rr = r1 - r2
    a2 = l2 - rr * rr
    il2 = 1.0 / l2
    pa = p - a
    y = pa @ ba
    z = y - l2
    xv = pa * l2 - y[:, None] * ba
    x2 = np.einsum("ij,ij->i", xv, xv)
    y2 = y * y * l2
    z2 = z * z * l2
    k = math.copysign(1.0, rr) * rr * rr * x2 if rr != 0 else np.zeros_like(x2)
    d_end = np.sqrt(x2 + z2) * il2 - r2
    d_start = np.sqrt(x2 + y2) * il2 - r1
    d_mid = (np.sqrt(np.maximum(x2 * a2 * il2, 0.0)) + y * rr) * il2 - r1
    return np.where(np.sign(z) * a2 * z2 > k, d_end, np.where(np.sign(y) * a2 * y2 < k, d_start, d_mid))


def round_cone(a, b, r1, r2):
    """Capsule from a (radius r1) to b (radius r2). Exact distance."""
    a, b = v3(a), v3(b)
    if r1 < r2:  # formula prefers r1 >= r2 for numerical stability; swap ends
        a, b, r1, r2 = b, a, r2, r1
    c = (a + b) / 2
    rad = np.linalg.norm(b - a) / 2 + max(r1, r2)
    return Shape(lambda p: _round_cone_raw(p, a, b, r1, r2), c, rad)


def capsule(a, b, r):
    return round_cone(a, b, r, r)


def chain(points, radii, flat=1.0, normal=None, k=0.0):
    """A tube through `points` whose radius follows `radii` (smooth, tapering).

    flat > 1 squashes the tube along `normal` (thickness = radius / flat): sculpted hair locks,
    cloth tails and straps are flat ribbons, not round pipes. The points should lie in the plane
    through points[0] perpendicular to `normal` (true for planar curves)."""
    pts = v3(points)
    rs = v3(radii)
    if rs.ndim == 0:
        rs = np.full(len(pts), float(rs))
    if flat != 1.0:
        n = norm(normal)
        o = pts[0]
        sq = lambda p: p + (flat - 1.0) * ((p - o) @ n)[:, None] * n  # noqa: E731
        spts = sq(pts)
    else:
        sq = None
        spts = pts
    segs = []
    for i in range(len(spts) - 1):
        a, b, r1, r2 = spts[i], spts[i + 1], rs[i], rs[i + 1]
        if np.linalg.norm(b - a) < 1e-6:
            continue
        if r1 < r2:
            segs.append((b, a, r2, r1))
        else:
            segs.append((a, b, r1, r2))
    c = pts.mean(axis=0)
    rad = float(np.max(np.linalg.norm(pts - c, axis=1)) + rs.max())

    def f(p):
        q = sq(p) if sq is not None else p
        d = None
        for a, b, r1, r2 in segs:
            di = _round_cone_raw(q, a, b, r1, r2)
            d = di if d is None else (smin(d, di, k) if k > 0 else np.minimum(d, di))
        return d / flat if flat > 1.0 else d

    return Shape(f, c, rad)


def ribbon(points, radii, axes, flat=2.0, k=0.004):
    """Like chain(), but every segment is squashed along its own axis (axes = one unit vector per
    point, roughly perpendicular to the curve). Good for 3D curves such as hair locks that stay
    flat towards the head while curling in any direction."""
    pts = v3(points)
    rs = v3(radii)
    if rs.ndim == 0:
        rs = np.full(len(pts), float(rs))
    ax = v3(axes)
    if ax.ndim == 1:
        ax = np.tile(ax, (len(pts), 1))
    segs = []
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        t = b - a
        tl = np.linalg.norm(t)
        if tl < 1e-6:
            continue
        t = t / tl
        n = ax[i] + ax[i + 1]
        n = n - (n @ t) * t
        nl = np.linalg.norm(n)
        n = n / nl if nl > 1e-6 else norm(np.cross(t, (0.0, 0.0, 1.0)) + 1e-3)
        r1, r2 = rs[i], rs[i + 1]
        if r1 >= r2:
            segs.append((a, b - a, r1, r2, n, False))
        else:
            segs.append((b, a - b, r2, r1, n, True))
    zero = np.zeros(3)
    c = pts.mean(axis=0)
    rad = float(np.max(np.linalg.norm(pts - c, axis=1)) + rs.max())

    def f(p):
        d = None
        for a, ba, r1, r2, n, _ in segs:
            q = p - a
            q = q + (flat - 1.0) * (q @ n)[:, None] * n
            di = _round_cone_raw(q, zero, ba, r1, r2)
            d = di if d is None else (smin(d, di, k) if k > 0 else np.minimum(d, di))
        return d / flat

    return Shape(f, c, rad)


def project_to(shape: Shape, pts, iters=12):
    """Move points onto the surface of `shape` (Newton steps along the numerical gradient)."""
    p = v3(pts).copy()
    h = 1e-3
    for _ in range(iters):
        d = shape(p)
        g = np.zeros_like(p)
        for i in range(3):
            e = np.zeros(3)
            e[i] = h
            g[:, i] = (shape(p + e) - shape(p - e)) / (2 * h)
        g /= np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)
        p = p - d[:, None] * g
    return p, g


def torus(c, R, r, Rm=None):
    """Ring around local Z."""
    c = v3(c)
    Rm = np.eye(3) if Rm is None else v3(Rm)

    def f(p):
        q = (p - c) @ Rm
        qx = np.sqrt(q[:, 0] ** 2 + q[:, 1] ** 2) - R
        return np.sqrt(qx * qx + q[:, 2] ** 2) - r

    return Shape(f, c, R + r)


def elliptic_ring(c, rx, ry, half_h, thick, Rm=None, rad=0.01):
    """A flat band (like a belt) around an elliptic cylinder with radii rx, ry around local Z."""
    c = v3(c)
    Rm = np.eye(3) if Rm is None else v3(Rm)

    def f(p):
        q = (p - c) @ Rm
        # approximate distance to the ellipse in the xy plane
        k0 = np.sqrt((q[:, 0] / rx) ** 2 + (q[:, 1] / ry) ** 2)
        k1 = np.sqrt((q[:, 0] / rx**2) ** 2 + (q[:, 1] / ry**2) ** 2)
        de = k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)
        dx = np.abs(de) - (thick - rad)
        dz = np.abs(q[:, 2]) - (half_h - rad)
        out = np.sqrt(np.maximum(dx, 0) ** 2 + np.maximum(dz, 0) ** 2)
        return out + np.minimum(np.maximum(dx, dz), 0.0) - rad

    return Shape(f, c, max(rx, ry) + thick + half_h)


def union(shapes, k=0.0):
    shapes = list(shapes)
    c = np.mean([s.center for s in shapes], axis=0)
    rad = max(np.linalg.norm(s.center - c) + s.radius for s in shapes)

    def f(p):
        d = shapes[0](p)
        for s in shapes[1:]:
            d = smin(d, s(p), k)
        return d

    return Shape(f, c, rad)


def subtract(a: Shape, b: Shape, k=0.0):
    return Shape(lambda p: smax(a(p), -b(p), k), a.center, a.radius)


def intersect(a: Shape, b: Shape, k=0.0):
    return Shape(lambda p: smax(a(p), b(p), k), a.center, a.radius)


def halfspace(point, normal):
    """Inside = behind the plane (opposite side of `normal`)."""
    o, n = v3(point), norm(normal)
    return Shape(lambda p: (p - o) @ n, o, 1e3)


def prism2d(poly_xz, y_range, rad=0.0):
    """Infinite-ish prism along Y of a 2D polygon in the XZ plane (convex or concave)."""
    poly = v3(poly_xz)
    y0, y1 = y_range
    cy = (y0 + y1) / 2
    hy = (y1 - y0) / 2

    def f(p):
        px, pz = p[:, 0], p[:, 2]
        n = len(poly)
        d = np.full(len(p), np.inf)
        s = np.ones(len(p))
        for i in range(n):
            a = poly[i]
            b = poly[(i + 1) % n]
            e = b - a
            wx, wz = px - a[0], pz - a[1]
            t = np.clip((wx * e[0] + wz * e[1]) / (e @ e), 0, 1)
            bx, bz = wx - e[0] * t, wz - e[1] * t
            d = np.minimum(d, bx * bx + bz * bz)
            c1 = pz >= a[1]
            c2 = pz < b[1]
            c3 = e[0] * wz > e[1] * wx
            flip = (c1 & c2 & c3) | (~c1 & ~c2 & ~c3)
            s = np.where(flip, -s, s)
        d2 = s * np.sqrt(d) - rad
        dy = np.abs(p[:, 1] - cy) - hy
        return np.maximum(d2, dy)

    c = (poly[:, 0].mean(), cy, poly[:, 1].mean())
    return Shape(f, c, float(np.max(np.linalg.norm(poly - poly.mean(axis=0), axis=1)) + hy + rad))


# --------------------------------------------------------------------------- groups (one mesh each)


class Op:
    __slots__ = ("kind", "shape", "k", "mat", "bone", "bias")

    def __init__(self, kind, shape, k, mat, bone, bias):
        self.kind, self.shape, self.k, self.mat, self.bone, self.bias = kind, shape, k, mat, bone, bias


class Group:
    """One closed mesh (e.g. head+hair, body, sash). Ops are applied in order."""

    def __init__(self, name, voxel=0.004):
        self.name = name
        self.voxel = voxel
        self.ops: list[Op] = []
        self.decals: list[tuple[Shape, str, float]] = []

    def add(self, shape, k=0.0, mat=None, bone=None, bias=0.0):
        self.ops.append(Op("add", shape, k, mat, bone, bias))
        return shape

    def cut(self, shape, k=0.0, mat=None, bone=None, bias=0.0):
        self.ops.append(Op("cut", shape, k, mat, bone, bias))
        return shape

    def paint(self, shape, mat, soft=0.0):
        """Colour-only region: surface points inside `shape` get material `mat` (later = on top)."""
        self.decals.append((shape, mat, soft))

    # ------------------------------------------------------------------ evaluation
    def field(self, p, cull_c=None, cull_r=0.0, margin=0.0):
        f = np.full(len(p), 10.0)
        for op in self.ops:
            s = op.shape
            if cull_c is not None and np.linalg.norm(s.center - cull_c) > s.radius + cull_r + op.k + margin:
                continue
            d = s(p)
            if op.kind == "add":
                f = smin(f, d, op.k)
            else:
                f = smax(f, -d, op.k)
        return f

    def material_names(self):
        names = []
        for op in self.ops:
            if op.mat is not None and op.mat not in names:
                names.append(op.mat)
        for _, m, _ in self.decals:
            if m not in names:
                names.append(m)
        return names

    def classify(self, p, chunk=200000, with_field=False, cull_c=None, cull_r=0.0, margin=0.02):
        """Material index per surface point. Shapes are replayed in order: a shape that defines the
        surface at p (it is the closest so far, or its carve wins) paints p with its material, so a
        later layer (cloth over skin) always wins where it is on top."""
        names = self.material_names()
        out = np.empty(len(p), dtype=np.int32)
        for i0 in range(0, len(p), chunk):
            q = p[i0 : i0 + chunk]
            f = np.full(len(q), 10.0)
            idx = np.zeros(len(q), dtype=np.int32)
            for op in self.ops:
                if cull_c is not None and np.linalg.norm(op.shape.center - cull_c) > op.shape.radius + cull_r + op.k + margin:
                    continue
                d = op.shape(q)
                if op.kind == "add":
                    if op.mat is not None:
                        idx = np.where(d - op.bias < f, names.index(op.mat), idx)
                    f = smin(f, d, op.k)
                else:
                    if op.mat is not None:
                        idx = np.where(-d > f - op.bias, names.index(op.mat), idx)
                    f = smax(f, -d, op.k)
            for shape, m, _ in self.decals:
                idx = np.where(shape(q) < 0, names.index(m), idx)
            out[i0 : i0 + chunk] = idx
        return out, names

    def bone_distances(self, p, bones):
        """Signed distance from p to the shapes of each bone (for skin weights)."""
        D = np.full((len(p), len(bones)), 10.0)
        for op in self.ops:
            if op.bone is None or op.kind != "add":
                continue
            j = bones.index(op.bone)
            D[:, j] = np.minimum(D[:, j], op.shape(p))
        return D


# --------------------------------------------------------------------------- meshing

_G = None  # group used by worker processes (inherited through fork)


def _eval_block(args):
    lo, n, vs, cull_r, margin = args
    xs = lo[0] + vs * np.arange(n[0])
    ys = lo[1] + vs * np.arange(n[1])
    zs = lo[2] + vs * np.arange(n[2])
    P = np.stack(np.meshgrid(xs, ys, zs, indexing="ij"), axis=-1).reshape(-1, 3)
    c = v3(lo) + vs * (v3(n) - 1) / 2
    f = _G.field(P, cull_c=c, cull_r=cull_r, margin=margin)
    return f.reshape(n).astype(np.float32)


def sample(group: Group, lo, hi, block=20, procs=None, verbose=True):
    """Sample the group's field on a voxel grid, accurately only near the surface."""
    global _G
    _G = group
    vs = group.voxel
    lo, hi = v3(lo), v3(hi)
    dims = np.ceil((hi - lo) / vs).astype(int) + 1
    nb = np.ceil(dims / block).astype(int)
    t0 = time.time()
    # block centres
    bi = np.stack(np.meshgrid(*[np.arange(k) for k in nb], indexing="ij"), axis=-1).reshape(-1, 3)
    starts = bi * block
    sizes = np.minimum(block, dims - starts)
    centers = lo + vs * (starts + (sizes - 1) / 2)
    half_diag = vs * block * math.sqrt(3) / 2
    fc = group.field(centers)
    near = np.abs(fc) < half_diag * 1.6 + 2 * vs
    vol = np.empty(tuple(dims), dtype=np.float32)
    for (sx, sy, sz), (ex, ey, ez), f in zip(starts, sizes, fc):
        vol[sx : sx + ex, sy : sy + ey, sz : sz + ez] = f
    jobs = []
    idx = np.nonzero(near)[0]
    for i in idx:
        s, n = starts[i], sizes[i]
        jobs.append((lo + vs * s, tuple(int(x) for x in n), vs, half_diag, 4 * vs))
    procs = procs or os.cpu_count() or 4
    ctx = mp.get_context("fork")
    with ctx.Pool(procs) as pool:
        results = pool.map(_eval_block, jobs, chunksize=4)
    for i, r in zip(idx, results):
        s, n = starts[i], sizes[i]
        vol[s[0] : s[0] + n[0], s[1] : s[1] + n[1], s[2] : s[2] + n[2]] = r
    if verbose:
        print(f"  [{group.name}] grid {tuple(dims)}, {len(idx)}/{len(fc)} blocks near surface, {time.time() - t0:.1f} s", flush=True)
    return vol, lo


def mesh(group: Group, lo, hi, procs=None):
    from skimage.measure import marching_cubes

    vol, lo = sample(group, lo, hi, procs=procs)
    t0 = time.time()
    verts, faces, normals, _ = marching_cubes(vol, level=0.0, spacing=(group.voxel,) * 3, allow_degenerate=False)
    verts = verts + lo
    # (skimage winds the faces so that normals point outwards for a field that is negative inside)
    print(f"  [{group.name}] marching cubes: {len(verts)} verts, {len(faces)} tris, {time.time() - t0:.1f} s", flush=True)
    return verts.astype(np.float64), faces.astype(np.int64)


def gradient(group: Group, p, h=None):
    h = h or group.voxel * 0.5
    g = np.zeros_like(p)
    for i in range(3):
        e = np.zeros(3)
        e[i] = h
        g[:, i] = (group.field(p + e) - group.field(p - e)) / (2 * h)
    n = np.linalg.norm(g, axis=1, keepdims=True)
    return g / np.maximum(n, 1e-9)


def taubin(verts, faces, iters=4, lam=0.5, mu=-0.53):
    """Light smoothing that does not shrink (removes marching-cubes stair steps)."""
    n = len(verts)
    e = np.concatenate([faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 0]]])
    e = np.concatenate([e, e[:, ::-1]])
    import scipy.sparse as sp

    A = sp.coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(n, n)).tocsr()
    A.data[:] = 1.0
    deg = np.asarray(A.sum(axis=1)).ravel()
    deg[deg == 0] = 1
    v = verts.copy()
    for _ in range(iters):
        for f in (lam, mu):
            avg = (A @ v) / deg[:, None]
            v = v + f * (avg - v)
    return v


# --------------------------------------------------------------------------- evaluation at scattered points
_JOB = None


def _job_eval(args):
    kind, idx, c, r = args
    g, P, extra = _JOB
    q = P[idx]
    if kind == "field":
        return _JOB[0].field(q, cull_c=c, cull_r=r, margin=0.02)
    if kind == "classify":
        return _JOB[0].classify(q, cull_c=c, cull_r=r)[0]
    raise ValueError(kind)


def eval_points(group: Group, P, kind="field", cell=0.07, procs=None):
    """Evaluate the field (or material index) at many scattered points, fast: points are binned
    in space and every bin only evaluates the shapes near it."""
    global _JOB
    P = np.asarray(P, np.float64)
    lo = P.min(axis=0)
    key3 = np.floor((P - lo) / cell).astype(np.int64)
    key = (key3[:, 0] * 4096 + key3[:, 1]) * 4096 + key3[:, 2]
    order = np.argsort(key, kind="stable")
    ks = key[order]
    cuts = np.nonzero(np.diff(ks))[0] + 1
    bins = np.split(order, cuts)
    jobs = []
    half = cell * math.sqrt(3) / 2
    for b in bins:
        k3 = key3[b[0]]
        c = lo + (k3 + 0.5) * cell
        jobs.append((kind, b, c, half + 0.012))
    _JOB = (group, P, None)
    ctx = mp.get_context("fork")
    with ctx.Pool(procs or os.cpu_count() or 4) as pool:
        res = pool.map(_job_eval, jobs, chunksize=8)
    out = np.empty(len(P), dtype=np.int32 if kind == "classify" else np.float64)
    for (_, b, _, _), r in zip(jobs, res):
        out[b] = r
    return out
