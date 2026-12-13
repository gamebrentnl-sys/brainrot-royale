"""AST-001 Solar Striker (card Id "Sokkolino"): an original shonen brawler.

Look: jet-black spiky hair that flares up like a sun crown, sleeveless orange gi with gold lapels and a
sun emblem on the back, navy sash (team colour in the game), navy gi pants, white wrist wraps, huge
fists and chunky leather boots. Proportions in the mobile-arena style: big head, very broad shoulders,
heavy arms and hands, short sturdy legs (about 3.8 heads tall without the hair).

Everything here is a smooth distance-field shape that is blended like clay (see sdf.py). Three groups
become three meshes: Head (face, hair, neck), Body, and TeamColor (the sash).
"""
from __future__ import annotations

import math

import numpy as np

from sdf import (
    Group,
    bezier,
    capsule,
    chain,
    elliptic_ring,
    ellipsoid,
    euler,
    frame,
    halfspace,
    intersect,
    norm,
    prism2d,
    project_to,
    quad_bezier,
    ribbon,
    round_box,
    round_cone,
    sphere,
    subtract,
    torus,
    union,
    v3,
)

NAME = "Sokkolino"
TITLE = "Solar Striker"

BONES = [
    # name, head, tail, parent
    ("Root", (0, 0, 0), (0, 0, 0.2), None),
    ("Hips", (0, 0.02, 0.66), (0, 0.02, 0.84), "Root"),
    ("Spine", (0, 0.02, 0.84), (0, 0.02, 1.0), "Hips"),
    ("Chest", (0, 0.02, 1.0), (0, 0.03, 1.2), "Spine"),
    ("Neck", (0, 0.03, 1.2), (0, 0.025, 1.33), "Chest"),
    ("Head", (0, 0.025, 1.33), (0, 0.02, 1.72), "Neck"),
]
for side, s in (("L", 1), ("R", -1)):
    BONES += [
        (f"Shoulder.{side}", (s * 0.08, 0.03, 1.2), (s * 0.3, 0.03, 1.15), "Chest"),
        (f"UpperArm.{side}", (s * 0.35, 0.03, 1.13), (s * 0.5, 0.075, 0.9), f"Shoulder.{side}"),
        (f"LowerArm.{side}", (s * 0.5, 0.075, 0.9), (s * 0.54, -0.09, 0.73), f"UpperArm.{side}"),
        (f"Hand.{side}", (s * 0.54, -0.09, 0.73), (s * 0.56, -0.2, 0.6), f"LowerArm.{side}"),
        (f"UpperLeg.{side}", (s * 0.115, 0.02, 0.64), (s * 0.185, -0.06, 0.38), "Hips"),
        (f"LowerLeg.{side}", (s * 0.185, -0.06, 0.38), (s * 0.205, 0.0, 0.13), f"UpperLeg.{side}"),
        (f"Foot.{side}", (s * 0.205, 0.0, 0.13), (s * 0.21, -0.2, 0.06), f"LowerLeg.{side}"),
    ]
BONE_NAMES = [b[0] for b in BONES]

# Base colours (sRGB 0-255) of every material. The painter adds light, shadow and detail on top.
COLORS = {
    "skin": (238, 168, 118),
    "skin_dark": (214, 136, 100),
    "hair": (24, 22, 34),
    "lash": (24, 18, 26),
    "brow": (28, 24, 34),
    "eye": (250, 247, 242),
    "mouth": (104, 28, 36),
    "teeth": (252, 249, 240),
    "tongue": (214, 92, 96),
    "ear_in": (220, 140, 108),
    "gi": (255, 128, 22),
    "trim": (255, 200, 64),
    "pants": (44, 54, 102),
    "wrap": (246, 240, 226),
    "boot": (128, 70, 40),
    "cuff": (160, 98, 58),
    "sole": (58, 40, 34),
    "strap": (76, 46, 32),
    "gold": (255, 206, 72),
    "band": (255, 196, 46),
    "sash": (232, 232, 236),  # TeamColor: light, tinted in the game (navy in previews)
    "knot": (232, 232, 236),
}
# Material look in the renders/game (roughness, metalness)
SURFACE = {
    "skin": (0.55, 0.0),
    "hair": (0.42, 0.0),
    "lash": (0.5, 0.0),
    "brow": (0.6, 0.0),
    "eye": (0.15, 0.0),
    "mouth": (0.5, 0.0),
    "teeth": (0.25, 0.0),
    "tongue": (0.35, 0.0),
    "gi": (0.8, 0.0),
    "trim": (0.55, 0.0),
    "pants": (0.85, 0.0),
    "wrap": (0.85, 0.0),
    "boot": (0.45, 0.0),
    "cuff": (0.5, 0.0),
    "sole": (0.7, 0.0),
    "strap": (0.5, 0.0),
    "gold": (0.3, 0.5),
    "band": (0.7, 0.0),
    "sash": (0.75, 0.0),
    "knot": (0.75, 0.0),
}
PREVIEW_TEAM = (36, 56, 128)  # navy sash for the preview renders

# Eye painting info for the texture painter: centre, gaze direction, radii of iris/pupil.
EYES = []

HEAD_C = v3((0, 0.02, 1.48))


def _mirror(fn):
    """Call fn(s) for s = +1 (character's left, +X) and s = -1."""
    for s in (1, -1):
        fn(s)


# =========================================================================== HEAD
def build_face(g: Group, B="Head"):
    # --- skull and face mass: wide cheekbones, clean jaw line, slightly pointed chin ---------
    cranium = ellipsoid((0, 0.02, 1.505), (0.192, 0.205, 0.198))
    face = ellipsoid((0, -0.045, 1.428), (0.163, 0.15, 0.16))
    jaw = round_cone((0, -0.05, 1.39), (0, -0.128, 1.288), 0.124, 0.036)
    skull = union([cranium, face], k=0.08)
    skull = union([skull, jaw], k=0.07)
    g.add(skull, mat="skin", bone=B)

    def jaw_corner(s):
        g.add(ellipsoid((s * 0.11, -0.03, 1.355), (0.04, 0.058, 0.045), euler(z=s * 10)), k=0.05, mat="skin", bone=B)
        g.add(ellipsoid((s * 0.104, -0.108, 1.418), (0.05, 0.04, 0.034)), k=0.04, mat="skin", bone=B)  # cheekbone

    _mirror(jaw_corner)
    g.add(ellipsoid((0, -0.122, 1.296), (0.04, 0.034, 0.03)), k=0.03, mat="skin", bone=B)  # chin
    g.add(ellipsoid((0, -0.158, 1.52), (0.13, 0.036, 0.03)), k=0.05, mat="skin", bone=B)  # brow ridge

    # --- neck -------------------------------------------------------------------------------
    g.add(round_cone((0, 0.02, 1.36), (0, 0.035, 1.12), 0.082, 0.104), k=0.05, mat="skin", bone="Neck")
    _mirror(lambda s: g.add(capsule((s * 0.05, -0.02, 1.32), (s * 0.02, -0.07, 1.17), 0.028), k=0.04, mat="skin", bone="Neck"))

    # --- ears -------------------------------------------------------------------------------
    def ear(s):
        R = euler(x=-12, z=s * -18)
        g.add(ellipsoid((s * 0.18, 0.012, 1.43), (0.026, 0.048, 0.066), R), k=0.022, mat="skin", bone=B)
        g.cut(ellipsoid((s * 0.2, 0.006, 1.432), (0.014, 0.03, 0.044), R), k=0.012, mat="ear_in", bone=B)

    _mirror(ear)

    # --- eyes: almond shape under a heavy upper lid = intense, determined look ----------------
    EYES.clear()

    def eye(s):
        c = v3((s * 0.071, -0.166, 1.452))
        tilt = euler(y=-s * 9)
        g.cut(ellipsoid(c + (0, -0.03, 0.004), (0.054, 0.03, 0.036), tilt), k=0.014, mat="skin", bone=B)
        g.add(ellipsoid(c + (0, 0.006, 0), (0.047, 0.032, 0.042), tilt), k=0.003, mat="eye", bone=B)
        EYES.append(dict(center=c + (0, 0.006, 0), gaze=norm((-s * 0.05, -1.0, 0.02)), side=s, radius=0.04))
        # upper lid: covers the top of the eyeball, lower towards the nose (determined look)
        g.add(ellipsoid(c + (s * 0.004, 0.002, 0.047), (0.056, 0.036, 0.022), euler(y=-s * 9, x=0) @ euler(y=s * 0, z=0) @ euler(y=-s * 2)),
              k=0.008, mat="skin", bone=B)
        # thick lash line along the lid edge with a wing at the outer corner
        pts = bezier(c + (-s * 0.046, -0.022, -0.002), c + (-s * 0.022, -0.03, 0.03), c + (s * 0.028, -0.03, 0.032),
                     c + (s * 0.054, -0.02, 0.016), n=14)
        pts = np.vstack([pts, c + (s * 0.07, -0.01, 0.024)])
        rs = np.concatenate([np.linspace(0.006, 0.0095, 7), np.linspace(0.0095, 0.0075, 7), [0.0035]])
        g.add(chain(pts, rs, k=0.004), k=0.005, mat="lash", bone=B)
        # lower lid: a soft fold
        g.add(ellipsoid(c + (s * 0.004, -0.002, -0.036), (0.048, 0.026, 0.011), tilt), k=0.008, mat="skin", bone=B)
        # brow: thick, low and angled down towards the nose
        pts = bezier(c + (-s * 0.04, -0.04, 0.06), c + (-s * 0.008, -0.038, 0.081), c + (s * 0.04, -0.032, 0.088),
                     c + (s * 0.075, -0.004, 0.07), n=12)
        g.add(chain(pts, np.linspace(0.016, 0.0075, 12), flat=1.7, normal=(0, -1, 0.15)), k=0.008, mat="brow", bone=B)

    _mirror(eye)

    # --- nose: small, defined bridge and tip ----------------------------------------------------
    g.add(round_cone((0, -0.2, 1.46), (0, -0.222, 1.392), 0.01, 0.017), k=0.026, mat="skin", bone=B)
    _mirror(lambda s: g.add(ellipsoid((s * 0.017, -0.198, 1.384), (0.013, 0.011, 0.01)), k=0.014, mat="skin", bone=B))

    # --- mouth: big confident lopsided grin, upper teeth showing ---------------------------------
    mc = v3((0.006, -0.182, 1.33))
    Rm = euler(y=-6)
    cav = intersect(ellipsoid(mc + (0, -0.022, 0.004), (0.058, 0.038, 0.026), Rm),
                    halfspace(mc + (0, 0, 0.012), Rm @ v3((0, 0, 1))), k=0.006)
    g.cut(cav, k=0.008, mat="mouth", bone=B)
    g.add(ellipsoid((mc[0], -0.153, mc[2] + 0.007), (0.05, 0.03, 0.0085), Rm), k=0.003, mat="teeth", bone=B)
    g.add(ellipsoid((mc[0], -0.155, mc[2] - 0.014), (0.035, 0.028, 0.01), Rm), k=0.004, mat="tongue", bone=B)
    # smile corners lift the cheeks
    _mirror(lambda s: g.add(ellipsoid(mc + (s * 0.062, 0.022, 0.012 + s * 0.005), (0.018, 0.015, 0.018)), k=0.018, mat="skin", bone=B))


def build_hair(g: Group, B="Head"):
    # --- hair: a flame-like crown of big sculpted locks, pushed up by a headband ----------
    cap = ellipsoid((0, 0.03, 1.54), (0.212, 0.228, 0.205))
    line = halfspace((0, 0, 1.475), -norm((0, 0.55, 1.0)))  # inside = above the hairline plane
    cap = intersect(cap, line, k=0.03)
    g.add(cap, k=0.012, mat="hair", bone=B)
    g.add(ellipsoid((0, 0.0, 1.68), (0.17, 0.17, 0.09)), k=0.06, mat="hair", bone=B)  # volume on top

    def lock(root, tip, r0, face, bend=(0, 0, 0), flat=1.75, tip_r=0.011, k=0.035, n=30, sub=0.0):
        root, tip = v3(root), v3(tip)
        mid = root + (tip - root) * 0.5 + v3(bend)
        pts = quad_bezier(root, mid, tip, n=n)
        t = np.linspace(0, 1, n)
        rs = tip_r + (r0 - tip_r) * (1.0 - t) * (1.0 + 0.3 * np.sin(np.pi * t))
        # flat side faces the viewer: thin front-to-back (or top-to-bottom for locks that point backwards)
        d = norm(tip - root)
        pref = v3((0, -1, 0)) if abs(d[1]) < 0.75 else v3((0, 0, 1))
        fn = norm(pref - (pref @ d) * d)
        # k=0 between the segments: a smooth blend would add a tiny bump at every joint, which the
        # curvature-based painting turns into rings across the lock
        g.add(chain(pts, rs, flat=flat, normal=fn), k=k, mat="hair", bone=B)
        if sub:
            # a smaller lock beside it: the clump splits in two, like sculpted anime hair
            d = norm(tip - root)
            side = norm(np.cross(fn, d)) * sub
            r2 = root + side * r0 * 0.7
            t2 = root + (tip - root) * 0.72 + side * r0 * 1.5 + fn * 0.01
            m2 = r2 + (t2 - r2) * 0.5 + v3(bend) * 0.7
            pts2 = quad_bezier(r2, m2, t2, n=24)
            t_ = np.linspace(0, 1, 24)
            rs2 = tip_r * 0.9 + (r0 * 0.62 - tip_r) * (1.0 - t_) * (1.0 + 0.3 * np.sin(np.pi * t_))
            g.add(chain(pts2, rs2, flat=flat, normal=fn), k=k * 0.6, mat="hair", bone=B)

    # crown: a front row and a taller middle row of separate flame-like spikes, then sides and back
    K = 0.018
    lock((-0.14, -0.1, 1.63), (-0.34, 0.0, 1.92), 0.085, (-0.45, -1, 0.35), bend=(-0.01, -0.05, 0.0), k=K, sub=-1)
    lock((-0.05, -0.13, 1.66), (-0.1, -0.02, 2.02), 0.09, (-0.15, -1, 0.35), bend=(0, -0.06, 0.0), k=K)
    lock((0.05, -0.13, 1.66), (0.13, 0.0, 2.04), 0.09, (0.15, -1, 0.35), bend=(0, -0.06, 0.0), k=K, sub=1)
    lock((0.14, -0.1, 1.63), (0.36, 0.02, 1.9), 0.085, (0.45, -1, 0.35), bend=(0.01, -0.05, 0.0), k=K)
    lock((-0.08, 0.0, 1.7), (-0.21, 0.16, 2.07), 0.1, (-0.2, -1, 0.6), bend=(0, -0.04, 0.04), k=K)
    lock((0.08, 0.0, 1.7), (0.19, 0.18, 2.09), 0.1, (0.2, -1, 0.6), bend=(0, -0.04, 0.04), k=K, sub=1)
    lock((-0.17, -0.02, 1.6), (-0.44, 0.1, 1.82), 0.09, (-1, -0.35, 0.5), bend=(0, -0.02, 0.06), k=K, sub=1)
    lock((0.17, -0.02, 1.6), (0.45, 0.12, 1.8), 0.09, (1, -0.35, 0.5), bend=(0, -0.02, 0.06), k=K, sub=-1)
    lock((-0.19, 0.02, 1.52), (-0.41, 0.24, 1.62), 0.075, (-1, 0, 0.25), bend=(-0.02, 0, 0.04), k=K)
    lock((0.19, 0.02, 1.52), (0.42, 0.25, 1.6), 0.075, (1, 0, 0.25), bend=(0.02, 0, 0.04), k=K)
    lock((0.0, 0.08, 1.7), (0.01, 0.42, 1.98), 0.11, (0, 0.5, 1), bend=(0, 0.0, 0.07), k=K, sub=1)
    lock((-0.12, 0.15, 1.62), (-0.31, 0.47, 1.74), 0.095, (-0.4, 1, 0.5), bend=(0, 0, 0.05), k=K, sub=1)
    lock((0.12, 0.15, 1.62), (0.32, 0.48, 1.72), 0.095, (0.4, 1, 0.5), bend=(0, 0, 0.05), k=K, sub=-1)
    lock((0.0, 0.2, 1.47), (0.0, 0.43, 1.32), 0.085, (0, 1, -0.2), bend=(0, 0.04, 0.02), k=K)
    lock((-0.13, 0.17, 1.46), (-0.25, 0.37, 1.33), 0.072, (-0.6, 1, -0.2), bend=(0, 0.03, 0.02), k=K)
    lock((0.13, 0.17, 1.46), (0.26, 0.37, 1.33), 0.072, (0.6, 1, -0.2), bend=(0, 0.03, 0.02), k=K)
    # flat locks lying on the sides of the head (break up the smooth cap)
    for sx in (-1, 1):
        lock((sx * 0.16, 0.12, 1.6), (sx * 0.23, 0.2, 1.43), 0.06, (sx * 1, 0.4, 0), bend=(sx * 0.02, 0, 0), flat=2.4, k=0.02)
        lock((sx * 0.13, -0.02, 1.62), (sx * 0.215, 0.06, 1.47), 0.058, (sx * 1, -0.1, 0), bend=(sx * 0.025, 0, 0), flat=2.4, k=0.02)
    # bangs: one big lock falling over the forehead and the band, one small one, and sideburns
    lock((-0.09, -0.16, 1.645), (-0.15, -0.232, 1.588), 0.05, (-0.2, -1, 0.15), bend=(0, -0.03, 0.0), flat=2.2, tip_r=0.008)
    lock((-0.172, -0.06, 1.53), (-0.19, -0.112, 1.375), 0.05, (-1, -0.25, 0), bend=(-0.015, -0.02, 0), flat=2.0, tip_r=0.007)
    lock((0.172, -0.06, 1.53), (0.192, -0.112, 1.372), 0.05, (1, -0.25, 0), bend=(0.015, -0.02, 0), flat=2.0, tip_r=0.007)
    # headband last: it lies on top of the lock roots (one clean band); only the big bang falls in front of it
    Rb = euler(x=-4)
    ring = elliptic_ring((0, 0.03, 1.552), 0.219, 0.238, 0.024, 0.021, Rb, rad=0.012)
    g.add(ring, k=0.006, mat="band", bone=B)
    kb = v3((0.0, 0.27, 1.54))
    g.add(ellipsoid(kb, (0.04, 0.03, 0.034)), k=0.01, mat="band", bone=B)
    for p1, p2, p3, w in (((0.05, 0.37, 1.52), (0.13, 0.47, 1.45), (0.2, 0.57, 1.35), 1.0),
                          ((-0.04, 0.36, 1.51), (-0.1, 0.44, 1.41), (-0.15, 0.51, 1.29), 0.85)):
        pts = bezier(kb + (0, 0.02, -0.01), v3(p1), v3(p2), v3(p3), n=12)
        rs = np.linspace(0.026, 0.034, 12) * w
        rs[-1] *= 0.6
        g.add(chain(pts, rs, flat=3.0, normal=np.cross(norm(v3(p3) - kb), (0, 0, 1)) + (0, 0, 0.6)), k=0.01, mat="band", bone=B)
    # where the band touches a lock it melts a little: keep the band's own surface yellow
    g.paint(ring.offset(0.004), "band")
    g.paint(ellipsoid(kb, (0.046, 0.036, 0.04)), "band")
    # the big bang falls over the band and the forehead (added after the band so it stays on top)
    lock((0.03, -0.165, 1.63), (0.1, -0.256, 1.478), 0.07, (0.1, -1, 0.15), bend=(0.0, -0.055, 0.01), flat=2.2, tip_r=0.008)


def build_head(voxel=0.004) -> Group:
    g = Group("Head", voxel)
    build_face(g)
    build_hair(g)
    return g


# =========================================================================== BODY
def arm_points(s):
    S = v3((s * 0.35, 0.03, 1.13))
    E = v3((s * 0.5, 0.075, 0.9))
    W = v3((s * 0.54, -0.09, 0.73))
    F = v3((s * 0.55, -0.16, 0.65))
    return S, E, W, F


def leg_points(s):
    H = v3((s * 0.115, 0.02, 0.64))
    K = v3((s * 0.185, -0.06, 0.38))
    A = v3((s * 0.205, 0.0, 0.13))
    return H, K, A


def along(a, b, t):
    return a + (b - a) * t


def build_body(voxel=0.004) -> Group:
    g = Group("Body", voxel)

    # --- torso (skin under the gi; visible in the V-neck) -------------------------------
    g.add(ellipsoid((0, 0.02, 1.05), (0.25, 0.18, 0.21)), mat="skin", bone="Chest")
    g.add(ellipsoid((0, 0.015, 1.16), (0.27, 0.15, 0.09)), k=0.08, mat="skin", bone="Chest")

    def pec(s):
        g.add(ellipsoid((s * 0.103, -0.094, 1.085), (0.112, 0.068, 0.082), euler(y=s * 10)), k=0.05, mat="skin", bone="Chest")

    _mirror(pec)
    g.add(round_cone((0, -0.01, 0.98), (0, 0.0, 0.8), 0.2, 0.176), k=0.08, mat="skin", bone="Spine")
    _mirror(lambda s: g.add(round_cone((s * 0.02, 0.06, 1.25), (s * 0.24, 0.045, 1.19), 0.085, 0.06), k=0.06, mat="skin", bone="Chest"))
    # collarbones and a soft line between the pecs (visible in the open gi)
    _mirror(lambda s: g.add(capsule((s * 0.025, -0.135, 1.2), (s * 0.2, -0.075, 1.215), 0.017), k=0.035, mat="skin", bone="Chest"))
    g.cut(capsule((0, -0.2, 1.16), (0, -0.19, 0.99), 0.012), k=0.03, mat="skin", bone="Chest")
    _mirror(lambda s: g.add(ellipsoid((s * 0.17, 0.07, 1.02), (0.09, 0.1, 0.16)), k=0.06, mat="skin", bone="Chest"))

    # --- arms -----------------------------------------------------------------------
    def arm(s):
        S, E, W, F = arm_points(s)
        ua = frame(E - S)
        fa = frame(W - E)
        g.add(ellipsoid((s * 0.365, 0.02, 1.135), (0.128, 0.132, 0.148), frame(E - S + (s * 0.15, 0, 0.25))), k=0.05, mat="skin", bone=f"UpperArm.{'L' if s > 0 else 'R'}")
        side = "L" if s > 0 else "R"
        g.add(round_cone(S, E, 0.105, 0.08), k=0.05, mat="skin", bone=f"UpperArm.{side}")
        g.add(ellipsoid(along(S, E, 0.5) + (0, -0.04, 0), (0.094, 0.088, 0.14), ua), k=0.045, mat="skin", bone=f"UpperArm.{side}")
        g.add(ellipsoid(along(S, E, 0.42) + (s * 0.01, 0.045, 0), (0.092, 0.094, 0.14), ua), k=0.045, mat="skin", bone=f"UpperArm.{side}")
        g.add(sphere(E, 0.075), k=0.04, mat="skin", bone=f"LowerArm.{side}")
        g.add(round_cone(E, W, 0.09, 0.064), k=0.04, mat="skin", bone=f"LowerArm.{side}")
        g.add(ellipsoid(along(E, W, 0.3) + (s * 0.012, -0.02, 0), (0.102, 0.09, 0.13), fa), k=0.05, mat="skin", bone=f"LowerArm.{side}")
        # wrist wraps: cloth over the lower forearm with spiral bands
        a = along(W, E, -0.08)
        b = along(W, E, 0.5)
        g.add(round_cone(a, b, 0.074, 0.088), k=0.012, mat="wrap", bone=f"LowerArm.{side}")
        for i in range(5):
            c = along(a, b, 0.1 + i * 0.2)
            R = fa @ euler(x=16, y=s * 10)
            r_here = 0.074 + (0.088 - 0.074) * (0.1 + i * 0.2) + 0.004
            g.add(torus(c, r_here, 0.007, R), k=0.008, mat="wrap", bone=f"LowerArm.{side}")
        # --- fist --------------------------------------------------------------
        A = norm(F - W)                     # down the arm, towards the knuckles
        L = norm(np.cross(A, (0, 1, 0))) * s  # lateral (back of the hand)
        L = norm(L - (L @ A) * A)
        Fr = norm(np.cross(L, A))  # front (towards -Y)
        if Fr[1] > 0:
            Fr = -Fr
        R = np.stack([L, Fr, A], axis=1)
        hb = f"Hand.{side}"
        hs = 1.15  # big brawler fists
        g.add(round_box(F + (A * -0.005 + L * 0.008) * hs, v3((0.062, 0.084, 0.074)) * hs, 0.04 * hs, R), k=0.03, mat="skin", bone=hb)
        for j, o in enumerate((0.058, 0.02, -0.02, -0.056)):
            kn = F + (A * 0.06 + L * 0.03 + Fr * o) * hs
            g.add(sphere(kn, (0.031 - 0.002 * (j == 3)) * hs), k=0.016, mat="skin", bone=hb)
            g.add(capsule(kn + L * -0.005, F + (A * 0.062 - L * 0.055 + Fr * o) * hs, (0.029 - 0.002 * (j == 3)) * hs), k=0.018, mat="skin", bone=hb)
        g.add(capsule(F + (-A * 0.03 + Fr * 0.07 - L * 0.02) * hs, F + (A * 0.035 + Fr * 0.078 - L * 0.055) * hs, 0.027 * hs), k=0.014, mat="skin", bone=hb)

    _mirror(arm)

    # --- legs: baggy gi pants -------------------------------------------------------------
    g.add(ellipsoid((0, 0.02, 0.7), (0.205, 0.16, 0.15)), k=0.06, mat="pants", bone="Hips")
    _mirror(lambda s: g.add(ellipsoid((s * 0.09, 0.09, 0.67), (0.1, 0.08, 0.1)), k=0.05, mat="pants", bone="Hips"))

    def leg(s):
        H, K, A = leg_points(s)
        side = "L" if s > 0 else "R"
        g.add(round_cone(H, K, 0.13, 0.108), k=0.06, mat="pants", bone=f"UpperLeg.{side}")
        g.add(round_cone(K, A + (0, 0, 0.14), 0.108, 0.104), k=0.04, mat="pants", bone=f"LowerLeg.{side}")
        g.add(ellipsoid((s * 0.197, -0.03, 0.33), (0.118, 0.112, 0.085)), k=0.04, mat="pants", bone=f"LowerLeg.{side}")
        # folds bunching above the boot
        for i, z in enumerate((0.305, 0.36)):
            R = euler(x=8 - 14 * i, y=s * 6)
            g.add(torus((s * 0.198, -0.025, z), 0.108 - 0.006 * i, 0.012, R), k=0.018, mat="pants", bone=f"LowerLeg.{side}")
        # --- boots --------------------------------------------------------------
        bx = s * 0.205
        g.add(round_cone((bx, 0.01, 0.1), (bx, 0.008, 0.27), 0.098, 0.112), k=0.02, mat="boot", bone=f"LowerLeg.{side}")
        g.add(torus((bx, 0.008, 0.285), 0.11, 0.03, euler(x=-4)), k=0.012, mat="cuff", bone=f"LowerLeg.{side}")
        foot = union([
            round_box((bx + s * 0.004, -0.06, 0.075), (0.09, 0.14, 0.07), 0.065),
            ellipsoid((bx + s * 0.008, -0.17, 0.07), (0.092, 0.09, 0.066)),
        ], k=0.05)
        g.add(foot, k=0.04, mat="boot", bone=f"Foot.{side}")
        sole = intersect(foot.offset(0.014), halfspace((0, 0, 0.042), (0, 0, 1)), k=0.006)
        g.add(sole, k=0.006, mat="sole", bone=f"Foot.{side}")
        g.add(torus((bx, -0.03, 0.14), 0.1, 0.016, euler(x=-28)), k=0.01, mat="strap", bone=f"Foot.{side}")
        g.add(round_box((bx + s * 0.1, -0.02, 0.15), (0.012, 0.03, 0.026), 0.008, euler(x=-28)), k=0.004, mat="gold", bone=f"Foot.{side}")

    _mirror(leg)

    # --- gi top (sleeveless, wrapped, with a short skirt below the sash) ------------------------
    gi_base = union([
        ellipsoid((0, 0.02, 1.045), (0.272, 0.2, 0.232)),
        ellipsoid((0, 0.015, 1.165), (0.288, 0.168, 0.1)),
        round_cone((0, 0.0, 0.97), (0, 0.0, 0.79), 0.216, 0.192),
        round_cone((0, 0.006, 0.8), (0, 0.02, 0.6), 0.196, 0.245),
    ], k=0.08)
    gi = gi_base.offset(0.016)
    gi = subtract(gi, union([sphere((0.362, 0.025, 1.1), 0.128), sphere((-0.362, 0.025, 1.1), 0.128)]), k=0.02)
    vneck = prism2d([(-0.135, 1.34), (0.135, 1.34), (0.035, 0.9), (-0.025, 0.9)], (-0.5, -0.02), rad=0.012)
    gi = subtract(gi, vneck, k=0.012)
    gi = subtract(gi, capsule((0, 0.03, 1.2), (0, 0.03, 1.5), 0.12), k=0.02)  # neck hole
    gi = intersect(gi, halfspace((0, 0, 0.6), (0, 0, -1)), k=0.012)  # hem
    g.add(gi, k=0.006, mat="gi", bone="Chest")

    # lapels: a gold band along the V and round the back of the neck
    path = [(-0.005, 0.83), (-0.03, 0.92), (-0.075, 1.06), (-0.115, 1.2), (-0.125, 1.27)]
    front_l = [(x, -0.4, z) for x, z in path]
    front_r = [(-x + 0.012, -0.4, z) for x, z in path]
    pts_l, _ = project_to(gi_base, np.array(front_l, float) * (1, 0, 1) + (0, -0.15, 0))
    pts_r, _ = project_to(gi_base, np.array(front_r, float) * (1, 0, 1) + (0, -0.15, 0))
    back = []
    for a in np.linspace(-1.0, 1.0, 9):
        ang = a * math.radians(112)
        back.append((0.13 * math.sin(ang), 0.03 + 0.125 * math.cos(ang), 1.275))
    collar_pts = np.vstack([pts_l, np.array(back), pts_r[::-1]])
    collar_pts, normals = project_to(gi_base, collar_pts)
    from scipy.ndimage import gaussian_filter1d

    dense = []
    for i in range(len(collar_pts) - 1):
        for t in np.linspace(0, 1, 10, endpoint=False):
            dense.append(collar_pts[i] * (1 - t) + collar_pts[i + 1] * t)
    dense.append(collar_pts[-1])
    dense = gaussian_filter1d(np.array(dense), 3.0, axis=0, mode="nearest")
    dense, normals = project_to(gi_base, dense)
    normals = gaussian_filter1d(normals, 4.0, axis=0, mode="nearest")
    normals /= np.linalg.norm(normals, axis=1, keepdims=True)
    dense = gaussian_filter1d(dense + normals * 0.024, 2.0, axis=0, mode="nearest")
    g.add(ribbon(dense, 0.046, normals, flat=4.2, k=0.02), k=0.008, mat="trim", bone="Chest")

    # cloth folds above the sash (gathered towards the knot) and at the armpits
    def fold(p0, p1, r=0.018):
        pts = np.array([p0, (np.array(p0) + np.array(p1)) / 2, p1], float)
        pts, nn = project_to(gi_base, pts)
        pts = pts + nn * 0.017
        g.add(chain(pts, [r * 0.4, r, r * 0.3]), k=0.03, mat="gi", bone="Spine")

    for s in (1, -1):
        fold((s * 0.16, -0.12, 0.86), (s * 0.08, -0.17, 0.97))
        fold((s * 0.2, -0.04, 0.86), (s * 0.2, -0.08, 0.99))
        fold((s * 0.19, 0.08, 0.86), (s * 0.13, 0.16, 0.97))
        fold((s * 0.06, 0.18, 0.86), (s * 0.02, 0.2, 0.96))
        fold((s * 0.24, -0.06, 1.06), (s * 0.15, -0.14, 1.0), r=0.012)
        fold((s * 0.24, 0.07, 1.05), (s * 0.16, 0.15, 0.98), r=0.012)
        # skirt folds below the sash
        fold((s * 0.1, -0.2, 0.75), (s * 0.12, -0.22, 0.63), r=0.013)
        fold((s * 0.2, -0.06, 0.75), (s * 0.23, -0.07, 0.63), r=0.013)
        fold((s * 0.16, 0.14, 0.75), (s * 0.19, 0.16, 0.63), r=0.013)

    # sun emblem painted on the back of the gi
    g.paint(_disc_y((0, 1.06), 0.062, y_min=0.06), "trim")
    rays = []
    for i in range(10):
        a = i * math.tau / 10
        d = np.array([math.cos(a), math.sin(a)])
        e = np.array([-d[1], d[0]])
        base = np.array([0, 1.06]) + d * 0.075
        tip = np.array([0, 1.06]) + d * (0.125 if i % 2 == 0 else 0.105)
        rays.append([tuple(base + e * 0.022), tuple(tip), tuple(base - e * 0.022)])
    for tri in rays:
        g.paint(prism2d(tri, (0.06, 0.6)), "trim")
    return g


def _disc_y(cxz, r, y_min=0.0):
    """Region: a disc in the XZ plane seen from behind (y > y_min)."""
    from sdf import Shape

    cx, cz = cxz

    def f(p):
        d = np.sqrt((p[:, 0] - cx) ** 2 + (p[:, 2] - cz) ** 2) - r
        return np.maximum(d, y_min - p[:, 1])

    return Shape(f, (cx, 0.3, cz), r + 0.5)


# =========================================================================== SASH (TeamColor)
def build_sash(voxel=0.004) -> Group:
    g = Group("TeamColor", voxel)
    R = euler(x=-7)
    g.add(elliptic_ring((0, 0.006, 0.82), 0.234, 0.224, 0.05, 0.026, R, rad=0.016), mat="sash", bone="Hips")
    # soft folds on the band
    for i in range(3):
        g.add(elliptic_ring((0, 0.006, 0.795 + 0.025 * i), 0.256, 0.246, 0.006, 0.006, R, rad=0.005), k=0.01, mat="sash", bone="Hips")
    kc = v3((0.075, -0.238, 0.808))
    g.add(ellipsoid(kc, (0.05, 0.036, 0.046), euler(y=20)), k=0.012, mat="knot", bone="Hips")
    g.add(ellipsoid(kc + (-0.055, 0.004, 0.006), (0.04, 0.024, 0.03), euler(y=-25)), k=0.014, mat="knot", bone="Hips")
    g.add(ellipsoid(kc + (0.055, 0.008, 0.012), (0.042, 0.024, 0.03), euler(y=35)), k=0.014, mat="knot", bone="Hips")
    # two tails hanging down, flaring at the ends
    for p1, p2, p3, w in (
        ((0.1, -0.27, 0.66), (0.16, -0.272, 0.55), (0.19, -0.262, 0.44), 1.0),
        ((0.045, -0.274, 0.68), (0.01, -0.276, 0.6), (-0.005, -0.266, 0.5), 0.9),
    ):
        pts = bezier(kc + (0, -0.02, -0.03), v3(p1), v3(p2), v3(p3), n=12)
        rs = np.linspace(0.04, 0.056, 12) * w
        g.add(chain(pts, rs, flat=5.0, normal=(0, 1, 0)), k=0.012, mat="sash", bone="Hips")
    return g


def build(voxel=0.004):
    # the head gets finer voxels: face and hair carry most of the detail
    return [build_head(voxel * 0.875), build_body(voxel), build_sash(voxel)]


BOUNDS = {
    "Head": ((-0.6, -0.36, 1.08), (0.6, 0.66, 2.14)),
    "Body": ((-0.8, -0.42, -0.01), (0.8, 0.36, 1.36)),
    "TeamColor": ((-0.3, -0.32, 0.4), (0.3, 0.3, 0.92)),
}
