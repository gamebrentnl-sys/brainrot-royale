# Rendert de arena als zwevend eiland (blikvanger midden op het homescherm).
# Draai: python tools/ui_v3/render3d/arena.py  -> out/arena_hero.png
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector
from icons import reset, mat, box, cyl, ball, prism, star, stage, render, OUT
import icons

def tower(x, y, team, king=False):
    stone = mat((200, 196, 214), 0.7)
    roof = mat((70, 140, 255) if team == 'blue' else (255, 80, 110), 0.45, coat=0.3)
    s = 0.95 if king else 0.72
    box((1.5 * s, 1.5 * s, 1.5 * s), (x, y, 0.75 * s + 0.3), stone, 0.12)
    box((1.75 * s, 1.75 * s, 0.4 * s), (x, y, 1.55 * s + 0.3), roof, 0.1)
    for dx in (-1, 1):
        for dy in (-1, 1):
            box((0.42 * s, 0.42 * s, 0.4 * s), (x + dx * 0.68 * s, y + dy * 0.68 * s, 1.95 * s + 0.3), stone, 0.06, ol=0.035)
    if king:
        icons.crown_model((x, y, 2.05 * s + 0.3), 0.45, mat((255, 205, 60), 0.3, 0.35))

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
    for sy in (-1, 1):
        for i in range(0, 6, 2):
            y = sy * (1.2 + i * 0.85 + 0.42)
            box((W - 0.5, 0.85, 0.02), (0, y, 0.31), light_grass, 0, ol=0)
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
    box((W - 0.2, 1.45, 0.1), (0, 0, 0.08), mat((150, 70, 240), 0.1, emit=0.35, coat=1), 0.05, ol=0)
    wood = mat((176, 104, 50), 0.7)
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
    render('arena_hero')
    print('ok arena_hero')
