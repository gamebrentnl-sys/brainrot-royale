"""Aura Royale v12 helden – Chunky Mobile-Arena stijl, precies volgens v12-document.

Run:  /tmp/bv/bin/python heroes_v12.py <CardId|all> [outdir]
"""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import bpy, bmesh
from mathutils import Vector
from common import *
from chibi import build_chibi, blob, capsule, spike, to_world, HEAD_Z, HEAD_R, surf_y
import chibi as _chibi
from heroes import hair_cap, bangs, face_locks, torus_obj, star, sash, hand_r, hand_l
from pipeline import build_model

# ---------------------------------------------------------------------- v12 stretch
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

# ---------------------------------------------------------------------- helpers
def tri_lock(base, tip, r, col, sideways=0.0):
    """Driehoekige haarlok: breed aan de basis, puntig naar de tip, licht gebogen."""
    b, t = Vector(base), Vector(tip)
    bnd = Vector((sideways, 0.1, -0.05)) * (t - b).length
    return spike(b, t, r, col, bend=bnd)

def headband(B, col, z=HEAD_Z + 0.26, w=HEAD_R * 1.1):
    """Stoffen hoofdband over het voorhoofd."""
    B.append(blob(w, (0, 0.03, z), col, scale=(1, 0.3, 0.22)))
    for sx in (-1, 1):
        B += spike((sx * w * 0.9, 0.0, z + 0.04), (sx * w * 1.3, 0.1, z), 0.09, col)

def plate(B, col, loc, size=(0.26, 0.04, 0.18), bevel=0.03):
    o = cube(size, (0, 0, 0)); o.location = loc; to_world(o)
    B.append(finish(o, col, bevel=bevel, segs=2))

def straw_hat(B, straw_col, band_col, z=HEAD_Z + 0.46):
    """Strohoed: brede ronde rand + bollende kroon."""
    B.append(blob(0.5, (0, 0.03, z - 0.06), straw_col, scale=(1, 1, 0.26)))   # rand
    B.append(blob(0.28, (0, 0.02, z + 0.06), straw_col, scale=(0.9, 0.9, 0.52)))  # kroon
    B.append(torus_obj(0.15, 0.04, (0, 0.02, z - 0.04), band_col, rot=(math.pi/2, 0, 0)))  # band

def sandal_straps(grp, col, pos):
    grp.append(blob(0.015, (pos[0], pos[1] - 0.08, pos[2] + 0.04), col, scale=(1.6, 0.4, 0.3)))
    grp.append(blob(0.015, (pos[0], pos[1] - 0.1, pos[2] + 0.01), col, scale=(2.0, 0.3, 0.3)))

# ---------------------------------------------------------------------- AST-001 Solar Striker (Kairo)
def solar_striker(g, c):
    """Jet-black asymmetrische driehoekige haarlokken, oranje gi, navy ondershirt, geknoopte sash."""
    w = c["w"]
    HAIR = mat("hairBlack", (16, 13, 20)); ORANGE = mat("orange", (245, 138, 25))
    NAVY = mat("navy", (23, 44, 97)); WRAP = mat("wrap", (246, 240, 228)); GOLD = mat("gold", (255, 212, 71))
    B = g["Body"]
    # haarkapje
    B.append(hair_cap(HAIR, front_z=HEAD_Z + 0.1, back_z=HEAD_Z - 0.3, r=HEAD_R * 1.06))
    # asymmetrische driehoekige lokken die zijwaarts en omhoog uitstralen
    lock_cfg = [
        ((0.04, -0.08, HEAD_Z + 0.26), (0.08, 0.14, HEAD_Z + 0.78), 0.21, 0.0),
        ((-0.22, -0.04, HEAD_Z + 0.22), (-0.52, 0.2, HEAD_Z + 0.72), 0.19, -0.08),
        ((0.22, -0.04, HEAD_Z + 0.22), (0.52, 0.2, HEAD_Z + 0.72), 0.19, 0.08),
        ((-0.14, 0.2, HEAD_Z + 0.18), (-0.28, 0.6, HEAD_Z + 0.46), 0.16, -0.04),
        ((0.14, 0.2, HEAD_Z + 0.18), (0.28, 0.6, HEAD_Z + 0.46), 0.16, 0.04),
        ((-0.36, 0.06, HEAD_Z + 0.06), (-0.7, 0.28, HEAD_Z + 0.22), 0.13, 0.0),
        ((0.36, 0.06, HEAD_Z + 0.06), (0.7, 0.28, HEAD_Z + 0.22), 0.13, 0.0),
    ]
    for base, tip, r, side in lock_cfg:
        B += tri_lock(base, tip, r, HAIR, sideways=side)
    # korte puntlokjes op het voorhoofd (overlapping shorter pointed forehead locks)
    B += bangs(HAIR, n=5, length=0.22, spread=0.24, r=0.12)
    # oranje gi V-kraag over navy ondershirt
    for sx in (-1, 1):
        B.append(blob(0.1, (sx * 0.13, -0.27, 0.86), NAVY, scale=(0.6, 0.35, 1.2)))  # navy revers
    # polsbanden (thick cloth wristbands)
    for grp, pos in (("ArmR", hand_r(w)), ("ArmL", hand_l(w))):
        g[grp].append(blob(0.115, pos, WRAP, scale=(1.1, 0.95, 0.9)))
        g[grp].append(torus_obj(0.09, 0.03, (pos[0]*0.98, pos[1]+0.01, pos[2]+0.11), WRAP))
    # sash met twee losse uiteinden
    g["TeamColor"].append(sash(c, z=0.56, r=0.31, w=w, thick=0.052))
    B += spike((0.0, -0.26, 0.56), (0.14, -0.3, 0.3), 0.055, c["TEAM"])  # sash-uiteinde R
    B += spike((0.0, -0.26, 0.56), (-0.14, -0.3, 0.3), 0.055, c["TEAM"])  # sash-uiteinde L

# ---------------------------------------------------------------------- AST-002 Kitsune Clones
def kitsune_clones(g, c):
    """3x compact ninja: gouden haar in driehoekige tuften, blauw oog, 3 wang-strepen, hoofdband + plaat, oranje jas."""
    w = c["w"]
    GOLD = mat("ninGold", (244, 197, 66)); BLU = mat("ninBlue", (54, 155, 234))
    ORG = mat("ninOrg", (240, 120, 32)); DRK = mat("ninDark", (32, 35, 42)); CREAM = mat("cream", (242, 238, 220))
    SILVER = mat("silver", (192, 196, 200)); STRIPE = mat("stripe", (40, 36, 56))
    B = g["Body"]
    B.append(hair_cap(GOLD, front_z=HEAD_Z + 0.08, r=HEAD_R * 1.05))
    # Outward-pointing triangular tufts
    for base, tip, r in [
        ((0, -0.06, HEAD_Z + 0.26), (0.04, 0.06, HEAD_Z + 0.52), 0.16),
        ((-0.18, 0.0, HEAD_Z + 0.2), (-0.3, 0.14, HEAD_Z + 0.44), 0.13),
        ((0.18, 0.0, HEAD_Z + 0.2), (0.3, 0.14, HEAD_Z + 0.44), 0.13),
    ]:
        B += tri_lock(base, tip, r, GOLD)
    # hoofdband donker (mostly exposed forehead)
    headband(B, DRK, z=HEAD_Z + 0.22)
    # rechthoekige metalen plaat met witte ster
    plate(B, SILVER, (0.0, -HEAD_R * 1.14, HEAD_Z + 0.26), size=(0.22, 0.03, 0.14))
    B.append(star(0.055, 0.025, (0, -HEAD_R * 1.17, HEAD_Z + 0.26), mat("wStar", (245, 245, 248)), rot=(math.pi/2, 0, 0)))
    # twee doektaarten achter hoofd
    for sx in (-1, 1):
        B += spike((sx * 0.1, 0.22, HEAD_Z + 0.1), (sx * 0.12, 0.62, HEAD_Z - 0.2), 0.07, DRK)
    # drie wang-strepen per zij (dark cheek markings)
    for sx in (-1, 1):
        for dz in (0.06, 0.0, -0.06):
            x = sx * 0.21; z = HEAD_Z - 0.1 + dz
            y = surf_y(x, z, lift=0.015)
            B.append(blob(0.025, (x, y, z), STRIPE, scale=(0.5, 0.25, 1.4)))
    # hoge cream-gevoerde kraag + oranje jas
    B.append(blob(0.14, (0, 0.02, 1.08), CREAM, scale=(1*w, 0.8, 0.5)))  # kraag
    for sx in (-1, 1):  # zwarte schouder/mouwpanelen
        B.append(blob(0.1, (sx*0.28, 0.0, 0.84), DRK, scale=(0.72, 0.75, 0.62)))
    g["TeamColor"].append(blob(0.045, (0, -0.26, 0.56), c["TEAM"], scale=(0.8, 0.4, 0.5)))
    # kleine gesloten dijzak
    B.append(blob(0.06, (-0.18*w, -0.15, 0.6), DRK, scale=(0.9, 0.8, 1.0)))
    # vuisten
    for grp, pos in (("ArmR", hand_r(w)), ("ArmL", hand_l(w))):
        g[grp].append(blob(0.11, pos, DRK, scale=(1.05, 0.9, 0.85)))

# ---------------------------------------------------------------------- AST-003 Rubber Buccaneer
def rubber_buccaneer(g, c):
    """Strohoed, nonchalant, bloter borst met X-litteken, gele sash, rubber-rekbare vuisten."""
    w = c["w"]
    STRAW = mat("straw", (242, 206, 91)); RED = mat("vest", (217, 56, 58)); DENIM = mat("denim", (43, 91, 158))
    SASH = mat("sash", (244, 197, 66)); SKIN = mat("tan", (200, 148, 100)); HAIR = mat("hair", (18, 19, 24))
    GOLD = mat("btn", (218, 180, 80)); SAND = mat("sandal", (160, 128, 90))
    B = g["Body"]
    B.append(hair_cap(HAIR, front_z=HEAD_Z + 0.08, back_z=HEAD_Z - 0.32))
    B += bangs(HAIR, n=5, length=0.26, spread=0.3, r=0.12)  # thick choppy bangs
    B += face_locks(HAIR, length=0.38)
    # strohoed
    straw_hat(B, STRAW, RED, z=HEAD_Z + 0.46)
    # klein gebogen litteken linker wang (curved scar beneath left eye)
    x_scar = 0.18; z_scar = HEAD_Z - 0.17; y_scar = surf_y(x_scar, z_scar, lift=0.012)
    B.append(blob(0.03, (x_scar, y_scar, z_scar), mat("scarTan", (220, 160, 100)), scale=(0.5, 0.25, 1.4)))
    # borst X-litteken: twee diagonale reepjes
    for ang in (math.radians(35), math.radians(-35)):
        o = cube((0.04, 0.025, 0.14), (0, 0, 0)); o.rotation_euler = (0, 0, ang)
        o.location = (0.0, -0.3, 0.84); to_world(o); B.append(finish(o, mat("scar", (186, 110, 80)), bevel=0.01))
    # vest-knopen
    for z in (0.84, 0.74):
        for sx in (-1, 1):
            B.append(blob(0.025, (sx * 0.1, -0.31, z), GOLD, scale=(1, 0.5, 1)))
    g["TeamColor"].append(sash(c, z=0.56, r=0.31, w=w, thick=0.05))
    # sandalen (simple brown)
    for grp, shpos in (("LegR", (-0.14*w, -0.08, 0.07)), ("LegL", (0.14*w, -0.08, 0.07))):
        g[grp].append(blob(0.14, shpos, SAND, scale=(0.9, 1.4, 0.65)))
    # rubber-uitgerekte handen: grote ronde vlezige vuisten
    for grp, pos in (("ArmR", hand_r(w)), ("ArmL", hand_l(w))):
        g[grp].append(blob(0.14, pos, SKIN, scale=(1.1, 0.95, 1.0)))
        # oversized knokkelrichels
        g[grp].append(blob(0.1, (pos[0], pos[1]-0.03, pos[2]+0.06), SKIN, scale=(1.0, 0.6, 0.6)))

# ---------------------------------------------------------------------- AST-004 Astral Brawler
def astral_brawler(g, c):
    """Korte visor-pet met hoge kraag, gouden ketting, losse jas, spectraalvuisten."""
    w = c["w"]
    BLK = mat("coat", (23, 24, 29)); GOLD = mat("chain", (212, 166, 74)); TEAL = mat("teal", (57, 142, 131))
    PURP = mat("spirit", (134, 88, 216)); HAIR = mat("hBlack", (22, 23, 28))
    B = g["Body"]
    B.append(hair_cap(HAIR, front_z=HEAD_Z + 0.06, back_z=HEAD_Z - 0.32, r=HEAD_R * 1.04))
    # korte onregelmatige achterlijn van het haar (jagged rear)
    for x, z in ((-0.26, HEAD_Z - 0.3), (0.26, HEAD_Z - 0.3), (0, HEAD_Z - 0.42), (-0.14, HEAD_Z - 0.46)):
        B += spike((x, 0.26, z+0.1), (x*1.1, 0.46, z), 0.1, HAIR)
    # student-pet: platte cap met korte klep
    B.append(blob(HEAD_R * 1.1, (0, 0.02, HEAD_Z + 0.38), BLK, scale=(1, 1, 0.22)))
    B.append(blob(HEAD_R * 1.18, (0.0, -0.07, HEAD_Z + 0.28), BLK, scale=(1, 0.55, 0.12)))  # klep
    # gouden cap-embleem
    B.append(blob(0.065, (0, -HEAD_R*1.14, HEAD_Z + 0.38), GOLD, scale=(1, 0.3, 1)))
    # gouden ketting
    B.append(torus_obj(0.11, 0.028, (0, 0, 1.03), GOLD, rot=(math.pi/2, 0, 0)))
    # hoge opstaande kraag
    B.append(blob(0.15, (0, 0.02, 1.1), BLK, scale=(1*w, 0.8, 0.62)))
    # losse jas-revers (open front)
    for sx in (-1, 1):
        B.append(blob(0.12, (sx*0.18, -0.24, 0.84), BLK, scale=(0.6, 0.35, 1.2)))
    g["TeamColor"].append(blob(0.04, (0, -0.14, 1.07), c["TEAM"], scale=(1, 0.5, 0.5)))
    # spectraal vuistset: paarse overlay vuisten (detachable translucent layer)
    for grp, pos in (("ArmR", hand_r(w)), ("ArmL", hand_l(w))):
        g[grp].append(blob(0.14, pos, PURP, scale=(1.15, 1.0, 0.95)))
        # spiervorm overlay
        g[grp].append(blob(0.09, (pos[0], pos[1]+0.0, pos[2]+0.1), PURP, scale=(1, 0.9, 0.8)))

# ---------------------------------------------------------------------- AST-005 Emerald Volt Hero
def emerald_volt(g, c):
    """Groene hero met bolvormige krul-clusters, rode laarzen, bliksem-accessoires, 4 sproeten."""
    w = c["w"]
    GRN = mat("suit", (40, 102, 75)); DKGRN = mat("hair", (21, 36, 29))
    RED = mat("boots", (201, 50, 50)); WHT = mat("glove", (244, 246, 248)); BOLT = mat("bolt", (74, 242, 161))
    NECK = mat("neck", (60, 70, 65))
    B = g["Body"]
    # dikke krul-clusters (overlapping chunky curl clusters, leaf-shaped pointed ends)
    B.append(hair_cap(DKGRN, front_z=HEAD_Z + 0.12, r=HEAD_R * 1.14))
    for base, tip, r in [
        ((0.0, -0.06, HEAD_Z+0.28), (0.08, 0.14, HEAD_Z+0.68), 0.21),
        ((-0.2, -0.02, HEAD_Z+0.24), (-0.36, 0.2, HEAD_Z+0.62), 0.18),
        ((0.2, -0.02, HEAD_Z+0.24), (0.36, 0.2, HEAD_Z+0.62), 0.18),
        ((-0.14, 0.22, HEAD_Z+0.1), (-0.24, 0.56, HEAD_Z+0.32), 0.15),
        ((0.14, 0.22, HEAD_Z+0.1), (0.24, 0.56, HEAD_Z+0.32), 0.15),
        ((-0.08, 0.3, HEAD_Z-0.02), (-0.16, 0.6, HEAD_Z+0.1), 0.13),
    ]:
        b, t = Vector(base), Vector(tip)
        B += spike(b, t, r, DKGRN, bend=Vector((0, 0.09, -0.04)) * (t-b).length)
    B += bangs(DKGRN, n=5, length=0.2, spread=0.22, r=0.09)
    # 4 sproeten (four symmetrical cheek freckles)
    for sx in (-1, 1):
        for dz in (0.04, -0.04):
            x = sx*0.19; z = HEAD_Z - 0.14 + dz; y = surf_y(x, z, lift=0.012)
            B.append(blob(0.018, (x, y, z), mat("freckle", (170, 110, 80)), scale=(1, 0.4, 1)))
    # metalen nekhalsband
    B.append(torus_obj(0.14, 0.03, (0, 0.0, 1.02), NECK, rot=(math.pi/2, 0, 0)))
    g["TeamColor"].append(blob(0.04, (0, -0.14, 0.72), c["TEAM"], scale=(0.8, 0.4, 0.5)))
    # witte handschoenen
    for grp, pos in (("ArmR", hand_r(w)), ("ArmL", hand_l(w))):
        g[grp].append(blob(0.115, pos, WHT, scale=(1.1, 0.9, 0.85)))

# ---------------------------------------------------------------------- AST-006 Nimbus Cub
def nimbus_cub(g, c):
    """Klein aapjeskind op goudkleurige wolk, rode staf, zwarte haarspikes, oranje tuniek."""
    w = c["w"]
    ORG = mat("tunic", (241, 140, 36)); HAIR = mat("hair", (20, 20, 24))
    GOLD = mat("cloud", (245, 200, 61)); RED = mat("staff", (186, 52, 51))
    B = g["Body"]
    B.append(hair_cap(HAIR, front_z=HEAD_Z+0.08, r=HEAD_R*1.04))
    for base, tip, r in [
        ((0, -0.08, HEAD_Z+0.18), (0.02, 0.0, HEAD_Z+0.52), 0.16),
        ((-0.14, 0.02, HEAD_Z+0.14), (-0.26, 0.2, HEAD_Z+0.4), 0.13),
        ((0.14, 0.02, HEAD_Z+0.14), (0.26, 0.2, HEAD_Z+0.4), 0.13),
    ]:
        b, t = Vector(base), Vector(tip)
        B += spike(b, t, r, HAIR, bend=Vector((0, 0.06, -0.02))*(t-b).length)
    # aapjesstaart
    B += spike((0, 0.26, 0.6), (0.1, 0.72, 0.9), 0.1, HAIR, bend=(0.08, 0.1, 0.1))
    B += spike((0.1, 0.72, 0.9), (0.18, 0.86, 0.72), 0.08, HAIR, bend=(0.06, 0.04, -0.06))
    # rode staf diagonaal op rug (cylindrical fantasy staff placed diagonally)
    shaft = tube([(0.3, 0.14, 0.42), (-0.3, 0.26, 1.2)], [0.045, 0.045], RED, res=10, bres=4)
    B.append(shaft)
    B.append(blob(0.07, (0.3, 0.13, 0.42), RED, scale=(1, 1, 1.1)))
    B.append(blob(0.07, (-0.3, 0.26, 1.2), RED, scale=(1, 1, 1.1)))
    g["TeamColor"].append(sash(c, z=0.6, r=0.27, w=w, thick=0.045))
    # goudkleurige wolk-rijplatform (broad flattened cushion of large smooth lobes)
    B.append(blob(0.46, (0, 0.04, 0.0), GOLD, scale=(1.6, 1.0, 0.45)))
    for sx in (-1, 1):
        B.append(blob(0.26, (sx*0.3, 0.06, 0.08), GOLD, scale=(1, 0.9, 0.55)))
    B.append(blob(0.2, (0, 0.06, 0.1), GOLD, scale=(1, 0.8, 0.6)))

# ---------------------------------------------------------------------- AST-007 Crimson Colossus
def crimson_colossus(g, c):
    """Kale reus, anatomische rode spierbanden, ivoren kaakplaten, stoom-schouderemitters."""
    w = c["w"]
    RED = mat("redMuscle", (169, 68, 67)); PINK = mat("pinkMuscle", (215, 125, 118))
    IVR = mat("ivory", (229, 212, 187)); SHD = mat("shadow", (84, 44, 50)); STEAM = mat("steam", (228, 226, 222))
    B = g["Body"]
    # kaal hoofd
    B.append(blob(HEAD_R*0.95, (0, 0, HEAD_Z), SHD, scale=(1.0, 0.95, 1.05)))
    # ivoren kaakplaten
    for sx in (-1, 1):
        B.append(blob(0.18, (sx*0.26, -0.26, HEAD_Z-0.14), IVR, scale=(1, 0.3, 0.72)))
    # witte rechthoekige tanden (small intense eyes sockets + rectangular white teeth)
    B.append(blob(0.1, (0, -0.36, HEAD_Z-0.2), IVR, scale=(1.4, 0.3, 0.45)))
    # spierbanden – interlocking red-pink muscle-like bands
    for z, rxy, rz in [(0.84, 0.32, 0.56), (0.62, 0.3, 0.52), (0.42, 0.26, 0.48)]:
        B.append(blob(1, (0, 0, z), RED, scale=(rxy*w, rxy*0.82, rz)))
        B.append(blob(1, (0, 0, z), PINK, scale=(rxy*0.75*w, rxy*0.6, rz*0.7)))
    # stoom-schouderemitters
    for sx in (-1, 1):
        B.append(blob(0.1, (sx*0.38*w, 0.04, 0.9), STEAM, scale=(1, 1, 1.2)))
        B += spike((sx*0.38*w, 0.04, 0.9), (sx*0.42*w, 0.1, 1.2), 0.08, STEAM)
    # ivoor-buikband als interne markering
    B.append(blob(0.26, (0, 0, 0.42), IVR, scale=(1.0*w, 0.7, 0.4)))

# ---------------------------------------------------------------------- AST-008 Nine-Tail Spirit Bomb
def nine_tail_spirit(g, c):
    """Bovennatuurlijk vossilhouet: langwerpige bek, smalle rode ogen, negen vlammende staarten."""
    CORE = mat("core", (255, 254, 120)); MID = mat("mid", (255, 118, 33)); OUT = mat("out", (186, 48, 39))
    WHT = mat("w", (255, 252, 240)); DRK = mat("d", (60, 20, 10)); DARK = mat("dark", (30, 20, 30))
    B = g["Body"]
    # brede ronde voskop
    B.append(blob(0.46, (0, 0, 0.5), MID, scale=(1.0, 1.05, 0.9)))
    # langwerpige bek (elongated angular muzzle)
    B.append(blob(0.28, (0, -0.3, 0.42), CORE, scale=(0.78, 1.1, 0.6)))
    B.append(blob(0.07, (0, -0.56, 0.42), DRK, scale=(1.3, 0.9, 0.9)))
    # smalle puntige oren
    for sx in (-1, 1):
        B += spike((sx*0.24, 0.04, 0.8), (sx*0.44, 0.12, 1.26), 0.17, OUT)
        B += spike((sx*0.22, 0.01, 0.82), (sx*0.4, 0.06, 1.12), 0.08, CORE)
    # grafisch oogmasker: smal crimson slit
    for sx in (-1, 1):
        B.append(blob(0.09, (sx*0.18, -0.34, 0.6), WHT, scale=(1.1, 0.4, 0.58)))
        B.append(blob(0.045, (sx*0.18, -0.38, 0.59), DRK, scale=(1.1, 0.4, 0.62)))
    # wangfluffs
    for sx in (-1, 1):
        B += spike((sx*0.4, -0.04, 0.4), (sx*0.68, 0.18, 0.3), 0.15, MID)
    # negen staarten in fan-arc (3 hoog + 3 midden + 3 laag)
    tail_cfg = [
        (0, 0.28, 0.6, 1.3, 0.3, OUT),   (-0.22, 0.24, 0.46, 0.95, 0.21, MID),  (0.22, 0.26, 0.68, 1.0, 0.21, MID),
        (-0.1, 0.32, 0.72, 0.72, 0.15, MID),(0.1, 0.3, 0.52, 0.68, 0.15, MID),  (0, 0.36, 0.56, 0.84, 0.17, OUT),
        (-0.16, 0.2, 0.36, 0.58, 0.11, MID),(0.16, 0.2, 0.36, 0.58, 0.11, MID),(0, 0.24, 0.42, 0.62, 0.12, MID),
    ]
    for x, y0, z0, L, r, col in tail_cfg:
        B += spike((x, y0, z0), (x*1.6, y0+L, z0+0.18), r, col)

# ---------------------------------------------------------------------- kaartenlijst
HEROES_V12 = {
    "Sokkolino": dict(
        name="solar", skin=(220, 170, 110), top=(245, 138, 25), pants=(23, 44, 97),
        sleeve=(245, 138, 25), shoes=(23, 44, 97), eyes=(60, 110, 200), brows=18,
        sharp=0.5, mouth="grin", extras=solar_striker, width=1.18,
    ),
    "MiniMuffini": dict(
        name="kitsune", skin=(220, 190, 160), top=(240, 120, 32), pants=(240, 120, 32),
        sleeve=(32, 35, 42), shoes=(50, 44, 36), eyes=(54, 155, 234), brows=14,
        sharp=0.4, mouth="none", extras=kitsune_clones, width=0.95,
    ),
    "PolpoPizzaiolo": dict(
        name="pirate", skin=(200, 148, 100), top=(43, 91, 158), pants=(43, 91, 158),
        sleeve=(43, 91, 158), shoes=(160, 128, 90), eyes=(150, 96, 60), mouth="grin",
        extras=rubber_buccaneer, width=1.3,
    ),
    "BoxerinoBroccolo": dict(
        name="astral", skin=(185, 148, 120), top=(23, 24, 29), pants=(23, 24, 29),
        sleeve=(23, 24, 29), shoes=(30, 30, 40), eyes=(57, 142, 131), brows=24,
        sharp=0.75, mouth="none", extras=astral_brawler, width=1.26,
    ),
    "LampadinaMagica": dict(
        name="volt", skin=(220, 190, 160), top=(40, 102, 75), pants=(40, 102, 75),
        sleeve=(40, 102, 75), shoes=(201, 50, 50), eyes=(74, 200, 140), mouth="smile",
        extras=emerald_volt, width=1.05,
    ),
    "MonopattinoMatto": dict(
        name="nimbus", skin=(220, 170, 100), top=(241, 140, 36), pants=(241, 140, 36),
        sleeve=(241, 140, 36), shoes=(60, 50, 40), eyes=(70, 150, 230), mouth="grin",
        extras=nimbus_cub, width=1.0, rig={},
    ),
    "LavatrinoGigante": dict(
        name="colossus", skin=(169, 68, 67), top=(169, 68, 67), pants=(84, 44, 50),
        sleeve=(169, 68, 67), shoes=(84, 44, 50), eyes=(229, 212, 187), brows=28,
        sharp=0.9, mouth="none", extras=crimson_colossus, width=1.42,
    ),
    "PolpettaCometa": dict(
        name="ninetail", skin=(255, 118, 33), top=(255, 118, 33), pants=(186, 48, 39),
        sleeve=(255, 118, 33), shoes=(60, 20, 10), eyes=(255, 254, 120), mouth="grin",
        extras=nine_tail_spirit, width=1.0, rig={},
    ),
}

# ---------------------------------------------------------------------- build
def build(card_id, out_dir=None):
    reset()
    spec = dict(HEROES_V12[card_id]); spec.setdefault("rig", None); rigextra = spec.pop("rig")
    if rigextra is not None: spec["rig"] = {}
    groups, rig = build_v12(spec)
    team = ("TeamColor",) if "TeamColor" in groups else ()
    out = out_dir or (sys.argv[2] if len(sys.argv) > 2 else "/tmp/models_out_v12")
    build_model(card_id, groups, rig, out, team_parts=team, dark=0.55, ao_distance=0.25)
    print(f"[OK] {card_id}")

if __name__ == "__main__":
    which = sys.argv[1] if len(sys.argv) > 1 else "Sokkolino"
    cards = list(HEROES_V12) if which == "all" else [which]
    for c in cards:
        build(c)
