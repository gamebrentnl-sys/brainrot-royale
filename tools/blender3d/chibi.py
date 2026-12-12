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
    return [tube([tuple(base), tuple(q1), tuple(mid), tuple(tip)], [r, r * 0.9, r * 0.62, r * 0.12], m, res=6, bres=3),
            blob(r, tuple(base), m, seg=12, ring=8)]

HEAD_Z = 1.36; HEAD_R = 0.42

def face(spec, out):
    eye_col = mat("iris_" + spec["name"], spec.get("eyes", (70, 120, 220)))
    WHITE = mat("white", (252, 252, 252)); DARK = mat("dark", (34, 26, 48)); BLUSH = mat("blush", (255, 160, 170))
    hy = -HEAD_R * 0.93
    for sx in (-1, 1):
        x = sx * 0.155
        # big anime eye: tall white, big iris, dark pupil, two highlights. All flattened onto the face.
        out.append(blob(0.105, (x, hy + 0.035, HEAD_Z - 0.04), WHITE, scale=(0.85, 0.32, 1.15)))
        out.append(blob(0.085, (x, hy + 0.005, HEAD_Z - 0.06), eye_col, scale=(0.82, 0.3, 1.12)))
        out.append(blob(0.05, (x, hy - 0.01, HEAD_Z - 0.065), DARK, scale=(0.8, 0.3, 1.1)))
        out.append(blob(0.026, (x - sx * 0.025, hy - 0.025, HEAD_Z - 0.01), WHITE, scale=(1, 0.4, 1)))
        out.append(blob(0.013, (x + sx * 0.025, hy - 0.025, HEAD_Z - 0.1), WHITE, scale=(1, 0.4, 1)))
        out.append(blob(0.05, (sx * 0.27, hy + 0.09, HEAD_Z - 0.17), BLUSH, scale=(1, 0.3, 0.55)))
        if spec.get("brows"):  # determined/angry brows
            b = cube((0.12, 0.03, 0.028), (0, 0, 0)); b.rotation_euler = (0, sx * math.radians(spec["brows"]), 0)
            b.location = (x, hy + 0.01, HEAD_Z + 0.13); to_world(b); out.append(finish(b, DARK, bevel=0.012, segs=2))
    # mouth
    mood = spec.get("mouth", "smile")
    if mood == "smile":
        out.append(tube([(-0.05, hy + 0.06, HEAD_Z - 0.2), (0, hy + 0.045, HEAD_Z - 0.225), (0.05, hy + 0.06, HEAD_Z - 0.2)], [0.012, 0.014, 0.012], DARK, res=6, bres=3))
    elif mood == "grin":
        out.append(blob(0.045, (0, hy + 0.06, HEAD_Z - 0.21), mat("mouth", (150, 40, 60)), scale=(1.2, 0.3, 0.7)))
    else:
        out.append(blob(0.02, (0, hy + 0.06, HEAD_Z - 0.21), DARK, scale=(1.8, 0.3, 0.5)))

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
    body.append(blob(HEAD_R, (0, 0, HEAD_Z), SKIN, scale=(1.0, 0.95, 0.95), seg=32, ring=20))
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
    rig = {
        "ArmR": {"role": "Throw", "hinge": (-0.3 * w, 0, 0.88), "axis": (-1, 0, 0)},
        "ArmL": {"role": "Walk", "hinge": (0.3 * w, 0, 0.88), "axis": (-1, 0, 0), "phase": math.pi},
        "LegL": {"role": "Walk", "hinge": (0.13 * w, 0, 0.45), "axis": (-1, 0, 0), "phase": 0},
        "LegR": {"role": "Walk", "hinge": (-0.13 * w, 0, 0.45), "axis": (-1, 0, 0), "phase": math.pi},
    }
    rig = {k: v for k, v in rig.items() if k in groups}
    rig.update(S.get("rig", {}))
    return groups, rig
