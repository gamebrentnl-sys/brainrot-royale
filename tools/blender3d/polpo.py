import sys, math, random
import os
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from common import *
from mathutils import Vector
reset(); random.seed(3)
PURPLE = mat("purple",(150,92,226)); PURPLED = mat("purpled",(118,68,196)); SPOT = mat("spot",(186,140,245))
SUCK = mat("suck",(240,200,235)); WHITE = mat("white",(250,250,250)); BLACK = mat("black",(25,20,32))
HAT = mat("hat",(248,248,244)); CRUST = mat("crust",(232,170,90)); SAUCE = mat("sauce",(214,52,40)); CHEESE = mat("cheese",(250,214,110))
PEP = mat("pep",(190,40,40)); BASIL = mat("basil",(70,160,60)); PINK = mat("pink",(255,150,180))
parts = []

def tube(points, radii, material, res=10, bres=6):
    cu = bpy.data.curves.new("t", 'CURVE'); cu.dimensions = '3D'; cu.bevel_depth = 1.0; cu.bevel_resolution = bres; cu.use_fill_caps = True
    sp = cu.splines.new('NURBS'); sp.points.add(len(points)-1)
    for p, co, r in zip(sp.points, points, radii):
        p.co = (*co, 1); p.radius = r
    sp.use_endpoint_u = True; sp.order_u = 4; sp.resolution_u = res
    o = bpy.data.objects.new("t", cu); bpy.context.scene.collection.objects.link(o)
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.object.convert(target='MESH'); o = bpy.context.active_object
    return finish(o, material)

# body / head
parts.append(finish(sphere(0.56, (0,0,0.98), scale=(1,0.94,1.08), seg=40, ring=24), PURPLE))
for (x,z,y,r) in [(-0.38,1.25,-0.25,0.07),(0.42,1.05,-0.18,0.06),(-0.3,0.78,-0.4,0.05),(0.25,1.38,-0.3,0.05),(0.5,0.85,0.1,0.07),(-0.5,1.0,0.15,0.06)]:
    v = Vector((x,y,z)); n = (v - Vector((0,0,0.98))).normalized()
    p = Vector((0,0,0.98)) + Vector((n.x*0.56, n.y*0.53, n.z*0.6))
    parts.append(finish(sphere(r, p, scale=(1,1,0.35), seg=16, ring=8, rot=n.to_track_quat('Z','Y').to_euler()), SPOT))

# tentacles (5 on the ground, 1 raised holding the pizza)
angles = [200, 250, 300, 345, 30, 140]  # degrees around Z (270 = front -Y)
for i, deg in enumerate(angles[:5] + [angles[5]]):
    a = math.radians(deg); d = Vector((math.cos(a), math.sin(a), 0))
    side = Vector((-d.y, d.x, 0))
    pts = [d*0.2 + Vector((0,0,0.62)), d*0.42 + Vector((0,0,0.32)), d*0.62 + Vector((0,0,0.12)), d*0.86 + Vector((0,0,0.1)), d*1.0 + side*0.06 + Vector((0,0,0.22)), d*0.94 + side*0.14 + Vector((0,0,0.3))]
    rad = [0.2, 0.17, 0.13, 0.1, 0.065, 0.04]
    parts.append(tube([tuple(p) for p in pts], rad, PURPLED))
    for k, (t, r) in enumerate([(0.45,0.05),(0.65,0.045),(0.82,0.035)]):
        p = d*(0.3 + t*0.62) + Vector((0,0,0.05 + (0.06 if k==2 else 0)))
        parts.append(finish(sphere(r, tuple(p), scale=(1,1,0.45), seg=12, ring=6), SUCK))
# raised arm (right side, +X), from body side up to pizza
arm = [(0.4,-0.05,0.8),(0.66,-0.1,0.9),(0.82,-0.15,1.12),(0.84,-0.16,1.34),(0.78,-0.14,1.46)]
parts.append(tube(arm, [0.15,0.13,0.11,0.09,0.08], PURPLED))

# pizza, held above the arm tip, tilted toward the viewer
pz = []
pz.append(finish(cyl(0.34, 0.05, (0,0,0), 40), CRUST))
pz.append(finish(torus(0.33, 0.045, (0,0,0.02), maj=40, mn=10), CRUST))
pz.append(finish(cyl(0.29, 0.02, (0,0,0.03), 40), SAUCE))
pz.append(finish(cyl(0.25, 0.022, (0,0,0.04), 40), CHEESE))
for k in range(6):
    a = k/6*2*math.pi + 0.3; r = 0.15 if k%2 else 0.17
    pz.append(finish(cyl(0.055, 0.02, (math.cos(a)*r, math.sin(a)*r, 0.055), 20), PEP))
for k in range(4):
    a = k/4*2*math.pi + 1.0
    pz.append(finish(sphere(0.03, (math.cos(a)*0.08, math.sin(a)*0.08, 0.055), scale=(1.4,0.8,0.3), seg=10, ring=6), BASIL))
pizza = join(pz, "pizza")
pizza.rotation_euler = (math.radians(62), 0, math.radians(-12)); pizza.location = (0.86, -0.22, 1.66)
apply(pizza); bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
parts.append(pizza)

# chef hat
parts.append(finish(cyl(0.33, 0.24, (0,0.02,1.57), 40), HAT, bevel=0.02))
for k in range(6):
    a = k/6*2*math.pi
    parts.append(finish(sphere(0.2, (math.cos(a)*0.2, 0.02+math.sin(a)*0.2, 1.8), seg=20, ring=12), HAT))
parts.append(finish(sphere(0.25, (0,0.02,1.88), seg=20, ring=12), HAT))

# face (front = -Y)
for sx in (-1,1):
    ex = sx*0.19
    parts.append(finish(sphere(0.17, (ex,-0.43,1.12), scale=(1,0.7,1.1), seg=24, ring=14), WHITE))
    parts.append(finish(sphere(0.08, (ex - sx*0.02,-0.535,1.1), scale=(1,0.6,1.1), seg=16, ring=10), BLACK))
    parts.append(finish(sphere(0.024, (ex - sx*0.04,-0.58,1.14), seg=8, ring=6), WHITE))
    # angry brow: thick, tilted down toward the middle
    b = cube((0.24,0.07,0.065),(0,0,0)); b.location = (sx*0.2,-0.5,1.3); b.rotation_euler = (math.radians(-15),0,math.radians(0) - sx*math.radians(-22))
    b.rotation_euler = (math.radians(-15), 0, 0); apply(b)
    b.rotation_euler = (0, -sx*math.radians(24), 0); apply(b); bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
    parts.append(finish(b, BLACK, bevel=0.025, segs=2))
    # moustache curl
    pts = [(sx*0.02,-0.56,0.9),(sx*0.12,-0.56,0.86),(sx*0.24,-0.52,0.84),(sx*0.33,-0.46,0.88),(sx*0.34,-0.45,0.96),(sx*0.27,-0.48,0.97),(sx*0.25,-0.49,0.92)]
    parts.append(tube(pts, [0.06,0.065,0.055,0.045,0.035,0.03,0.025], BLACK))
parts.append(finish(sphere(0.06, (0,-0.55,0.92), seg=12, ring=8), PURPLED))  # nose bump
mouth = tube([(-0.09,-0.53,0.75),(0,-0.545,0.78),(0.09,-0.53,0.75)], [0.022,0.026,0.022], BLACK)
parts.append(mouth)
# cheek blush
for sx in (-1,1):
    parts.append(finish(sphere(0.07,(sx*0.34,-0.42,0.9),scale=(1,0.4,0.7),seg=12,ring=8), PINK))
body = join(parts, "PolpoPizzaiolo")
m = body.modifiers.new("dec","DECIMATE"); m.ratio = 15000 / tri_count(body)
apply_mods([body])
print("tris", tri_count(body))
bpy.ops.wm.save_as_mainfile(filepath=HERE + "/polpo_raw.blend")
