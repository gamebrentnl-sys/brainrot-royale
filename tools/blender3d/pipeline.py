"""Bake a multi-part model into one texture, split it back into named parts, export FBX and rig data.

A model script builds a dict {part_name: [objects]} and optional rig info per part:
  rig = {part_name: {"role": "Throw"|"Walk"|..., "hinge": (x,y,z) blender coords, "axis": (x,y,z), "phase": n}}
Roblox coords after export: (X, Y, Z) = (-x, z, y); front = -Z. Hinges are written normalized:
(position - bbox bottom-center) / bbox height, so ImportedModels can scale them with the model.
"""
import json, math, os
import bpy, bmesh
from mathutils import Vector
from common import join, bake_to_texture, tri_count, apply


def build_model(name, groups, rig, outdir, tex_size=1024, team_parts=(), **bake_kw):
    os.makedirs(outdir, exist_ok=True)
    joined = {}
    for part, objs in groups.items():
        o = join(objs, part)
        vg = o.vertex_groups.new(name="grp_" + part)
        vg.add([v.index for v in o.data.vertices], 1.0, 'REPLACE')
        joined[part] = o
    # Team parts get their own small texture so Roblox can tint them (Color multiplies the texture).
    main = [p for p in joined if p not in team_parts]
    whole = join([joined[p] for p in main], name)
    bake_to_texture(whole, tex_size, os.path.join(outdir, name + ".png"), **bake_kw)
    for p in team_parts:
        bake_to_texture(joined[p], 256, os.path.join(outdir, name + "_" + p + ".png"), **bake_kw)
    # split by vertex group
    result = {p: joined[p] for p in team_parts}
    for p in main:
        bpy.ops.object.select_all(action='DESELECT')
        whole.select_set(True); bpy.context.view_layer.objects.active = whole
        if len(main) == 1 or p == main[-1]:
            whole.name = p; whole.data.name = p; result[p] = whole
            break
        bpy.ops.object.mode_set(mode='EDIT')
        bpy.ops.mesh.select_all(action='DESELECT')
        whole.vertex_groups.active_index = whole.vertex_groups["grp_" + p].index
        bpy.ops.object.vertex_group_select()
        bpy.ops.mesh.separate(type='SELECTED')
        bpy.ops.object.mode_set(mode='OBJECT')
        new = [o for o in bpy.context.selected_objects if o != whole][0]
        new.name = p; new.data.name = p; result[p] = new
    for o in result.values():
        for vg in list(o.vertex_groups): o.vertex_groups.remove(vg)
    # bbox in blender coords
    pts = [o.matrix_world @ v.co for o in result.values() for v in o.data.vertices]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    height = hi.z - lo.z
    cx, cy = (lo.x + hi.x) / 2, (lo.y + hi.y) / 2
    def to_rbx(p):  # normalized roblox model-local
        return [round(-(p[0] - cx) / height, 4), round((p[2] - lo.z) / height, 4), round((p[1] - cy) / height, 4)]
    def axis_rbx(a):
        return [round(-a[0], 4), round(a[2], 4), round(a[1], 4)]
    rigout = {}
    for p, info in (rig or {}).items():
        rigout[p] = {"Role": info["role"], "Hinge": to_rbx(info["hinge"]), "Axis": axis_rbx(info["axis"]), "Phase": info.get("phase", 0)}
    tris = {p: tri_count(o) for p, o in result.items()}
    print("parts", tris, "total", sum(tris.values()))
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(outdir, name + "_baked.blend"))
    export(os.path.join(outdir, name + ".fbx"))
    with open(os.path.join(outdir, name + "_rig.json"), "w") as f:
        json.dump({"Model": name, "Width": round(max(hi.x - lo.x, hi.y - lo.y) / height, 4), "Parts": rigout}, f, indent=1)
    return result


def export(path):
    for o in list(bpy.data.objects):
        if o.type != 'MESH': bpy.data.objects.remove(o)
    bpy.ops.object.select_all(action='DESELECT')
    for o in bpy.data.objects:
        o.rotation_euler = (0, 0, math.pi); o.select_set(True)
        bpy.context.view_layer.objects.active = o
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=False)
    for img in bpy.data.images:
        if img.filepath_raw: img.filepath = img.filepath_raw
    bpy.ops.export_scene.fbx(filepath=path, axis_forward='-Z', axis_up='Y', path_mode='COPY', embed_textures=True,
                             mesh_smooth_type='FACE', apply_scale_options='FBX_SCALE_ALL', bake_anim=False)
    # undo the rotation in the open scene (for renders)
    for o in bpy.data.objects:
        o.rotation_euler = (0, 0, math.pi)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=False)
