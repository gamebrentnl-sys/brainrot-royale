"""Aura Royale v12 arena-kaarten – Chunky Mobile-Arena stijl, precies volgens v12-document.

Run:  /tmp/bv/bin/python cards_v12.py <CardId|all|arenaN> [outdir]
Front = Blender -Y. Elke builder geeft (groups, rig).
"""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import bpy, bmesh
from mathutils import Vector
from common import *
from chibi import blob, capsule, spike, to_world, build_chibi, HEAD_Z, HEAD_R, surf_y
import chibi as _chibi
from heroes import hair_cap, bangs, face_locks, torus_obj, star, sash, hand_r, hand_l

def T(): return mat("team", (235, 235, 235))

# ---- v12 stretch override ----
def _v12_stretch(objs, z0=1.0, k=1.08, s=1.10):
    for o in objs:
        to_world(o)
        if o.type != "MESH": continue
        for v in o.data.vertices:
            z = v.co.z
            v.co.x *= s; v.co.y *= s
            v.co.z = z * k if z < z0 else z0 * k + (z - z0)

class _V12Props:
    def __enter__(self):
        self._old = _chibi.stretch
        _chibi.stretch = _v12_stretch
    def __exit__(self, *_):
        _chibi.stretch = self._old

v12 = _V12Props()

def build_v12(spec):
    with v12:
        return build_chibi(spec)

# ---- reusable shapes ----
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

# ---------------------------------------------------------------- arena 1 (AST-009..012)

def bamboo_demoness_extras(g, c):
    """AST-009: 3.1H petite female, zwart haar+oranje tips, bamboe in mond, roze kimono, haori."""
    w = c["w"]
    HAIR  = mat("bdHair",  (28, 28, 34))
    TIP   = mat("bdTip",   (244, 122, 42))
    PINK  = mat("bdKim",   (242, 155, 178))
    OBI   = mat("bdObi",   (40, 40, 50))
    BAMB  = mat("bdBamb",  (89, 158, 73))
    BAMBD = mat("bdBambD", (67, 118, 55))
    B = g["Body"]
    # haarkapje
    B.append(hair_cap(HAIR, front_z=HEAD_Z + 0.08, back_z=HEAD_Z - 0.3, r=HEAD_R * 1.04))
    B += bangs(HAIR, n=4, length=0.22, spread=0.26, r=0.09)
    # oranje haar-tips als bollen boven op het hoofd
    for ox, oy, oz in ((0.0, 0.1, HEAD_Z + 0.52), (-0.18, 0.08, HEAD_Z + 0.46), (0.18, 0.08, HEAD_Z + 0.46)):
        B.append(blob(0.1, (ox, oy, oz), TIP, scale=(0.8, 0.8, 1.1)))
    # bamboe stokje tussen de tanden, horizontaal (-X → +X)
    B.append(cylr(0.028, (-0.3, -0.44, HEAD_Z - 0.06), (0.3, -0.44, HEAD_Z - 0.06), BAMB, verts=12))
    for sx in (-1, 1):
        B.append(blob(0.025, (sx * 0.26, -0.44, HEAD_Z - 0.06), BAMBD, scale=(0.6, 0.6, 1.5)))
    # roze kimono-lichaam + haori-overjas
    B.append(blob(0.28, (0, 0.02, 0.6), PINK, scale=(1.02 * w, 0.9, 1.3)))
    # obi-sash
    g["TeamColor"].append(sash(c, z=0.56, r=0.28, w=w, thick=0.07))
    # ster-blad patroon op kimono (kleine bollen)
    for ox, oz in ((0.1, 0.72), (-0.1, 0.65), (0.07, 0.52)):
        B.append(blob(0.025, (ox, -0.26, oz), mat("star", (255, 255, 255)), scale=(1, 0.3, 1)))

def bamboo_demoness():
    with v12:
        spec = dict(name="bdDemon", skin=(252, 220, 190), top=(242, 155, 178), pants=(242, 155, 178),
                    sleeve=(242, 155, 178), shoes=(40, 40, 50), eyes=(30, 20, 40),
                    sharp=0.4, brows=4, mouth="smile", extras=bamboo_demoness_extras, width=0.88)
        groups, rig = build_v12(spec)
    return groups, rig

# ----------------------------------------------------------------
def onyx_ravens():
    """AST-010: Drie compacte zwarte kraaien, crimson ogen, violet glans, pootband."""
    B, Tm = [], []
    BLK  = mat("orBlk",  (17, 18, 25))
    VIO  = mat("orVio",  (48, 51, 76))
    RED  = mat("orRed",  (216, 50, 64))
    BEAK = mat("orBeak", (60, 56, 65))
    def one_crow(ox, oy, oz, scale=1.0):
        s = scale
        # lichaam
        B.append(blob(0.28*s, (ox, oy+0.05*s, oz+0.6*s), BLK, scale=(0.85, 1.25, 0.85)))
        B.append(blob(0.21*s, (ox, oy-0.26*s, oz+0.78*s), BLK))
        # snavel
        B.append(cone(0.07*s, 0.005, (ox, oy-0.42*s, oz+0.76*s), (ox, oy-0.65*s, oz+0.7*s), BEAK, verts=12))
        # ogen
        for sx in (-1, 1):
            B.append(blob(0.055*s, (ox+sx*0.1*s, oy-0.4*s, oz+0.82*s), RED, scale=(0.8, 0.4, 1)))
        # vleugels
        for sx in (-1, 1):
            for k in range(3):
                a = 0.2 + k*0.18
                wx = ox + sx*(0.18+0.35*math.cos(a*0.6))*s
                wy = oy + 0.04*k*s
                wz = oz + 0.68*s + 0.25*math.sin(a)*s
                B.append(blob(0.19*s, (wx, wy, wz), BLK if k%2==0 else VIO,
                              scale=(1.7, 0.5, 0.11), rot=(0, sx*-0.3, sx*(0.12+k*0.1))))
        # pootband (TeamColor)
        Tm.append(torus_obj(0.035*s, 0.015*s, (ox, oy+0.04*s, oz+0.26*s), T()))
    # drie kraaien in een driehoekige opstelling
    one_crow( 0.0,  0.0, 0.0, 1.0)
    one_crow(-0.72, 0.0, 0.0, 0.85)
    one_crow( 0.72, 0.0, 0.0, 0.85)
    return {"Body": B, "TeamColor": Tm}, {}

# ----------------------------------------------------------------
def ember_drake():
    """AST-011: Oranje vuur-draak, creme buik, brede lederen teal vleugels, brandende staart."""
    B, Tm = [], []
    ORA   = mat("edOra",   (240, 124, 41))
    TEAL  = mat("edTeal",  (42, 123, 118))
    TEAL2 = mat("edTeal2", (28, 92, 88))
    CREAM = mat("edCrm",   (246, 227, 161))
    FLAME = mat("edFlm",   (255, 228, 92))
    # lichaam
    B.append(blob(0.46, (0, 0, 0.72), ORA, scale=(1, 0.9, 1.05)))
    B.append(blob(0.32, (0, -0.1, 0.65), CREAM, scale=(0.65, 0.7, 0.9)))  # buik
    # nek + hoofd
    B.append(cylr(0.2, (0, -0.1, 1.05), (0, -0.3, 1.45), ORA, verts=20))
    B.append(blob(0.26, (0, -0.42, 1.65), ORA, scale=(0.9, 1.1, 0.85)))
    B.append(blob(0.18, (0, -0.62, 1.58), ORA, scale=(0.9, 1.4, 0.65)))  # snuit
    # twee achterwaartse hoorns
    for sx in (-1, 1):
        B += spike((sx*0.15, 0.05, 1.82), (sx*0.35, 0.3, 2.18), 0.07, ORA, bend=(0, 0, sx*0.04))
    # ogen
    for sx in (-1, 1):
        B.append(blob(0.045, (sx*0.1, -0.52, 1.72), mat("w", (255,255,255)), scale=(0.9, 0.4, 1.1)))
        B.append(blob(0.03, (sx*0.1, -0.56, 1.72), mat("pupil", (20,16,20)), scale=(0.9, 0.4, 1.0)))
    # brede teal vleugels
    for sx in (-1, 1):
        # vleugelmembraan: afgeplatte bol
        B.append(blob(0.65, (sx*0.65, 0.12, 0.88), TEAL, scale=(1.6, 0.08, 1.1), rot=(0, sx*0.3, 0)))
        # ribben
        for k in range(3):
            ax = sx*(0.25+k*0.22); az = 0.7 + k*0.15
            B.append(blob(0.1, ((ax+sx*0.9)/2, 0.1, (az+1.1)/2), TEAL2, scale=(2.2, 0.06, 0.1)))
    # poten
    for sx in (-1, 1):
        B += capsule((sx*0.22, 0, 0.42), (sx*0.26, -0.1, 0.1), 0.1, ORA)
        for k in range(3):
            B += spike((sx*0.26, -0.1+k*0.06, 0.08), (sx*(0.26+0.18), -0.26+k*0.08, 0.0), 0.04, ORA)
    # staart met vuurpunt
    pts = [(0, 0.3, 0.55), (0, 0.65, 0.42), (0.1, 0.9, 0.3), (0.0, 1.1, 0.18)]
    B.append(tube(pts, [0.18, 0.14, 0.1, 0.03], ORA, res=4, bres=4))
    B += spike((0, 1.1, 0.18), (0, 1.3, 0.35), 0.07, FLAME, bend=(0, 0, 0))
    Tm.append(torus_obj(0.08, 0.025, (0, -0.62, 1.58), T(), rot=(math.radians(80), 0, 0)))
    return {"Body": B, "TeamColor": Tm}, {}

# ----------------------------------------------------------------
def caravel_mortar():
    """AST-012: Verankerd nautisch kanon, donker loop, messing banden, hout rijtuig, schaap-achtig boegbeeld."""
    B, Tm = [], []
    WOOD  = mat("cmWood",  (148, 97, 58))
    WOODD = mat("cmWoodD", (110, 70, 42))
    IRON  = mat("cmIron",  (52, 56, 68))
    BRASS = mat("cmBrss",  (215, 170, 87))
    HOLE  = mat("cmHole",  (22, 20, 26))
    WOOL  = mat("cmWool",  (240, 235, 228))
    # dekbasis
    B.append(box((1.4, 1.5, 0.16), (0, 0, 0.08), WOODD, bevel=0.05))
    for i in range(5):
        B.append(box((1.35, 0.26, 0.03), (0, -0.56+i*0.28, 0.17), WOOD, bevel=0.01))
    # rijtuig
    B.append(box((0.75, 0.9, 0.3), (0, 0.05, 0.4), WOOD, bevel=0.06))
    for sx in (-1, 1):
        for y in (-0.3, 0.35):
            B.append(cylr(0.22, (sx*0.4, y, 0.38), (sx*0.5, y, 0.38), WOODD, verts=24, bevel=0.03))
            B.append(cylr(0.065, (sx*0.48, y, 0.38), (sx*0.54, y, 0.38), BRASS, verts=14))
    # loop: dik, breed, omhoog gericht (mortier)
    a = Vector((0, 0.15, 0.6)); b = Vector((0, -0.3, 1.1))
    B.append(cone(0.32, 0.26, a, b, IRON, verts=36, bevel=0.03))
    B.append(cone(0.26, 0.38, b, b+(b-a).normalized()*0.14, IRON, verts=36, bevel=0.03))
    B.append(blob(0.32, tuple(a), IRON))
    B.append(blob(0.26, tuple(b+(b-a).normalized()*0.15), HOLE, scale=(1, 0.2, 1)))
    for t in (0.2, 0.55, 0.85):
        p = a + (b - a) * t
        B.append(torus_obj(0.32-0.06*t, 0.034, tuple(p), BRASS, rot=(math.pi/2-0.3, 0, 0)))
    # schaap-achtig boegbeeld (bol met ronde uitsteeksels)
    fig = Vector((0, 0.78, 0.44))
    B.append(blob(0.14, tuple(fig), WOOL, scale=(1, 1.2, 0.95)))
    B.append(blob(0.1, tuple(fig+Vector((0, 0.12, 0.08))), WOOL, scale=(0.9, 1, 0.8)))  # kop
    for sx in (-1, 1):
        B.append(blob(0.065, tuple(fig+Vector((sx*0.14, -0.02, 0.06))), WOOL, scale=(1, 0.5, 1.2)))  # oor
    # vlagmast + TeamColor vlag
    B.append(cylr(0.028, (0.58, 0.58, 0.18), (0.58, 0.58, 1.55), WOODD, verts=10, bevel=0))
    Tm.append(box((0.04, 0.46, 0.3), (0.58, 0.36, 1.38), T(), bevel=0.014))
    return {"Body": B, "TeamColor": Tm}, {}

# ---------------------------------------------------------------- arena 2 (AST-013..016)

def kunai_storm():
    """AST-013: Tijdelijke spreuk, diamantvormige zwarte kunai, papieren charm, cirkelvormige greeplus."""
    B, Tm = [], []
    BLADE = mat("ksBlade", (37, 42, 53))
    EDGE  = mat("ksEdge",  (120, 130, 150))
    WRAP  = mat("ksWrap",  (70, 60, 56))
    PAPER = mat("ksPaper", (241, 229, 200))
    INK   = mat("ksInk",   (40, 34, 40))
    # diamantvormig blad (net als cards.py kunai maar iets dikker)
    bm = bmesh.new()
    pts = [(0,0,0),(0.17,0,0.56),(0,0,0.82),(-0.17,0,0.56)]
    vs = [bm.verts.new((x,-0.045,z)) for x,_,z in pts] + [bm.verts.new((x,0.045,z)) for x,_,z in pts]
    bm.faces.new(vs[:4]); bm.faces.new(list(reversed(vs[4:])))
    for i in range(4):
        j=(i+1)%4; bm.faces.new((vs[i],vs[j],vs[4+j],vs[4+i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    me = bpy.data.meshes.new("ksblade"); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("ksblade", me); bpy.context.scene.collection.objects.link(o)
    B.append(finish(o, BLADE, bevel=0.02, segs=2))
    B.append(box((0.022, 0.1, 0.65), (0, 0, 0.42), EDGE, bevel=0.008))
    B.append(cylr(0.048, (0,0,0.82), (0,0,1.18), WRAP, verts=12))
    for z in (0.88, 0.96, 1.04, 1.12):
        B.append(torus_obj(0.052, 0.013, (0,0,z), INK))
    B.append(torus_obj(0.11, 0.028, (0,0,1.28), BLADE, rot=(math.pi/2,0,0)))
    Tm.append(box((0.21, 0.013, 0.36), (0.0, -0.064, 1.32), T(), rot=(0,0.15,0), bevel=0.004))
    B.append(box((0.17, 0.015, 0.32), (0.0, -0.069, 1.32), PAPER, rot=(0,0.15,0), bevel=0.004))
    B.append(box((0.03, 0.017, 0.19), (0.0, -0.074, 1.32), INK, rot=(0,0.15,0), bevel=0.004))
    return {"Body": B, "TeamColor": Tm}, {}

# ----------------------------------------------------------------
def tide_sun_swordsman_extras(g, c):
    """AST-014: 3.6H zwaardvechter, bordeaux haar, geruit haori (smaragd/donker), donkere jas, katana."""
    w = c["w"]
    HAIR  = mat("tsHair",  (92, 29, 36))
    CHECK = mat("tsChk",   (46, 139, 87))
    CHDARK= mat("tsChkD",  (23, 24, 28))
    DARK  = mat("tsDark",  (23, 24, 28))
    BELT  = mat("tsBelt",  (242, 242, 240))
    STEEL = mat("tsStl",   (200, 210, 220))
    GUARD = mat("tsGrd",   (220, 184, 82))
    SAY   = mat("tsSaya",  (28, 24, 24))
    B = g["Body"]
    # haar achterover gekamd
    B.append(hair_cap(HAIR, front_z=HEAD_Z+0.1, back_z=HEAD_Z-0.28, r=HEAD_R*1.04))
    B += bangs(HAIR, n=3, length=0.18, spread=0.22, r=0.09, tilt=0.04)
    # geboortevlekje op het voorhoofd
    B.append(blob(0.022, (0.08, -0.4, HEAD_Z+0.14), mat("mark", (60, 32, 40)), scale=(1,0.4,1)))
    # geruit haori: donkergroen/donker blokken
    B.append(blob(0.32, (0,0.02,0.65), CHECK, scale=(1.06*w, 0.88, 1.2)))
    for ox, oz in ((0.0,0.75),(0.14,0.6),(-0.14,0.6),(0.0,0.5)):
        B.append(box((0.12,0.03,0.12),(ox,-0.26,oz),CHDARK,bevel=0.01))
    # witte riem
    g["TeamColor"].append(sash(c, z=0.56, r=0.3, w=w, thick=0.06))
    # saya (scheede) aan de heup
    B.append(cylr(0.028, (0.28,0.14,0.52),(0.52,-0.3,0.28), SAY, verts=10))
    # katana in de rechterhand
    h = hand_r(w)
    g["ArmR"].append(box((0.028, 0.055, 1.05), (h[0], h[1]-0.04, h[2]+0.58), STEEL, bevel=0.01))
    g["ArmR"].append(cylr(0.055, (h[0],h[1]-0.04,h[2]+0.08),(h[0],h[1]-0.04,h[2]+0.12), GUARD, verts=14, bevel=0))

def tide_sun_swordsman():
    with v12:
        spec = dict(name="tsSword", skin=(210,180,155), top=(23,24,28), pants=(23,24,28),
                    sleeve=(46,139,87), shoes=(40,38,42), eyes=(100,160,180),
                    sharp=0.7, brows=16, mouth="none", extras=tide_sun_swordsman_extras, width=0.98)
        groups, rig = build_v12(spec)
    return groups, rig

# ----------------------------------------------------------------
def emerald_dojo_gate():
    """AST-015: Verankerd poortgebouw, twee grote donkergroene deuren, rood dak, houten palen, doeken."""
    B, Tm = [], []
    GREEN  = mat("dgGreen",  (55, 102, 83))
    GREEND = mat("dgGreenD", (40, 80, 62))
    ROOF   = mat("dgRoof",   (163, 77, 67))
    TIMB   = mat("dgTimb",   (121, 82, 59))
    TIMBD  = mat("dgTimbD",  (90, 60, 42))
    STONE  = mat("dgStone",  (148, 149, 142))
    # stenen sokkel
    for x in (-0.72, 0.72):
        B.append(box((0.52, 0.52, 0.2),(x,0,0.1), STONE, bevel=0.06))
    # houten palen
    for sx in (-1, 1):
        B.append(box((0.2, 0.22, 1.9),(sx*0.72,0,1.05), TIMB, bevel=0.03))
        B.append(blob(0.1,(sx*0.72,-0.18,0.26), mat("moss",(110,150,80)), scale=(1.3,0.5,0.5)))
    # twee grote panelen deuren
    for sx in (-1, 1):
        door = box((0.62, 0.075, 1.4),(sx*0.34,0.02,0.86), GREEN, bevel=0.02)
        B.append(door)
        for z in (0.44, 0.88, 1.32):
            B.append(box((0.56, 0.038, 0.038),(sx*0.34,-0.025,z), GREEND, bevel=0.009))
        B.append(blob(0.042,(sx*0.06,-0.048,0.9), TIMBD))
        # stoffen banner
        Tm.append(box((0.28, 0.038, 0.9),(sx*1.22,0.0,0.96), T(), bevel=0.014))
        B.append(cylr(0.024,(sx*1.22,0,0.18),(sx*1.22,0,1.6), TIMB, verts=10, bevel=0))
    # horizontale balk
    B.append(box((1.9, 0.32, 0.14),(0,0,1.72), TIMB, bevel=0.03))
    # gekruld dak
    roof = blob(1.0,(0,0,1.98), ROOF, scale=(1.3,0.5,0.2), seg=40, ring=16); B.append(roof)
    for sx in (-1, 1):
        B += spike((sx*0.98,0,1.98),(sx*1.42,0,2.12), 0.12, ROOF, bend=(0,0,-0.04))
    B.append(box((0.65,0.18,0.1),(0,0,2.2), ROOF, bevel=0.04))
    return {"Body": B, "TeamColor": Tm}, {}

# ----------------------------------------------------------------
def hollow_reaper_extras(g, c):
    """AST-016: 3.9H donker gerobd vechter, oranje spikhaar, zwarte reaper-jas, diagonale borstriem, enorm kapmes."""
    w = c["w"]
    HAIR   = mat("hrHair",  (242, 123, 41))
    ROBE   = mat("hrRobe",  (22, 23, 28))
    COLL   = mat("hrColl",  (245, 246, 250))
    STRAP  = mat("hrStrap", (245, 246, 250))
    STEEL  = mat("hrSteel", (195, 205, 215))
    STEELD = mat("hrSteelD",(80, 90, 100))
    B = g["Body"]
    # spiky oranje haar
    B.append(hair_cap(HAIR, front_z=HEAD_Z+0.1, back_z=HEAD_Z-0.28, r=HEAD_R*1.06))
    B += bangs(HAIR, n=4, length=0.24, spread=0.28, r=0.1, tilt=0.0)
    for sx in (-1,1):
        B += spike((sx*0.28, 0.1, HEAD_Z+0.14),(sx*0.52, 0.28, HEAD_Z+0.52), 0.12, HAIR)
    B += spike((0.0, 0.14, HEAD_Z+0.18),(0.0, 0.28, HEAD_Z+0.68), 0.14, HAIR)
    # zwarte lange jas
    B.append(blob(0.34,(0,0.02,0.6), ROBE, scale=(1.06*w, 0.9, 1.4)))
    # witte kraag
    B.append(blob(0.22,(0,-0.18,0.9), COLL, scale=(1.05*w,0.25,0.35)))
    # diagonale witte borstriem
    B.append(box((0.045,0.028,0.78),(0.0,-0.22,0.65), STRAP, rot=(0,0,0.52), bevel=0.012))
    # enorm kapmes in rechterhand (omhoog, licht gebogen)
    h = hand_r(w)
    g["ArmR"].append(box((0.07,0.035,1.3),(h[0], h[1]-0.05, h[2]+0.68), STEEL, bevel=0.02))
    g["ArmR"].append(blob(0.18,(h[0]+0.14, h[1]-0.04, h[2]+1.28), STEEL, scale=(2.2,0.2,0.3)))
    g["ArmR"].append(blob(0.055,(h[0], h[1]-0.055, h[2]+0.08), STEELD))  # guard
    g["TeamColor"].append(torus_obj(0.14,0.055,(0,0,0.98), c["TEAM"], scale=(1,1,0.75)))

def hollow_reaper():
    with v12:
        spec = dict(name="hrReap", skin=(212,180,152), top=(22,23,28), pants=(22,23,28),
                    sleeve=(22,23,28), shoes=(24,24,30), eyes=(240,120,42),
                    sharp=0.9, brows=22, mouth="grin", extras=hollow_reaper_extras, width=1.0)
        groups, rig = build_v12(spec)
    return groups, rig

# ---------------------------------------------------------------- arena 3 (AST-017..020)

def arc_lightning():
    """AST-017: Tijdelijke spreuk, wit elektrisch kern, cyaan bliksemlinten, donkere stormwolk."""
    B, Tm = [], []
    CLOUD = mat("alCloud", (53,55,71)); CLOUD2= mat("alCloud2",(75,78,98))
    WHITE = mat("alWhite", (249,255,255)); CYAN  = mat("alCyan",  (99,223,255)); BLUE  = mat("alBlue",  (51,109,222))
    for x,y,z,r in ((0,0,2.2,0.44),(-0.44,0.05,2.14,0.32),(0.44,0.0,2.14,0.34),(0.14,0.3,2.28,0.29),(-0.19,-0.24,2.24,0.27),(0.29,-0.24,2.11,0.24)):
        B.append(blob(r,(x,y,z), CLOUD if r>0.3 else CLOUD2, scale=(1,1,0.68), seg=18, ring=10))
    zig = [(0,0,1.95),(0.14,0,1.5),(-0.1,0,1.14),(0.11,0,0.7),(-0.06,0,0.3),(0.02,0,0.0)]
    B.append(tube(zig,[0.088,0.088,0.082,0.068,0.048,0.028], CYAN, res=2, bres=3))
    B.append(tube([(x,y-0.058,z) for x,y,z in zig],[0.048,0.048,0.042,0.038,0.028,0.014], WHITE, res=2, bres=3))
    for a,b in (((0.14,0,1.5),(0.44,0,1.24)),((-0.1,0,1.14),(-0.41,0,0.94)),((0.11,0,0.7),(0.37,0,0.5))):
        mid = ((a[0]+b[0])/2+0.05,0,(a[2]+b[2])/2+0.05)
        B.append(tube([a,mid,b],[0.044,0.028,0.012], BLUE, res=2, bres=2))
    Tm.append(torus_obj(0.38,0.028,(0,0,0.03), T(), scale=(1,1,0.5)))
    return {"Body": B, "TeamColor": Tm}, {}

# ----------------------------------------------------------------
def nitro_grenadier_extras(g, c):
    """AST-018: 3.4H agressieve rusher, as-blond spikhaar, rood ogen, zwart tank-top, oranjeX-riemen, granaat-vuisthandschoenen."""
    w = c["w"]
    HAIR  = mat("ngHair",  (244, 209, 90))
    TANK  = mat("ngTank",  (26, 28, 34))
    XSTR  = mat("ngXstr",  (255, 118, 33))
    GLOV  = mat("ngGlov",  (79, 102, 68))
    GLOVD = mat("ngGlovD", (55, 76, 48))
    B = g["Body"]
    B.append(hair_cap(HAIR, front_z=HEAD_Z+0.12, back_z=HEAD_Z-0.24, r=HEAD_R*1.06))
    B += bangs(HAIR, n=4, length=0.22, spread=0.26, r=0.1, tilt=0.0)
    for sx in (-1,1):
        B += spike((sx*0.26, 0.1, HEAD_Z+0.1),(sx*0.48, 0.26, HEAD_Z+0.44), 0.11, HAIR)
    B += spike((0, 0.14, HEAD_Z+0.16),(0, 0.3, HEAD_Z+0.56), 0.13, HAIR)
    # zwart mouwloos shirt
    B.append(blob(0.3,(0,0,0.74), TANK, scale=(1.04*w,0.84,0.88)))
    # oranje X-riemen
    B.append(box((0.04,0.028,0.72),(0.0,-0.22,0.68), XSTR, rot=(0,0,0.5), bevel=0.01))
    B.append(box((0.04,0.028,0.72),(0.0,-0.22,0.68), XSTR, rot=(0,0,-0.5), bevel=0.01))
    # grote granaat-handschoenen
    for grp, sx in (("ArmR",-1),("ArmL",1)):
        g[grp].append(blob(0.22,(sx*0.48*w,-0.08,0.34), GLOV, scale=(1.1,1.3,1.0)))
        g[grp].append(blob(0.14,(sx*0.48*w,-0.14,0.14), GLOVD, scale=(1.0,0.7,0.8)))

def nitro_grenadier():
    with v12:
        spec = dict(name="ngGren", skin=(210,170,140), top=(26,28,34), pants=(26,28,34),
                    sleeve=(26,28,34), shoes=(28,30,36), eyes=(220,60,60),
                    sharp=0.9, brows=24, mouth="grin", extras=nitro_grenadier_extras, width=1.02)
        groups, rig = build_v12(spec)
    return groups, rig

# ----------------------------------------------------------------
def azure_jelly_swarm():
    """AST-019: Twaalf kleine ronde jellyfish-achtige koepelwezens, cyaan, twee donkere ogen."""
    B, Tm = [], []
    AZU  = mat("ajAzu",  (88, 220, 255))
    HI   = mat("ajHi",   (231, 251, 255))
    EYE  = mat("ajEye",  (38, 53, 68))
    import random; rnd = random.Random(42)
    positions = []
    for row in range(3):
        for col in range(4):
            ox = (col - 1.5)*0.46 + rnd.uniform(-0.06,0.06)
            oz = row*0.38 + rnd.uniform(-0.04,0.04) + 0.18
            oy = rnd.uniform(-0.06,0.06)
            positions.append((ox, oy, oz))
    for ox, oy, oz in positions:
        s = rnd.uniform(0.78, 1.0)
        # koepelllichaam
        o = to_world(sphere(0.2*s,(ox,oy,oz), scale=(1,0.95,0.78), seg=18, ring=10))
        Tm.append(finish(o, T()))
        B.append(blob(0.065*s,(ox-0.08*s, oy-0.17*s, oz+0.04*s), HI, scale=(1.2,0.4,0.5)))
        for sx in (-1,1):
            B.append(blob(0.038*s,(ox+sx*0.075*s, oy-0.18*s, oz-0.02*s), EYE, scale=(0.8,0.38,1.2)))
        # tentakels
        for k in range(3):
            a_t = k/3*2*math.pi + rnd.uniform(-0.2,0.2)
            tx = ox + math.cos(a_t)*0.08*s
            tz_b = oz - 0.14*s
            B.append(tube([(tx,oy,tz_b),(tx*1.1,oy+0.02,tz_b-0.14*s)],[0.012*s,0.004*s], AZU, res=4, bres=2))
    return {"Body": B, "TeamColor": Tm}, {}

# ----------------------------------------------------------------
def shadow_log_decoy():
    """AST-020: Dikke cilindrische boomstam, onregelmatige schors, bleke zaagvlakken met jaarringen, charm."""
    B, Tm = [], []
    BARK  = mat("slBark",  (121, 80, 57))
    BARKD = mat("slBarkD", (90, 58, 40))
    WOOD  = mat("slWood",  (216, 178, 124))
    RING  = mat("slRing",  (190, 146, 96))
    PAPER = mat("slPaper", (240, 227, 197))
    INK   = mat("slInk",   (40, 34, 40))
    a, b = Vector((-0.52,0,0.3)), Vector((0.52,0,0.3))
    B.append(cylr(0.28, a, b, BARK, verts=20, bevel=0.03))
    for i in range(8):
        ang = i/8*2*math.pi
        B.append(box((0.96,0.055,0.055),(0, math.cos(ang)*0.27, 0.3+math.sin(ang)*0.27), BARKD, rot=(ang,0,0), bevel=0.018))
    for sx in (-1,1):
        B.append(cylr(0.26,(sx*0.525,0,0.3),(sx*0.545,0,0.3), WOOD, verts=22, bevel=0.01))
        for r in (0.17,0.09):
            B.append(torus_obj(r,0.011,(sx*0.56,0,0.3), RING, rot=(0,math.pi/2,0)))
    B.append(box((0.22,0.019,0.38),(0.05,-0.3,0.32), PAPER, bevel=0.005))
    Tm.append(box((0.28,0.014,0.44),(0.05,-0.302,0.32), T(), bevel=0.005))
    for z in (0.42,0.34,0.26):
        B.append(box((0.11,0.021,0.024),(0.05,-0.31,z), INK, bevel=0.006))
    return {"Body": B, "TeamColor": Tm}, {}

# ---------------------------------------------------------------- arena 4 (AST-021..024)

def skyline_ranger_extras(g, c):
    """AST-021: Vier vlugge jonge soldaten, bruine leerjas, bleke shirts, creme broek, donkere harnas, laarzen, kapjes."""
    w = c["w"]
    LEATH = mat("srLeath", (147, 99, 67))
    SHIRT = mat("srShirt", (245, 240, 228))
    HARNS = mat("srHarn",  (52, 54, 60))
    CAPE  = mat("srCape",  (66, 92, 73))
    SILVR = mat("srSilv",  (191, 201, 209))
    B = g["Body"]
    B.append(hair_cap(mat("srHair",(88,64,42)), front_z=HEAD_Z+0.12, back_z=HEAD_Z-0.22))
    B += bangs(mat("srHair",(88,64,42)), n=4, length=0.18, spread=0.24, r=0.09)
    B.append(blob(0.28,(0,0.02,0.72), LEATH, scale=(1.04*w,0.86,0.72)))   # korte jas
    B.append(blob(0.24,(0,0.0,0.52), SHIRT, scale=(1.0*w,0.84,0.6)))      # shirt
    B.append(torus_obj(0.3,0.022,(0,0,0.74), HARNS, rot=(0,math.radians(28),0), scale=(1,0.86,1)))
    g["TeamColor"].append(blob(0.28,(0,0.18,0.72), c["TEAM"], scale=(1.04,0.3,1.08)))  # kapje
    for grp, h in (("ArmR",hand_r(w)),("ArmL",hand_l(w))):
        g[grp].append(box((0.046,0.3,0.028),(h[0],h[1]-0.18,h[2]), SILVR, bevel=0.011))

def _make_ranger(idx):
    hair_colors = [(88,64,42),(100,74,52),(78,56,36),(90,68,46)]
    HC = hair_colors[idx % len(hair_colors)]
    def ranger():
        with v12:
            spec = dict(name=f"srRng{idx}", skin=(225,195,165), top=(147,99,67), pants=(230,221,200),
                        sleeve=(147,99,67), shoes=(110,78,52), eyes=(90,130,90),
                        sharp=0.5, brows=10, mouth="none", extras=skyline_ranger_extras, width=0.92)
            return build_v12(spec)
    return ranger

def skyline_ranger_squad():
    """Bouw vier rangers als subgroepen in één model (geen reset() tussentijds)."""
    B, Tm = [], []
    offsets = [(-0.9,0.1,0),(0.9,0.1,0),(-0.3,0.3,0),(0.3,0.3,0)]
    for i, (ox,oy,_) in enumerate(offsets):
        grps, _ = _make_ranger(i)()
        for grp, objs in grps.items():
            for o in objs:
                o.location.x += ox; o.location.y += oy
                to_world(o)
            (Tm if grp == "TeamColor" else B).extend(objs)
    return {"Body": B, "TeamColor": Tm}, {}

# ----------------------------------------------------------------
def jade_wish_serpent():
    """AST-022: Lange smaragd oosterlijke draak, goud buik, rode ogen, vertakte gewei, 7 amber bollen."""
    B, Tm = [], []
    JADE  = mat("jwJade",  (57, 134, 77))
    BELLY = mat("jwBelly", (224, 185, 91))
    EYE   = mat("jwEye",   (220, 52, 56))
    ANT   = mat("jwAnt",   (184, 139, 84))
    MANE  = mat("jwMane",  (28, 90, 56))
    AMBER = mat("jwAmb",   (220, 165, 60))
    STONE = mat("jwSton",  (133, 138, 130))
    STON2 = mat("jwSton2", (108, 112, 108))
    # stenen voetstuk
    B.append(cylr(0.72,(0,0,0),(0,0,0.24), STONE, verts=40, bevel=0.05))
    B.append(cylr(0.52,(0,0,0.24),(0,0,0.48), STON2, verts=40, bevel=0.05))
    B.append(cylr(0.33,(0,0,0.48),(0,0,1.18), STONE, verts=32, bevel=0.04))
    # gespiraliseerd lichaam om de paal
    pts=[]; rad=[]
    n=22
    for i in range(n):
        t = i/(n-1)
        a = -math.pi/2 + t*2.6*math.pi
        r = 0.52-0.1*t
        pts.append((math.cos(a)*r, math.sin(a)*r, 0.44+t*0.9)); rad.append(0.058+0.11*math.sin(math.pi*min(1,t*1.2)))
    pts += [(0.0,-0.33,1.58),(0.0,-0.38,1.88)]; rad += [0.14,0.13]
    B.append(tube(pts,rad, JADE, res=4, bres=4))
    # buikschubben
    B.append(tube([(p[0]*0.3, p[1]*0.3, p[2]) for p in pts[:18]], [r*0.55 for r in rad[:18]], BELLY, res=4, bres=3))
    # hoofd
    head = Vector((0,-0.48,1.98))
    B.append(blob(0.19, tuple(head), JADE, scale=(0.9,1.1,0.84)))
    B.append(blob(0.13, tuple(head+Vector((0,-0.21,-0.05))), JADE, scale=(0.9,1.3,0.68)))
    B.append(blob(0.09, tuple(head+Vector((0,-0.24,-0.12))), BELLY, scale=(0.9,1.2,0.5)))
    for sx in (-1,1):
        B.append(blob(0.043, tuple(head+Vector((sx*0.1,-0.11,0.08))), EYE, scale=(0.8,0.5,0.6)))
        B.append(tube([tuple(head+Vector((sx*0.06,-0.07,0.14))),tuple(head+Vector((sx*0.19,0.04,0.38))),tuple(head+Vector((sx*0.3,0.11,0.48)))],[0.034,0.028,0.014], ANT, res=6, bres=2))
        for k in range(2):
            B.append(tube([tuple(head+Vector((sx*0.06,-0.07+k*0.05,0.14))),tuple(head+Vector((sx*0.14+k*sx*0.08,0.06+k*0.04,0.3+k*0.08)))],[0.016,0.008], ANT, res=5, bres=2))
        B += spike(tuple(head+Vector((sx*0.13,0.11,0.04))),tuple(head+Vector((sx*0.28,0.28,-0.01))),0.055, MANE)
    # 7 amber bollen langs het lichaam
    for k in range(7):
        t = 0.1 + k*0.12
        idx = int(t*(n-1))
        p = pts[min(idx,len(pts)-1)]
        B.append(blob(0.065,(p[0]+0.0,p[1]-0.0,p[2]+0.1), AMBER, scale=(1,1,1)))
    Tm.append(blob(0.12,(0,-0.62,1.44), T()))
    return {"Body": B, "TeamColor": Tm}, {}

# ----------------------------------------------------------------
def sawblade_fiend_extras(g, c):
    """AST-023: 3.7H hybride krijger, wit overhemd/zwarte stropdas, oranje kettingzaag helm, bijpassende zaagarmen."""
    w = c["w"]
    SHIRT = mat("sfShrt",  (248, 248, 244))
    TIE   = mat("sfTie",   (26, 28, 34))
    ORA   = mat("sfOra",   (240, 120, 32))
    METL  = mat("sfMetl",  (90, 98, 112))
    METLD = mat("sfMetlD", (60, 68, 80))
    B = g["Body"]
    # geen eigen haar: hoofd is de zaaghelm
    # helm: oranje koepel met centraal blad bovenop
    B.append(blob(HEAD_R*1.22,(0,0,HEAD_Z), ORA, scale=(1,1,1.08)))
    B.append(blob(HEAD_R*0.92,(0,-0.08,HEAD_Z), mat("helmetFace",(80,88,100)), scale=(0.88,0.6,0.86)))
    # gele ogen van de helm
    for sx in (-1,1):
        B.append(blob(0.065,(sx*0.14,-HEAD_R*0.95,HEAD_Z+0.02), mat("helYellow",(255,230,40)), scale=(1,0.4,1.1)))
    # metalen tanden
    for i in range(5):
        B.append(box((0.038,0.024,0.062),((i-2)*0.058,-HEAD_R*0.98,HEAD_Z-0.08), METL, bevel=0.01))
    # centraal zaagblad bovenop
    B.append(cylr(0.32,(0,0,HEAD_Z+0.42),(0,0,HEAD_Z+0.58), METL, verts=36, bevel=0.0))
    for k in range(14):
        a = k/14*2*math.pi
        x,y = math.cos(a)*0.3, math.sin(a)*0.3
        B.append(blob(0.04,(x,y,HEAD_Z+0.5), METLD, scale=(0.5,0.5,0.4), rot=(0,0,a)))
    # wit overhemd
    B.append(blob(0.3,(0,0,0.74), SHIRT, scale=(1.04*w,0.84,0.86)))
    # zwarte stropdas
    B.append(box((0.038,0.025,0.42),(0.0,-0.25,0.7), TIE, rot=(0,0.05,0), bevel=0.01))
    B.append(blob(0.052,(0.0,-0.26,0.5), TIE, scale=(1.4,0.4,0.9)))
    # kettingzaag-onderarmen
    for grp, sx in (("ArmR",-1),("ArmL",1)):
        g[grp].append(box((0.14,0.1,0.52),(sx*0.46*w,-0.06,0.42), ORA, bevel=0.04))
        g[grp].append(cylr(0.14,(sx*0.46*w,-0.06,0.42),(sx*0.46*w,-0.06,0.17), ORA, verts=28, bevel=0.0))
        for k in range(10):
            a_k = k/10*2*math.pi
            g[grp].append(blob(0.028,(sx*0.46*w+math.cos(a_k)*0.14,-0.06+math.sin(a_k)*0.14,0.3), METLD, scale=(0.5,0.5,0.4)))

def sawblade_fiend():
    with v12:
        spec = dict(name="sfFiend", skin=(210,180,152), top=(248,248,244), pants=(26,28,34),
                    sleeve=(248,248,244), shoes=(26,28,34), eyes=(255,230,40),
                    sharp=0.5, brows=0, mouth="none", extras=sawblade_fiend_extras, width=1.0)
        groups, rig = build_v12(spec)
    return groups, rig

# ----------------------------------------------------------------
def dusk_warden_extras(g, c):
    """AST-024: 3.9H slanke jager, jet-black haar, violet-blauwe ogen, midnight-zwarte lange jas, dubbele dolken."""
    w = c["w"]
    HAIR  = mat("dwHair",  (20, 22, 28))
    COAT  = mat("dwCoat",  (20, 22, 29))
    VIOL  = mat("dwViol",  (134, 88, 216))
    CYAN  = mat("dwCyan",  (83, 210, 255))
    SHAD  = mat("dwShad",  (35, 24, 47))
    BLADE = mat("dwBlade", (83, 210, 255))
    B = g["Body"]
    # gekamd zwart haar met middenscheiding
    B.append(hair_cap(HAIR, front_z=HEAD_Z+0.08, back_z=HEAD_Z-0.3, r=HEAD_R*1.04))
    B += bangs(HAIR, n=4, length=0.21, spread=0.26, r=0.09)
    B += face_locks(HAIR, length=0.38, r=0.07)
    # middenlangse scheiding
    B.append(box((0.03,0.015,0.24),(0.0,-0.38,HEAD_Z+0.1), HAIR, bevel=0.006))
    # midnight jas met hoge kraag
    B.append(blob(0.34,(0,0.02,0.6), COAT, scale=(1.06*w,0.9,1.5)))
    B.append(blob(0.24,(0,-0.1,0.95), COAT, scale=(1.04*w,0.42,0.52)))  # hoge kraag
    # schaduwwervelingen
    for ox,oy,oz in ((0.28,0.14,0.52),(-0.28,0.14,0.52),(0,0.2,0.3)):
        B += spike((ox,oy,oz),(ox*1.5,oy+0.2,oz+0.3),0.04, SHAD)
    # dubbele gebogen dolken
    for grp, sx, h in (("ArmR",-1,hand_r(w)),("ArmL",1,hand_l(w))):
        g[grp].append(box((0.028,0.04,0.56),(h[0],h[1]-0.04,h[2]+0.3), BLADE, rot=(0,sx*0.3,0), bevel=0.01))
        g[grp].append(blob(0.045,(h[0],h[1]-0.04,h[2]+0.1), VIOL, scale=(1,1,0.6)))  # guard
    g["TeamColor"].append(torus_obj(0.14,0.055,(0,0,0.98), c["TEAM"], scale=(1,1,0.76)))

def dusk_warden():
    with v12:
        spec = dict(name="dwWard", skin=(205,175,148), top=(20,22,29), pants=(20,22,29),
                    sleeve=(20,22,29), shoes=(20,22,29), eyes=(83,210,255),
                    sharp=0.6, brows=12, mouth="none", extras=dusk_warden_extras, width=0.96)
        groups, rig = build_v12(spec)
    return groups, rig

# ---------------------------------------------------------------- arena 5 (AST-025..028)

def thunderclap_ronin_extras(g, c):
    """AST-025: 3.4H sluimerende zwaardvechter, goud-geel haar met oranje tips, haori met witte driehoeken, katana."""
    w = c["w"]
    HAIR  = mat("trHair",  (255, 212, 71))
    TIP   = mat("trTip",   (245, 138, 25))
    HAORI = mat("trHaori", (255, 212, 71))
    TRIA  = mat("trTri",   (255, 255, 255))
    DARK  = mat("trDark",  (28, 30, 38))
    WRAP  = mat("trWrap",  (255, 255, 255))
    STEEL = mat("trStl",   (200,210,220))
    GUARD = mat("trGrd",   (220,184,82))
    SAY   = mat("trSaya",  (28,24,24))
    B = g["Body"]
    # dikke vierkante haarlokken, oranje tips
    B.append(hair_cap(HAIR, front_z=HEAD_Z+0.1, back_z=HEAD_Z-0.3, r=HEAD_R*1.08))
    for i in range(5):
        a = (i-2)*0.22
        B += spike((a*0.9, -0.08, HEAD_Z+0.26),(a*1.2, 0.18, HEAD_Z+0.68), 0.14, HAIR if i!=2 else TIP)
    B += bangs(HAIR, n=4, length=0.24, spread=0.28, r=0.1)
    # gesloten ogen (sluimerende uitdrukking)
    for sx in (-1,1):
        B.append(box((0.1,0.02,0.02),(sx*0.14,-HEAD_R*0.96,HEAD_Z+0.0), mat("lash",(20,16,24)), rot=(0,0,sx*0.1), bevel=0.005))
    # geel haori met witte driehoeken
    B.append(blob(0.32,(0,0.02,0.65), HAORI, scale=(1.06*w,0.88,1.22)))
    for ox, oz in ((0.1,0.72),(-0.1,0.65),(0.14,0.56),(-0.14,0.56),(0.0,0.5)):
        B.append(blob(0.04,(ox,-0.26,oz), TRIA, scale=(1.6,0.3,1.4)))
    # witte riem + beenwindsels
    g["TeamColor"].append(sash(c, z=0.56, r=0.3, w=w, thick=0.06))
    # saya
    B.append(cylr(0.025,(0.28,0.14,0.52),(0.52,-0.3,0.28), SAY, verts=10))
    # katana ingeschede
    h = hand_r(w)
    g["ArmR"].append(box((0.026,0.052,1.0),(h[0],h[1]-0.04,h[2]+0.55), STEEL, bevel=0.01))
    g["ArmR"].append(cylr(0.052,(h[0],h[1]-0.04,h[2]+0.08),(h[0],h[1]-0.04,h[2]+0.12), GUARD, verts=14, bevel=0))

def thunderclap_ronin():
    with v12:
        spec = dict(name="trRonin", skin=(212,185,158), top=(28,30,38), pants=(28,30,38),
                    sleeve=(255,212,71), shoes=(40,38,42), eyes=(255,212,71),
                    sharp=0.5, brows=0, mouth="smile", extras=thunderclap_ronin_extras, width=0.98)
        groups, rig = build_v12(spec)
    return groups, rig

# ----------------------------------------------------------------
def titan_rubber_fist():
    """AST-026: Tijdelijk reusachtige gebalde vuist, donkere glanzende coating op knokkel, witte wolkpluimen, bliksem."""
    B, Tm = [], []
    SKIN  = mat("tfSkin",  (233, 178, 140))
    COAT  = mat("tfCoat",  (37, 40, 51))
    CLOUD = mat("tfCloud", (248, 249, 250))
    VIOL  = mat("tfViol",  (134, 88, 216))
    # handrug/handpalm
    B.append(blob(0.52,(0,0,0.52), SKIN, scale=(1.0,0.84,0.78)))
    for i in range(4):
        x = (i-1.5)*0.23
        B.append(blob(0.17,(x,-0.1,0.17), SKIN, scale=(0.74,1.08,0.88)))
        B.append(blob(0.13,(x,-0.36,0.3), COAT, scale=(0.78,0.78,0.88)))
        B.append(blob(0.043,(x,-0.48,0.25), mat("nail",(245,205,180)), scale=(1,0.5,0.7)))
    # duim
    B.append(blob(0.17,(0.32,-0.38,0.52), SKIN, scale=(0.78,0.68,1.48), rot=(0.3,0,0)))
    # pols
    B.append(cylr(0.36,(0,0.04,0.92),(0,0.14,1.4), SKIN, verts=30, bevel=0.05))
    # wolkpluimen bij de pols
    for ox,oy in ((0.36,0),(-0.36,0),(0.0,0.36),(0.0,-0.36)):
        B.append(blob(0.14,(ox,oy,1.18), CLOUD, scale=(1,1,0.6)))
        B.append(blob(0.1,(ox*0.6,oy*0.6,1.3), CLOUD, scale=(1,1,0.5)))
    # bliksemflitsen (violet)
    for sx in (-1,1):
        B += spike((sx*0.28,0.0,0.52),(sx*0.55,0.1,0.42),0.03, VIOL)
    Tm.append(cylr(0.39,(0,0.05,1.02),(0,0.09,1.26), T(), verts=30, bevel=0.04))
    return {"Body": B, "TeamColor": Tm}, {}

# ----------------------------------------------------------------
def glacier_sovereign():
    """AST-027: Tijdelijke ijscluster, onregelmatige hoge centrale scherven, lichtblauwe gradiënt."""
    B, Tm = [], []
    ICE  = mat("gsIce",  (185, 236, 255))
    DEEP = mat("gsDeep", (85, 159, 212))
    FRST = mat("gsFrst", (241, 252, 255))
    def shard(base, h, r, tilt, yaw, m):
        o = cone(r, r*0.04,(0,0,0),(0,0,h),m,verts=6)
        o.rotation_euler=(tilt,0,yaw); o.location=base; to_world(o); return o
    B.append(shard((0,0,0), 1.65, 0.33, 0, 0.3, ICE))
    B.append(shard((0.06,0.06,0), 1.12, 0.21, 0.0, 0.8, DEEP))
    import random; rnd=random.Random(7)
    for k in range(9):
        a = k/9*2*math.pi+rnd.uniform(-0.2,0.2)
        d = rnd.uniform(0.34,0.68)
        B.append(shard((math.cos(a)*d,math.sin(a)*d,0),rnd.uniform(0.44,0.94),rnd.uniform(0.1,0.17),0.44,a+math.pi/2, ICE if k%3 else DEEP))
    B.append(cylr(0.92,(0,0,0),(0,0,0.04), FRST, verts=40, bevel=0.014))
    Tm.append(blob(0.11,(0,0,0.52), T(), scale=(1,1,2)))
    return {"Body": B, "TeamColor": Tm}, {}

# ----------------------------------------------------------------
def lionheart_sky_galleon():
    """AST-028: Vliegend schip, warme bruine romp, creme reling, gouden leeuw-boegbeeld, gestreepte luchtballon."""
    B, Tm = [], []
    WOOD  = mat("lgWood",  (167, 106, 64))
    WOODD = mat("lgWoodD", (120, 74, 44))
    CREAM = mat("lgCream", (247, 232, 196))
    GOLD  = mat("lgGold",  (231, 184, 76))
    ROPE  = mat("lgRope",  (200, 170, 120))
    PORT  = mat("lgPort",  (40, 34, 36))
    LFACE = mat("lgLFace", (220, 170, 80))
    # romp
    hull = blob(0.58,(0,0,0.33), WOOD, scale=(0.74,1.48,0.5), seg=32, ring=16)
    for v in hull.data.vertices:
        if v.co.z > 0.33: v.co.z = 0.33+(v.co.z-0.33)*0.14
    B.append(hull)
    B.append(torus_obj(0.58,0.034,(0,0,0.4), CREAM, scale=(0.74,1.48,1)))  # reling
    for i in range(3):
        for sx in (-1,1):
            B.append(blob(0.048,(sx*0.38,-0.33+i*0.34,0.28), PORT, scale=(0.4,1,1)))
    B.append(box((0.38,0.42,0.28),(0,0.44,0.52), WOODD, bevel=0.04))  # kajuit
    # leeuwenkop boegbeeld
    fig = Vector((0,-0.92,0.42))
    B.append(blob(0.14, tuple(fig), LFACE, scale=(0.9,1.0,0.9)))
    B.append(blob(0.1, tuple(fig+Vector((0,-0.1,0.08))), LFACE, scale=(0.85,1.0,0.78)))  # kop
    B.append(torus_obj(0.1,0.04,tuple(fig), GOLD, rot=(math.pi/2,0,0), scale=(1.4,1.4,0.4)))  # maan
    for sx in (-1,1):
        B.append(blob(0.058,tuple(fig+Vector((sx*0.14,-0.0,0.1))), LFACE, scale=(0.6,0.5,1.0)))  # oor
    # luchtballon
    for k in range(8):
        a = k/8*math.pi
        o = to_world(sphere(0.72,(0,0,0), scale=(0.23,1,1.04), seg=24, ring=16))
        o.rotation_euler=(0,0,a); o.location=(0,0,1.88); to_world(o)
        (Tm if k%2==0 else B).append(finish(o, T() if k%2==0 else CREAM))
    # touwen
    for sx in (-1,1):
        for sy in (-1,1):
            B.append(tube([(sx*0.3,sy*0.48,0.4),(sx*0.43,sy*0.43,0.82),(sx*0.48,sy*0.38,1.26)],[0.012,0.012,0.012], ROPE, res=4, bres=2))
    B.append(cylr(0.11,(0,0,1.1),(0,0,1.18), GOLD, verts=20, bevel=0.01))
    return {"Body": B, "TeamColor": Tm}, {}

# ---------------------------------------------------------------- arena 6 (AST-029..032)

def apex_berserker_extras(g, c):
    """AST-029: 4.5H torenhoge gespierde humanoid, puntoren, smaragdgroene ogen, donker haar, cyaan kristal knokkel."""
    w = c["w"]
    CRST  = mat("abCrst",  (88, 220, 255))
    HAIR  = mat("abHair",  (74, 50, 34))
    B = g["Body"]
    # puntoren
    for sx in (-1,1):
        B += spike((sx*HEAD_R*0.9,0.04,HEAD_Z+0.0),(sx*HEAD_R*1.5,0.08,HEAD_Z+0.32),0.065, c["SKIN"])
    # slordig donkerbruin haar in dikke rafelige lokken
    B.append(hair_cap(HAIR, front_z=HEAD_Z+0.08, back_z=HEAD_Z-0.42, r=HEAD_R*1.1))
    for ox,oy,oz in ((-0.24,0.14,HEAD_Z+0.28),(0.24,0.14,HEAD_Z+0.28),(0,0.3,HEAD_Z+0.18)):
        B += spike((ox,oy,oz),(ox*1.4,oy+0.2,oz+0.28),0.14, HAIR)
    # brede gladde spiervlakken: geen extra kleding
    for grp, sx in (("ArmR",-1),("ArmL",1)):
        # cyaan kristal-shells over knokkels
        g[grp].append(blob(0.19,(sx*0.52*w,-0.1,0.3), CRST, scale=(1.1,0.8,0.9)))
        for k in range(4):
            a_k = k/4*math.pi-math.pi/8
            g[grp].append(blob(0.055,(sx*0.52*w+math.cos(a_k)*0.14,-0.1+math.sin(a_k)*0.14,0.3), CRST, scale=(0.6,0.6,0.5)))
    g["TeamColor"].append(torus_obj(0.14,0.06,(0,0,0.98), c["TEAM"], scale=(1,1,0.76)))

def apex_berserker_titan():
    with v12:
        spec = dict(name="abTitan", skin=(217,160,119), top=(217,160,119), pants=(90,72,54),
                    sleeve=(217,160,119), shoes=(74,60,44), eyes=(74,242,161),
                    sharp=0.4, brows=20, mouth="grin", extras=apex_berserker_extras, width=1.14)
        groups, rig = build_v12(spec)
    return groups, rig

# ----------------------------------------------------------------
def void_limit_sorcerer_extras(g, c):
    """AST-030: 4.0H slanke tovenaar, sneeuwwit haar omhoog, brede blinddoek, donkere marineblauwe jas met hoge kraag."""
    w = c["w"]
    HAIR  = mat("vlHair",  (245, 247, 255))
    BLIND = mat("vlBlind", (16, 16, 20))
    UNI   = mat("vlUni",   (23, 25, 34))
    CYAN  = mat("vlCyan",  (83, 210, 255))
    B = g["Body"]
    # sneeuwwit haar in hoge spitse lokken omhoog
    B.append(hair_cap(HAIR, front_z=HEAD_Z+0.1, back_z=HEAD_Z-0.3, r=HEAD_R*1.06))
    for i in range(3):
        ox = (i-1)*0.2
        B += spike((ox,-0.04,HEAD_Z+0.28),(ox*1.1,0.1,HEAD_Z+0.78),0.14, HAIR)
    # brede matte zwarte blinddoek
    B.append(box((0.78,0.025,0.2),(0.0,-HEAD_R*0.9,HEAD_Z+0.06), BLIND, bevel=0.02))
    # slanke elegante kaak (ingebakken in skin)
    # donkere marineblauwe jas, extreem hoge staande kraag
    B.append(blob(0.32,(0,0.02,0.6), UNI, scale=(1.04*w,0.9,1.4)))
    B.append(blob(0.26,(0,-0.08,0.96), UNI, scale=(1.04*w,0.42,0.52)))  # hoge kraag
    # asymmetrische glimlach (geen tanden)
    B.append(blob(0.025,(0.07,-HEAD_R*0.96,HEAD_Z-0.12), mat("smirk",(20,16,24)), scale=(1.6,0.4,0.6)))
    g["TeamColor"].append(sash(c, z=0.58, r=0.3, w=w, thick=0.06))

def void_limit_sorcerer():
    with v12:
        spec = dict(name="vlSorc", skin=(205,175,148), top=(23,25,34), pants=(23,25,34),
                    sleeve=(23,25,34), shoes=(16,16,20), eyes=(83,210,255),
                    sharp=0.3, brows=0, mouth="none", extras=void_limit_sorcerer_extras, width=0.95)
        groups, rig = build_v12(spec)
    return groups, rig

# ----------------------------------------------------------------
def calamity_king_extras(g, c):
    """AST-031: 3.8H gespierde brede schouders, roze spikhaar, symmetrische stamtekeningen, losse witte kimono."""
    w = c["w"]
    HAIR  = mat("ckHair",  (242, 155, 178))
    MARK  = mat("ckMark",  (16, 16, 20))
    KIM   = mat("ckKim",   (248, 248, 244))
    COLL  = mat("ckColl",  (16, 16, 20))
    SASH  = mat("ckSash",  (16, 16, 20))
    B = g["Body"]
    # roze spikhaar achterover gekamd, donkere zijkanten
    B.append(hair_cap(HAIR, front_z=HEAD_Z+0.1, back_z=HEAD_Z-0.26, r=HEAD_R*1.08))
    for sx in (-1,1):
        for i in range(3):
            B += spike((sx*(0.1+i*0.1),0.08,HEAD_Z+(0.14+i*0.08)),(sx*(0.2+i*0.14),0.26,HEAD_Z+(0.44+i*0.1)),0.1, HAIR)
    # stamtekeningen: gebogen zwarte strepen op gezicht
    for ox,oy,oz,rx,rz in ((0.0,-0.35,HEAD_Z+0.14,0,0),(0.16,-0.34,HEAD_Z+0.06,0,0.2),(-0.16,-0.34,HEAD_Z+0.06,0,-0.2)):
        B.append(box((0.028,0.014,0.14),(ox,oy,oz), MARK, rot=(rx,0,rz), bevel=0.005))
    # witte kimono met zwarte kraag
    B.append(blob(0.34,(0,0.02,0.6), KIM, scale=(1.1*w,0.88,1.3)))
    B.append(blob(0.24,(0,-0.1,0.92), KIM, scale=(1.08*w,0.4,0.48)))
    B.append(box((0.06,0.025,0.5),(0.0,-0.22,0.78), COLL, bevel=0.01))  # zwarte kraag rand
    # zwarte sash
    g["TeamColor"].append(sash(c, z=0.56, r=0.32, w=w, thick=0.07))
    # stamtekeningen op polsen
    for grp, sx in (("ArmR",-1),("ArmL",1)):
        g[grp].append(box((0.1,0.015,0.04),(sx*0.46*w,-0.06,0.3), MARK, bevel=0.01))

def calamity_king():
    with v12:
        spec = dict(name="ckKing", skin=(212,185,158), top=(248,248,244), pants=(22,24,30),
                    sleeve=(248,248,244), shoes=(22,24,30), eyes=(220,52,56),
                    sharp=0.9, brows=24, mouth="grin", extras=calamity_king_extras, width=1.08)
        groups, rig = build_v12(spec)
    return groups, rig

# ----------------------------------------------------------------
def tri_blade_samurai_extras(g, c):
    """AST-032: 3.8H brede zwaardvechter, mosgroen haar in botte puntige plukken, wit shirt, groen sash, 3 zwaarden."""
    w = c["w"]
    HAIR  = mat("tbHair",  (87, 139, 67))
    BAND  = mat("tbBand",  (22, 24, 30))
    SHIRT = mat("tbShirt", (238, 237, 230))
    GSASH = mat("tbGSash", (57, 112, 75))
    STEEL = mat("tbSteel", (195, 205, 215))
    GUARD = mat("tbGuard", (221, 179, 78))
    GOLD  = mat("tbGold",  (221, 179, 78))
    B = g["Body"]
    # mosgroen haar, korte oneven botte puntige plukken
    B.append(hair_cap(HAIR, front_z=HEAD_Z+0.09, back_z=HEAD_Z-0.22, r=HEAD_R*1.06))
    for i in range(5):
        ox = (i-2)*0.16
        B += spike((ox,-0.04,HEAD_Z+0.2),(ox+0.04,0.1,HEAD_Z+0.46+abs(i-2)*0.04),0.11, HAIR)
    # donkere gebonden hoofdband
    B.append(blob(HEAD_R*1.1,(0,0.02,HEAD_Z+0.24), BAND, scale=(1,0.28,0.2)))
    for sx in (-1,1):
        B += spike((sx*HEAD_R*0.9,-0.04,HEAD_Z+0.24),(sx*HEAD_R*1.4,0.08,HEAD_Z+0.2),0.08, BAND)
    # wit kort-mouwloos open shirt
    B.append(blob(0.3,(0,0.02,0.72), SHIRT, scale=(1.06*w,0.84,0.86)))
    # brede geribbelde groene sash
    g["TeamColor"].append(sash(c, z=0.56, r=0.32, w=w, thick=0.09))
    # drie gouden oorbellen op linkeroor
    for k in range(3):
        B.append(torus_obj(0.028,0.012,(HEAD_R*0.92-k*0.02,0.04,HEAD_Z-0.04-k*0.06), GOLD, rot=(0,math.pi/2,0)))
    # twee zwaarden in handen + één derde bij de mond (props)
    for grp, h in (("ArmR",hand_r(w)),("ArmL",hand_l(w))):
        g[grp].append(box((0.028,0.052,0.9),(h[0],h[1]-0.04,h[2]+0.5), STEEL, bevel=0.01))
        g[grp].append(cylr(0.052,(h[0],h[1]-0.04,h[2]+0.08),(h[0],h[1]-0.04,h[2]+0.12), GUARD, verts=14, bevel=0))
    # derde zwaard bij de mond (nonfunctioneel prop)
    B.append(box((0.025,0.044,0.6),(0.0,-HEAD_R*0.95,HEAD_Z-0.08), STEEL, rot=(0.3,0,0.1), bevel=0.01))

def tri_blade_samurai():
    with v12:
        spec = dict(name="tbSamu", skin=(212,185,158), top=(238,237,230), pants=(37,40,48),
                    sleeve=(238,237,230), shoes=(24,26,32), eyes=(90,120,100),
                    sharp=0.8, brows=18, mouth="none", extras=tri_blade_samurai_extras, width=1.06)
        groups, rig = build_v12(spec)
    return groups, rig

# ---------------------------------------------------------------- Registry

BUILDERS = {
    "Clippini":       bamboo_demoness,
    "Buzzini":        onyx_ravens,
    "Pentolino":      ember_drake,
    "Cannoncino":     caravel_mortar,
    "Forkaroni":      kunai_storm,
    "Ventolone":      tide_sun_swordsman,
    "Staplerone":     emerald_dojo_gate,
    "Cucumbo":        hollow_reaper,
    "ZappaZappa":     arc_lightning,
    "Fiammo":         nitro_grenadier,
    "Ditalini":       azure_jelly_swarm,
    "Valigio":        shadow_log_decoy,
    "Bulloni":        skyline_ranger_squad,
    "Stirella":       jade_wish_serpent,
    "Donutino":       sawblade_fiend,
    "StregaPasta":    dusk_warden,
    "Mortadellona":   thunderclap_ronin,
    "Missilasagna":   titan_rubber_fist,
    "Granita":        glacier_sovereign,
    "Mozzaloon":      lionheart_sky_galleon,
    "ArmadioArmato":  apex_berserker_titan,
    "MaestroTempo":   void_limit_sorcerer,
    "Telescopino":    calamity_king,
    "SirCarrello":    tri_blade_samurai,
}

ARENAS = {
    "arena1": ["Clippini","Buzzini","Pentolino","Cannoncino"],
    "arena2": ["Forkaroni","Ventolone","Staplerone","Cucumbo"],
    "arena3": ["ZappaZappa","Fiammo","Ditalini","Valigio"],
    "arena4": ["Bulloni","Stirella","Donutino","StregaPasta"],
    "arena5": ["Mortadellona","Missilasagna","Granita","Mozzaloon"],
    "arena6": ["ArmadioArmato","MaestroTempo","Telescopino","SirCarrello"],
}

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
    for c in cards:
        build(c)
