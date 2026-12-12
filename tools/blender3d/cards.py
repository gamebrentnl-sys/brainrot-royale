"""Aura Royale: arena cards (original designs; roles, colors and props from the card prompt doc).

Run: python cards.py <CardId|all|arenaN> [outdir]
Front = Blender -Y. Each builder returns (groups, rig, team_parts).
"""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import bpy, bmesh
from mathutils import Vector
from common import *
from chibi import blob, capsule, spike, to_world, build_chibi, HEAD_Z, HEAD_R, surf_y
from heroes import hair_cap, bangs, face_locks, torus_obj, star, sash, hand_r, hand_l

def T(): return mat("team", (235, 235, 235))

def cone(r1, r2, base, tip, m, verts=24, bevel=0.0):
    base, tip = Vector(base), Vector(tip); d = tip - base
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=d.length)
    o = active(); o.rotation_euler = d.to_track_quat('Z', 'Y').to_euler(); o.location = (base + tip) / 2
    to_world(o); return finish(o, m, bevel=bevel, segs=2)

def box(size, loc, m, rot=(0, 0, 0), bevel=0.03):
    o = cube(size, (0, 0, 0)); o.rotation_euler = rot; o.location = loc; to_world(o)
    return finish(o, m, bevel=bevel, segs=3)

def cylr(r, a, b, m, verts=32, bevel=0.02):
    return cone(r, r, a, b, m, verts, bevel)

def eyes_simple(out, z, y, dx, r, col=(30, 26, 40), white=True, scale=(1, 0.35, 1.2)):
    for sx in (-1, 1):
        if white: out.append(blob(r * 1.5, (sx * dx, y + 0.01, z), mat("w", (252, 252, 252)), scale=scale))
        out.append(blob(r, (sx * dx, y - 0.01, z), mat("pupil", col), scale=scale))
        out.append(blob(r * 0.35, (sx * dx - sx * r * 0.3, y - 0.03, z + r * 0.4), mat("w", (255, 255, 255)), scale=(1, 0.4, 1)))

# ---------------------------------------------------------------- arena 1
def hollow_masks():
    B, Tm = [], []
    BODY = mat("shade", (40, 30, 60)); PURP = mat("shadePurp", (88, 64, 128)); IVORY = mat("ivory", (242, 238, 229)); HOLE = mat("hole", (22, 18, 31))
    B.append(blob(0.42, (0, 0, 0.95), BODY, scale=(1, 0.95, 1.05)))
    B.append(blob(0.32, (0, 0.02, 0.6), BODY, scale=(1, 0.95, 1)))
    B.append(tube([(0, 0.02, 0.5), (0.05, 0.1, 0.3), (-0.08, 0.2, 0.15), (0.06, 0.32, 0.05)], [0.26, 0.18, 0.1, 0.03], BODY, res=10, bres=4))
    for sx in (-1, 1):  # side wisps
        B += spike((sx * 0.34, 0.02, 0.9), (sx * 0.62, 0.15, 0.7), 0.1, PURP, bend=(0, 0.05, 0.08))
    B += spike((0, 0.1, 1.3), (0.05, 0.35, 1.6), 0.13, PURP, bend=(0, 0.05, 0.05))
    # porcelain mask: front shell of a sphere
    o = to_world(sphere(0.47, (0, -0.02, 1.0), scale=(0.95, 1, 1.12), seg=32, ring=20))
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, -0.22, 0), plane_no=(0, 1, 0), clear_outer=True)
    bm.to_mesh(o.data); bm.free()
    sol = o.modifiers.new("s", "SOLIDIFY"); sol.thickness = 0.04; apply_mods([o]); B.append(finish(o, IVORY))
    for sx in (-1, 1):
        B.append(blob(0.09, (sx * 0.15, -0.46, 1.06), HOLE, scale=(1, 0.35, 1.35), rot=(0, sx * 0.35, 0)))
    for i in range(5):  # teeth slits
        x = (i - 2) * 0.06
        B.append(box((0.018, 0.02, 0.08), (x, -0.47 + abs(x) * 0.3, 0.8), HOLE, bevel=0.006))
    Tm.append(torus_obj(0.2, 0.04, (0, 0.02, 0.66), T(), scale=(1.4, 1.2, 0.6)))
    Tm += spike((0.05, 0.25, 0.68), (0.25, 0.6, 0.45), 0.05, T())
    return {"Body": B, "TeamColor": Tm}, {}

def crow():
    B, Tm = [], []
    BLK = mat("crowBlk", (28, 29, 40)); VIO = mat("crowVio", (60, 64, 96)); BEAK = mat("beak", (70, 66, 74)); RED = mat("crowRed", (216, 50, 64))
    B.append(blob(0.34, (0, 0.05, 0.75), BLK, scale=(0.85, 1.3, 0.85)))
    B.append(blob(0.26, (0, -0.32, 0.95), BLK))
    B.append(cone(0.1, 0.01, (0, -0.5, 0.93), (0, -0.78, 0.86), BEAK, verts=16))
    for sx in (-1, 1):
        B.append(blob(0.07, (sx * 0.13, -0.48, 1.0), RED, scale=(0.8, 0.4, 1)))
        B.append(blob(0.03, (sx * 0.14, -0.51, 1.0), mat("pupil", (20, 16, 24)), scale=(0.8, 0.4, 1)))
        # wings: layered flat feathers spread out
        for k in range(4):
            a = 0.25 + k * 0.17
            base = (sx * 0.2, 0.0 + k * 0.08, 0.85)
            tip = (sx * (0.55 + 0.42 * math.cos(a * 0.6)), 0.05 + k * 0.17, 0.85 + 0.3 * math.sin(a))
            o = blob(0.24, ((base[0] + tip[0]) / 2, (base[1] + tip[1]) / 2, (base[2] + tip[2]) / 2), BLK if k % 2 == 0 else VIO,
                     scale=(1.9, 0.55, 0.12), rot=(0, sx * -0.35, sx * (0.15 + k * 0.12)))
            B.append(o)
    for k in range(3):  # tail fan
        B.append(blob(0.2, ((k - 1) * 0.08, 0.5, 0.68), BLK if k != 1 else VIO, scale=(0.35, 1.4, 0.1), rot=(0, 0, (k - 1) * 0.3)))
    for sx in (-1, 1):  # legs
        B += capsule((sx * 0.1, 0.05, 0.5), (sx * 0.1, 0.0, 0.18), 0.03, BEAK)
    Tm.append(torus_obj(0.045, 0.02, (0.1, 0.03, 0.34), T()))
    return {"Body": B, "TeamColor": Tm}, {}

def flame_spirit():
    B, Tm = [], []
    Y = mat("fsY", (255, 228, 92)); O = mat("fsO", (255, 138, 37)); R = mat("fsR", (232, 75, 37)); DK = mat("fsDk", (60, 30, 30))
    B.append(blob(0.5, (0, 0, 0.75), O, scale=(1, 0.9, 1)))
    B.append(blob(0.42, (0, -0.1, 0.7), Y, scale=(1, 0.75, 0.95)))
    for base, tip, r, m in [((0, 0.05, 1.05), (0.05, 0.1, 1.75), 0.3, O), ((-0.3, 0.05, 0.95), (-0.55, 0.15, 1.4), 0.2, R), ((0.3, 0.05, 0.95), (0.58, 0.12, 1.35), 0.2, R),
                            ((-0.15, 0.25, 1.0), (-0.2, 0.45, 1.5), 0.2, R), ((0.18, 0.25, 1.0), (0.25, 0.45, 1.45), 0.2, O), ((0, -0.15, 1.05), (-0.06, -0.12, 1.45), 0.16, Y)]:
        B += spike(base, tip, r, m, bend=(0, 0.04, 0))
    for sx in (-1, 1):
        B.append(blob(0.13, (sx * 0.16, -0.42, 0.85), mat("w", (255, 255, 255)), scale=(0.9, 0.35, 1.15)))
        B.append(blob(0.065, (sx * 0.14, -0.47, 0.83), DK, scale=(0.9, 0.35, 1.1)))
        B.append(blob(0.022, (sx * 0.12, -0.5, 0.88), mat("w", (255, 255, 255)), scale=(1, 0.4, 1)))
        b = box((0.14, 0.03, 0.04), (sx * 0.17, -0.43, 1.04), DK, rot=(0, -sx * 0.35, 0), bevel=0.015); B.append(b)
    B.append(blob(0.17, (0, -0.4, 0.55), DK, scale=(1.4, 0.35, 0.6)))  # grin
    for i in range(5):
        B.append(box((0.045, 0.02, 0.05), ((i - 2) * 0.06, -0.46, 0.6), mat("w", (255, 255, 255)), bevel=0.01))
    Tm.append(blob(0.14, (0, -0.32, 0.36), T(), scale=(1, 0.5, 0.6)))  # inner core glow below the face
    return {"Body": B, "TeamColor": Tm}, {}

def pirate_cannon():
    B, Tm = [], []
    WOOD = mat("wood", (148, 97, 58)); WOODD = mat("woodD", (110, 70, 42)); IRON = mat("iron", (52, 56, 68)); BRASS = mat("brass", (215, 170, 87)); HOLE = mat("hole", (22, 20, 26))
    B.append(box((1.5, 1.6, 0.18), (0, 0, 0.09), WOODD, bevel=0.05))  # deck base
    for i in range(5):
        B.append(box((1.45, 0.28, 0.03), (0, -0.62 + i * 0.31, 0.19), WOOD, bevel=0.012))
    B.append(box((0.8, 1.0, 0.32), (0, 0.05, 0.42), WOOD, bevel=0.06))  # carriage
    for sx in (-1, 1):
        for y in (-0.32, 0.38):
            w = cylr(0.24, (sx * 0.42, y, 0.4), (sx * 0.52, y, 0.4), WOODD, verts=28, bevel=0.03); B.append(w)
            B.append(cylr(0.07, (sx * 0.5, y, 0.4), (sx * 0.56, y, 0.4), BRASS, verts=16))
    # barrel: thick rounded, flared front, pointing forward (-Y) and up a little
    a = Vector((0, 0.45, 0.72)); b = Vector((0, -0.75, 0.86))
    B.append(cone(0.3, 0.24, a, b, IRON, verts=36, bevel=0.03))
    B.append(cone(0.24, 0.34, b, b + (b - a).normalized() * 0.14, IRON, verts=36, bevel=0.03))
    B.append(blob(0.3, tuple(a), IRON))
    B.append(blob(0.24, tuple(b + (b - a).normalized() * 0.15), HOLE, scale=(1, 0.2, 1)))
    for t in (0.15, 0.5, 0.85):
        p = a + (b - a) * t
        B.append(torus_obj(0.3 - 0.06 * t, 0.035, tuple(p), BRASS, rot=(math.pi / 2 - 0.12, 0, 0)))
    B.append(blob(0.08, (0, 0.78, 0.68), BRASS))
    # pennant pole + team flag
    B.append(cylr(0.03, (0.62, 0.62, 0.2), (0.62, 0.62, 1.6), WOODD, verts=12, bevel=0))
    Tm.append(box((0.04, 0.5, 0.32), (0.62, 0.38, 1.4), T(), bevel=0.015))
    B.append(blob(0.1, (0.6, 0.38, 1.42), mat("strawhat", (240, 210, 120)), scale=(1, 1.2, 0.35)))  # straw-hat emblem
    return {"Body": B, "TeamColor": Tm}, {}

# ---------------------------------------------------------------- arena 2
def kunai():
    B, Tm = [], []
    BLADE = mat("kBlade", (37, 42, 53)); EDGE = mat("kEdge", (120, 130, 150)); WRAP = mat("kWrap", (70, 60, 56)); PAPER = mat("paper", (241, 229, 200)); INK = mat("ink", (40, 34, 40))
    # pointing down (spell rains them): tip at z=0
    bm = bmesh.new()
    pts = [(0, 0, 0), (0.16, 0, 0.55), (0, 0, 0.8), (-0.16, 0, 0.55)]
    vs = [bm.verts.new((x, -0.04, z)) for x, _, z in pts] + [bm.verts.new((x, 0.04, z)) for x, _, z in pts]
    bm.faces.new(vs[:4]); bm.faces.new(list(reversed(vs[4:])))
    for i in range(4):
        j = (i + 1) % 4; bm.faces.new((vs[i], vs[j], vs[4 + j], vs[4 + i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new("blade"); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("blade", me); bpy.context.scene.collection.objects.link(o); B.append(finish(o, BLADE, bevel=0.02, segs=2))
    B.append(box((0.02, 0.09, 0.62), (0, 0, 0.42), EDGE, bevel=0.008))
    B.append(cylr(0.045, (0, 0, 0.8), (0, 0, 1.15), WRAP, verts=12))
    for z in (0.86, 0.94, 1.02, 1.1):
        B.append(torus_obj(0.048, 0.012, (0, 0, z), INK))
    B.append(torus_obj(0.1, 0.025, (0, 0, 1.25), BLADE, rot=(math.pi / 2, 0, 0)))
    Tm.append(box((0.2, 0.012, 0.34), (0.0, -0.06, 1.3), T(), rot=(0, 0.15, 0), bevel=0.004))
    B.append(box((0.16, 0.014, 0.3), (0.0, -0.065, 1.3), PAPER, rot=(0, 0.15, 0), bevel=0.004))
    B.append(box((0.03, 0.016, 0.18), (0.0, -0.07, 1.3), INK, rot=(0, 0.15, 0), bevel=0.004))
    return {"Body": B, "TeamColor": Tm}, {}

def fan_mesh(center, open_angle, radius, m_panel, m_rib, yaw=0.0, tilt=0.0):
    """Open folding fan: a flat wedge of panels with ribs, hinge at center."""
    out = []
    n = 7
    for i in range(n):
        a = -open_angle / 2 + open_angle * (i + 0.5) / n
        rot = (tilt, a, yaw)
        p = blob(radius * 0.5, (0, 0, 0), m_panel if i % 2 == 0 else m_rib, scale=(0.22, 0.06, 1.0))
        p.location = (0, 0, radius * 0.5); to_world(p)
        p.rotation_euler = rot; p.location = center; to_world(p); out.append(p)
    return out

def fan_dancer_extras(g, c):
    w = c["w"]; HAIR = mat("fdHair", (176, 92, 70)); OUT = mat("fdOut", (48, 36, 60)); FAN = mat("fan", (238, 231, 211)); RIB = mat("rib", (60, 44, 72))
    B = g["Body"]
    B.append(hair_cap(HAIR, front_z=HEAD_Z + 0.14, back_z=HEAD_Z - 0.35))
    B += bangs(HAIR, n=5, length=0.26, spread=0.28, r=0.09, tilt=0.03)
    B += face_locks(HAIR, length=0.45, r=0.075)
    B.append(blob(0.17, (0, 0.28, HEAD_Z + 0.34), HAIR))  # high bun
    B += spike((0, 0.36, HEAD_Z + 0.3), (0.05, 0.6, HEAD_Z - 0.55), 0.13, HAIR)  # long tail from the bun
    B.append(blob(0.035, (0.0, 0.18, HEAD_Z + 0.5), mat("pin", (230, 200, 120)), scale=(1, 1, 3)))  # hairpin
    # wide sleeves + short tunic hem
    for grp, sx in (("ArmR", -1), ("ArmL", 1)):
        g[grp].append(blob(0.16, (sx * 0.4 * w, 0.0, 0.62), OUT, scale=(0.8, 1.0, 1.1)))
    B.append(blob(0.31, (0, 0, 0.45), OUT, scale=(1.05, 0.9, 0.55)))
    g["TeamColor"].append(sash(c, z=0.6, r=0.31, w=w, thick=0.07))
    g["TeamColor"] += spike((0.08, 0.26, 0.6), (0.14, 0.45, 0.35), 0.05, c["TEAM"])
    # two big open fans in the hands
    for grp, h, sx in (("ArmR", hand_r(w), -1), ("ArmL", hand_l(w), 1)):
        g[grp] += fan_mesh(h, math.radians(150), 0.55, FAN, RIB, yaw=0, tilt=0)
        g[grp].append(blob(0.04, h, RIB))

def archer_extras(g, c):
    w = c["w"]; HAIR = mat("arHair", (206, 210, 222)); HAK = mat("hakama", (40, 110, 120)); CYAN = mat("lightbow", (120, 228, 255)); WHITE = mat("arTop", (243, 244, 250))
    B = g["Body"]
    B.append(hair_cap(HAIR, front_z=HEAD_Z + 0.12, back_z=HEAD_Z - 0.3))
    B += bangs(HAIR, n=5, length=0.25, spread=0.27, r=0.085, tilt=-0.04)
    B += face_locks(HAIR, length=0.5, r=0.07)
    B += spike((0, 0.36, HEAD_Z + 0.08), (0.0, 0.55, HEAD_Z - 0.75), 0.12, HAIR, bend=(0, 0.1, 0))  # low ponytail
    B.append(torus_obj(0.07, 0.025, (0, 0.4, HEAD_Z - 0.02), mat("tie", (40, 110, 120))))
    B.append(blob(0.3, (0, 0.0, 0.35), HAK, scale=(1.1 * w, 0.95, 0.9)))  # wide hakama
    g["TeamColor"].append(torus_obj(0.3, 0.025, (0, 0, 0.75), c["TEAM"], rot=(0, math.radians(35), 0), scale=(1, 0.85, 1)))  # cross-straps
    g["TeamColor"].append(torus_obj(0.3, 0.025, (0, 0, 0.75), c["TEAM"], rot=(0, math.radians(-35), 0), scale=(1, 0.85, 1)))
    h = hand_l(w)  # bow in the left hand, made of light
    pts = [(h[0], h[1] - 0.05, h[2] - 0.6), (h[0] + 0.12, h[1] - 0.12, h[2] - 0.25), (h[0], h[1] - 0.06, h[2]), (h[0] + 0.12, h[1] - 0.12, h[2] + 0.25), (h[0], h[1] - 0.05, h[2] + 0.6)]
    g["ArmL"].append(tube(pts, [0.012, 0.035, 0.04, 0.035, 0.012], CYAN, res=8, bres=3))
    g["ArmL"].append(tube([pts[0], (h[0] - 0.05, h[1] + 0.02, h[2]), pts[-1]], [0.006, 0.006, 0.006], CYAN, res=4, bres=2))

def leaf_gate():
    B, Tm = [], []
    GREEN = mat("gateGreen", (55, 102, 83)); ROOF = mat("roof", (163, 77, 67)); TIMBER = mat("timber", (121, 82, 59)); STONE = mat("stone", (146, 147, 140)); CREAM = mat("cream", (240, 228, 200))
    DARK = mat("hinge", (50, 44, 40)); LANT = mat("lantern", (255, 214, 140)); MOSS = mat("moss", (110, 150, 80))
    for i, x in enumerate((-0.9, -0.3, 0.3, 0.9)):
        B.append(box((0.58, 0.6, 0.22), (x, 0, 0.11), STONE, bevel=0.06))
    for sx in (-1, 1):
        B.append(box((0.22, 0.26, 1.7), (sx * 0.78, 0, 1.0), TIMBER, bevel=0.03))
        B.append(blob(0.12, (sx * 0.78, -0.2, 0.25), MOSS, scale=(1.4, 0.5, 0.5)))
        door = box((0.66, 0.08, 1.3), (sx * 0.34, 0.02, 0.88), GREEN, bevel=0.025); B.append(door)
        for z in (0.45, 0.88, 1.31):
            B.append(box((0.6, 0.04, 0.04), (sx * 0.34, -0.03, z), DARK, bevel=0.01))
        B.append(blob(0.045, (sx * 0.06, -0.05, 0.9), DARK))
        # lanterns + banners
        B.append(cylr(0.1, (sx * 1.02, -0.1, 1.2), (sx * 1.02, -0.1, 1.45), LANT, verts=16, bevel=0.03))
        Tm.append(box((0.3, 0.04, 0.95), (sx * 1.25, 0.0, 1.0), T(), bevel=0.015))
        B.append(cylr(0.025, (sx * 1.25, 0, 0.2), (sx * 1.25, 0, 1.6), TIMBER, verts=10, bevel=0))
    B.append(box((2.0, 0.34, 0.16), (0, 0, 1.75), TIMBER, bevel=0.03))
    B.append(box((0.9, 0.06, 0.34), (0, -0.2, 1.5), CREAM, bevel=0.02))
    B += spike((-0.12, -0.24, 1.42), (0.14, -0.24, 1.6), 0.07, GREEN, bend=(0, 0, 0.05))  # original leaf-and-wind motif
    B.append(tube([(-0.25, -0.24, 1.48), (-0.05, -0.24, 1.58), (0.2, -0.24, 1.5), (0.32, -0.24, 1.56)], [0.015, 0.02, 0.018, 0.01], GREEN, res=8, bres=2))
    # wide curved roof
    roof = blob(1.0, (0, 0, 2.0), ROOF, scale=(1.35, 0.55, 0.22), seg=40, ring=16); B.append(roof)
    for sx in (-1, 1):
        B += spike((sx * 1.0, 0, 2.0), (sx * 1.45, 0, 2.15), 0.13, ROOF, bend=(0, 0, -0.05))
    B.append(box((0.7, 0.2, 0.12), (0, 0, 2.22), ROOF, bevel=0.05))
    return {"Body": B, "TeamColor": Tm}, {}

# ---------------------------------------------------------------- arena 3
def lightning():
    B, Tm = [], []
    CLOUD = mat("storm", (53, 55, 71)); CLOUD2 = mat("storm2", (75, 78, 98)); WHITE = mat("boltW", (249, 255, 255)); CYAN = mat("boltC", (99, 223, 255)); BLUE = mat("boltB", (51, 109, 222))
    for x, y, z, r in ((0, 0, 2.2, 0.45), (-0.45, 0.05, 2.15, 0.33), (0.45, 0.0, 2.15, 0.35), (0.15, 0.3, 2.3, 0.3), (-0.2, -0.25, 2.25, 0.28), (0.3, -0.25, 2.12, 0.25)):
        B.append(blob(r, (x, y, z), CLOUD if r > 0.3 else CLOUD2, scale=(1, 1, 0.7), seg=18, ring=10))
    zig = [(0, 0, 1.95), (0.15, 0, 1.5), (-0.1, 0, 1.15), (0.12, 0, 0.7), (-0.06, 0, 0.3), (0.02, 0, 0.0)]
    B.append(tube(zig, [0.09, 0.09, 0.085, 0.07, 0.05, 0.03], CYAN, res=2, bres=3))
    B.append(tube([(x, y - 0.06, z) for x, y, z in zig], [0.05, 0.05, 0.045, 0.04, 0.03, 0.015], WHITE, res=2, bres=3))
    for a, b in (((0.15, 0, 1.5), (0.45, 0, 1.25)), ((-0.1, 0, 1.15), (-0.42, 0, 0.95)), ((0.12, 0, 0.7), (0.38, 0, 0.5))):
        mid = ((a[0] + b[0]) / 2 + 0.05, 0, (a[2] + b[2]) / 2 + 0.05)
        B.append(tube([a, mid, b], [0.045, 0.03, 0.012], BLUE, res=2, bres=2))
    Tm.append(torus_obj(0.4, 0.03, (0, 0, 0.03), T(), scale=(1, 1, 0.5)))  # ground arc ring
    return {"Body": B, "TeamColor": Tm}, {}

def goblin_extras(g, c):
    w = c["w"]; GREEN = c["SKIN"]; DG = mat("gobDark", (55, 103, 53)); SUIT = mat("gobSuit", (37, 43, 49))
    B = g["Body"]
    B.append(blob(HEAD_R * 1.12, (0, 0.06, HEAD_Z + 0.12), GREEN, scale=(1.05, 1.05, 1.0)))  # bulbous cranium
    for i in range(3):  # crown ridges
        B.append(torus_obj(0.2 - i * 0.04, 0.025, (0, 0.06 + i * 0.12, HEAD_Z + 0.48 - i * 0.06), DG, rot=(math.radians(70 + i * 15), 0, 0), scale=(1.4, 1, 1)))
    for sx in (-1, 1):
        B += spike((sx * 0.38, 0.05, HEAD_Z + 0.02), (sx * 0.72, 0.12, HEAD_Z + 0.2), 0.08, GREEN, bend=(0, 0.02, -0.04))
    for grp, sx in (("ArmR", -1), ("ArmL", 1)):
        g[grp].append(blob(0.1, (sx * 0.41 * w, -0.05, 0.5), DG, scale=(1, 1.1, 0.9)))
    for grp, sx in (("LegR", -1), ("LegL", 1)):
        g[grp].append(blob(0.1, (sx * 0.14 * w, -0.06, 0.06), DG, scale=(1, 1.4, 0.6)))
    B.append(blob(0.16, (0, -0.2, 0.75), DG, scale=(1.2, 0.4, 0.9)))  # organic chest panel
    g["TeamColor"].append(torus_obj(0.16, 0.06, (0, 0, 0.99), c["TEAM"], scale=(1, 1, 0.8)))
    g["TeamColor"] += spike((0.05, 0.16, 0.98), (0.15, 0.36, 0.85), 0.05, c["TEAM"])

def slime():
    B, Tm = [], []
    HI = mat("slimeHi", (231, 251, 255)); EYE = mat("slimeEye", (38, 53, 68))
    o = to_world(sphere(0.5, (0, 0, 0.32), scale=(1, 0.95, 0.72), seg=36, ring=20))
    for v in o.data.vertices:  # flatten the base
        if v.co.z < 0.08: v.co.z = 0.08 - (0.08 - v.co.z) * 0.15
    Tm.append(finish(o, T()))
    B.append(blob(0.14, (-0.16, -0.25, 0.55), HI, scale=(1.3, 0.5, 0.5)))  # rim highlight
    for sx in (-1, 1):
        B.append(blob(0.055, (sx * 0.13, -0.42, 0.38), EYE, scale=(0.8, 0.4, 1.3)))
        B.append(blob(0.018, (sx * 0.13 - 0.015, -0.45, 0.41), HI, scale=(1, 0.4, 1)))
    B.append(tube([(-0.05, -0.43, 0.28), (0, -0.445, 0.265), (0.05, -0.43, 0.28)], [0.01, 0.012, 0.01], EYE, res=4, bres=2))
    return {"Body": B, "TeamColor": Tm}, {}

def log_sub():
    B, Tm = [], []
    BARK = mat("bark", (121, 80, 57)); BARKD = mat("barkD", (90, 58, 40)); WOOD = mat("woodCut", (216, 178, 124)); RING = mat("ring", (190, 146, 96)); PAPER = mat("paper", (240, 227, 197)); INK = mat("ink", (40, 34, 40))
    a, b = Vector((-0.55, 0, 0.32)), Vector((0.55, 0, 0.32))
    B.append(cylr(0.3, a, b, BARK, verts=20, bevel=0.03))
    for i in range(8):
        ang = i / 8 * 2 * math.pi
        B.append(box((1.0, 0.06, 0.06), (0, math.cos(ang) * 0.29, 0.32 + math.sin(ang) * 0.29), BARKD, rot=(ang, 0, 0), bevel=0.02))
    for sx in (-1, 1):
        B.append(cylr(0.275, (sx * 0.555, 0, 0.32), (sx * 0.575, 0, 0.32), WOOD, verts=24, bevel=0.01))
        for r in (0.18, 0.1):
            B.append(torus_obj(r, 0.012, (sx * 0.58, 0, 0.32), RING, rot=(0, math.pi / 2, 0)))
    B.append(box((0.24, 0.02, 0.4), (0.05, -0.31, 0.34), PAPER, bevel=0.005))
    Tm.append(box((0.3, 0.015, 0.46), (0.05, -0.302, 0.34), T(), bevel=0.005))
    for z in (0.44, 0.36, 0.28):
        B.append(box((0.12, 0.022, 0.025), (0.05, -0.32, z), INK, bevel=0.006))
    return {"Body": B, "TeamColor": Tm}, {}

# ---------------------------------------------------------------- arena 4
def scout_extras(g, c):
    w = c["w"]; HAIR = mat("scHair", (110, 72, 50)); NAVY = mat("scJack", (52, 66, 98)); STRAP = mat("strap", (60, 44, 36)); SILVER = mat("silver", (191, 201, 209)); GOG = mat("goggle", (120, 200, 220))
    B = g["Body"]
    B.append(hair_cap(HAIR, front_z=HEAD_Z + 0.18, back_z=HEAD_Z - 0.22))
    B += bangs(HAIR, n=4, length=0.2, spread=0.25, r=0.09, tilt=0.05)
    B.append(torus_obj(0.42, 0.04, (0, 0.0, HEAD_Z + 0.2), STRAP, rot=(math.radians(-15), 0, 0)))  # goggles strap
    for sx in (-1, 1):
        B.append(blob(0.08, (sx * 0.12, -0.38, HEAD_Z + 0.3), GOG, scale=(1, 0.5, 0.8)))
    B.append(blob(0.3, (0, 0, 0.78), NAVY, scale=(1.02 * w, 0.82, 0.7)))  # cropped jacket
    B.append(torus_obj(0.29, 0.02, (0, 0, 0.72), STRAP, rot=(0, math.radians(30), 0), scale=(1, 0.85, 1)))
    for sx in (-1, 1):
        B.append(blob(0.08, (sx * 0.3 * w, 0.05, 0.42), STRAP, scale=(0.8, 1.2, 1)))  # hip pouches
    g["TeamColor"].append(blob(0.3, (0, 0.18, 0.75), c["TEAM"], scale=(1.05, 0.3, 1.1)))  # short cape
    for grp, h in (("ArmR", hand_r(w)), ("ArmL", hand_l(w))):  # twin short blunt blades
        g[grp].append(box((0.05, 0.32, 0.03), (h[0], h[1] - 0.2, h[2]), SILVER, bevel=0.012))

def wish_dragon():
    B, Tm = [], []
    JADE = mat("jade", (44, 150, 130)); BELLY = mat("dBelly", (224, 185, 91)); EYE = mat("dEye", (250, 170, 60)); ANT = mat("antler", (184, 139, 84)); MANE = mat("mane", (30, 96, 90))
    STONE = mat("shrine", (133, 138, 132)); STONE2 = mat("shrine2", (110, 114, 110)); GOLD = mat("whisker", (240, 200, 90))
    B.append(cylr(0.75, (0, 0, 0), (0, 0, 0.25), STONE, verts=40, bevel=0.05))
    B.append(cylr(0.55, (0, 0, 0.25), (0, 0, 0.5), STONE2, verts=40, bevel=0.05))
    B.append(cylr(0.35, (0, 0, 0.5), (0, 0, 1.2), STONE, verts=32, bevel=0.04))
    # coiled body: helix around the pillar rising to the neck at the front
    pts, rad = [], []
    n = 22
    for i in range(n):
        t = i / (n - 1)
        a = -math.pi / 2 + t * 2.6 * math.pi
        r = 0.55 - 0.1 * t
        pts.append((math.cos(a) * r, math.sin(a) * r, 0.45 + t * 0.9)); rad.append(0.06 + 0.12 * math.sin(math.pi * min(1, t * 1.2)))
    pts += [(0.0, -0.35, 1.6), (0.0, -0.4, 1.9)]; rad += [0.15, 0.14]
    B.append(tube(pts, rad, JADE, res=4, bres=4))
    head = Vector((0, -0.5, 2.0))
    B.append(blob(0.2, tuple(head), JADE, scale=(0.9, 1.1, 0.85)))
    B.append(blob(0.14, tuple(head + Vector((0, -0.22, -0.05))), JADE, scale=(0.9, 1.3, 0.7)))  # snout
    B.append(blob(0.1, tuple(head + Vector((0, -0.25, -0.12))), BELLY, scale=(0.9, 1.2, 0.5)))  # jaw
    for sx in (-1, 1):
        B.append(blob(0.045, tuple(head + Vector((sx * 0.11, -0.12, 0.08))), EYE, scale=(0.8, 0.5, 0.6)))
        B.append(tube([tuple(head + Vector((sx * 0.06, -0.08, 0.15))), tuple(head + Vector((sx * 0.2, 0.05, 0.4))), tuple(head + Vector((sx * 0.32, 0.12, 0.5)))], [0.035, 0.03, 0.015], ANT, res=6, bres=2))
        B.append(tube([tuple(head + Vector((sx * 0.08, -0.3, -0.06))), tuple(head + Vector((sx * 0.3, -0.35, -0.1))), tuple(head + Vector((sx * 0.45, -0.25, -0.3)))], [0.014, 0.01, 0.005], GOLD, res=8, bres=2))
        B += spike(tuple(head + Vector((sx * 0.14, 0.12, 0.05))), tuple(head + Vector((sx * 0.3, 0.3, 0.0))), 0.06, MANE)
    for k in range(4):
        B += spike((0, -0.3 + k * 0.08, 1.85 - k * 0.15), (0, -0.1 + k * 0.1, 1.95 - k * 0.15), 0.06, MANE)
    for sx in (-1, 1):  # little forelimbs holding the orb
        B += capsule((sx * 0.1, -0.38, 1.55), (sx * 0.12, -0.58, 1.42), 0.04, JADE)
    Tm.append(blob(0.13, (0, -0.64, 1.45), T()))
    return {"Body": B, "TeamColor": Tm}, {}

def clay_bird_rider_extras(g, c):
    w = c["w"]; HAIR = mat("cbHair", (60, 150, 160)); CLOAK = mat("cbCloak", (35, 35, 43)); CLAY = mat("clay", (239, 237, 229)); CLAYD = mat("clayD", (210, 206, 196)); RED = mat("cbRed", (184, 68, 77))
    B = g["Body"]
    B.append(hair_cap(HAIR, front_z=HEAD_Z + 0.15, back_z=HEAD_Z - 0.25))
    B += bangs(HAIR, n=4, length=0.22, spread=0.25, r=0.09, tilt=-0.06)
    for base, tip in (((-0.15, 0.2, HEAD_Z + 0.3), (-0.3, 0.45, HEAD_Z + 0.35)), ((0.15, 0.2, HEAD_Z + 0.3), (0.32, 0.45, HEAD_Z + 0.38)), ((0, 0.3, HEAD_Z + 0.15), (0, 0.55, HEAD_Z)) ):
        B += spike(base, tip, 0.13, HAIR)
    B.append(torus_obj(0.42, 0.035, (0, 0, HEAD_Z + 0.22), mat("band", (60, 50, 40)), rot=(math.radians(-15), 0, 0)))
    for sx in (-1, 1):
        B.append(blob(0.075, (sx * 0.12, -0.38, HEAD_Z + 0.31), mat("goggle", (240, 170, 80)), scale=(1, 0.5, 0.8)))
    B.append(blob(0.31, (0, 0.02, 0.62), CLOAK, scale=(1.05 * w, 0.9, 1.15)))
    for sx, z in ((-1, 0.7), (1, 0.5)):
        B.append(blob(0.06, (sx * 0.18, -0.25, z), RED, scale=(1.2, 0.4, 0.8)))  # original geometric patches
    g["TeamColor"].append(torus_obj(0.15, 0.07, (0, 0, 0.98), c["TEAM"], scale=(1, 1, 0.8)))
    g["TeamColor"] += spike((-0.05, 0.15, 0.98), (-0.2, 0.55, 1.0), 0.06, c["TEAM"])
    # rider sits on a big clay bird
    lift = -0.1
    B = g.setdefault("Bird", [])
    B.append(blob(0.45, (0, 0.1, lift), CLAY, scale=(0.9, 1.5, 0.55)))
    B.append(blob(0.24, (0, -0.68, lift + 0.15), CLAY))
    B.append(cone(0.1, 0.01, (0, -0.88, lift + 0.13), (0, -1.08, lift + 0.08), CLAYD, verts=16))
    for sx in (-1, 1):
        B.append(blob(0.04, (sx * 0.12, -0.83, lift + 0.22), mat("pupil", (40, 36, 40)), scale=(0.8, 0.4, 1)))
        B.append(blob(0.55, (sx * 0.85, 0.15, lift + 0.12), CLAY, scale=(1.4, 0.65, 0.09), rot=(0, sx * -0.2, sx * 0.2)))
        for k in range(3):
            B.append(blob(0.2, (sx * (1.2 + k * 0.05), 0.35 + k * 0.12, lift + 0.08), CLAYD, scale=(1.2, 0.5, 0.07), rot=(0, sx * -0.2, sx * (0.4 + k * 0.15))))
    B.append(blob(0.3, (0, 0.85, lift + 0.05), CLAY, scale=(0.9, 1.1, 0.12)))

def summoner_extras(g, c):
    w = c["w"]; HAIR = mat("suHair", (58, 40, 84)); COAT = mat("haori", (238, 234, 240)); PAT = mat("haoriPat", (84, 50, 110)); SH = mat("shadowW", (35, 24, 47))
    B = g["Body"]
    B.append(hair_cap(HAIR, front_z=HEAD_Z + 0.12, back_z=HEAD_Z - 0.4))
    B += bangs(HAIR, n=5, length=0.27, spread=0.28, r=0.085)
    B += face_locks(HAIR, length=0.4, r=0.08)
    for sx in (-1, 1):  # chin-length bob sides
        B += spike((sx * 0.32, 0.12, HEAD_Z + 0.1), (sx * 0.36, 0.1, HEAD_Z - 0.35), 0.14, HAIR)
    B.append(blob(0.34, (0, 0.03, 0.6), COAT, scale=(1.05 * w, 0.92, 1.25)))  # long haori
    for sx in (-1, 1):
        for z in (0.35, 0.6):
            B.append(blob(0.05, (sx * 0.2, -0.25, z), PAT, scale=(1, 0.3, 1)))
    g["TeamColor"].append(torus_obj(0.15, 0.06, (0, 0, 0.99), c["TEAM"], scale=(1, 1, 0.8)))
    for grp, h in (("ArmR", hand_r(w)), ("ArmL", hand_l(w))):  # shadow wisps around the wrists
        g[grp].append(torus_obj(0.1, 0.03, (h[0], h[1], h[2] + 0.06), SH))
        g[grp] += spike((h[0], h[1], h[2] + 0.06), (h[0] * 1.2, h[1] + 0.1, h[2] + 0.35), 0.05, SH)

# ---------------------------------------------------------------- arena 5
def catapult():
    B, Tm = [], []
    WOOD = mat("cWood", (152, 112, 74)); WOODD = mat("cWoodD", (115, 82, 54)); BAMB = mat("bamboo", (99, 140, 62)); BAMBD = mat("bambooD", (75, 110, 46)); SEED = mat("seed", (140, 197, 77)); VINE = mat("vine", (117, 80, 141)); LEAF = mat("leaf", (110, 170, 70))
    B.append(cylr(0.75, (0, 0, 0), (0, 0, 0.28), WOODD, verts=8, bevel=0.06))
    B.append(cylr(0.62, (0, 0, 0.28), (0, 0, 0.36), WOOD, verts=8, bevel=0.03))
    # forked bamboo frame
    B.append(cylr(0.1, (0, 0, 0.36), (0, 0, 1.0), BAMB, verts=16))
    for sx in (-1, 1):
        B.append(cylr(0.08, (0, 0, 1.0), (sx * 0.45, 0, 1.75), BAMB, verts=16))
        for z in (1.25, 1.5):
            t = (z - 1.0) / 0.75
            B.append(torus_obj(0.085, 0.02, (sx * 0.45 * t, 0, z), BAMBD, rot=(0, sx * -0.54, 0)))
        B.append(blob(0.18, (sx * 0.5, 0.05, 1.82), LEAF, scale=(1.3, 0.4, 0.7), rot=(0, sx * 0.5, 0)))
    B.append(torus_obj(0.11, 0.022, (0, 0, 0.7), BAMBD))
    # vine band + seed pod held back
    B.append(tube([(-0.45, 0, 1.72), (-0.2, 0.3, 1.5), (0, 0.42, 1.45), (0.2, 0.3, 1.5), (0.45, 0, 1.72)], [0.03, 0.035, 0.04, 0.035, 0.03], VINE, res=8, bres=2))
    B.append(blob(0.22, (0, 0.45, 1.45), SEED, scale=(1, 1, 1.1)))
    for k in range(8):
        a = k / 8 * 2 * math.pi
        B += spike((math.cos(a) * 0.18, 0.45 + math.sin(a) * 0.18, 1.45), (math.cos(a) * 0.3, 0.45 + math.sin(a) * 0.3, 1.45), 0.04, SEED)
    for sx in (-1, 1):  # vine loops on the base
        B.append(torus_obj(0.18, 0.03, (sx * 0.4, -0.3, 0.38), VINE, rot=(math.radians(70), 0, sx * 0.4)))
    B.append(cylr(0.025, (0.6, 0.4, 0.3), (0.6, 0.4, 1.4), WOODD, verts=10, bevel=0))
    Tm.append(box((0.04, 0.42, 0.28), (0.6, 0.2, 1.25), T(), bevel=0.012))
    return {"Body": B, "TeamColor": Tm}, {}

def giant_fist():
    B, Tm = [], []
    SKIN = mat("fistSkin", (233, 178, 140)); SKIND = mat("fistSkinD", (205, 145, 110)); NAIL = mat("nail", (245, 205, 180))
    B.append(blob(0.55, (0, 0, 0.55), SKIN, scale=(1.0, 0.85, 0.8)))  # back of hand / palm mass
    for i in range(4):  # folded fingers: big rounded knuckles pointing DOWN (it slams from the sky)
        x = (i - 1.5) * 0.24
        B.append(blob(0.18, (x, -0.12, 0.18), SKIN, scale=(0.75, 1.1, 0.9)))
        B.append(blob(0.14, (x, -0.38, 0.32), SKIND, scale=(0.8, 0.8, 0.9)))
        B.append(blob(0.045, (x, -0.5, 0.26), NAIL, scale=(1, 0.5, 0.7)))
    B.append(blob(0.18, (0.34, -0.4, 0.55), SKIN, scale=(0.8, 0.7, 1.5), rot=(0.3, 0, 0)))  # thumb along the front
    B.append(cylr(0.38, (0, 0.05, 0.95), (0, 0.15, 1.45), SKIN, verts=32, bevel=0.05))
    Tm.append(cylr(0.41, (0, 0.06, 1.05), (0, 0.1, 1.3), T(), verts=32, bevel=0.04))
    return {"Body": B, "TeamColor": Tm}, {}

def ice_domain():
    B, Tm = [], []
    ICE = mat("ice", (185, 236, 255)); DEEP = mat("iceDeep", (85, 159, 212)); FROST = mat("frost", (241, 252, 255))
    def shard(base, h, r, tilt, yaw, m):
        o = cone(r, r * 0.05, (0, 0, 0), (0, 0, h), m, verts=6)
        o.rotation_euler = (tilt, 0, yaw); o.location = base; to_world(o); return o
    B.append(shard((0, 0, 0), 1.6, 0.32, 0, 0.3, ICE))
    B.append(shard((0.05, 0.05, 0), 1.1, 0.2, 0.0, 0.8, DEEP))
    import random; rnd = random.Random(7)
    for k in range(9):
        a = k / 9 * 2 * math.pi + rnd.uniform(-0.2, 0.2)
        d = rnd.uniform(0.35, 0.7)
        B.append(shard((math.cos(a) * d, math.sin(a) * d, 0), rnd.uniform(0.45, 0.95), rnd.uniform(0.1, 0.18), 0.45, a + math.pi / 2, ICE if k % 3 else DEEP))
    B.append(cylr(0.95, (0, 0, 0), (0, 0, 0.04), FROST, verts=40, bevel=0.015))
    Tm.append(blob(0.12, (0, 0, 0.55), T(), scale=(1, 1, 2)))
    return {"Body": B, "TeamColor": Tm}, {}

def galleon():
    B, Tm = [], []
    WOOD = mat("gWood", (167, 106, 64)); WOODD = mat("gWoodD", (120, 74, 44)); CREAM = mat("gCream", (247, 232, 196)); GOLD = mat("gGold", (231, 184, 76)); ROPE = mat("rope", (200, 170, 120)); PORT = mat("port", (40, 34, 36))
    KOI = mat("koi", (255, 140, 90)); KOIW = mat("koiW", (252, 248, 240))
    hull = blob(0.6, (0, 0, 0.35), WOOD, scale=(0.75, 1.5, 0.5), seg=32, ring=16)
    for v in hull.data.vertices:
        if v.co.z > 0.35: v.co.z = 0.35 + (v.co.z - 0.35) * 0.15
    B.append(hull)
    B.append(torus_obj(0.6, 0.035, (0, 0, 0.42), CREAM, scale=(0.75, 1.5, 1)))  # railing
    for i in range(3):
        for sx in (-1, 1):
            B.append(blob(0.05, (sx * 0.4, -0.35 + i * 0.35, 0.3), PORT, scale=(0.4, 1, 1)))
    B.append(box((0.4, 0.45, 0.3), (0, 0.45, 0.55), WOODD, bevel=0.04))  # cabin
    B.append(blob(0.14, (0, -0.95, 0.45), KOI, scale=(0.8, 1.3, 0.9)))  # koi figurehead
    B.append(blob(0.07, (0, -1.08, 0.5), KOIW, scale=(1, 0.8, 1)))
    for sx in (-1, 1):
        B.append(blob(0.025, (sx * 0.08, -1.04, 0.52), PORT))
    B += spike((0, -0.82, 0.5), (0, -0.7, 0.7), 0.06, KOI)
    # striped balloon: alternating team/cream gores
    for k in range(8):
        a = k / 8 * math.pi
        o = to_world(sphere(0.75, (0, 0, 0), scale=(0.24, 1, 1.05), seg=24, ring=16))
        o.rotation_euler = (0, 0, a); o.location = (0, 0, 1.9); to_world(o)
        (Tm if k % 2 == 0 else B).append(finish(o, T() if k % 2 == 0 else CREAM))
    for sx in (-1, 1):
        for sy in (-1, 1):
            B.append(tube([(sx * 0.32, sy * 0.5, 0.42), (sx * 0.45, sy * 0.45, 0.85), (sx * 0.5, sy * 0.4, 1.3)], [0.012, 0.012, 0.012], ROPE, res=4, bres=2))
    B.append(cylr(0.12, (0, 0, 1.12), (0, 0, 1.2), GOLD, verts=20, bevel=0.01))
    return {"Body": B, "TeamColor": Tm}, {}

# ---------------------------------------------------------------- arena 6
def mecha():
    B, Tm = [], []
    WHITE = mat("mWhite", (236, 238, 245)); GOLD = mat("mGold", (220, 178, 82)); JOINT = mat("mJoint", (34, 38, 48)); VIS = mat("visor", (120, 220, 255)); BLADE = mat("mBlade", (200, 230, 255))
    z0 = 0.0
    for sx in (-1, 1):  # long legs
        B += capsule((sx * 0.2, 0, 1.2), (sx * 0.22, 0, 0.35), 0.11, JOINT)
        B.append(box((0.26, 0.3, 0.55), (sx * 0.22, -0.02, 0.85), WHITE, bevel=0.06))
        B.append(box((0.3, 0.5, 0.18), (sx * 0.22, -0.08, 0.1), WHITE, bevel=0.06))
        B.append(box((0.24, 0.26, 0.3), (sx * 0.22, -0.04, 0.4), GOLD, bevel=0.05))
    B.append(box((0.55, 0.36, 0.3), (0, 0, 1.3), JOINT, bevel=0.06))  # waist
    B.append(box((0.8, 0.5, 0.55), (0, 0, 1.72), WHITE, bevel=0.1))  # chest
    B.append(box((0.4, 0.06, 0.3), (0, -0.26, 1.75), GOLD, bevel=0.04))  # chest hatch
    for sx in (-1, 1):
        B.append(blob(0.2, (sx * 0.52, 0, 1.92), WHITE, scale=(1.2, 1, 0.9)))
        Tm.append(box((0.12, 0.2, 0.45), (sx * 0.6, 0.05, 2.2), T(), rot=(0, sx * -0.2, 0), bevel=0.04))  # shoulder pylons
        B += capsule((sx * 0.55, 0, 1.85), (sx * 0.62, -0.08, 1.3), 0.08, JOINT)
        B.append(box((0.2, 0.22, 0.4), (sx * 0.62, -0.08, 1.38), WHITE, bevel=0.05))
        B.append(blob(0.11, (sx * 0.63, -0.12, 1.12), JOINT))
    B.append(box((0.3, 0.32, 0.3), (0, -0.02, 2.17), WHITE, bevel=0.08))  # helmet
    B.append(box((0.24, 0.04, 0.06), (0, -0.19, 2.17), VIS, bevel=0.015))
    B += spike((0, -0.12, 2.3), (0, -0.22, 2.62), 0.05, GOLD)  # crest
    for sx in (-1, 1):
        B += spike((sx * 0.1, -0.1, 2.28), (sx * 0.3, -0.05, 2.45), 0.035, GOLD)
    # greatsword in the right hand pointing down-forward
    B.append(box((0.07, 0.24, 1.5), (-0.63, -0.35, 1.2), BLADE, rot=(0.35, 0, 0), bevel=0.02))
    B.append(box((0.3, 0.1, 0.06), (-0.63, -0.12, 1.85), GOLD, rot=(0.35, 0, 0), bevel=0.02))
    return {"Body": B, "TeamColor": Tm}, {}

def sorcerer_extras(g, c):
    w = c["w"]; HAIR = mat("soHair", (150, 190, 230)); ROBE = mat("soRobe", (52, 40, 90)); GOLD = mat("soGold", (230, 190, 90))
    B = g["Body"]
    B.append(hair_cap(HAIR, front_z=HEAD_Z + 0.1, back_z=HEAD_Z - 0.35))
    B += bangs(HAIR, n=5, length=0.3, spread=0.3, r=0.085, tilt=-0.05)
    B += face_locks(HAIR, length=0.5, r=0.075)
    B += spike((0, 0.36, HEAD_Z - 0.05), (0, 0.42, HEAD_Z - 0.95), 0.1, HAIR, bend=(0, 0.06, 0))  # long low tail
    B.append(torus_obj(0.08, 0.025, (0, 0.4, HEAD_Z - 0.3), GOLD))
    B.append(blob(0.34, (0, 0.03, 0.55), ROBE, scale=(1.05 * w, 0.95, 1.35)))  # long robe
    B.append(torus_obj(0.55, 0.03, (0, 0.25, 1.05), GOLD, rot=(math.radians(80), 0, 0)))  # floating time ring behind
    for k in range(12):
        a = k / 12 * 2 * math.pi
        B.append(blob(0.03, (math.cos(a) * 0.55, 0.25, 1.05 + math.sin(a) * 0.55), GOLD))
    g["TeamColor"].append(sash(c, z=0.6, r=0.33, w=w, thick=0.06))

def gunner_extras(g, c):
    w = c["w"]; HAIR = mat("guHair", (226, 92, 58)); JACK = mat("guJack", (245, 245, 240)); RED = mat("guRed", (210, 60, 70))
    B = g["Body"]
    B.append(hair_cap(HAIR, front_z=HEAD_Z + 0.14, back_z=HEAD_Z - 0.32))
    B += bangs(HAIR, n=5, length=0.24, spread=0.28, r=0.09, tilt=0.04)
    B += face_locks(HAIR, length=0.32, r=0.085)
    for sx in (-1, 1):
        B += spike((sx * 0.3, 0.18, HEAD_Z + 0.0), (sx * 0.38, 0.3, HEAD_Z - 0.28), 0.13, HAIR)
    B.append(blob(0.31, (0, 0, 0.74), JACK, scale=(1.04 * w, 0.85, 0.85)))  # sporty jacket
    B.append(box((0.05, 0.03, 0.4), (0, -0.25, 0.75), RED, bevel=0.012))
    for sx in (-1, 1):
        B.append(box((0.04, 0.03, 0.3), (sx * 0.15, -0.23, 0.78), RED, bevel=0.01))
    # finger-point: right arm forward with glowing fingertip (team color)
    h = hand_r(w)
    g["ArmR"].append(capsule((h[0], h[1], h[2]), (h[0], h[1] - 0.14, h[2] + 0.02), 0.025, c["SKIN"])[0])
    g["TeamColor"].append(blob(0.06, (h[0] * 0.93, h[1] - 0.18, h[2] * 1.25 + 0.02), c["TEAM"]))

def ronin_extras(g, c):
    w = c["w"]; HAIR = mat("roHair", (40, 36, 46)); HAT = mat("kasa", (214, 180, 110)); KIM = mat("roKim", (70, 90, 120)); STEEL = mat("steel", (205, 212, 222)); GUARD = mat("guard", (220, 180, 80)); SAY = mat("saya", (40, 30, 30))
    B = g["Body"]
    B.append(hair_cap(HAIR, front_z=HEAD_Z + 0.12, back_z=HEAD_Z - 0.3))
    B += bangs(HAIR, n=4, length=0.26, spread=0.26, r=0.09, tilt=0.05)
    B += face_locks(HAIR, length=0.42, r=0.08)
    B += spike((0, 0.36, HEAD_Z + 0.1), (0.05, 0.62, HEAD_Z - 0.6), 0.12, HAIR)  # long ponytail
    B.append(cone(0.62, 0.05, (0, 0.05, HEAD_Z + 0.32), (0, 0.05, HEAD_Z + 0.62), HAT, verts=40, bevel=0.02))  # straw kasa hat
    B.append(blob(0.31, (0, 0.0, 0.62), KIM, scale=(1.05 * w, 0.9, 1.1)))
    g["TeamColor"].append(sash(c, z=0.6, r=0.32, w=w, thick=0.065))
    g["TeamColor"].append(torus_obj(0.15, 0.06, (0, 0, 0.99), c["TEAM"], scale=(1, 1, 0.8)))
    B.append(cylr(0.03, (0.3, 0.15, 0.55), (0.55, -0.35, 0.3), SAY, verts=10))  # sheath at the hip
    h = hand_r(w)
    g["ArmR"].append(box((0.03, 0.06, 0.95), (h[0], h[1] - 0.05, h[2] + 0.55), STEEL, bevel=0.012))
    g["ArmR"].append(cylr(0.06, (h[0], h[1] - 0.05, h[2] + 0.06), (h[0], h[1] - 0.05, h[2] + 0.1), GUARD, verts=16, bevel=0))

HUMANS = {
    "Ventolone": dict(name="fan", top=(48, 36, 60), pants=(40, 32, 50), sleeve=(48, 36, 60), shoes=(70, 56, 50), eyes=(70, 170, 150), sharp=0.4, brows=8, mouth="smile", extras=fan_dancer_extras, width=0.95),
    "Fiammo": dict(name="goblin", skin=(118, 184, 75), top=(37, 43, 49), pants=(37, 43, 49), sleeve=(37, 43, 49), shoes=(55, 103, 53), eyes=(227, 76, 67), sharp=0.9, brows=20, mouth="grin", extras=goblin_extras, width=0.95),
    "Bulloni": dict(name="scout", top=(230, 221, 200), pants=(230, 221, 200), sleeve=(52, 66, 98), shoes=(110, 76, 50), eyes=(90, 130, 90), sharp=0.6, brows=12, mouth="none", extras=scout_extras),
    "Donutino": dict(name="clay", top=(35, 35, 43), pants=(35, 35, 43), sleeve=(35, 35, 43), shoes=(50, 50, 60), eyes=(70, 140, 220), sharp=0.4, brows=4, mouth="grin", extras=clay_bird_rider_extras),
    "StregaPasta": dict(name="summoner", top=(32, 41, 55), pants=(32, 41, 55), sleeve=(238, 234, 240), shoes=(40, 40, 50), eyes=(150, 90, 200), sharp=0.5, brows=10, mouth="none", extras=summoner_extras, width=0.95),
    "MaestroTempo": dict(name="sorcerer", top=(52, 40, 90), pants=(52, 40, 90), sleeve=(52, 40, 90), shoes=(40, 34, 60), eyes=(240, 190, 80), sharp=0.3, brows=0, mouth="smile", extras=sorcerer_extras),
    "Telescopino": dict(name="gunner", top=(245, 245, 240), pants=(50, 54, 70), sleeve=(245, 245, 240), shoes=(210, 60, 70), eyes=(230, 120, 60), sharp=0.45, brows=14, mouth="grin", extras=gunner_extras),
    "SirCarrello": dict(name="ronin", top=(70, 90, 120), pants=(40, 44, 60), sleeve=(70, 90, 120), shoes=(60, 50, 44), eyes=(110, 150, 120), sharp=0.85, brows=20, mouth="none", extras=ronin_extras, width=1.08),
    "Cucumbo": dict(name="archer", top=(243, 244, 250), pants=(40, 110, 120), sleeve=(243, 244, 250), shoes=(60, 70, 80), eyes=(60, 120, 200), sharp=0.6, brows=6, mouth="none", extras=archer_extras),
}

def human(card):
    def f():
        spec = dict(HUMANS[card]); spec["rig"] = {}
        return build_chibi(spec)
    return f


BUILDERS = {
    "Clippini": hollow_masks, "Buzzini": crow, "Pentolino": flame_spirit, "Cannoncino": pirate_cannon,
    "Forkaroni": kunai, "Ventolone": human("Ventolone"), "Staplerone": leaf_gate, "Cucumbo": human("Cucumbo"),
    "ZappaZappa": lightning, "Fiammo": human("Fiammo"), "Ditalini": slime, "Valigio": log_sub,
    "Bulloni": human("Bulloni"), "Stirella": wish_dragon, "Donutino": human("Donutino"), "StregaPasta": human("StregaPasta"),
    "Mortadellona": catapult, "Missilasagna": giant_fist, "Granita": ice_domain, "Mozzaloon": galleon,
    "ArmadioArmato": mecha, "MaestroTempo": human("MaestroTempo"), "Telescopino": human("Telescopino"), "SirCarrello": human("SirCarrello"),
}
ARENAS = {"arena1": ["Clippini", "Buzzini", "Pentolino", "Cannoncino"], "arena2": ["Forkaroni", "Ventolone", "Staplerone", "Cucumbo"], "arena3": ["ZappaZappa", "Fiammo", "Ditalini", "Valigio"], "arena4": ["Bulloni", "Stirella", "Donutino", "StregaPasta"],
          "arena5": ["Mortadellona", "Missilasagna", "Granita", "Mozzaloon"], "arena6": ["ArmadioArmato", "MaestroTempo", "Telescopino", "SirCarrello"]}

def build(card):
    reset()
    groups, rig = BUILDERS[card]()
    groups = {k: v for k, v in groups.items() if v}
    team = ("TeamColor",) if "TeamColor" in groups else ()
    from pipeline import build_model
    out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(HERE, "out")
    build_model(card, groups, rig, out, team_parts=team, dark=0.55, ao_distance=0.25)

if __name__ == "__main__":
    w = sys.argv[1]
    cards = list(BUILDERS) if w == "all" else ARENAS.get(w, [w])
    for c in cards: build(c)
