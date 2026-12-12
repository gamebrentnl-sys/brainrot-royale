import sys, random, math
import os
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from common import *
reset()
random.seed(7)
STONE = mat("stone", (182,176,172)); STONE2 = mat("stone2",(158,152,152)); STONE3 = mat("stone3",(200,194,186))
MORTAR = mat("mortar",(96,88,92)); GOLD = mat("gold",(236,178,52)); WOOD = mat("wood",(150,90,48)); WOODD = mat("woodd",(105,62,36))
IRON = mat("iron",(70,72,92)); FLOOR = mat("floor",(196,150,96))
TEAM = mat("team",(235,235,235))  # tinted by Roblox Color
parts = []; team = []
R = 1.0
def ring_of_stones(z0, rows, h, n, radius, depth):
    for row in range(rows):
        z = z0 + row*h + h/2
        off = (row % 2) * 0.5
        for i in range(n):
            a = (i + off + random.uniform(-0.06,0.06)) / n * 2*math.pi
            da = (a + math.pi) % (2*math.pi) - math.pi
            if abs(da) < 0.36 and z < 0.66: continue
            w = 2*math.pi*radius/n*random.uniform(0.86,0.93)
            hh = h*random.uniform(0.86,0.94)
            o = cube((w, depth, hh), (0,0,0))
            o.location = (math.sin(a)*radius, -math.cos(a)*radius, z)
            o.rotation_euler = (random.uniform(-.03,.03), random.uniform(-.04,.04), a)
            apply(o); bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
            parts.append(finish(o, random.choice([STONE,STONE,STONE2,STONE3]), bevel=0.022, segs=1))
# core
parts.append(finish(cyl(0.95, 1.12, (0,0,0.56), 40), MORTAR))
ring_of_stones(0.06, 6, 0.145, 16, R, 0.16)
# plinth
parts.append(finish(cyl(1.16, 0.08, (0,0,0.04), 48), STONE2, bevel=0.02))
# band (team) + gold trims
team.append(finish(cyl(1.07, 0.13, (0,0,0.99), 64), TEAM, bevel=0.015))
for z in (0.92, 1.065):
    parts.append(finish(torus(1.075, 0.018, (0,0,z), maj=64, mn=8), GOLD))
for i in range(14):
    a = i/14*2*math.pi
    parts.append(finish(sphere(0.025, (math.sin(a)*1.075, -math.cos(a)*1.075, 0.99), seg=10, ring=6), GOLD))
# upper wall + crenels
ring_of_stones(1.07, 1, 0.13, 16, 1.0, 0.16)
parts.append(finish(cyl(0.86, 0.06, (0,0,1.17), 40), FLOOR))
n = 10
for i in range(n):
    a = (i+0.5)/n*2*math.pi
    o = cube((0.36, 0.22, 0.2), (0,0,0)); o.location=(math.sin(a)*0.97, -math.cos(a)*0.97, 1.3); o.rotation_euler=(0,0,a)
    apply(o); bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
    parts.append(finish(o, random.choice([STONE,STONE3]), bevel=0.03, segs=2))
# door (front = -Y)
d = cube((0.34, 0.1, 0.36), (0,-0.985,0.24)); parts.append(finish(d, WOOD, bevel=0.015))
d2 = cyl(0.17, 0.1, (0,-0.985,0.42), 24, rot=(math.pi/2,0,0)); parts.append(finish(d2, WOOD))
for x in (-0.06, 0.06):
    parts.append(finish(cube((0.012,0.11,0.5),(x,-0.99,0.3)), WOODD))
fr = torus(0.19, 0.03, (0,-1.03,0.42), rot=(math.pi/2,0,0), maj=32, mn=8)
bpy.ops.object.mode_set(mode='EDIT'); import bmesh as _b
bm = _b.from_edit_mesh(fr.data); _b.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < -0.0001 + 0 and False], context='VERTS'); bpy.ops.object.mode_set(mode='OBJECT')
parts.append(finish(fr, GOLD))
for x in (-0.19,0.19): parts.append(finish(cube((0.06,0.06,0.42),(x,-1.03,0.21)), GOLD, bevel=0.01))
parts.append(finish(cube((0.5,0.16,0.04),(0,-1.1,0.02)), STONE3, bevel=0.01))
# cannon
parts.append(finish(cube((0.46,0.5,0.18),(0,0.05,1.3)), WOOD, bevel=0.03))
for x in (-0.27,0.27):
    parts.append(finish(cyl(0.15,0.06,(x,0.05,1.27),20,rot=(0,math.pi/2,0)), WOODD, bevel=0.01))
    parts.append(finish(cyl(0.05,0.07,(x,0.05,1.27),12,rot=(0,math.pi/2,0)), GOLD))
br = cyl(0.19, 0.85, (0,0,0), 28, r2=0.15); br.rotation_euler=(math.radians(78),0,0); br.location=(0,-0.25,1.52); apply(br); bpy.ops.object.transform_apply(location=True,rotation=False,scale=False)
parts.append(finish(br, IRON, bevel=0.01))
parts.append(finish(torus(0.155,0.04,(0,-0.66,1.6),rot=(math.radians(78),0,0),maj=24,mn=8), IRON))
parts.append(finish(sphere(0.18,(0,0.18,1.47)), IRON))
# flag pole (back-right) + team flag
parts.append(finish(cyl(0.022, 0.9, (0.55,0.5,1.6), 10), WOODD))
parts.append(finish(sphere(0.045,(0.55,0.5,2.07),seg=12,ring=8), GOLD))
fl = cube((0.36,0.02,0.22),(0.74,0.5,1.88)); team.append(finish(fl, TEAM, bevel=0.005, segs=1))
from pipeline import build_model
import sys as _s
out = _s.argv[-1] if _s.argv[-1].endswith("out") else HERE + "/out"
build_model("SideTower", {"SideTower": parts, "TeamColor": team}, {}, out, team_parts=("TeamColor",), dark=0.55, ao_distance=0.4)
