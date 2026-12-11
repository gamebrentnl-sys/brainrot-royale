import sys, math
import os
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bpy
from mathutils import Vector
def render(path, target=(0,0,0.8), dist=4.2, elev=32, azim=-35, size=640, samples=48, ortho=None):
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'; sc.cycles.device='CPU'; sc.cycles.samples = samples
    sc.render.resolution_x = size; sc.render.resolution_y = size
    sc.render.film_transparent = False
    w = bpy.data.worlds.new("w") if not sc.world else sc.world; sc.world = w
    w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.55,0.6,0.7,1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    # ground
    if "Ground" not in bpy.data.objects:
        bpy.ops.mesh.primitive_plane_add(size=30, location=(0,0,0)); g = bpy.context.active_object; g.name="Ground"
        gm = bpy.data.materials.new("g"); gm.use_nodes=True; gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value=(0.35,0.55,0.25,1); g.data.materials.append(gm)
    sun = bpy.data.lights.new("sun","SUN"); sun.energy = 3.5; sun.angle = 0.3
    so = bpy.data.objects.new("sun", sun); sc.collection.objects.link(so); so.rotation_euler = (math.radians(50), 0, math.radians(-30))
    cam = bpy.data.cameras.new("cam"); co = bpy.data.objects.new("cam", cam); sc.collection.objects.link(co); sc.camera = co
    t = Vector(target); e = math.radians(elev); a = math.radians(azim)
    co.location = t + Vector((math.sin(a)*math.cos(e), -math.cos(a)*math.cos(e), math.sin(e))) * dist
    d = t - co.location; co.rotation_euler = d.to_track_quat('-Z','Y').to_euler()
    cam.lens = 50
    sc.view_settings.view_transform = 'Standard'
    sc.render.filepath = path; bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(so); bpy.data.objects.remove(co)
if __name__ == "__main__":
    bpy.ops.wm.open_mainfile(filepath=sys.argv[-2])
    render(sys.argv[-1])
