import sys, random, math, os
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from common import *
from pipeline import build_model
reset(); random.seed(11)
STONE = mat("stone", (182,176,172)); STONE2 = mat("stone2",(158,152,152)); STONE3 = mat("stone3",(200,194,186))
MORTAR = mat("mortar",(96,88,92)); GOLD = mat("gold",(240,182,52)); WOOD = mat("wood",(150,90,48)); WOODD = mat("woodd",(105,62,36))
FLOOR = mat("floor",(196,150,96)); TEAM = mat("team",(235,235,235))
BRAIN = mat("brain",(255,150,190)); BRAIND = mat("braind",(222,100,150)); WHITE = mat("white",(250,250,250)); BLACK = mat("black",(25,20,32))
RUBY = mat("ruby",(220,40,80)); IRON = mat("iron",(70,72,92))
body = []; team = []; brain = []; lids = []
R = 1.25
def ring(z0, rows, h, n, radius, depth, skip_front=False):
    for row in range(rows):
        z = z0 + row*h + h/2; off = (row % 2) * 0.5
        for i in range(n):
            a = (i + off + random.uniform(-0.05,0.05)) / n * 2*math.pi
            da = (a + math.pi) % (2*math.pi) - math.pi
            if skip_front and abs(da) < 0.33 and z < 0.75: continue
            w = 2*math.pi*radius/n*random.uniform(0.86,0.93); hh = h*random.uniform(0.86,0.94)
            o = cube((w, depth, hh), (0,0,0)); o.location = (math.sin(a)*radius, -math.cos(a)*radius, z)
            o.rotation_euler = (random.uniform(-.03,.03), random.uniform(-.04,.04), a)
            apply(o); bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
            body.append(finish(o, random.choice([STONE,STONE,STONE2,STONE3]), bevel=0.025, segs=1))
body.append(finish(cyl(R-0.06, 1.0, (0,0,0.5), 48), MORTAR))
ring(0.07, 6, 0.15, 20, R, 0.18, skip_front=True)
body.append(finish(cyl(R+0.2, 0.09, (0,0,0.045), 56), STONE2, bevel=0.02))
# team band + gold trims
team.append(finish(cyl(R+0.08, 0.16, (0,0,1.0), 64), TEAM, bevel=0.015))
for z in (0.915, 1.085): body.append(finish(torus(R+0.085, 0.02, (0,0,z), maj=64, mn=8), GOLD))
body.append(finish(cyl(R-0.1, 0.06, (0,0,1.12), 48), FLOOR))
for i in range(12):
    a = (i+0.5)/12*2*math.pi
    o = cube((0.36, 0.24, 0.22), (0,0,0)); o.location=(math.sin(a)*(R-0.02), -math.cos(a)*(R-0.02), 1.19); o.rotation_euler=(0,0,a)
    apply(o); bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
    body.append(finish(o, random.choice([STONE,STONE3]), bevel=0.03, segs=1))
# 4 corner turrets with team cone roofs
for k in range(4):
    a = math.radians(45 + k*90); x, y = math.sin(a)*(R+0.05), -math.cos(a)*(R+0.05)
    body.append(finish(cyl(0.28, 1.35, (x,y,0.675), 24), STONE3, bevel=0.02))
    body.append(finish(torus(0.29, 0.03, (x,y,1.3), maj=24, mn=6), GOLD))
    team.append(finish(cyl(0.36, 0.5, (x,y,1.6), 24, r2=0.0), TEAM))
    body.append(finish(sphere(0.06, (x,y,1.88), seg=12, ring=8), GOLD))
# gate
body.append(finish(cube((0.46, 0.12, 0.44), (0,-R+0.02,0.27)), WOOD, bevel=0.015))
body.append(finish(cyl(0.23, 0.12, (0,-R+0.02,0.49), 24, rot=(math.pi/2,0,0)), WOOD))
for x in (-0.08, 0.08): body.append(finish(cube((0.014,0.13,0.6),(x,-R+0.01,0.35)), WOODD))
body.append(finish(torus(0.25, 0.04, (0,-R-0.03,0.49), rot=(math.pi/2,0,0), maj=32, mn=8), GOLD))
for x in (-0.25,0.25): body.append(finish(cube((0.08,0.08,0.5),(x,-R-0.03,0.25)), GOLD, bevel=0.01))
# brain on top (the king)
bz = 1.62
RX, RY, RZ = 0.62, 0.52, 0.44
brain.append(finish(sphere(1.0, (0,0,bz), scale=(RX,RY,RZ), seg=40, ring=24), BRAIN))
def on_brain(x, y, lift=1.02):
    # point on the upper surface of the ellipsoid above (x, y)
    q = 1 - (x/RX)**2 - (y/RY)**2
    z = RZ*math.sqrt(max(q, 0.0))
    v = Vector((x, y, z)); n = Vector((x/RX**2, y/RY**2, z/RZ**2)).normalized()
    return tuple(Vector((x, y, bz + z)) + n*0.012*lift)
# central fissure
brain.append(tube([on_brain(0, y) for y in [ -0.42 + i*0.84/10 for i in range(11)]], [0.035]*11, BRAIND, res=6, bres=3))
# wavy folds on both halves, running front to back
for sx in (-1, 1):
    for g, x0 in enumerate([0.13, 0.27, 0.41, 0.53]):
        pts = []
        lim = RY*math.sqrt(max(0.05, 1-(x0/RX)**2))*0.92
        for t in range(14):
            y = -lim + t*2*lim/13
            x = sx*(x0 + 0.035*math.sin(t*1.7 + g*2))
            pts.append(on_brain(x, y))
        brain.append(tube(pts, [0.026]*len(pts), BRAIND, res=6, bres=3))
# eyes (open) + lids that the game hides when the king wakes up
for sx in (-1,1):
    brain.append(finish(sphere(0.15, (sx*0.2,-0.47,bz+0.02), scale=(1,0.7,1.1), seg=20, ring=12), WHITE))
    brain.append(finish(sphere(0.07, (sx*0.2,-0.57,bz+0.02), scale=(1,0.6,1.1), seg=14, ring=8), BLACK))
    brain.append(finish(sphere(0.022, (sx*0.18,-0.61,bz+0.06), seg=8, ring=6), WHITE))
    lids.append(finish(sphere(0.165, (sx*0.2,-0.48,bz+0.02), scale=(1,0.75,1.12), seg=20, ring=12), BRAIND))
# crown
cz = bz + 0.42
brain.append(finish(cyl(0.3, 0.16, (0,0.02,cz), 32), GOLD, bevel=0.02))
for k in range(6):
    a = k/6*2*math.pi
    brain.append(finish(cyl(0.07, 0.2, (math.cos(a)*0.27, 0.02+math.sin(a)*0.27, cz+0.16), 4, r2=0.0), GOLD))
    brain.append(finish(sphere(0.035, (math.cos(a)*0.27, 0.02+math.sin(a)*0.27, cz+0.28), seg=8, ring=6), GOLD))
brain.append(finish(sphere(0.06, (0,-0.3,cz), scale=(1,0.5,1), seg=12, ring=8), RUBY))
# make the king brain bigger: scale brain + lids around the floor center
from mathutils import Matrix
M = Matrix.Translation((0,0,1.15)) @ Matrix.Scale(1.3, 4) @ Matrix.Translation((0,0,-1.15))
from mathutils import Matrix as _M
for o in brain + lids:
    o.data.transform(o.matrix_world); o.matrix_world = _M.Identity(4)
    o.data.transform(M); o.data.update()
out = sys.argv[-1] if sys.argv[-1].endswith("out") else HERE + "/out"
build_model("KingTower", {"KingTower": body, "Brain": brain, "Lid": lids, "TeamColor": team}, {}, out, team_parts=("TeamColor",), dark=0.55, ao_distance=0.4)
