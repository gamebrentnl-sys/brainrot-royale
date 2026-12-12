# Anime-versies van de kisten (na de overstap van brainrots naar anime-helden).
# Zelfde bestandsnamen als de oude kisten (out/chest_*.png) en dezelfde plaatjesmaat, zodat de atlasindeling gelijk blijft.
#   chest_snack  -> Bento Box: houten bentodoos in een blauwe furoshiki-doek met knoop
#   chest_fridge -> Shogun Chest: grote vermiljoen lakkist met gouden beslag en een bloem-embleem
#   chest_pizza  -> Spirit Chest: paarse lakkist met een strotouw (shimenawa) en een zwevende geestvlam
# Draai: python tools/ui_v3/render3d/icons_anime.py [naam ...]   (Blender als Python-pakket: pip install bpy)
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from icons import reset, mat, box, cyl, ball, prism, torus, stage, render, OUT
from PIL import Image

GOLD = (255, 205, 60)


def flower(loc, r, m, depth=0.08, rot=(math.pi / 2, 0, 0)):
    """Vijfbladige bloem (mon-embleem) als platte vorm."""
    pts = []
    for i in range(40):
        a = i / 40 * 2 * math.pi
        rr = r * (0.72 + 0.28 * abs(math.cos(a * 2.5)))
        pts.append((math.sin(a) * rr, math.cos(a) * rr))
    prism(pts, depth, loc, m, rot=rot, bevel=0.02, ol=0.025)


def bento():
    wood = mat((236, 190, 130), 0.55, coat=0.2)
    lid = mat((214, 150, 92), 0.5, coat=0.3)
    cloth = mat((86, 160, 255), 0.6)
    dark = mat((40, 90, 200), 0.65)
    dots = mat((240, 248, 255), 0.5)
    # twee lagen houten doos + deksel
    box((2.0, 1.4, 0.5), (0, 0, 0.27), wood, 0.1)
    box((2.0, 1.4, 0.5), (0, 0, 0.8), wood, 0.1)
    box((2.1, 1.5, 0.22), (0, 0, 1.14), lid, 0.1)
    # doek eromheen: twee banden die over de doos lopen
    box((0.7, 1.5, 1.3), (0, 0, 0.62), cloth, 0.12, ol=0.035)
    box((0.72, 1.54, 0.26), (0, 0, 1.18), cloth, 0.1, ol=0.03)
    # knoop met twee oren bovenop
    ball(0.26, (0, -0.05, 1.42), dark, (1.1, 1, 0.8))
    for s in (-1, 1):
        ball(0.34, (s * 0.42, -0.05, 1.56), cloth, (1.2, 0.5, 0.75), ol=0.03)
        o = bpy.context.active_object
        o.rotation_euler = (0, s * -0.55, 0)
    # witte stipjes op de doek (furoshiki-patroon)
    for x, z in ((-0.18, 0.35), (0.16, 0.6), (-0.12, 0.9), (0.2, 0.2)):
        ball(0.07, (x, -0.76, z), dots, (1, 0.35, 1), ol=0)
    # lijntje tussen de lagen
    box((2.04, 1.44, 0.05), (0, 0, 0.53), mat((170, 110, 60), 0.6), 0.02, ol=0.02)


def shogun():
    lac = mat((236, 70, 46), 0.35, coat=0.6)
    dark = mat((70, 18, 20), 0.45, coat=0.4)
    gold = mat(GOLD, 0.3, 0.45)
    # hoge lakkist (zoals een tansu) met overstekend deksel
    box((1.7, 1.25, 1.9), (0, 0, 1.0), lac, 0.14)
    box((1.86, 1.4, 0.42), (0, 0, 2.12), lac, 0.16)
    box((1.88, 1.42, 0.09), (0, 0, 1.92), dark, 0.03, ol=0.02)
    box((1.74, 1.29, 0.08), (0, 0, 0.98), dark, 0.03, ol=0.02)
    # gouden hoekbeslag
    for sx in (-1, 1):
        for z in (0.2, 1.75, 2.18):
            box((0.36, 1.33 if z < 2 else 1.46, 0.34), (sx * (0.74 if z < 2 else 0.82), 0, z), gold, 0.06, ol=0.03)
    for sx in (-1, 1):
        torus(0.2, 0.05, (sx * 0.9, 0, 1.4), dark, rot=(0, math.pi / 2, 0), arc=True)
    # embleem voorop
    cyl(0.4, 0.08, (0, -0.66, 1.45), gold, rot=(math.pi / 2, 0, 0), bevel=0.03, ol=0.03)
    flower((0, -0.72, 1.45), 0.28, mat((255, 120, 150), 0.4, coat=0.4))
    cyl(0.08, 0.06, (0, -0.77, 1.45), mat(GOLD, 0.3, 0.4), rot=(math.pi / 2, 0, 0), bevel=0.01, ol=0.015)
    box((0.32, 0.14, 0.3), (0, -0.7, 0.55), gold, 0.05, ol=0.03)


def spirit():
    lac = mat((150, 80, 240), 0.35, coat=0.6)
    dark = mat((60, 22, 120), 0.45, coat=0.4)
    gold = mat(GOLD, 0.3, 0.45)
    rope = mat((236, 214, 150), 0.8)
    paper = mat((255, 255, 255), 0.6)
    box((2.0, 1.3, 0.9), (0, 0, 0.47), lac, 0.12)
    box((2.1, 1.4, 0.4), (0, 0, 1.1), lac, 0.14)
    box((2.12, 1.42, 0.08), (0, 0, 0.9), dark, 0.03, ol=0.02)
    for sx in (-1, 1):
        box((0.2, 1.44, 1.0), (sx * 0.72, 0, 0.5), gold, 0.05, ol=0.03)
    # strotouw (shimenawa) met papieren zigzagjes (shide)
    cyl(0.1, 2.16, (0, -0.68, 0.7), rope, rot=(0, math.pi / 2, 0), bevel=0, ol=0.03)
    for x in (-0.45, 0.45):
        prism([(-0.1, 0), (0.1, 0), (0.1, -0.14), (-0.02, -0.14), (-0.02, -0.3), (0.12, -0.3), (0.12, -0.44), (-0.1, -0.44)],
              0.04, (x, -0.8, 0.6), paper, rot=(-math.pi / 2, 0, 0), bevel=0.01, ol=0.02)
    # zwevende geestvlam boven het deksel
    glow = mat((196, 96, 255), 0.25, emit=0.9)
    ball(0.38, (0, 0, 1.78), glow, (1, 1, 1.05), ol=0.03)
    bpy.ops.mesh.primitive_cone_add(vertices=32, radius1=0.3, radius2=0.0, depth=0.7)
    from icons import finalize, xf, active
    finalize(xf(active(), (0.06, 0, 2.18), (0, 0.22, 0)), glow, ol=0.03)
    ball(0.16, (-0.05, -0.28, 1.74), mat((255, 225, 255), 0.2, emit=1.2), (1, 0.45, 1.1), ol=0)


def katana(rot):
    """Katana: smal, licht gebogen lemmet (prisma), ronde gouden tsuba, gewikkeld rood gevest."""
    steel = mat((232, 238, 252), 0.18, 0.65)
    # lemmet als platte vorm met een lichte kromming en schuine punt
    pts = []
    n = 10
    for i in range(n + 1):
        t = i / n; z = 0.35 + t * 1.75; bend = 0.12 * t * t
        pts.append((-0.11 + bend, z))
    pts.append((0.16 + 0.12, 2.22))
    for i in range(n, -1, -1):
        t = i / n; z = 0.35 + t * 1.75; bend = 0.12 * t * t
        pts.append((0.11 + bend, z))
    parts = [prism(pts, 0.07, (0, 0, 0), steel, bevel=0.02, ol=0.03)]
    parts.append(cyl(0.3, 0.08, (0, 0, 0.3), mat(GOLD, 0.3, 0.45), bevel=0.02, ol=0.03))
    parts.append(cyl(0.1, 0.62, (0, 0, -0.05), mat((214, 40, 52), 0.55), ol=0.03))
    for z in (-0.25, -0.05, 0.15):
        parts.append(box((0.24, 0.24, 0.05), (0, 0, z), mat((40, 18, 24), 0.6), 0.02, rot=(0, 0, math.pi / 4), ol=0.015))
    parts.append(cyl(0.12, 0.08, (0, 0, -0.38), mat(GOLD, 0.3, 0.45), bevel=0.02, ol=0.025))
    piv = bpy.data.objects.new('piv', None); bpy.context.scene.collection.objects.link(piv)
    for p in parts: p.parent = piv
    for p in parts: p.location.z -= 1.0
    piv.location = (0, 0.12 if rot > 0 else 0, 1.0); piv.rotation_euler = (0, rot, 0)


def nav_katanas():
    katana(0.75); katana(-0.75)


ITEMS = {
    'nav_battle': (nav_katanas, (0, 0, 1.0)),
    'chest_snack': (bento, (0, 0, 0.75)),
    'chest_fridge': (shogun, (0, 0, 1.15)),
    'chest_pizza': (spirit, (0, 0, 1.0)),
}


VIEW = {'nav_battle': (6, 0)}


def fit_to(name, size):
    """Zet het nieuwe plaatje in een doek met de oude maat (zelfde verhouding = zelfde atlasindeling)."""
    path = os.path.join(OUT, name + '.png')
    im = Image.open(path).convert('RGBA')
    W, H = size
    k = min(W / im.width, H / im.height)
    im = im.resize((max(1, round(im.width * k)), max(1, round(im.height * k))), Image.LANCZOS)
    canvas = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    canvas.paste(im, ((W - im.width) // 2, H - im.height), im)
    canvas.save(path)


if __name__ == '__main__':
    names = [a for a in sys.argv[1:] if a in ITEMS] or list(ITEMS)
    for n in names:
        old = Image.open(os.path.join(OUT, n + '.png')).size
        reset()
        build, target = ITEMS[n]
        build()
        stage(target, *VIEW.get(n, (20, -24)))
        render(n)
        fit_to(n, old)
        print('ok', n, old)
