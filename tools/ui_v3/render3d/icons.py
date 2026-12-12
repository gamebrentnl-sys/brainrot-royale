# Rendert de lobby-iconen (kisten, munt, gem, trofee, kronen, schild, tab-iconen) in 3D met Blender,
# zodat ze de "gerenderde" Supercell-achtige look krijgen in plaats van platte vectortekeningen.
# Draai: python tools/ui_v3/render3d/icons.py [naam ...]   (Blender als Python-pakket: pip install bpy)
# Uitvoer: tools/ui_v3/render3d/out/<naam>.png (doorzichtige achtergrond, bijgesneden).
import sys, math, os
import bpy, bmesh
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, 'out')
os.makedirs(OUT, exist_ok=True)

def srgb(rgb):
    def c(v):
        v = v / 255.0
        return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4
    return tuple(c(v) for v in rgb)

MATS = {}
def mat(rgb, rough=0.45, metal=0.0, emit=0.0, coat=0.0):
    key = (rgb, rough, metal, emit, coat)
    if key in MATS:
        return MATS[key]
    m = bpy.data.materials.new('m%d' % len(MATS)); m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*srgb(rgb), 1)
    b.inputs['Roughness'].default_value = rough
    b.inputs['Metallic'].default_value = metal
    if coat:
        b.inputs['Coat Weight'].default_value = coat
    if emit:
        b.inputs['Emission Color'].default_value = (*srgb(rgb), 1)
        b.inputs['Emission Strength'].default_value = emit
    MATS[key] = m
    return m

def ink_material(color=None):
    m = bpy.data.materials.new('ink'); m.use_nodes = True
    nt = m.node_tree; nt.nodes.clear()
    out = nt.nodes.new('ShaderNodeOutputMaterial'); em = nt.nodes.new('ShaderNodeEmission')
    em.inputs[0].default_value = color or (*srgb((24, 14, 40)), 1)
    tr = nt.nodes.new('ShaderNodeBsdfTransparent'); mix = nt.nodes.new('ShaderNodeMixShader')
    geo = nt.nodes.new('ShaderNodeNewGeometry'); lp = nt.nodes.new('ShaderNodeLightPath')
    mx = nt.nodes.new('ShaderNodeMath'); mx.operation = 'MAXIMUM'
    nt.links.new(geo.outputs['Backfacing'], mx.inputs[0]); nt.links.new(lp.outputs['Is Shadow Ray'], mx.inputs[1])
    nt.links.new(mx.outputs[0], mix.inputs[0]); nt.links.new(em.outputs[0], mix.inputs[1]); nt.links.new(tr.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], out.inputs[0])
    return m

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MATS.clear(); INKS.clear()
    global INK
    INK = ink_material()

def active():
    return bpy.context.active_object

def finalize(o, m, bevel=0.0, segs=4, sub=0, ol=0.05, smooth=True):
    o.data.materials.clear(); o.data.materials.append(m)
    if bevel:
        b = o.modifiers.new('bev', 'BEVEL'); b.width = bevel; b.segments = segs; b.limit_method = 'ANGLE'
    if sub:
        s = o.modifiers.new('sub', 'SUBSURF'); s.levels = sub; s.render_levels = sub
    if smooth:
        for p in o.data.polygons: p.use_smooth = True
    if ol:
        s = o.modifiers.new('ol', 'SOLIDIFY'); s.thickness = ol; s.offset = 1; s.use_flip_normals = True; s.material_offset = 1
        o.data.materials.append(tinted_ink(m))
    return o

INKS = {}
def tinted_ink(m):
    """Rand in een donkere tint van het materiaal zelf (zoals in geschilderde mobiele games), niet overal zwart."""
    if m.name in INKS:
        return INKS[m.name]
    b = m.node_tree.nodes.get('Principled BSDF')
    if not b:
        return INK
    r, g, bl, _ = b.inputs['Base Color'].default_value
    k = 0.07
    ink = ink_material((r * k + 0.004, g * k + 0.002, bl * k + 0.012, 1))
    INKS[m.name] = ink
    return ink

def xf(o, loc=(0, 0, 0), rot=(0, 0, 0), scale=(1, 1, 1)):
    o.location = loc; o.rotation_euler = rot; o.scale = scale
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    return o

def box(size, loc, m, bevel=0.1, rot=(0, 0, 0), ol=0.05, segs=4):
    bpy.ops.mesh.primitive_cube_add(size=1)
    return finalize(xf(active(), loc, rot, size), m, bevel=bevel, ol=ol, segs=segs)

def cyl(r, depth, loc, m, rot=(0, 0, 0), bevel=0.05, verts=48, r2=None, ol=0.05, smooth=True):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=depth)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r2, depth=depth)
    return finalize(xf(active(), loc, rot), m, bevel=bevel, ol=ol, smooth=smooth)

def ball(r, loc, m, scale=(1, 1, 1), ol=0.04):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, radius=r)
    return finalize(xf(active(), loc, (0, 0, 0), scale), m, ol=ol)

def torus(R, r, loc, m, rot=(0, 0, 0), ol=0.04, arc=None):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, major_segments=64, minor_segments=16)
    o = active()
    if arc is not None:  # halve ring: onderste helft weg
        bm = bmesh.new(); bm.from_mesh(o.data)
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.y < -r * 0.2], context='VERTS')
        bm.to_mesh(o.data); bm.free()
    return finalize(xf(o, loc, rot), m, ol=ol)

def prism(points, depth, loc, m, rot=(0, 0, 0), bevel=0.06, ol=0.05, segs=4):
    """Platte vorm (punten in x,z) die `depth` dik is in y."""
    me = bpy.data.meshes.new('p'); bm = bmesh.new()
    vs = [bm.verts.new((x, -depth / 2, z)) for x, z in points]
    f = bm.faces.new(vs)
    r = bmesh.ops.extrude_face_region(bm, geom=[f])
    for v in r['geom']:
        if isinstance(v, bmesh.types.BMVert): v.co.y += depth
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new('p', me); bpy.context.scene.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    o.location = loc; o.rotation_euler = rot
    return finalize(o, m, bevel=bevel, ol=ol, segs=segs, smooth=False)

def star(r1, r2, n=5):
    return [((r1 if i % 2 == 0 else r2) * math.sin(i * math.pi / n), (r1 if i % 2 == 0 else r2) * math.cos(i * math.pi / n)) for i in range(2 * n)]

# ------------------------------------------------------------------ licht, camera, render
def stage(target=(0, 0, 0.6), elev=22, azim=-26, dist=8.0, lens=50):
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'; sc.cycles.samples = 64; sc.cycles.use_denoising = True
    sc.render.resolution_x = sc.render.resolution_y = 640
    sc.render.film_transparent = True
    sc.view_settings.view_transform = 'Standard'
    sc.view_settings.look = 'None'
    w = bpy.data.worlds.new('w'); sc.world = w
    bg = w.node_tree.nodes['Background']
    bg.inputs[0].default_value = (0.78, 0.84, 1.0, 1); bg.inputs[1].default_value = 0.55
    t = Vector(target)
    def light(name, loc, energy, size, color):
        L = bpy.data.lights.new(name, 'AREA'); L.energy = energy; L.size = size; L.color = color
        o = bpy.data.objects.new(name, L); sc.collection.objects.link(o); o.location = loc
        o.rotation_euler = (t - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    light('key', (-4, -5, 4), 700, 7, (1, 0.95, 0.86))
    light('rim', (3, 5, 4), 1500, 3, (0.75, 0.85, 1))
    light('top', (0, 0, 7), 120, 6, (1, 1, 1))
    light('fill', (5, -4, 0.5), 300, 5, (0.95, 0.9, 1))
    cam = bpy.data.cameras.new('cam'); co = bpy.data.objects.new('cam', cam); sc.collection.objects.link(co); sc.camera = co
    e = math.radians(elev); a = math.radians(azim)
    co.location = t + Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e))) * dist
    co.rotation_euler = (t - co.location).to_track_quat('-Z', 'Y').to_euler(); cam.lens = lens

def render(name):
    sc = bpy.context.scene
    sc.render.filepath = os.path.join(OUT, name + '_raw.png')
    bpy.ops.render.render(write_still=True)
    from PIL import Image
    im = Image.open(sc.render.filepath)
    bbox = im.getchannel('A').point(lambda a: 255 if a > 8 else 0).getbbox()
    im.crop(bbox).save(os.path.join(OUT, name + '.png'))
    os.remove(sc.render.filepath)

# ------------------------------------------------------------------ modellen
PAL = {
    'golden': ((255, 190, 46), (196, 84, 22)),
    'snack': ((104, 186, 255), (36, 86, 196)),
    'fridge': ((255, 132, 72), (166, 54, 20)),
    'pizza': ((178, 96, 255), (84, 30, 168)),
    'crown': ((255, 78, 110), (150, 18, 52)),
    'free': ((96, 216, 74), (32, 120, 34)),
}
WHITE = (240, 244, 255)
GOLD = (255, 205, 60)

def chest_box(kind, handle=False, emblem=None):
    body, trim = PAL[kind]
    mb, mt = mat(body, 0.5, coat=0.3), mat(trim, 0.45)
    box((2.0, 1.3, 1.0), (0, 0, 0.5), mb, 0.14)
    box((2.1, 1.4, 0.42), (0, 0, 1.2), mb, 0.16)
    for x in (-0.62, 0.62):
        box((0.22, 1.44, 1.1), (x, 0, 0.52), mt, 0.06, ol=0.03)
        box((0.24, 1.5, 0.48), (x, 0, 1.2), mt, 0.08, ol=0.03)
    if emblem == 'crown':
        crown_model((0, 0.1, 1.42), 0.42, mat(GOLD, 0.3, 0.35))
        box((0.42, 0.14, 0.5), (0, -0.72, 0.86), mat((255, 226, 110), 0.35), 0.07, ol=0.03)
    else:
        box((0.42, 0.14, 0.5), (0, -0.72, 0.86), mat((255, 226, 110), 0.35), 0.07, ol=0.03)
        cyl(0.065, 0.1, (0, -0.8, 0.9), mat((40, 24, 50)), rot=(math.pi / 2, 0, 0), ol=0)
    if handle:
        torus(0.42, 0.08, (0, 0, 1.42), mat(GOLD, 0.3, 0.4), rot=(math.pi / 2, 0, 0), arc=True)

def fridge():
    body, trim = PAL['fridge']
    mb = mat(body, 0.45, coat=0.3)
    box((1.3, 1.1, 2.3), (0, 0, 1.15), mb, 0.18)
    box((1.36, 0.05, 0.06), (0, -0.56, 1.52), mat(trim), 0.02, ol=0.02)
    for z, h in ((1.95, 0.42), (0.95, 0.8)):
        box((0.12, 0.16, h), (0.44, -0.6, z), mat(WHITE, 0.3), 0.05, ol=0.03)
    ball(0.13, (-0.3, -0.58, 1.1), mat((255, 225, 70)), (1, 0.4, 1))
    box((0.3, 0.06, 0.2), (-0.25, -0.58, 0.72), mat((110, 210, 255)), 0.04, rot=(0, 0.2, 0), ol=0.025)
    box((1.2, 1.0, 0.12), (0, 0, 0.06), mat(trim), 0.05, ol=0.03)

def pizza():
    body, trim = PAL['pizza']
    mb = mat(body, 0.5, coat=0.3)
    box((2.1, 2.1, 0.46), (0, 0, 0.23), mat(trim, 0.5), 0.08)
    box((2.16, 2.16, 0.24), (0, 0, 0.56), mb, 0.08)
    slice_ = [(-0.62, 0.45), (0.62, 0.45), (0, -0.62)]
    prism(slice_, 0.1, (0, 0, 0.7), mat((255, 214, 80), 0.5), rot=(-math.pi / 2, 0, 0), bevel=0.04, ol=0.03)
    box((1.4, 0.3, 0.14), (0, 0.48, 0.74), mat((220, 140, 60), 0.6), 0.06, ol=0.03)
    for x, y in ((-0.2, 0.15), (0.22, 0.12), (0, -0.2)):
        cyl(0.11, 0.06, (x, y, 0.78), mat((230, 60, 40), 0.4), bevel=0.02, ol=0.02)
    prism(star(0.3, 0.13), 0.1, (0, -1.1, 0.3), mat((255, 236, 120)), ol=0.025, bevel=0.02)

def free_box():
    body, trim = PAL['free']
    mb = mat(body, 0.5, coat=0.3); my = mat((255, 222, 60), 0.4)
    box((1.6, 1.6, 1.3), (0, 0, 0.65), mb, 0.1)
    box((1.72, 1.72, 0.36), (0, 0, 1.42), mb, 0.1)
    box((0.3, 1.76, 1.36), (0, 0, 0.7), my, 0.04, ol=0.03)
    box((1.76, 0.3, 1.36), (0, 0, 0.7), my, 0.04, ol=0.03)
    box((0.32, 1.78, 0.4), (0, 0, 1.42), my, 0.04, ol=0.03)
    box((1.78, 0.32, 0.4), (0, 0, 1.42), my, 0.04, ol=0.03)
    for s in (-1, 1):
        torus(0.28, 0.09, (s * 0.26, 0, 1.78), my, rot=(math.pi / 2, s * 0.5, 0), ol=0.03)
    ball(0.13, (0, 0, 1.66), my)

def crown_model(loc, s, m, rot=(0, 0, 0), gemm=None):
    pts = [(-1, 0), (1, 0), (1.12, 1.05), (0.55, 0.5), (0, 1.25), (-0.55, 0.5), (-1.12, 1.05)]
    o = prism([(x * s, z * s) for x, z in pts], 0.5 * s, loc, m, rot=rot, bevel=0.08 * s, ol=0.04 * max(1, s))
    lx, ly, lz = loc
    for x, z in ((1.12, 1.05), (0, 1.25), (-1.12, 1.05)):
        ball(0.15 * s, (lx + x * s, ly, lz + z * s + 0.05 * s), m, ol=0.03)
    if gemm:
        ball(0.2 * s, (lx, ly - 0.28 * s, lz + 0.35 * s), gemm, (1, 0.5, 1), ol=0.03)
    return o

def crown(on):
    g = mat(GOLD, 0.3, 0.35) if on else mat((120, 112, 150), 0.5)
    gem = mat((255, 60, 100), 0.2, coat=1) if on else mat((80, 74, 100), 0.5)
    crown_model((0, 0, 0), 1.0, g, gemm=gem)

def coin():
    g = mat((255, 206, 48), 0.25, 0.25, coat=0.6)
    cyl(1.0, 0.32, (0, 0, 0), g, rot=(math.pi / 2, 0, 0), bevel=0.1, verts=64)
    cyl(0.74, 0.36, (0, 0, 0), mat((250, 172, 26), 0.3, 0.2), rot=(math.pi / 2, 0, 0), bevel=0.05, verts=64, ol=0.02)
    prism(star(0.5, 0.22), 0.4, (0, 0, 0), mat((255, 230, 120), 0.25, 0.3), bevel=0.05, ol=0.025)

def gem():
    m = mat((60, 225, 120), 0.12, coat=1)
    # geslepen: kroon (afgeknotte kegel) + paviljoen (kegel), plat gearceerd
    cyl(1.0, 0.45, (0, 0, 0.22), m, r2=0.62, verts=8, bevel=0, smooth=False)
    cyl(1.0, 1.0, (0, 0, -0.5), m, r2=0.0, verts=8, bevel=0, rot=(math.pi, 0, 0), smooth=False)

def trophy():
    g = mat((255, 198, 50), 0.25, 0.5)
    cyl(0.75, 1.0, (0, 0, 1.5), g, r2=0.95, bevel=0.06)
    cyl(0.95, 0.12, (0, 0, 2.0), g, bevel=0.04)
    cyl(0.2, 0.55, (0, 0, 0.8), g, r2=0.7, bevel=0.04)
    cyl(0.15, 0.5, (0, 0, 0.55), g)
    box((1.1, 0.8, 0.34), (0, 0, 0.17), mat((200, 110, 30), 0.4), 0.06)
    for s in (-1, 1):
        torus(0.32, 0.08, (s * 0.85, 0, 1.6), g, rot=(math.pi / 2, 0, 0))
    prism(star(0.28, 0.12), 0.06, (0, -0.86, 1.5), mat((255, 245, 170)), rot=(-0.12, 0, 0), bevel=0.02, ol=0.02)

def shield():
    pts = [(-1, 1.2), (1, 1.2), (1, 0.1), (0.75, -0.6), (0, -1.15), (-0.75, -0.6), (-1, 0.1)]
    prism(pts, 0.35, (0, 0, 0), mat((255, 205, 60), 0.3, 0.4), bevel=0.1)
    inner = [(x * 0.8, z * 0.8 + 0.04) for x, z in pts]
    prism(inner, 0.4, (0, -0.04, 0), mat((60, 140, 255), 0.4, coat=0.5), bevel=0.08, ol=0.02)

def nav_cards():
    for i, (col, rot, x) in enumerate((((184, 77, 255), 0.35, 0.55), ((255, 156, 46), -0.35, -0.55), ((63, 140, 255), 0, 0))):
        o = box((1.1, 0.12, 1.5), (0, 0, 0), mat(col, 0.45, coat=0.4), 0.1)
        o.location = (x, 0.3 - 0.15 * i, 0.8 - abs(x) * 0.15); o.rotation_euler = (0, rot, 0)
    prism(star(0.32, 0.14), 0.06, (0, -0.32, 0.85), mat((255, 236, 120)), ol=0.02, bevel=0.02)

def sword(rot):
    steel = mat((225, 232, 250), 0.2, 0.6)
    parts = [
        box((0.36, 0.1, 1.45), (0, 0, 0.98), steel, 0.05, ol=0.035),
        box((0.95, 0.24, 0.2), (0, 0, 0.22), mat(GOLD, 0.3, 0.4), 0.06, ol=0.035),
        cyl(0.11, 0.5, (0, 0, -0.1), mat((140, 70, 20)), ol=0.035),
        ball(0.16, (0, 0, -0.4), mat(GOLD, 0.3, 0.4)),
        cyl(0.25, 0.3, (0, 0, 1.85), steel, r2=0.0, verts=4, ol=0.035, smooth=False, rot=(0, 0, math.pi / 4)),
    ]
    piv = bpy.data.objects.new('piv', None); bpy.context.scene.collection.objects.link(piv)
    for p in parts: p.parent = piv
    for p in parts: p.location.z -= 1.0
    piv.location = (0, 0.12 if rot > 0 else 0, 1.0); piv.rotation_euler = (0, rot, 0)

def nav_battle():
    sword(0.75); sword(-0.75)

def nav_rank():
    for x, h, col in ((-0.9, 0.9, (200, 210, 230)), (0, 1.3, (255, 200, 50)), (0.9, 0.65, (230, 130, 50))):
        box((0.85, 0.85, h), (x, 0, h / 2), mat(col, 0.45, coat=0.3), 0.08)
    prism(star(0.42, 0.18), 0.16, (0, 0, 1.85), mat((255, 236, 120), 0.3), bevel=0.03, ol=0.03)

def gift():
    """Speeltijd-cadeau: roze doos met gouden lint en grote strik (anders dan de groene gratis box)."""
    mb = mat((255, 92, 170), 0.5, coat=0.35); my = mat((255, 214, 64), 0.35, 0.2)
    box((1.5, 1.5, 1.25), (0, 0, 0.62), mb, 0.1)
    box((1.64, 1.64, 0.38), (0, 0, 1.4), mb, 0.1)
    box((0.3, 1.66, 1.3), (0, 0, 0.66), my, 0.04, ol=0.03)
    box((1.66, 0.3, 1.3), (0, 0, 0.66), my, 0.04, ol=0.03)
    box((0.32, 1.7, 0.42), (0, 0, 1.4), my, 0.04, ol=0.03)
    box((1.7, 0.32, 0.42), (0, 0, 1.4), my, 0.04, ol=0.03)
    for s in (-1, 1):
        o = ball(0.42, (s * 0.42, 0, 1.92), my, (1.0, 0.45, 0.62))
        o.rotation_euler = (0, s * -0.55, 0)
    ball(0.17, (0, -0.02, 1.8), my)
    for s in (-1, 1):
        prism([(-0.1, 0), (0.1, 0), (0.18 * s + 0.05, -0.5), (0.18 * s - 0.12, -0.45)], 0.08, (s * 0.12, -0.86, 1.3), my, bevel=0.02, ol=0.025)

def calendar():
    """Dagelijkse beloning: scheurkalender met rode kop, ringen en een gouden ster."""
    page = mat((248, 246, 238), 0.55); red = mat((236, 58, 74), 0.45, coat=0.3)
    box((1.8, 0.42, 1.7), (0, 0, 0.85), page, 0.1)
    box((1.86, 0.48, 0.55), (0, 0, 1.62), red, 0.1)
    for x in (-0.5, 0.5):
        torus(0.16, 0.06, (x, 0, 2.0), mat((205, 210, 225), 0.25, 0.7), rot=(0, math.pi / 2, 0), ol=0.025)
    for i in range(3):
        for j in range(2):
            box((0.32, 0.06, 0.22), (-0.5 + i * 0.5, -0.23, 0.95 - j * 0.36), mat((206, 214, 236), 0.6), 0.03, ol=0.015)
    prism(star(0.5, 0.22), 0.14, (0.42, -0.3, 0.55), mat(GOLD, 0.3, 0.35), rot=(0, 0, 0), bevel=0.04, ol=0.03)

def gold_pile():
    g = mat((250, 190, 30), 0.6, 0.1); e = mat((236, 150, 18), 0.75, 0.0)
    spots = [(-0.7, 0, 0.16), (0.55, 0.2, 0.16), (0, -0.4, 0.16), (-0.25, 0.25, 0.48), (0.3, -0.2, 0.48), (0.0, 0.05, 0.8)]
    for x, y, z in spots:
        cyl(0.62, 0.26, (x, y, z), g, bevel=0.08, verts=48)
        cyl(0.46, 0.28, (x, y, z), e, bevel=0.03, verts=48, ol=0.02)
    o = cyl(0.62, 0.26, (0.95, -0.55, 0.62), g, rot=(math.pi / 2, 0.25, 0.2), bevel=0.08, verts=48)
    prism(star(0.3, 0.13), 0.3, (0.95, -0.55, 0.62), mat((255, 230, 120), 0.25, 0.3), rot=(0, 0.25, 0.2), bevel=0.03, ol=0.02)

def gem_pile():
    m = mat((60, 225, 120), 0.12, coat=1)
    for x, z, s in ((-0.75, 0.55, 0.62), (0.75, 0.55, 0.62), (0, 0.85, 0.85)):
        cyl(1.0 * s, 0.45 * s, (x, -abs(x) * 0.3, z + 0.22 * s), m, r2=0.62 * s, verts=8, bevel=0, smooth=False)
        cyl(1.0 * s, 1.0 * s, (x, -abs(x) * 0.3, z - 0.5 * s), m, r2=0.0, verts=8, bevel=0, rot=(math.pi, 0, 0), smooth=False)

# ------------------------------------------------------------------ instellingen en profiel (menu-atlas)
def gear_points(r_out, r_in, teeth):
    pts = []
    for i in range(teeth):
        a0 = 2 * math.pi * i / teeth
        step = 2 * math.pi / teeth
        for k, r in ((0.0, r_in), (0.12, r_out), (0.38, r_out), (0.5, r_in)):
            a = a0 + step * k
            pts.append((r * math.sin(a), r * math.cos(a)))
        pts.append((r_in * math.sin(a0 + step * 0.75), r_in * math.cos(a0 + step * 0.75)))
    return pts

def gear():
    steel = mat((214, 224, 246), 0.3, 0.35, coat=0.4)
    prism(gear_points(1.0, 0.78, 8), 0.42, (0, 0, 0), steel, bevel=0.05)
    cyl(0.42, 0.5, (0, 0, 0), mat((70, 120, 230), 0.35, coat=0.6), rot=(math.pi / 2, 0, 0), bevel=0.06, ol=0.03)
    cyl(0.2, 0.56, (0, 0, 0), mat((36, 52, 120), 0.5), rot=(math.pi / 2, 0, 0), bevel=0.03, ol=0.02)

def note():
    m = mat((190, 96, 255), 0.35, coat=0.6)
    for x, z in ((-0.55, -0.55), (0.55, -0.35)):
        ball(0.36, (x, 0, z), m, (1.25, 0.8, 0.9))
        box((0.14, 0.16, 1.45), (x + 0.36, 0, z + 0.7), m, 0.05, ol=0.035)
    box((1.26, 0.18, 0.32), (0.36, 0, 0.98), m, 0.06, rot=(0, -0.18, 0), ol=0.035)

def speaker():
    body = mat((255, 176, 40), 0.35, 0.2, coat=0.5)
    box((0.5, 0.6, 0.7), (-0.55, 0, 0), body, 0.08)
    cyl(0.75, 0.6, (-0.1, 0, 0), body, r2=0.3, rot=(0, -math.pi / 2, 0), bevel=0.05)
    cyl(0.55, 0.1, (0.22, 0, 0), mat((120, 60, 20), 0.6), rot=(0, math.pi / 2, 0), bevel=0.02, ol=0.02)
    wave = mat((120, 210, 255), 0.3, coat=0.5)
    for R in (0.55, 0.95):
        torus(R, 0.1, (0.3, 0, 0), wave, rot=(math.pi / 2, math.pi / 2, 0), arc=True)

def bell():
    g = mat((255, 200, 50), 0.25, 0.5, coat=0.4)
    cyl(0.95, 1.1, (0, 0, 0.75), g, r2=0.45, bevel=0.08)
    ball(0.5, (0, 0, 1.3), g, (1, 1, 0.8))
    torus(0.95, 0.1, (0, 0, 0.22), g)
    ball(0.2, (0, 0, 0.0), mat((200, 110, 30), 0.4))
    torus(0.2, 0.06, (0, 0, 1.78), g, rot=(math.pi / 2, 0, 0))

def medal():
    for s, col in ((-1, (60, 140, 255)), (1, (255, 80, 110))):
        o = box((0.5, 0.1, 1.2), (s * 0.25, 0.1, 0.9), mat(col, 0.5), 0.04, rot=(0, s * 0.35, 0), ol=0.03)
    cyl(0.62, 0.22, (0, 0, 0), mat((255, 200, 50), 0.25, 0.5, coat=0.4), rot=(math.pi / 2, 0, 0), bevel=0.06, verts=64)
    prism(star(0.36, 0.16), 0.26, (0, 0, 0), mat((255, 240, 150), 0.3, 0.3), bevel=0.03, ol=0.025)

def deck_cards():
    nav_cards()

ITEMS = {
    'chest_golden': (lambda: chest_box('golden', handle=True), (0, 0, 0.8)),
    'chest_snack': (lambda: chest_box('snack'), (0, 0, 0.7)),
    'chest_crown': (lambda: chest_box('crown', emblem='crown'), (0, 0, 0.7)),
    'chest_fridge': (fridge, (0, 0, 1.15)),
    'chest_pizza': (pizza, (0, 0, 0.5)),
    'chest_free': (free_box, (0, 0, 0.9)),
    'crownBigOn': (lambda: crown(True), (0, 0, 0.65)),
    'crownBigOff': (lambda: crown(False), (0, 0, 0.65)),
    'coin': (coin, (0, 0, 0)),
    'gem': (gem, (0, 0, 0)),
    'trophy': (trophy, (0, 0, 1.1)),
    'shieldBig': (shield, (0, 0, 0)),
    'nav_cards': (nav_cards, (0, 0, 0.8)),
    'nav_battle': (nav_battle, (0, 0, 1.0)),
    'nav_rank': (nav_rank, (0, 0, 0.9)),
    'gift': (gift, (0, 0, 1.05)),
    'calendar': (calendar, (0, 0, 1.05)),
    'gold_pile': (gold_pile, (0, 0, 0.45)),
    'gem_pile': (gem_pile, (0, 0, 0.5)),
    'gear': (gear, (0, 0, 0)),
    'note': (note, (0, 0, 0.35)),
    'speaker': (speaker, (0, 0, 0)),
    'bell': (bell, (0, 0, 0.85)),
    'medal': (medal, (0, 0, 0.35)),
}
VIEW = {  # (elev, azim) per icoon: platte dingen recht van voren
    'coin': (8, -14), 'gem': (18, -10), 'shieldBig': (6, -10), 'nav_cards': (6, -8), 'nav_battle': (6, 0),
    'nav_rank': (16, -14), 'trophy': (10, -14), 'crownBigOn': (12, -14), 'crownBigOff': (12, -14),
    'calendar': (12, -18), 'gem_pile': (14, -6),
    'gear': (10, -12), 'note': (6, -8), 'speaker': (8, -22), 'bell': (10, -14), 'medal': (6, -8),
}

if __name__ == '__main__':
    names = [a for a in sys.argv[1:] if a in ITEMS] or list(ITEMS)
    for n in names:
        reset()
        build, target = ITEMS[n]
        build()
        elev, azim = VIEW.get(n, (22, -26))
        stage(target, elev, azim)
        render(n)
        print('ok', n)
