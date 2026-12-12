import bpy, bmesh, math, os
import os
HERE = os.path.dirname(os.path.abspath(__file__))
from mathutils import Vector, Matrix

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def mat(name, rgb, rough=0.8, metal=0.0, emit=0.0):
    m = bpy.data.materials.get(name)
    if m: return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*srgb(rgb), 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    m.diffuse_color = (*srgb(rgb), 1)
    return m

def srgb(rgb):
    def c(v):
        v = v / 255.0
        return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4
    return tuple(c(v) for v in rgb)

def finish(obj, material, bevel=0.0, segs=2, subsurf=0, smooth=True, name=None):
    if name: obj.name = name
    obj.data.materials.clear()
    obj.data.materials.append(material)
    if bevel > 0:
        m = obj.modifiers.new("bev", "BEVEL"); m.width = bevel; m.segments = segs; m.limit_method = 'ANGLE'
    if subsurf:
        m = obj.modifiers.new("sub", "SUBSURF"); m.levels = subsurf; m.render_levels = subsurf
    if smooth:
        for p in obj.data.polygons: p.use_smooth = True
    return obj

def active():
    return bpy.context.active_object

def cube(size, loc, rot=(0,0,0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = active(); o.scale = size; apply(o); return o

def cyl(r, depth, loc, verts=32, rot=(0,0,0), r2=None):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=depth, location=loc, rotation=rot)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r2, depth=depth, location=loc, rotation=rot)
    o = active(); apply(o); return o

def sphere(r, loc, scale=(1,1,1), seg=24, ring=16, rot=(0,0,0)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=ring, radius=r, location=loc, rotation=rot)
    o = active(); o.scale = scale; apply(o); return o

def torus(R, r, loc, rot=(0,0,0), maj=48, mn=12):
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, location=loc, rotation=rot, major_segments=maj, minor_segments=mn)
    o = active(); apply(o); return o

def apply(o):
    bpy.ops.object.select_all(action='DESELECT')
    o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)

def apply_mods(objs):
    for o in objs:
        bpy.context.view_layer.objects.active = o
        for m in list(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=m.name)

def join(objs, name):
    apply_mods(objs)
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    o = active(); o.name = name; o.data.name = name
    return o

def tri_count(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)

def bake_to_texture(obj, size, path, ao_strength=0.6, dark=0.35, ao_distance=0.6):
    """Bake base color * soft AO into one texture with a fresh UV map, then replace materials by one textured material."""
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = int(os.environ.get("BAKE_SAMPLES", "64"))
    # UV unwrap
    bpy.ops.object.select_all(action='DESELECT'); obj.select_set(True); bpy.context.view_layer.objects.active = obj
    me = obj.data
    while me.uv_layers: me.uv_layers.remove(me.uv_layers[0])
    me.uv_layers.new(name="UVMap")
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.004)
    bpy.ops.uv.pack_islands(margin=0.004)
    bpy.ops.object.mode_set(mode='OBJECT')
    dark_f = dark
    img = bpy.data.images.new(obj.name + "_tex", size, size)
    # Insert AO mix into each material, then bake diffuse color via EMIT trick
    for m in me.materials:
        nt = m.node_tree
        b = nt.nodes["Principled BSDF"]
        col = b.inputs["Base Color"].default_value[:]
        ao = nt.nodes.new("ShaderNodeAmbientOcclusion"); ao.inputs["Distance"].default_value = ao_distance; ao.samples = 16
        ao.inputs["Color"].default_value = col
        mix = nt.nodes.new("ShaderNodeMix"); mix.data_type = 'RGBA'; mix.blend_type = 'MULTIPLY'
        mix.inputs[0].default_value = ao_strength
        mix.inputs[6].default_value = col
        nt.links.new(ao.outputs["AO"], mix.inputs[7])
        # convert AO float to color -> lighten: use AO as factor of multiply between col and col*0.35
        dark = tuple(c * dark_f for c in col[:3]) + (1,)
        mix2 = nt.nodes.new("ShaderNodeMix"); mix2.data_type = 'RGBA'
        mix2.inputs[6].default_value = dark; mix2.inputs[7].default_value = col
        pw = nt.nodes.new("ShaderNodeMath"); pw.operation = 'POWER'; pw.inputs[1].default_value = ao_strength
        nt.links.new(ao.outputs["AO"], pw.inputs[0])
        nt.links.new(pw.outputs[0], mix2.inputs[0])
        em = nt.nodes.new("ShaderNodeEmission")
        nt.links.new(mix2.outputs[2], em.inputs["Color"])
        out = nt.nodes["Material Output"]
        nt.links.new(em.outputs[0], out.inputs["Surface"])
        tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = img
        for n in nt.nodes: n.select = False
        tn.select = True; nt.nodes.active = tn
    scene.cycles.bake_type = 'EMIT'
    scene.render.bake.margin = 8
    bpy.ops.object.bake(type='EMIT')
    img.filepath_raw = path; img.file_format = 'PNG'; img.save()
    # single textured material
    tm = bpy.data.materials.new(obj.name + "_mat"); tm.use_nodes = True
    nt = tm.node_tree; b = nt.nodes["Principled BSDF"]
    tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = img
    nt.links.new(tn.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.9
    me.materials.clear(); me.materials.append(tm)
    return img

def tube(points, radii, material, res=10, bres=6):
    cu = bpy.data.curves.new("t", 'CURVE'); cu.dimensions = '3D'; cu.bevel_depth = 1.0; cu.bevel_resolution = bres; cu.use_fill_caps = True
    sp = cu.splines.new('NURBS'); sp.points.add(len(points)-1)
    for p, co, r in zip(sp.points, points, radii):
        p.co = (*co, 1); p.radius = r
    sp.use_endpoint_u = True; sp.order_u = min(4, len(points)); sp.resolution_u = res
    o = bpy.data.objects.new("t", cu); bpy.context.scene.collection.objects.link(o)
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.object.convert(target='MESH'); o = bpy.context.active_object
    return finish(o, material)

