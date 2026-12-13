"""Step 3: hand-painted textures from the baked data maps.

Every texel knows where it sits on the sculpt (position + normal + AO). We ask the sculpt which material
is there (skin, hair, gi, ...), how curved it is (edges catch light, creases go dark) and paint it like
a mobile-arena character: rich base colour, warm coloured shadows, soft top light, light edges, anime eyes
and hair highlights. Output per mesh (1024 px, what Roblox uses): Color, Normal, Roughness, Metalness.

    /tmp/bpyenv/bin/python paint.py [bakedir] [outdir] [hero]
"""
import importlib
import json
import math
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402
from scipy import ndimage  # noqa: E402

import sdf  # noqa: E402

OUT_RES = int(os.environ.get("PAINT_RES", 1024))


def srgb2lin(c):
    c = np.asarray(c, np.float64) / 255.0
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def lin2srgb(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.power(c, 1 / 2.4) - 0.055)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    t = np.asarray(t)[..., None] if np.ndim(t) == 1 else t
    return a * (1 - t) + b * t


# per material: shadow tint (colour in deep occlusion), edge light colour, edge strength, cavity strength
LOOK = {
    "skin": dict(shadow=(180, 82, 62), edge=(255, 226, 190), e=0.26, cav=0.12, ao=0.6),
    "ear_in": dict(shadow=(140, 56, 46), edge=(255, 210, 180), e=0.1, cav=0.3),
    "hair": dict(shadow=(6, 5, 14), edge=(64, 72, 112), e=0.14, cav=0.35),
    "lash": dict(shadow=(10, 8, 12), edge=(80, 70, 90), e=0.05, cav=0.0),
    "brow": dict(shadow=(10, 8, 12), edge=(80, 76, 100), e=0.1, cav=0.0),
    "eye": dict(shadow=(150, 150, 175), edge=(255, 255, 255), e=0.0, cav=0.0),
    "mouth": dict(shadow=(50, 10, 16), edge=(150, 50, 60), e=0.0, cav=0.0),
    "teeth": dict(shadow=(170, 160, 165), edge=(255, 255, 255), e=0.05, cav=0.2),
    "tongue": dict(shadow=(120, 40, 46), edge=(240, 140, 140), e=0.1, cav=0.1),
    "gi": dict(shadow=(176, 52, 10), edge=(255, 196, 96), e=0.32, cav=0.3, ao=0.85),
    "trim": dict(shadow=(206, 128, 34), edge=(255, 244, 170), e=0.35, cav=0.2, ao=0.7),
    "band": dict(shadow=(206, 122, 30), edge=(255, 240, 160), e=0.3, cav=0.2, ao=0.7),
    "pants": dict(shadow=(16, 18, 46), edge=(110, 128, 196), e=0.35, cav=0.35),
    "wrap": dict(shadow=(150, 128, 112), edge=(255, 255, 250), e=0.2, cav=0.4),
    "boot": dict(shadow=(54, 24, 12), edge=(214, 140, 86), e=0.4, cav=0.35),
    "cuff": dict(shadow=(70, 34, 18), edge=(226, 160, 104), e=0.35, cav=0.3),
    "sole": dict(shadow=(24, 16, 14), edge=(110, 86, 74), e=0.25, cav=0.2),
    "strap": dict(shadow=(30, 16, 10), edge=(150, 100, 70), e=0.3, cav=0.2),
    "gold": dict(shadow=(150, 80, 10), edge=(255, 250, 200), e=0.5, cav=0.3),
    "sash": dict(shadow=(96, 96, 110), edge=(255, 255, 255), e=0.25, cav=0.35),
    "knot": dict(shadow=(96, 96, 110), edge=(255, 255, 255), e=0.25, cav=0.35),
}


def value_noise(P, scale, seed=0):
    """Smooth 3D value noise in [-1, 1] (for painterly colour variation)."""
    rng = np.random.default_rng(seed)
    perm = rng.integers(0, 2**31 - 1, size=(4096,), dtype=np.int64)
    q = P * scale
    i0 = np.floor(q).astype(np.int64)
    f = q - i0
    f = f * f * (3 - 2 * f)

    def h(ix, iy, iz):
        k = (ix * 73856093) ^ (iy * 19349663) ^ (iz * 83492791)
        return (perm[k % 4096] % 10000) / 5000.0 - 1.0

    out = 0.0
    for dx in (0, 1):
        wx = f[:, 0] if dx else 1 - f[:, 0]
        for dy in (0, 1):
            wy = f[:, 1] if dy else 1 - f[:, 1]
            for dz in (0, 1):
                wz = f[:, 2] if dz else 1 - f[:, 2]
                out = out + wx * wy * wz * h(i0[:, 0] + dx, i0[:, 1] + dy, i0[:, 2] + dz)
    return out


def paint_eyes(hero, P, N, col, mask):
    """Anime eyes: amber iris darker at the top, dark ring, pupil, two white highlights."""
    if not mask.any():
        return
    for e in hero.EYES:
        c, g, s = e["center"], e["gaze"], e["side"]
        up = np.array([0.0, 0.0, 1.0])
        up = up - (up @ g) * g
        up /= np.linalg.norm(up)
        right = np.cross(g, up)
        v = P - c
        sel = mask & (np.linalg.norm(v, axis=1) < 0.075) & ((v @ g) > 0)
        if not sel.any():
            continue
        x = v[sel] @ right
        y = v[sel] @ up
        y = y - 0.002  # iris sits a bit low under the heavy lid
        r = np.sqrt(x * x + y * y)
        cc = col[sel]
        R_IRIS, R_PUPIL = 0.0235, 0.0105
        iris_top = srgb2lin((150, 58, 12))
        iris_mid = srgb2lin((232, 128, 24))
        iris_low = srgb2lin((255, 206, 90))
        t = smooth(-R_IRIS, R_IRIS, y)
        iris = mix(mix(iris_low, iris_mid, smooth(0.0, 0.6, t)), iris_top, smooth(0.55, 1.0, t))
        # radial streaks in the iris
        ang = np.arctan2(y, x)
        iris *= (0.92 + 0.08 * np.sin(ang * 14 + 1.3))[:, None]
        ring = smooth(R_IRIS - 0.0045, R_IRIS - 0.001, r)
        iris = mix(iris, srgb2lin((70, 22, 6)), ring)
        a_iris = 1 - smooth(R_IRIS - 0.0008, R_IRIS + 0.0008, r)
        cc = mix(cc, iris, a_iris)
        a_pup = 1 - smooth(R_PUPIL - 0.001, R_PUPIL + 0.001, r)
        cc = mix(cc, srgb2lin((24, 10, 8)), a_pup)
        # highlights: big one upper-outer, small one lower-inner
        for hx, hy, hr in ((-s * 0.0075, 0.0085, 0.0058), (s * 0.009, -0.009, 0.0028)):
            d = np.sqrt((x - hx) ** 2 + (y - hy) ** 2)
            a = 1 - smooth(hr - 0.0009, hr + 0.0009, d)
            cc = mix(cc, srgb2lin((255, 255, 255)), a)
        col[sel] = cc


def paint(hero, group, maps, cover, bounds, res):
    lo, hi = np.array(bounds[0]), np.array(bounds[1])
    pos = maps["pos"].reshape(-1, 3).astype(np.float64)
    nrm = maps["nrm"].reshape(-1, 3).astype(np.float64) * 2 - 1
    ao = maps["ao"].reshape(-1).astype(np.float64)
    m = cover.reshape(-1) & (pos.sum(axis=1) > 1e-6)
    P = lo + pos[m] * (hi - lo)
    N = nrm[m]
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
    A = ao[m]
    t0 = time.time()
    mat = sdf.eval_points(group, P, "classify")
    names = group.material_names()
    print(f"  classify {len(P)} texels: {time.time() - t0:.0f} s", flush=True)
    # curvature from the field: Laplacian of the distance (convex > 0)
    t0 = time.time()
    h = 0.007
    f0 = sdf.eval_points(group, P, "field")
    lap = -6 * f0
    for i in range(3):
        e = np.zeros(3)
        e[i] = h
        lap += sdf.eval_points(group, P + e, "field") + sdf.eval_points(group, P - e, "field")
    lap /= h * h
    curv = np.clip(lap / 40.0, -1, 1)
    # hair: measure over a wider step, so the light follows the big lock shapes and not small dents
    names0 = group.material_names()
    if "hair" in names0:
        hs = mat == names0.index("hair")
        Ph, h2 = P[hs], 0.014
        lap2 = -6 * f0[hs]
        for i in range(3):
            e = np.zeros(3)
            e[i] = h2
            lap2 += sdf.eval_points(group, Ph + e, "field") + sdf.eval_points(group, Ph - e, "field")
        curv[hs] = np.clip(lap2 / (h2 * h2) / 40.0, -1, 1)
    print(f"  curvature: {time.time() - t0:.0f} s", flush=True)

    colors = dict(hero.COLORS)
    base = np.array([srgb2lin(colors[n]) for n in names])[mat]
    col = base.copy()
    top = N[:, 2] * 0.5 + 0.5
    aoc = smooth(0.12, 0.92, A)
    z = P[:, 2]
    noise = value_noise(P, 9.0, seed=3) * 0.6 + value_noise(P, 23.0, seed=7) * 0.4
    fine = value_noise(P, 90.0, seed=11)
    weave = np.sin(P[:, 0] * 1400 + P[:, 1] * 300) * np.sin(P[:, 2] * 1400 + P[:, 1] * 300) * 0.6 + value_noise(P, 160.0, seed=5) * 0.4
    for i, n in enumerate(names):
        sel = mat == i
        if not sel.any():
            continue
        L = LOOK.get(n, dict(shadow=(60, 60, 70), edge=(255, 255, 255), e=0.2, cav=0.3))
        c = col[sel]
        sh = srgb2lin(L["shadow"])
        ed = srgb2lin(L["edge"])
        a = aoc[sel] ** 0.85
        k_ao = L.get("ao", 0.82)
        c = mix(sh, c, (1 - k_ao) + k_ao * a)
        c = c * (0.78 + 0.34 * top[sel])[:, None]
        cv = curv[sel]
        c = mix(c, ed, np.clip(cv, 0, 1) * L["e"])
        c = c * (1 - L["cav"] * np.clip(-cv, 0, 1))[:, None]
        if n in ("gi", "pants", "boot", "wrap", "sash", "knot", "band", "skin", "cuff", "trim"):
            c = c * (1 + 0.05 * noise[sel])[:, None]
        if n in ("gi", "pants", "wrap", "sash", "knot", "band"):
            c = c * (1 + 0.045 * weave[sel])[:, None]  # fine cloth grain
        if n in ("boot", "cuff", "strap"):
            c = c * (1 + 0.07 * fine[sel])[:, None]  # worn leather
        col[sel] = c

    # ---- special painting ------------------------------------------------------------------
    nm = {n: i for i, n in enumerate(names)}
    if "skin" in nm:
        sk = mat == nm["skin"]
        # blush on cheeks and nose tip, warm knuckles
        for cx, cy, cz, rr, amt in ((0.1, -0.165, 1.392, 0.034, 0.5), (-0.1, -0.165, 1.392, 0.034, 0.5), (0, -0.22, 1.39, 0.022, 0.4)):
            d = np.linalg.norm(P - (cx, cy, cz), axis=1)
            w = (1 - smooth(rr * 0.2, rr, d)) * amt * sk
            col = col * (1 - w[:, None] * np.array([0.0, 0.14, 0.12]))
    if "hair" in nm:
        hm = mat == nm["hair"]
        # anime sheen: a narrow cool highlight on the upper side of each lock
        lightdir = np.array([-0.2, -0.5, 0.85])
        lightdir /= np.linalg.norm(lightdir)
        facing = smooth(0.62, 0.92, N @ lightdir)
        bulge = smooth(0.05, 0.5, curv)
        brk = smooth(-0.2, 0.4, value_noise(P, 14.0, seed=21))
        hl = facing * bulge * brk * hm
        col = mix(col, srgb2lin((84, 96, 146)), np.clip(hl * 0.75, 0, 1))
        # roots darker, tips a touch bluer
        tip = smooth(1.8, 2.06, z) * hm * 0.25
        col = mix(col, srgb2lin((52, 56, 92)), tip)
    if "eye" in nm:
        paint_eyes(hero, P, N, col, mat == nm["eye"])
    if "skin" in nm:
        sk = mat == nm["skin"]
        warm = smooth(0.25, 0.8, curv) * sk * 0.35  # knuckles, elbows, nose tip: a little redder
        col = mix(col, col * np.array([1.06, 0.82, 0.76]), warm)
    # sewn seams: dashed lines a little inside the border of a cloth/leather part
    from scipy.spatial import cKDTree

    seams = {"gi": ((150, 56, 12), 0.013), "trim": ((200, 120, 30), 0.009), "pants": ((24, 28, 62), 0.012),
             "boot": ((70, 36, 20), 0.011), "cuff": ((92, 52, 28), 0.01), "band": ((200, 120, 28), 0.008)}
    dash = np.sin((P[:, 0] * 0.8 + P[:, 1] * 0.5 + P[:, 2]) * (2 * np.pi / 0.016)) > -0.2
    for n, (scol, off) in seams.items():
        if n not in nm:
            continue
        own = mat == nm[n]
        other = ~own
        if not own.any() or not other.any():
            continue
        oth = P[other]
        if len(oth) > 400000:
            oth = oth[:: len(oth) // 400000 + 1]
        dist, _ = cKDTree(oth).query(P[own], k=1, distance_upper_bound=off * 2)
        line = (1 - smooth(0.0016, 0.0032, np.abs(dist - off))) * dash[own]
        cc = col[own]
        col[own] = mix(cc, srgb2lin(scol), line * 0.8)
    if "teeth" in nm:
        tm = mat == nm["teeth"]
        col = mix(col, srgb2lin((214, 206, 210)), smooth(0.0, 1.0, -(P[:, 2] - 1.337) / 0.008) * tm * 0.6)
    if "gi" in nm:
        gm = mat == nm["gi"]
        # darker hem band and armhole edges (sewn seams)
        hem = (1 - smooth(0.6, 0.625, z)) * gm
        col = mix(col, col * np.array([0.78, 0.6, 0.5]), hem)
    # lower body a bit darker (grounding, like the genre leader's renders)
    col *= (0.86 + 0.14 * smooth(0.0, 0.9, z))[:, None]

    # roughness / metalness
    rough = np.array([hero.SURFACE.get(n, (0.7, 0.0))[0] for n in names])[mat] + 0.04 * noise
    metal = np.array([hero.SURFACE.get(n, (0.7, 0.0))[1] for n in names])[mat]

    def to_img(values, channels):
        img = np.zeros((res * res, channels), np.float64)
        img[m] = values.reshape(len(values), channels)
        img = img.reshape(res, res, channels)
        # fill the empty texels around islands with the nearest painted colour (no seams in mipmaps)
        mask2 = m.reshape(res, res)
        idx = ndimage.distance_transform_edt(~mask2, return_distances=False, return_indices=True)
        return img[idx[0], idx[1]]

    out = {
        "color": to_img(lin2srgb(col), 3),
        "rough": to_img(np.clip(rough, 0.05, 1), 1),
        "metal": to_img(metal, 1),
    }
    return out, names, mat


def save(arr, path, res, mode):
    a = np.clip(arr, 0, 1)
    a = (a * 255 + 0.5).astype(np.uint8)
    if a.ndim == 3 and a.shape[2] == 1:
        a = a[..., 0]
    im = Image.fromarray(a[::-1], mode)  # Blender rows are bottom-up
    if im.size[0] != res:
        im = im.resize((res, res), Image.LANCZOS)
    im.save(path)


def main():
    src = sys.argv[1] if len(sys.argv) > 1 else "/tmp/hero/bake"
    out = sys.argv[2] if len(sys.argv) > 2 else "/tmp/hero/tex"
    hero = importlib.import_module(sys.argv[3] if len(sys.argv) > 3 else "solar_striker")
    os.makedirs(out, exist_ok=True)
    info = json.load(open(os.path.join(src, "info.json")))
    groups = {g.name: g for g in hero.build(0.004)}
    for name in info["groups"]:
        t0 = time.time()
        maps = dict(np.load(os.path.join(src, f"{name}_maps.npz")))
        cover = np.load(os.path.join(src, f"{name}_cover.npy"))
        res = cover.shape[0]
        out_res = min(OUT_RES, res) if name != "TeamColor" else min(512, res)
        tex, names, _ = paint(hero, groups[name], maps, cover, info["bounds"][name], res)
        save(tex["color"], os.path.join(out, f"{name}_Color.png"), out_res, "RGB")
        save(tex["rough"], os.path.join(out, f"{name}_Roughness.png"), out_res, "L")
        save(tex["metal"], os.path.join(out, f"{name}_Metalness.png"), out_res, "L")
        nimg = Image.open(os.path.join(src, f"{name}_normal.png")).convert("RGB")
        # dilate the normal map too
        na = np.asarray(nimg)[::-1].astype(np.float64) / 255.0
        mask2 = cover
        idx = ndimage.distance_transform_edt(~mask2, return_distances=False, return_indices=True)
        na = na[idx[0], idx[1]]
        save(na, os.path.join(out, f"{name}_Normal.png"), out_res, "RGB")
        print(f"{name}: painted in {time.time() - t0:.0f} s ({', '.join(names)})", flush=True)


if __name__ == "__main__":
    main()
