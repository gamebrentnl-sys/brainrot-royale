import sys, math
import os
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bpy
src, out = sys.argv[-2], sys.argv[-1]
bpy.ops.wm.open_mainfile(filepath=src)
for o in list(bpy.data.objects):
    if o.type != 'MESH' or o.name == "Ground": bpy.data.objects.remove(o)
for o in bpy.data.objects:
    # Front of the model faces Blender -Y; rotate so it faces +Y (exports as -Z = Roblox front).
    o.rotation_euler = (0, 0, math.pi)
    bpy.context.view_layer.objects.active = o; o.select_set(True)
bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
for img in bpy.data.images:
    if img.filepath_raw: img.filepath = img.filepath_raw
bpy.ops.export_scene.fbx(filepath=out, use_selection=False, axis_forward='-Z', axis_up='Y',
    path_mode='COPY', embed_textures=True, mesh_smooth_type='FACE', apply_scale_options='FBX_SCALE_ALL', bake_anim=False)
print("exported", out)
