# Rendert de arena als zwevend eiland in anime-stijl (pagodes, stenen lantaarns, sakura-bomen, rode bruggen) (blikvanger midden op het homescherm).
# Draai: python tools/ui_v3/render3d/arena.py  -> out/arena_hero.png
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector
from icons import reset, mat, box, cyl, ball, prism, star, stage, render, OUT
import icons
from PIL import Image
from icons_anime import fit_to

def pyramid(r, depth, loc, m, ol=0.04):
    """Vierkant dakje (piramide) dat 45 graden gedraaid staat, zodat de randen recht lopen."""
    return cyl(r, depth, loc, m, rot=(0, 0, math.pi / 4), r2=r * 0.18, verts=4, bevel=0.04, ol=ol, smooth=False)


def tower(x, y, team, king=False):
    """Anime-thema: koningstoren = pagode, zijtorens = stenen lantaarns (toro), dak in teamkleur."""
    stone = mat((214, 208, 222), 0.7)
    roof = mat((70, 140, 255) if team == 'blue' else (255, 80, 110), 0.4, coat=0.4)
    wood = mat((236, 70, 46), 0.45, coat=0.3)  # vermiljoen houtwerk
    glow = mat((255, 226, 150), 0.3, emit=1.2)
    if king:
        s = 0.95
        box((1.7 * s, 1.7 * s, 0.4), (x, y, 0.5), stone, 0.1)
        z = 0.7
        for i, (bw, bh, rw) in enumerate(((1.25, 0.7, 1.32), (1.0, 0.55, 1.12), (0.78, 0.45, 0.9))):
            box((bw * s, bw * s, bh), (x, y, z + bh / 2), wood, 0.06)
            box((bw * s * 0.6, 0.05, bh * 0.5), (x, y - bw * s / 2 - 0.01, z + bh / 2), glow, 0.02, ol=0.02)
            pyramid(rw, 0.42, (x, y, z + bh + 0.18), roof)
            z += bh + 0.3
        cyl(0.05, 0.6, (x, y, z + 0.2), mat((255, 205, 60), 0.3, 0.4), ol=0.02, bevel=0)
        icons.crown_model((x, y, z + 0.38), 0.32, mat((255, 205, 60), 0.3, 0.35))
    else:
        s = 0.8
        box((1.0 * s, 1.0 * s, 0.3), (x, y, 0.45), stone, 0.08)
        cyl(0.22 * s, 0.9, (x, y, 1.05), stone, verts=6, ol=0.035, smooth=False)
        box((0.9 * s, 0.9 * s, 0.18), (x, y, 1.55), stone, 0.05, ol=0.03)
        box((0.66 * s, 0.66 * s, 0.5), (x, y, 1.88), glow, 0.05, ol=0.03)
        for dx in (-1, 1):
            box((0.1, 0.7 * s, 0.52), (x + dx * 0.3 * s, y, 1.88), stone, 0.02, ol=0.02)
        pyramid(0.85, 0.5, (x, y, 2.38), roof)
        ball(0.11, (x, y, 2.7), roof, ol=0.02)


def build():
    reset()
    random.seed(3)
    W, L = 9.0, 13.0
    grass = mat((110, 205, 80), 0.8)
    dirt = mat((170, 110, 70), 0.85)
    # eiland: grasplaat met aarden zijkant die naar onder smaller wordt
    half = (L - 1.4) / 2
    for sy in (-1, 1):
        box((W, half, 0.5), (0, sy * (0.7 + half / 2), 0.05), grass, 0.22)
        box((W - 0.3, half - 0.2, 1.3), (0, sy * (0.7 + half / 2), -0.75), dirt, 0.3)
    light_grass = mat((140, 222, 96), 0.8)
    tile = 0.9
    for sy in (-1, 1):
        for j in range(6):
            for i in range(9):
                if (i + j) % 2:
                    continue
                x = -W / 2 + 0.45 + tile * (i + 0.5); y = sy * (0.95 + tile * (j + 0.5))
                if abs(x) > W / 2 - 0.5 or abs(y) > L / 2 - 0.4:
                    continue
                box((tile, tile, 0.02), (x, y, 0.31), light_grass, 0, ol=0)
    # stenen rand rond het speelveld
    curb = mat((214, 206, 196), 0.75)
    for sy in (-1, 1):
        yc = sy * (0.7 + half / 2)
        box((W + 0.1, 0.3, 0.28), (0, sy * (L / 2 - 0.05), 0.38), curb, 0.08, ol=0.03)
        for sx in (-1, 1):
            box((0.3, half, 0.28), (sx * (W / 2 - 0.02), yc, 0.38), curb, 0.08, ol=0.03)
    # bomen in de hoeken
    leaf = mat((255, 168, 205), 0.6, coat=0.2); leaf2 = mat((255, 206, 228), 0.6, coat=0.2); trunk = mat((96, 60, 50), 0.8)
    for tx, ty in ((-4.1, -6.0), (4.1, -5.9), (-4.1, 5.9), (4.15, 6.0), (-4.2, 2.6), (4.2, -2.7)):
        cyl(0.13, 0.7, (tx, ty, 0.6), trunk, ol=0.025, bevel=0)
        ball(0.6, (tx, ty, 1.2), leaf, (1, 1, 0.9), ol=0.04)
        ball(0.42, (tx + 0.25, ty - 0.2, 1.55), leaf2, ol=0.035)
    # bloemetjes
    for _ in range(26):
        fx = random.choice((-1, 1)) * random.uniform(0.6, 1.8); fy = random.choice((-1, 1)) * random.uniform(1.6, 5.6)
        ball(0.07, (fx, fy, 0.36), mat(random.choice(((255, 190, 220), (255, 140, 180), (255, 255, 255))), 0.5), (1, 1, 0.6), ol=0.012)
    rock = mat((150, 140, 160), 0.8)
    for _ in range(10):
        x = random.uniform(-W / 2 + 0.6, W / 2 - 0.6)
        ball(random.uniform(0.25, 0.45), (x, -L / 2 + 0.05, random.uniform(-1.0, -0.4)), rock, (1.2, 0.6, 0.8), ol=0.03)
    # tegelpad (lichte stenen) in de lengte en rond de torens
    path = mat((236, 214, 170), 0.75)
    for x in (-2.6, 2.6):
        for i in range(12):
            y = -5.6 + i * 1.02
            if abs(y) < 1.4:
                continue
            box((1.0, 0.9, 0.14), (x + random.uniform(-0.05, 0.05), y, 0.33), path, 0.08, ol=0.025)
    # rivier met Aura-water
    box((W - 0.3, 1.6, 0.9), (0, 0, -0.4), mat((70, 50, 120), 0.8), 0.1, ol=0)
    box((W - 0.2, 1.45, 0.1), (0, 0, 0.08), mat((160, 80, 250), 0.08, emit=0.5, coat=1), 0.05, ol=0)
    wood = mat((236, 70, 46), 0.45, coat=0.3)
    for x in (-2.6, 2.6):
        box((1.6, 2.2, 0.22), (x, 0, 0.4), wood, 0.06)
        for side in (-1, 1):
            box((0.12, 2.2, 0.3), (x + side * 0.82, 0, 0.62), wood, 0.04, ol=0.03)
    # struikjes en steentjes
    bush = mat((60, 170, 70), 0.7)
    for _ in range(14):
        x = random.choice((-1, 1)) * random.uniform(3.6, 4.1); y = random.uniform(-5.8, 5.8)
        if abs(y) < 1.2: continue
        ball(random.uniform(0.25, 0.4), (x, y, 0.4), bush, (1, 1, 0.8), ol=0.03)
    # torens
    tower(-2.6, -3.6, 'blue'); tower(2.6, -3.6, 'blue'); tower(0, -5.4, 'blue', king=True)
    tower(-2.6, 3.6, 'red'); tower(2.6, 3.6, 'red'); tower(0, 5.4, 'red', king=True)
    # wolkjes onder het eiland
    cloud = mat((255, 255, 255), 0.9)
    for x, y, r in ((-4.5, -5, 0.9), (-3.6, -6.2, 0.7), (4.6, 5.5, 0.9), (3.8, 6.4, 0.7), (4.8, -4.5, 0.6)):
        ball(r, (x, y, -0.7), cloud, (1.4, 1, 0.7), ol=0.04)

if __name__ == '__main__':
    build()
    stage((0, 0.4, -0.3), elev=42, azim=0, dist=42, lens=85)
    sc = bpy.context.scene; sc.render.resolution_x = 1100; sc.render.resolution_y = 1100
    old = Image.open(os.path.join(OUT, 'arena_hero.png')).size
    render('arena_hero')
    fit_to('arena_hero', old)
    print('ok arena_hero', old)
