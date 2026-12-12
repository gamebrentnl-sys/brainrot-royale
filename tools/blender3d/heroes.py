"""Aura Royale starter-deck heroes (chibi anime, soft edges, no outlines).

Run: python heroes.py <CardId|all> [outdir]
Each hero = spec for chibi.build_chibi + an `extras` function that adds hair, clothes and props.
"""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import bpy, bmesh
from mathutils import Vector
from common import *
from chibi import build_chibi, blob, capsule, spike, to_world, HEAD_Z, HEAD_R

def hair_cap(col, front_z=HEAD_Z + 0.12, back_z=HEAD_Z - 0.3, r=HEAD_R * 1.08, dz=0.03):
    """Hair shell over the top and back of the head, cut off by a plane low at the nape and high at the brow."""
    o = to_world(sphere(r, (0, 0.015, HEAD_Z + dz), seg=32, ring=20))
    bm = bmesh.new(); bm.from_mesh(o.data)
    p0 = Vector((0, -r, front_z)); p1 = Vector((0, r, back_z))
    d = p1 - p0; n = Vector((0, -d.z, d.y)).normalized()  # normal pointing up/forward
    if n.z < 0: n = -n
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=p0, plane_no=n, clear_inner=True)
    bm.to_mesh(o.data); bm.free()
    return finish(o, col)

def bangs(col, n=5, z=HEAD_Z + 0.22, length=0.3, spread=0.3, r=0.1, tilt=0.0):
    """Fringe: pointed anime locks from the hair line over the forehead, alternating long/short, tips toward the eyes."""
    out = []
    for i in range(n):
        t = (i / (n - 1) - 0.5) * 2 if n > 1 else 0
        x = t * spread
        yb = -math.sqrt(max(HEAD_R ** 2 - x ** 2, 0.01)) * 0.95
        L = length * (1.0 if i % 2 == 0 else 0.72) * (1 - abs(t) * 0.15)
        base = (x * 0.85, yb + 0.08, z + 0.05 - abs(t) * 0.07)
        tip = (x * 1.08 + tilt + t * 0.04, yb - 0.04, z - L)
        out += spike(base, tip, r * (1 - abs(t) * 0.25), col, bend=(t * 0.02, -0.07, 0.03))
    return out

def face_locks(col, length=0.42, r=0.085, z=HEAD_Z + 0.12):
    """Two locks in front of the ears framing the face down to the chin: the most 'anime' hair cue."""
    out = []
    for sx in (-1, 1):
        out += spike((sx * 0.3, -0.18, z), (sx * 0.31, -0.24, z - length), r, col, bend=(sx * 0.05, -0.03, 0))
    return out

def torus_obj(R, r, loc, m, rot=(0, 0, 0), scale=(1, 1, 1)):
    o = torus(R, r, loc, rot=rot, maj=40, mn=12); o.scale = scale; apply(o); return finish(o, m)

def star(r, depth, loc, m, rot=(math.pi / 2, 0, 0)):
    """Puffy five-point star (rounded by a small bevel)."""
    bm = bmesh.new(); pts = []
    for i in range(10):
        a = math.pi / 2 + i * math.pi / 5; rr = r if i % 2 == 0 else r * 0.48
        pts.append(bm.verts.new((math.cos(a) * rr, math.sin(a) * rr, -depth / 2)))
    f = bm.faces.new(pts)
    ext = bmesh.ops.extrude_face_region(bm, geom=[f])
    bmesh.ops.translate(bm, vec=(0, 0, depth), verts=[v for v in ext["geom"] if isinstance(v, bmesh.types.BMVert)])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new("star"); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("star", me); bpy.context.scene.collection.objects.link(o)
    o.rotation_euler = rot; o.location = loc
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return finish(o, m, bevel=depth * 0.45, segs=3)

def sash(ctx, z=0.5, r=0.27, w=1.0, thick=0.05):
    return torus_obj(r * w, thick, (0, 0, z), ctx["TEAM"], scale=(1, 0.82, 0.8))

def hand_r(w): return (-0.41 * w, -0.05, 0.5)
def hand_l(w): return (0.41 * w, -0.05, 0.5)

# ---------------------------------------------------------------- heroes
def brawler(g, c):
    w = c["w"]; RED = mat("hairRed", (214, 52, 64)); TIP = mat("hairTip", (255, 176, 120))
    WRAP = mat("wrap", (246, 240, 228)); GREEN = mat("giGreen", (64, 160, 96))
    B = g["Body"]
    B.append(hair_cap(RED, front_z=HEAD_Z + 0.2))
    # big flame-like chunks swept up and back, glowing tips continue each chunk
    for base, tip, r in [((0, -0.12, HEAD_Z + 0.34), (0, 0.1, HEAD_Z + 0.86), 0.2), ((-0.2, -0.04, HEAD_Z + 0.3), (-0.4, 0.22, HEAD_Z + 0.74), 0.18),
                         ((0.2, -0.04, HEAD_Z + 0.3), (0.4, 0.22, HEAD_Z + 0.74), 0.18), ((-0.12, 0.24, HEAD_Z + 0.26), (-0.22, 0.66, HEAD_Z + 0.5), 0.17),
                         ((0.12, 0.24, HEAD_Z + 0.26), (0.22, 0.66, HEAD_Z + 0.5), 0.17), ((-0.33, 0.06, HEAD_Z + 0.06), (-0.62, 0.3, HEAD_Z + 0.24), 0.13),
                         ((0.33, 0.06, HEAD_Z + 0.06), (0.62, 0.3, HEAD_Z + 0.24), 0.13)]:
        b, t = Vector(base), Vector(tip); bend = Vector((0, 0.12, -0.06)) * (t - b).length
        B += spike(b, t, r, RED, bend=bend)
    B += bangs(RED, n=5, length=0.3, spread=0.28, r=0.12)
    B += face_locks(RED, length=0.36, r=0.09)
    # gi: white jacket lapels (green trim) over green pants; green V collar
    o = cube((0.07, 0.03, 0.42), (0, 0, 0)); o.rotation_euler = (math.radians(-10), math.radians(-32), 0)
    o.location = (0.02, -0.24, 0.76); to_world(o); B.append(finish(o, GREEN, bevel=0.02, segs=2))  # crossed gi lapel
    g["TeamColor"].append(sash(c, z=0.54, r=0.3, w=w))
    # bandaged fists: bigger wrapped hands + forearm wraps
    for grp, h in (("ArmR", hand_r(w)), ("ArmL", hand_l(w))):
        g[grp].append(blob(0.095, h, WRAP, scale=(1, 1, 0.95)))
        g[grp].append(torus_obj(0.085, 0.03, (h[0] * 0.98, h[1] + 0.01, h[2] + 0.1), WRAP))

def ninja(g, c):
    NAVY = mat("ninNavy", (58, 66, 112)); HAIR = mat("ninHair", (40, 38, 58)); MASK = mat("ninMask", (70, 80, 132))
    B = g["Body"]
    B.append(hair_cap(HAIR, front_z=HEAD_Z + 0.16))
    for base, tip, r in [((0, -0.08, HEAD_Z + 0.36), (0.04, 0.42, HEAD_Z + 0.5), 0.17), ((-0.2, 0.05, HEAD_Z + 0.28), (-0.38, 0.42, HEAD_Z + 0.3), 0.15),
                         ((0.2, 0.05, HEAD_Z + 0.28), (0.38, 0.42, HEAD_Z + 0.3), 0.15), ((-0.14, 0.3, HEAD_Z + 0.05), (-0.22, 0.55, HEAD_Z - 0.2), 0.13),
                         ((0.14, 0.3, HEAD_Z + 0.05), (0.22, 0.55, HEAD_Z - 0.2), 0.13)]:
        B += spike(base, tip, r, HAIR)
    B += bangs(HAIR, n=5, length=0.28, spread=0.26, r=0.1, tilt=0.04)
    B += face_locks(HAIR, length=0.3)
    # cloth mask over nose and mouth
    o = to_world(sphere(HEAD_R * 1.03, (0, 0, HEAD_Z - 0.01), seg=40, ring=24))
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, HEAD_Z - 0.21), plane_no=(0, 0, 1), clear_outer=True)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0.05, 0), plane_no=(0, 1, 0), clear_outer=True)
    bm.to_mesh(o.data); bm.free(); B.append(finish(o, MASK))
    # overly long scarf: neck ring + two tails flowing back
    g["TeamColor"].append(torus_obj(0.15, 0.065, (0, 0, 0.99), c["TEAM"], scale=(1, 1, 0.9)))
    g["TeamColor"].append(tube([(0.06, 0.12, 0.98), (0.16, 0.45, 1.0), (0.32, 0.8, 1.08), (0.46, 1.15, 1.0)], [0.085, 0.085, 0.08, 0.07], c["TEAM"], res=10, bres=2))
    g["TeamColor"].append(tube([(-0.04, 0.13, 0.96), (-0.1, 0.42, 0.9), (-0.2, 0.7, 0.92), (-0.3, 0.95, 0.84)], [0.08, 0.08, 0.075, 0.065], c["TEAM"], res=10, bres=2))
    # shuriken-free: small blade in the attack hand
    g["ArmR"].append(blob(0.05, (-0.42, -0.18, 0.47), mat("blade", (200, 210, 225)), scale=(0.35, 2.2, 0.5)))
    B.append(sash(c, z=0.55, r=0.29) if False else blob(0.01, (0, 0, 0.7), NAVY))

def chef(g, c):
    w = c["w"]; CLOTH = mat("cloth", (245, 242, 235)); HAIR = mat("chefHair", (120, 78, 52))
    RICE = mat("rice", (250, 250, 246)); NORI = mat("nori", (46, 64, 56)); WICKER = mat("wicker", (205, 160, 96))
    B = g["Body"]
    B.append(hair_cap(HAIR, front_z=HEAD_Z + 0.08, back_z=HEAD_Z - 0.22))
    # head cloth (tied bandana) over the hair, knot at the back
    o = to_world(sphere(HEAD_R * 1.12, (0, 0.015, HEAD_Z + 0.05), seg=40, ring=24))
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, HEAD_Z + 0.12), plane_no=(0, 0.3, 1), clear_inner=True)
    bm.to_mesh(o.data); bm.free(); B.append(finish(o, CLOTH))
    B.append(torus_obj(0.462, 0.05, (0, 0.015, HEAD_Z + 0.12), CLOTH, rot=(math.radians(-16.7), 0, 0)))
    for sx in (-1, 1):  # knot with two short tails at the back
        B.append(blob(0.08, (sx * 0.07, 0.5, HEAD_Z - 0.0), CLOTH, scale=(1.2, 0.6, 0.85)))
        B += spike((sx * 0.05, 0.5, HEAD_Z - 0.04), (sx * 0.14, 0.6, HEAD_Z - 0.26), 0.05, CLOTH)
    B += bangs(HAIR, n=4, length=0.18, spread=0.22, r=0.08, z=HEAD_Z + 0.15)
    B += face_locks(HAIR, length=0.26, r=0.07, z=HEAD_Z + 0.06)
    # apron in team color across the round belly
    g["TeamColor"].append(blob(0.3, (0, -0.07, 0.6), c["TEAM"], scale=(0.95 * w, 0.75, 1.0)))
    # basket on the left hip with rice balls
    bk = cyl(0.17, 0.16, (0.45 * w, 0.0, 0.48), 24, r2=0.21); B.append(finish(bk, WICKER, bevel=0.03, segs=2))
    B.append(torus_obj(0.21, 0.025, (0.45 * w, 0.0, 0.56), WICKER))
    for dx, dy in ((-0.07, -0.05), (0.07, -0.03), (0, 0.07)):
        B.append(blob(0.08, (0.45 * w + dx, dy, 0.6), RICE, scale=(1, 0.8, 0.9)))
    # rice ball in the throwing hand
    h = hand_r(w)
    g["ArmR"].append(blob(0.13, (h[0], h[1] - 0.08, h[2] + 0.04), RICE, scale=(1, 0.8, 0.95)))
    g["ArmR"].append(blob(0.08, (h[0], h[1] - 0.17, h[2] - 0.03), NORI, scale=(1.1, 0.35, 0.75)))

def boss(g, c):
    w = c["w"]; COAT = mat("coat", (44, 46, 70)); HAIR = mat("bossHair", (58, 40, 36)); GOLD = mat("btn", (232, 196, 96)); GRASS = mat("grass", (120, 186, 80))
    B = g["Body"]
    B.append(hair_cap(HAIR, front_z=HEAD_Z + 0.18))
    B += face_locks(HAIR, length=0.3, r=0.08)
    # big pompadour swooping forward
    B += spike((0, 0.05, HEAD_Z + 0.34), (0, -0.48, HEAD_Z + 0.44), 0.2, HAIR)
    B += spike((-0.16, 0.0, HEAD_Z + 0.3), (-0.18, -0.38, HEAD_Z + 0.36), 0.14, HAIR)
    B += spike((0.16, 0.0, HEAD_Z + 0.3), (0.18, -0.38, HEAD_Z + 0.36), 0.14, HAIR)
    # long coat down to the knees + high collar + gold buttons
    B.append(blob(0.33, (0, 0.02, 0.5), COAT, scale=(1.05 * w, 0.85, 1.2)))
    o = cyl(0.17, 0.13, (0, 0, 1.0), 32, r2=0.2); B.append(finish(o, COAT, bevel=0.03))
    for z in (0.86, 0.72, 0.58):
        B.append(blob(0.028, (0, -0.255 if z > 0.6 else -0.27, z), GOLD, scale=(1, 0.5, 1)))
    # grass stalk in the mouth
    B.append(tube([(0.04, -0.38, HEAD_Z - 0.21), (0.14, -0.47, HEAD_Z - 0.19), (0.24, -0.52, HEAD_Z - 0.12)], [0.012, 0.01, 0.006], GRASS, res=6, bres=2))
    g["ArmL"].append(torus_obj(0.1, 0.035, (0.427, -0.02, 0.72), mat("armband", (206, 64, 70)), rot=(0, math.radians(-21), 0)))  # armband
    g["TeamColor"].append(sash(c, z=0.47, r=0.33, w=w, thick=0.04))

def witch(g, c):
    w = c["w"]; MINT = mat("mint", (150, 222, 196)); LILAC = mat("lilacHair", (196, 166, 236)); STAR = mat("star", (255, 222, 110))
    WOOD = mat("staffWood", (176, 128, 96)); MINTD = mat("mintIn", (110, 186, 164))
    B = g["Body"]
    B.append(hair_cap(LILAC, front_z=HEAD_Z + 0.12, back_z=HEAD_Z - 0.5))
    B += bangs(LILAC, n=7, length=0.3, spread=0.32, r=0.085)
    B += face_locks(LILAC, length=0.55, r=0.08)
    for sx in (-1, 1):  # long side locks
        B += spike((sx * 0.36, -0.05, HEAD_Z + 0.05), (sx * 0.4, -0.1, HEAD_Z - 0.55), 0.11, LILAC)
    B += spike((0, 0.3, HEAD_Z - 0.1), (0, 0.4, HEAD_Z - 0.7), 0.2, LILAC)  # back hair
    B.append(star(0.08, 0.04, (0.27, -0.25, HEAD_Z + 0.25), STAR, rot=(math.radians(70), 0, math.radians(-20))))
    B.append(star(0.06, 0.035, (0.34, -0.14, HEAD_Z + 0.12), STAR, rot=(math.radians(70), 0, math.radians(-40))))
    # hood (down, behind the head) and cape
    o = to_world(sphere(HEAD_R * 1.18, (0, 0.12, HEAD_Z - 0.05), seg=40, ring=24))
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0.06, 0), plane_no=(0, 1, -0.6), clear_inner=True)
    bm.to_mesh(o.data); bm.free(); B.append(finish(o, MINT))
    cape = cyl(0.26, 0.72, (0, 0.05, 0.6), 40, r2=0.15)  # cone, wide at bottom
    cape.scale = (w, 0.9, 1); apply(cape); B.append(finish(cape, MINT, bevel=0.04, segs=3))
    B.append(blob(0.27, (0, 0.04, 0.3), MINTD, scale=(1.1 * w, 0.95, 0.3)))
    g["TeamColor"].append(blob(0.07, (0, -0.15, 1.0), c["TEAM"], scale=(1.6, 0.6, 0.8)))  # bow at the neck
    for sx in (-1, 1):
        g["TeamColor"].append(blob(0.035, (sx * 0.05, -0.18, 0.93), c["TEAM"], scale=(0.8, 0.6, 1.8)))
    # staff with big star in the casting hand
    h = hand_r(w)
    g["ArmR"] += capsule((h[0] + 0.03, h[1] - 0.04, h[2] - 0.3), (h[0] - 0.12, h[1] - 0.04, h[2] + 0.85), 0.032, WOOD)
    g["ArmR"].append(star(0.2, 0.08, (h[0] - 0.14, h[1] - 0.04, h[2] + 1.04), STAR))

def courier(g, c):
    w = c["w"]; HAIR = mat("courHair", (92, 196, 206)); JACK = mat("jacket", (255, 206, 92)); BOARD = mat("board", (240, 240, 248)); PAD = mat("pad", (150, 230, 255))
    BAG = mat("bag", (150, 104, 78))
    B = g["Body"]
    B.append(hair_cap(HAIR, front_z=HEAD_Z + 0.12, back_z=HEAD_Z - 0.32))
    B += bangs(HAIR, n=5, length=0.28, spread=0.3, r=0.09, tilt=-0.03)
    B += face_locks(HAIR, length=0.38)
    B += spike((0, 0.36, HEAD_Z + 0.12), (0.05, 0.78, HEAD_Z - 0.1), 0.13, HAIR)  # ponytail
    # big headphones (team color cups + band)
    for sx in (-1, 1):
        g["TeamColor"].append(blob(0.13, (sx * 0.44, 0.0, HEAD_Z), c["TEAM"], scale=(0.6, 1, 1)))
    g["TeamColor"].append(torus_obj(0.46, 0.035, (0, 0.0, HEAD_Z + 0.02), c["TEAM"], rot=(0, math.pi / 2, math.pi / 2), scale=(1, 1, 1)))
    B.append(blob(0.3, (0, -0.02, 0.76), JACK, scale=(1.02 * w, 0.82, 0.85)))
    # courier bag on the hip with a strap
    B.append(blob(0.13, (0.34, 0.12, 0.52), BAG, scale=(0.7, 1.1, 0.8)))
    B.append(torus_obj(0.33, 0.022, (0, 0, 0.72), BAG, rot=(0, math.radians(-40), 0), scale=(1, 0.8, 1)))
    # rides a small fluffy golden cloud (soft puffs, no glow)
    CLOUD = mat("cloud", (255, 228, 156)); CLOUD2 = mat("cloudLo", (250, 206, 120))
    for x, y, z, r in ((0, 0, 0.02, 0.3), (-0.26, 0.05, 0.0, 0.22), (0.26, 0.04, 0.0, 0.22), (0, 0.28, 0.0, 0.24), (0, -0.26, 0.0, 0.22),
                       (-0.18, 0.3, -0.02, 0.17), (0.2, -0.24, -0.02, 0.17), (0.0, 0.52, 0.02, 0.15), (0.02, 0.7, 0.06, 0.1)):
        B.append(blob(r, (x, y, z), CLOUD if r > 0.16 else CLOUD2, scale=(1, 1, 0.62), seg=14, ring=8))

def kaiju(g, c):
    w = c["w"]; PURP = c["SKIN"]; BELLY = mat("belly", (236, 214, 246)); HORN = mat("horn", (255, 236, 200)); SPOT = mat("spot", (170, 140, 220))
    B = g["Body"]
    for sx in (-1, 1):
        B += spike((sx * 0.2, 0.02, HEAD_Z + 0.32), (sx * 0.3, 0.06, HEAD_Z + 0.55), 0.07, HORN)
    B.append(blob(0.26, (0, -0.1, 0.62), BELLY, scale=(0.95 * w, 0.6, 1.05)))
    # stubby tail (back = +Y) with soft round spots, no plates
    B.append(tube([(0, 0.15, 0.45), (0, 0.42, 0.32), (0, 0.66, 0.24), (0, 0.82, 0.24)], [0.2, 0.16, 0.1, 0.05], PURP, res=10, bres=4))
    for (x, y, z, r) in ((0.0, 0.33, 0.52, 0.06), (0.0, 0.58, 0.38, 0.045), (0.0, 0.26, 0.98, 0.05), (0.0, 0.3, HEAD_Z + 0.1, 0.06)):
        B.append(blob(r, (x, y, z), SPOT, scale=(1, 0.5, 1)))
    # little claws
    for grp, h in (("ArmR", hand_r(w)), ("ArmL", hand_l(w))):
        for dx in (-0.04, 0, 0.04):
            g[grp].append(blob(0.025, (h[0] + dx, h[1] - 0.08, h[2] - 0.04), HORN))
    for grp, sx in (("LegR", -1), ("LegL", 1)):
        for dx in (-0.05, 0.05):
            g[grp].append(blob(0.03, (sx * 0.14 * w + dx, -0.17, 0.06), HORN))
    g["TeamColor"].append(blob(0.2, (0, -0.06, 0.97), c["TEAM"], scale=(1.15, 0.95, 0.35)))  # bib/scarf

HEROES = {
    "Sokkolino": dict(name="brawler", top=(246, 244, 236), pants=(64, 160, 96), sleeve=(246, 244, 236), eyes=(60, 170, 110), brows=18, sharp=0.55, mouth="grin", extras=brawler),
    "MiniMuffini": dict(name="ninja", top=(58, 66, 112), pants=(58, 66, 112), shoes=(40, 44, 70), eyes=(120, 90, 210), brows=14, sharp=0.5, mouth="none", extras=ninja, width=0.92),
    "PolpoPizzaiolo": dict(name="chef", top=(250, 246, 238), pants=(96, 110, 150), eyes=(150, 96, 60), mouth="grin", extras=chef, width=1.28),
    "BoxerinoBroccolo": dict(name="boss", top=(44, 46, 70), pants=(44, 46, 70), shoes=(30, 30, 40), eyes=(170, 70, 60), brows=24, sharp=0.8, mouth="none", extras=boss, width=1.22),
    "LampadinaMagica": dict(name="witch", top=(196, 172, 236), pants=(196, 172, 236), shoes=(150, 120, 200), eyes=(120, 200, 180), mouth="smile", extras=witch, sleeve=(150, 222, 196)),
    "MonopattinoMatto": dict(name="courier", top=(255, 206, 92), pants=(70, 72, 96), shoes=(240, 240, 248), eyes=(70, 150, 230), mouth="grin", extras=courier),
    "LavatrinoGigante": dict(name="kaiju", skin=(196, 164, 236), top=(196, 164, 236), pants=(196, 164, 236), shoes=(196, 164, 236), eyes=(250, 190, 80), mouth="grin", extras=kaiju, width=1.3),
}
# courier rides: legs don't walk
HEROES["MonopattinoMatto"]["rig"] = {}

def fox_fire():
    """PolpettaCometa: kitsunebi, a fireball shaped like a fox head with a flame trail. Front = -Y."""
    CORE = mat("core", (255, 236, 150)); MID = mat("mid", (255, 168, 70)); OUT = mat("out", (240, 96, 60))
    WHITE = mat("w", (255, 252, 240)); DARK = mat("d", (120, 40, 30))
    p = []
    p.append(blob(0.42, (0, 0, 0.5), MID, scale=(1.0, 1.05, 0.85)))
    p.append(blob(0.3, (0, -0.25, 0.42), CORE, scale=(0.8, 0.9, 0.6)))  # snout
    p.append(blob(0.07, (0, -0.52, 0.42), DARK, scale=(1.2, 0.8, 0.8)))  # nose
    for sx in (-1, 1):
        p += spike((sx * 0.22, 0.02, 0.78), (sx * 0.38, 0.08, 1.2), 0.15, OUT)  # ears
        p += spike((sx * 0.22, -0.02, 0.8), (sx * 0.36, 0.02, 1.08), 0.07, CORE)
        p.append(blob(0.08, (sx * 0.17, -0.33, 0.6), WHITE, scale=(1.1, 0.4, 0.55), rot=(0, sx * 0.4, 0)))  # sly eyes
        p.append(blob(0.04, (sx * 0.17, -0.37, 0.59), DARK, scale=(1.1, 0.4, 0.6)))
        p += spike((sx * 0.36, -0.05, 0.4), (sx * 0.62, 0.15, 0.3), 0.14, MID)  # cheek fluffs
    # flame trail behind (+Y): three soft licks
    for x, z, L, r, m in ((0, 0.55, 1.2, 0.3, OUT), (-0.18, 0.4, 0.8, 0.18, MID), (0.18, 0.62, 0.85, 0.18, MID)):
        p += spike((x, 0.25, z), (x * 1.6, 0.25 + L, z + 0.15), r, m)
    return {"Body": p}, {}

def build(card):
    reset()
    if card == "PolpettaCometa":
        groups, rig = fox_fire(); team = ()
    else:
        spec = dict(HEROES[card]); spec.setdefault("rig", None)
        rigextra = spec.pop("rig")
        if rigextra is not None: spec["rig"] = {}
        groups, rig = build_chibi(spec)
        team = ("TeamColor",) if "TeamColor" in groups else ()
    from pipeline import build_model
    out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(HERE, "out")
    build_model(card, groups, rig, out, team_parts=team, dark=0.55, ao_distance=0.25)

if __name__ == "__main__":
    which = sys.argv[1]
    cards = list(HEROES) + ["PolpettaCometa"] if which == "all" else [which]
    for c in cards: build(c)
