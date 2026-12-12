# Rendert anime-helden (FBX uit de Blender-pijplijn) in een actie-pose voor het laadscherm,
# het game-icoon en de thumbnail. Draai: python render_heroes.py <fbx-map> <scene> <uit.png>
# Scenes staan in SCENES hieronder. Blender als Python-pakket (pip install bpy).
import sys, math, os
import bpy
from mathutils import Vector, Matrix

FBX_DIR, SCENE, OUT = sys.argv[1], sys.argv[2], sys.argv[3]

def srgb(v):
    v = v / 255.0
    return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4

def load(name, loc, rot_z, pose, scale=1.0, team=(64, 140, 255)):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.join(FBX_DIR, name + '.fbx'))
    objs = [o for o in bpy.data.objects if o not in before]
    # alles in een lege ouder zodat we de held als geheel kunnen plaatsen
    root = bpy.data.objects.new(name + '_root', None)
    bpy.context.scene.collection.objects.link(root)
    for o in objs:
        if o.parent is None:
            o.parent = root
    # ledematen draaien rond hun bovenkant (schouder/heup)
    for part, (rx, ry, rz) in pose.items():
        o = bpy.data.objects.get(part) if part in [x.name for x in objs] else None
        o = next((x for x in objs if x.name.split('.')[0] == part), None)
        if not o or o.type != 'MESH':
            continue
        ws = [o.matrix_world @ v.co for v in o.data.vertices]
        top = max(w.z for w in ws)
        piv = Vector((sum(w.x for w in ws) / len(ws), sum(w.y for w in ws) / len(ws), top - 0.06))
        R = (Matrix.Rotation(math.radians(rz), 4, 'Z') @ Matrix.Rotation(math.radians(ry), 4, 'Y')
             @ Matrix.Rotation(math.radians(rx), 4, 'X'))
        o.data.transform(o.matrix_world)
        o.matrix_world = Matrix.Identity(4)
        o.data.transform(Matrix.Translation(piv) @ R @ Matrix.Translation(-piv))
        o.parent = root
    for o in objs:
        if o.name.split('.')[0] == 'TeamColor':
            m = o.active_material
            if m and m.node_tree:
                b = m.node_tree.nodes.get('Principled BSDF')
                if b:
                    for l in list(b.inputs['Base Color'].links):
                        m.node_tree.links.remove(l)
                    b.inputs['Base Color'].default_value = (*[srgb(c) for c in team], 1)
    root.location = loc
    root.rotation_euler = (0, 0, math.radians(rot_z))
    root.scale = (scale, scale, scale)
    # baked textures: wat zachter en verzadigder renderen
    for o in objs:
        for s in o.material_slots:
            m = s.material
            if m and m.node_tree:
                b = m.node_tree.nodes.get('Principled BSDF')
                if b:
                    b.inputs['Roughness'].default_value = 0.6
                    if 'Specular IOR Level' in b.inputs:
                        b.inputs['Specular IOR Level'].default_value = 0.25
    return root

def light(kind, loc, energy, color=(255, 255, 255), size=2.0, target=(0, 0, 1)):
    d = bpy.data.lights.new('L', kind)
    d.energy = energy
    d.color = [srgb(c) for c in color]
    if kind == 'AREA':
        d.size = size
    o = bpy.data.objects.new('L', d)
    bpy.context.scene.collection.objects.link(o)
    o.location = loc
    dirv = Vector(target) - Vector(loc)
    o.rotation_euler = dirv.to_track_quat('-Z', 'Y').to_euler()

def camera(loc, target, lens, res):
    c = bpy.data.cameras.new('C'); c.lens = lens
    o = bpy.data.objects.new('C', c)
    bpy.context.scene.collection.objects.link(o)
    o.location = loc
    o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    sc = bpy.context.scene
    sc.camera = o
    sc.render.resolution_x, sc.render.resolution_y = res

# Pose-afspraken (graden, rond de schouder): X = arm naar voren/achteren, Y = arm zijwaarts.
FIST_UP = {'ArmR': (0, -140, 0), 'ArmL': (85, 0, 0), 'LegL': (0, 12, 0), 'LegR': (0, -12, 0)}

SCENES = {
    'lineup': dict(
        heroes=[(n, (i * 1.6 - 5.6, 0, 0), 0, {}) for i, n in enumerate(
            ['Sokkolino', 'MiniMuffini', 'PolpoPizzaiolo', 'BoxerinoBroccolo', 'LampadinaMagica',
             'MonopattinoMatto', 'LavatrinoGigante', 'PolpettaCometa'])],
        cam=((0, 16, 1.5), (0, 0, 1.0), 50, (1600, 500))),
    # groep: + x staat LINKS in beeld (camera kijkt vanaf +Y)
    'group': dict(
        heroes=[
            ('LavatrinoGigante', (-2.9, -2.0, 0), -25, {'ArmL': (50, 25, 0), 'ArmR': (50, -25, 0)}, 1.35, (255, 80, 110)),
            ('LampadinaMagica', (2.5, -1.7, 0), 25, {}, 1.0),
            ('BoxerinoBroccolo', (-1.6, -0.7, 0), -18, {'ArmL': (0, 15, 0), 'ArmR': (0, -15, 0)}, 1.05),
            ('MiniMuffini', (1.6, -0.6, 0), 18, {'ArmR': (75, 0, 0), 'ArmL': (40, 30, 0)}, 1.0),
            ('Sokkolino', (0, 0.7, 0), 0, FIST_UP, 1.18),
            ('PolpettaCometa', (-1.0, -1.2, 2.9), -30, {}, 0.8)],
        cam=((0.4, 8.5, 0.55), (0, 0, 1.4), 38, (1600, 1000)), samples=64),
    'icon': dict(
        heroes=[('Sokkolino', (0, 0, 0), 12, FIST_UP)],
        cam=((0.9, 3.4, 0.75), (0.05, 0, 1.45), 45, (1024, 1024)), samples=96),
    'test': dict(
        heroes=[('Sokkolino', (0, 0, 0), 0, FIST_UP)],
        cam=((1.5, 5.5, 0.6), (0, 0, 1.0), 50, (600, 600))),
}

bpy.ops.wm.read_factory_settings(use_empty=True)
spec = SCENES[SCENE]
for h in spec['heroes']:
    load(h[0], h[1], h[2], h[3], *(h[4:] if len(h) > 4 else []))
camera(*spec['cam'])
for l in spec.get('lights', [
        ('SUN', (2, 5, 6), 3.4, (255, 246, 230)),
        ('AREA', (-4, -3, 3), 700, (120, 190, 255), 4.0),
        ('AREA', (4, -3, 2.5), 700, (255, 130, 230), 4.0),
        ('AREA', (0.5, 7, 2.2), 420, (255, 250, 245), 8.0)]):
    light(*l)
w = bpy.data.worlds.new('W'); bpy.context.scene.world = w
w.use_nodes = True
w.node_tree.nodes['Background'].inputs[0].default_value = (0.35, 0.33, 0.45, 1)
w.node_tree.nodes['Background'].inputs[1].default_value = 0.6
sc = bpy.context.scene
sc.render.engine = 'CYCLES'; sc.cycles.samples = spec.get('samples', 48); sc.cycles.use_denoising = True
sc.cycles.device = 'CPU'
sc.render.film_transparent = True
sc.view_settings.view_transform = 'Standard'
sc.render.image_settings.file_format = 'PNG'; sc.render.image_settings.color_mode = 'RGBA'
sc.render.filepath = OUT
bpy.ops.render.render(write_still=True)
print('OK', OUT)
