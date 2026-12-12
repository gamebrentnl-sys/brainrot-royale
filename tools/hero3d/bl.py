"""Blender helpers shared by the hero scripts (bpy 5.x, Cycles on CPU)."""
import math
import os

import bpy
import bmesh  # noqa: F401  (import after bpy)
import numpy as np
from mathutils import Vector


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.use_denoising = True
    try:
        sc.cycles.denoiser = "OPENIMAGEDENOISE"
    except Exception:
        pass
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    try:
        sc.render.compositor_device = "CPU"
    except Exception:
        pass
    if sc.world is None:
        sc.world = bpy.data.worlds.new("World")
    return sc


def srgb_to_lin(c):
    c = np.asarray(c, float) / 255.0
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def mesh_from_arrays(name, verts, faces, smooth=True):
    me = bpy.data.meshes.new(name)
    me.vertices.add(len(verts))
    me.vertices.foreach_set("co", np.asarray(verts, np.float32).ravel())
    nf = len(faces)
    me.loops.add(nf * 3)
    me.loops.foreach_set("vertex_index", np.asarray(faces, np.int32).ravel())
    me.polygons.add(nf)
    me.polygons.foreach_set("loop_start", np.arange(0, nf * 3, 3, dtype=np.int32))
    me.update(calc_edges=True)
    me.validate()
    if smooth:
        me.shade_smooth()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def set_vertex_colors(ob, cols_lin, name="Col"):
    """cols_lin: (nverts, 3) linear colours -> point colour attribute."""
    me = ob.data
    attr = me.color_attributes.new(name, "FLOAT_COLOR", "POINT")
    rgba = np.ones((len(me.vertices), 4), np.float32)
    rgba[:, :3] = cols_lin
    attr.data.foreach_set("color", rgba.ravel())
    me.color_attributes.active_color = attr
    return attr


def vcol_material(name, rough=0.6, attr="Col"):
    m = bpy.data.materials.new(name)
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    a = nt.nodes.new("ShaderNodeAttribute")
    a.attribute_name = attr
    nt.links.new(a.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = rough
    nt.links.new(bsdf.outputs[0], out.inputs["Surface"])
    return m


def look_at(ob, target):
    d = Vector(target) - ob.location
    ob.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()


def studio(sc, strength=1.0, bg=(0.16, 0.17, 0.22), key_dir=(-0.45, -1.0, 0.85)):
    """Soft studio light: big key front-left-top, fill right, rim from behind, light grey-blue world."""
    for o in [o for o in bpy.data.objects if o.type == "LIGHT"]:
        bpy.data.objects.remove(o)
    w = sc.world
    nt = w.node_tree
    bgn = nt.nodes.get("Background") or nt.nodes.new("ShaderNodeBackground")
    bgn.inputs["Color"].default_value = (*bg, 1)
    bgn.inputs["Strength"].default_value = 0.55 * strength
    outn = nt.nodes.get("World Output") or nt.nodes.new("ShaderNodeOutputWorld")
    nt.links.new(bgn.outputs[0], outn.inputs[0])

    def area(name, loc, energy, size, color=(1, 1, 1)):
        ld = bpy.data.lights.new(name, "AREA")
        ld.energy = energy * strength
        ld.size = size
        ld.color = color
        lo = bpy.data.objects.new(name, ld)
        sc.collection.objects.link(lo)
        lo.location = loc
        look_at(lo, (0, 0, 1.0))
        return lo

    k = Vector(key_dir).normalized() * 6
    area("Key", (k.x, k.y, 1.0 + k.z), 780, 3.2, (1.0, 0.93, 0.82))
    area("Fill", (5.0, -3.5, 1.6), 115, 6.0, (0.76, 0.84, 1.0))
    area("Rim", (1.8, 5.5, 3.4), 650, 2.5, (0.86, 0.93, 1.0))
    area("Top", (0, 0, 6.5), 140, 5.0, (1, 1, 1))


def camera(sc, loc, target, lens=85, ortho=None):
    cd = bpy.data.cameras.new("Cam")
    if ortho:
        cd.type = "ORTHO"
        cd.ortho_scale = ortho
    else:
        cd.lens = lens
    cd.clip_start = 0.05
    cd.clip_end = 500
    co = bpy.data.objects.new("Cam", cd)
    sc.collection.objects.link(co)
    co.location = loc
    look_at(co, target)
    sc.camera = co
    return co


def render(sc, path, size=(900, 900), samples=32, transparent=False):
    sc.render.resolution_x, sc.render.resolution_y = size
    sc.render.resolution_percentage = 100
    sc.cycles.samples = samples
    sc.render.film_transparent = transparent
    sc.render.image_settings.file_format = "PNG"
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    return path


VIEWS = {
    # name: azimuth in degrees (0 = front, camera at -Y), elevation
    "front": (0, 6),
    "threequarter": (-38, 10),
    "side": (-90, 6),
    "back": (180, 8),
}


def view_cam(sc, az, el, dist=7.5, target=(0, 0, 1.0), lens=70):
    a, e = math.radians(az), math.radians(el)
    loc = (dist * math.sin(a) * math.cos(e), -dist * math.cos(a) * math.cos(e), target[2] + dist * math.sin(e))
    return camera(sc, loc, target, lens=lens)
