"""Chibi anime base for Aura Royale heroes: ~2.6 heads tall, soft shapes, eyes as painted-on geometry.

build_chibi(spec) returns (groups, rig) for pipeline.build_model. Parts:
  Body (torso, head, hair, face, accessories), ArmL, ArmR (attack arm, role Throw), LegL, LegR (role Walk), TeamColor.
Front faces Blender -Y. Character's right arm = Blender -X side (viewer's left when facing the front).
"""
import math
from mathutils import Vector, Matrix
from common import *

def to_world(o):
    bpy.context.view_layer.update()
    o.data.transform(o.matrix_world); o.matrix_world = Matrix.Identity(4); return o

def capsule(p0, p1, r, m, seg=16, r1=None):
    p0, p1 = Vector(p0), Vector(p1); r1 = r if r1 is None else r1
    d = p1 - p0; L = d.length
    c = cyl(1, 1, (0, 0, 0), seg, r2=r1 / r) if r1 != r else cyl(1, 1, (0, 0, 0), seg)
    o = active(); o.scale = (r, r, L); apply(o)
    o.rotation_euler = d.to_track_quat('Z', 'Y').to_euler(); o.location = (p0 + p1) / 2
    to_world(o)
    a = to_world(sphere(r, tuple(p0), seg=seg, ring=10)); b = to_world(sphere(r1, tuple(p1), seg=seg, ring=10))
    return [finish(o, m), finish(a, m), finish(b, m)]

def blob(r, loc, m, scale=(1, 1, 1), seg=None, ring=None, rot=(0, 0, 0)):
    big = r * max(scale) > 0.12
    seg = seg or (24 if big else 14); ring = ring or (14 if big else 8)
    return finish(to_world(sphere(r, loc, scale=scale, seg=seg, ring=ring, rot=rot)), m)

def spike(base, tip, r, m, bend=None, seg=12):
    """A soft hair chunk: curved tapered tube from base to tip (rounded base, near-pointed soft tip).
    bend = offset of the middle point; default bends the chunk a little downward/backward like hair weight."""
    base, tip = Vector(base), Vector(tip)
    mid = (base + tip) / 2 + (Vector(bend) if bend is not None else Vector((0, 0.04, -0.03)) * (tip - base).length)
    q1 = base + (mid - base) * 0.5
    return [tube([tuple(base), tuple(q1), tuple(mid), tuple(tip)], [r, r * 0.9, r * 0.62, r * 0.12], m, res=5, bres=3),
            blob(r * 0.9, tuple(base), m, seg=10, ring=6)]

HEAD_Z = 1.36; HEAD_R = 0.42

def surf_y(x, z, lift=0.0):
    """Front (-Y) surface of the head sphere at (x, z), plus `lift` towards the viewer."""
    d = HEAD_R ** 2 - x ** 2 - (z - HEAD_Z) ** 2
    return -math.sqrt(max(d, 0.0004)) * 0.95 - lift

def face(spec, out):
    """Anime face: tall eyes that are mostly iris, thick upper lash line with an outer flick, thin brows,
    tiny mouth. Everything is thin geometry lying on the face (reads as painted, no outlines)."""
    eye_col = mat("iris_" + spec["name"], spec.get("eyes", (70, 120, 220)))
    eye_lo = mat("irisLo_" + spec["name"], tuple(min(255, int(c * 0.55 + 255 * 0.45)) for c in spec.get("eyes", (70, 120, 220))))
    WHITE = mat("white", (252, 252, 252)); DARK = mat("dark", (34, 26, 48)); BLUSH = mat("blush", (255, 182, 186))
    LASH = mat("lash", (40, 28, 44)); MOUTH = mat("mouth", (170, 60, 70))
    sharp = spec.get("sharp", 0.0)  # 0 = big round eyes, 1 = narrow fierce eyes
    eh = 0.125 * (1 - 0.35 * sharp); ew = 0.085
    ez = HEAD_Z - 0.07
    for sx in (-1, 1):
        x = sx * 0.15
        y0 = surf_y(x, ez)
        out.append(blob(ew, (x, y0 + 0.012, ez), WHITE, scale=(1.0, 0.28, eh / ew)))
        out.append(blob(ew * 0.86, (x + sx * 0.004, y0 - 0.002, ez - 0.012), eye_col, scale=(1.0, 0.28, eh / ew * 0.98)))
        out.append(blob(ew * 0.6, (x + sx * 0.004, y0 - 0.008, ez - 0.045), eye_lo, scale=(1.0, 0.25, 0.8)))  # lighter lower iris
        out.append(blob(ew * 0.42, (x + sx * 0.004, y0 - 0.012, ez + 0.0), DARK, scale=(0.9, 0.25, 1.3)))
        out.append(blob(0.028, (x - sx * 0.03, surf_y(x - sx * 0.03, ez + 0.04, 0.02), ez + 0.04), WHITE, scale=(1, 0.4, 1.15)))
        out.append(blob(0.013, (x + sx * 0.03, surf_y(x + sx * 0.03, ez - 0.05, 0.02), ez - 0.05), WHITE, scale=(1, 0.4, 1)))
        # upper lash line: arc over the eye, thick, with a flick at the outer corner (sloped down to the outside if sharp)
        top = ez + eh * 0.95
        pts, rad = [], []
        for i, t in enumerate((-1.1, -0.5, 0.15, 0.75, 1.15, 1.45)):
            px = x + sx * t * ew
            pz = top - (t ** 2) * 0.035 + (0.012 if t > 1.0 else 0) - sharp * 0.03 * t
            pts.append((px, surf_y(px, pz, 0.012), pz)); rad.append((0.013, 0.019, 0.022, 0.022, 0.017, 0.006)[i])
        out.append(tube(pts, rad, LASH, res=8, bres=3))
        # thin lower lash hint at the outer side
        pz = ez - eh * 0.9
        out.append(tube([(x + sx * 0.02, surf_y(x + sx * 0.02, pz, 0.008), pz), (x + sx * ew * 0.9, surf_y(x + sx * ew * 0.9, pz + 0.03, 0.008), pz + 0.03)], [0.005, 0.007], LASH, res=4, bres=2))
        # brow: thin arc, angled down to the middle when fierce
        bz = top + 0.07
        tilt = spec.get("brows", 0) / 100.0
        bp = []
        for t in (-0.9, 0.0, 0.9):
            px = x + sx * t * ew
            pz = bz - 0.015 * t * t + tilt * 0.25 * t
            bp.append((px, surf_y(px, pz, 0.008), pz))
        out.append(tube(bp, [0.007, 0.01, 0.006], LASH, res=6, bres=2))
        out.append(blob(0.045, (sx * 0.25, surf_y(sx * 0.25, ez - 0.13, -0.005), ez - 0.13), BLUSH, scale=(1, 0.25, 0.5)))
    mood = spec.get("mouth", "smile"); mz = HEAD_Z - 0.27
    if mood == "smile":
        out.append(tube([(-0.035, surf_y(-0.035, mz + 0.01, 0.005), mz + 0.01), (0, surf_y(0, mz, 0.005), mz), (0.035, surf_y(0.035, mz + 0.01, 0.005), mz + 0.01)], [0.007, 0.009, 0.007], LASH, res=6, bres=2))
    elif mood == "grin":
        out.append(blob(0.032, (0, surf_y(0, mz, -0.004), mz), MOUTH, scale=(1.3, 0.3, 0.75)))
    else:
        out.append(tube([(-0.025, surf_y(-0.025, mz, 0.005), mz), (0.025, surf_y(0.025, mz, 0.005), mz)], [0.006, 0.006], LASH, res=3, bres=2))

def anime_head(skin):
    """Sphere with a soft pointed chin and slimmer cheeks."""
    o = to_world(sphere(HEAD_R, (0, 0, HEAD_Z), seg=40, ring=24))
    for v in o.data.vertices:
        dz = HEAD_Z - v.co.z
        t = max(0.0, min(1.0, dz / HEAD_R))
        if t > 0:
            front = max(0.0, -v.co.y / HEAD_R)
            v.co.x *= 1 - 0.32 * t ** 1.4
            v.co.z -= 0.09 * t ** 2 * front
            v.co.y *= 1 - 0.1 * t
        v.co.y *= 0.95
    return o

def stretch(objs, z0=1.0, k=1.25, s=0.93):
    """Anime proportions: body below the neck gets taller and slimmer, head gets a bit smaller."""
    for o in objs:
        to_world(o)
        if o.type != 'MESH': continue
        for v in o.data.vertices:
            z = v.co.z
            v.co.x *= s; v.co.y *= s
            v.co.z = z * k if z < z0 else z0 * k + (z - z0) * s

def build_chibi(spec):
    S = spec
    SKIN = mat("skin_" + S["name"], S.get("skin", (255, 214, 186)))
    TOP = mat("top_" + S["name"], S["top"]); PANTS = mat("pants_" + S["name"], S["pants"])
    SHOE = mat("shoe_" + S["name"], S.get("shoes", (70, 60, 80)))
    TEAM = mat("team", (235, 235, 235))
    body, team, arml, armr, legl, legr = [], [], [], [], [], []
    w = S.get("width", 1.0)
    # torso: soft egg
    body.append(blob(0.3, (0, 0, 0.72), TOP, scale=(1.0 * w, 0.78, 1.05)))
    body.append(blob(0.26, (0, 0, 0.5), PANTS, scale=(1.02 * w, 0.82, 0.6)))
    body.append(blob(0.11, (0, 0, 0.98), SKIN, scale=(1, 1, 0.9)))  # neck
    # head
    body.append(finish(anime_head(SKIN), SKIN))
    for sx in (-1, 1):
        body.append(blob(0.07, (sx * HEAD_R * 0.98, 0.02, HEAD_Z - 0.04), SKIN, scale=(0.5, 0.8, 1)))  # ears
    face(S, body)
    # legs (hip hinges)
    for sx, grp in ((-1, legr), (1, legl)):
        hip = (sx * 0.13 * w, 0, 0.45)
        grp += capsule(hip, (sx * 0.14 * w, 0, 0.14), 0.1, PANTS)
        grp.append(blob(0.12, (sx * 0.14 * w, -0.05, 0.07), SHOE, scale=(0.9, 1.35, 0.65)))
    # arms (shoulder hinges); right arm (Blender -X) is the attack arm
    for sx, grp in ((-1, armr), (1, arml)):
        sh = (sx * 0.3 * w, 0, 0.88)
        grp += capsule(sh, (sx * 0.4 * w, -0.04, 0.56), 0.085, mat("sleeve_" + S["name"], S.get("sleeve", S["top"])))
        grp.append(blob(0.09, (sx * 0.41 * w, -0.05, 0.5), SKIN))
    groups = {"Body": body, "ArmL": arml, "ArmR": armr, "LegL": legl, "LegR": legr, "TeamColor": team}
    ctx = {"SKIN": SKIN, "TOP": TOP, "PANTS": PANTS, "TEAM": TEAM, "w": w}
    S["extras"](groups, ctx)
    groups = {k: v for k, v in groups.items() if v}
    stretch([o for v in groups.values() for o in v])
    rig = {
        "ArmR": {"role": "Throw", "hinge": (-0.3 * w, 0, 0.88), "axis": (-1, 0, 0)},
        "ArmL": {"role": "Walk", "hinge": (0.3 * w, 0, 0.88), "axis": (-1, 0, 0), "phase": math.pi},
        "LegL": {"role": "Walk", "hinge": (0.13 * w, 0, 0.45), "axis": (-1, 0, 0), "phase": 0},
        "LegR": {"role": "Walk", "hinge": (-0.13 * w, 0, 0.45), "axis": (-1, 0, 0), "phase": math.pi},
    }
    rig = {k: v for k, v in rig.items() if k in groups}
    rig.update(S.get("rig", {}))
    return groups, rig
