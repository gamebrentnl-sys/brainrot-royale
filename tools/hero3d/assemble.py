"""Step 4: PBR materials, rig + skin weights, preview renders, FBX export for Roblox.

    /tmp/bpyenv/bin/python assemble.py [bakedir] [texdir] [outdir] [hero]

Output in outdir: <Name>.fbx (meshes Head, Body, TeamColor + armature, textures embedded),
renders (front, threequarter, side, back, sheet, pose test) and <Name>.blend.
"""
import importlib
import math
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Euler, Vector  # noqa: E402

import bl  # noqa: E402


def load_img(path, non_color):
    img = bpy.data.images.load(path, check_existing=True)
    if non_color:
        img.colorspace_settings.name = "Non-Color"
    return img


def pbr_material(name, tex, prefix, tint=None):
    m = bpy.data.materials.new(name)
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs[0], out.inputs["Surface"])

    def tex_node(kind, non_color):
        n = nt.nodes.new("ShaderNodeTexImage")
        n.image = load_img(os.path.join(tex, f"{prefix}_{kind}.png"), non_color)
        n.label = kind
        return n

    c = tex_node("Color", False)
    if tint is not None:
        mixn = nt.nodes.new("ShaderNodeMix")
        mixn.data_type = "RGBA"
        mixn.blend_type = "MULTIPLY"
        mixn.inputs["Factor"].default_value = 1.0
        nt.links.new(c.outputs["Color"], mixn.inputs[6])
        mixn.inputs[7].default_value = (*bl.srgb_to_lin(tint), 1)
        nt.links.new(mixn.outputs[2], bsdf.inputs["Base Color"])
    else:
        nt.links.new(c.outputs["Color"], bsdf.inputs["Base Color"])
    r = tex_node("Roughness", True)
    nt.links.new(r.outputs["Color"], bsdf.inputs["Roughness"])
    mt = tex_node("Metalness", True)
    nt.links.new(mt.outputs["Color"], bsdf.inputs["Metallic"])
    n = tex_node("Normal", True)
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(n.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    bsdf.inputs["Specular IOR Level"].default_value = 0.35
    return m


def build_armature(hero):
    arm = bpy.data.armatures.new("Rig")
    ob = bpy.data.objects.new(hero.NAME + "Rig", arm)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    eb = {}
    for name, head, tail, parent in hero.BONES:
        b = arm.edit_bones.new(name)
        b.head = Vector(head)
        b.tail = Vector(tail)
        if parent:
            b.parent = eb[parent]
            b.use_connect = False
        b.use_deform = name != "Root"
        eb[name] = b
    bpy.ops.object.mode_set(mode="OBJECT")
    return ob


def rig(meshes, arm_ob):
    bpy.ops.object.select_all(action="DESELECT")
    for m in meshes:
        m.select_set(True)
    arm_ob.select_set(True)
    bpy.context.view_layer.objects.active = arm_ob
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    for m in meshes:
        bpy.ops.object.select_all(action="DESELECT")
        m.select_set(True)
        bpy.context.view_layer.objects.active = m
        bpy.ops.object.vertex_group_clean(group_select_mode="ALL", limit=0.01)
        bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
        bpy.ops.object.vertex_group_normalize_all(lock_active=False)
        # every vertex must belong to at least one bone
        unweighted = sum(1 for v in m.data.vertices if len(v.groups) == 0)
        print(f"  {m.name}: {len(m.vertex_groups)} bone groups, unweighted verts: {unweighted}", flush=True)


def stage(sc, ground=True):
    bl.studio(sc, strength=1.0, bg=(0.22, 0.25, 0.34))
    if ground:
        bpy.ops.mesh.primitive_plane_add(size=30, location=(0, 0, 0))
        g = bpy.context.active_object
        g.name = "ShadowCatcher"
        g.is_shadow_catcher = True


def gradient_bg(size, top=(70, 84, 120), bottom=(28, 32, 48)):
    from PIL import Image

    w, h = size
    t = np.linspace(0, 1, h)[:, None, None]
    a = np.array(top, float) * (1 - t) + np.array(bottom, float) * t
    # soft vignette
    yy, xx = np.mgrid[0:h, 0:w]
    r = np.sqrt(((xx - w / 2) / w) ** 2 + ((yy - h * 0.55) / h) ** 2)
    a = a * (1.08 - 0.5 * r[..., None] ** 1.6)
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).convert("RGBA")


def composite(path_rgba, out_path):
    from PIL import Image

    fg = Image.open(path_rgba).convert("RGBA")
    bg = gradient_bg(fg.size)
    bg.alpha_composite(fg)
    bg.convert("RGB").save(out_path)


def render_views(sc, outdir, size, samples, prefix="", target_z=1.0, dist=6.2, lens=70):
    paths = []
    for v, (az, el) in bl.VIEWS.items():
        for o in [o for o in bpy.data.objects if o.type == "CAMERA"]:
            bpy.data.objects.remove(o)
        bl.view_cam(sc, az, el, dist=dist, target=(0, 0, target_z), lens=lens)
        raw = os.path.join(outdir, f"_raw_{prefix}{v}.png")
        bl.render(sc, raw, size=size, samples=samples, transparent=True)
        p = os.path.join(outdir, f"{prefix}{v}.png")
        composite(raw, p)
        os.remove(raw)
        paths.append(p)
    return paths


def sheet(paths, out, labels):
    from PIL import Image, ImageDraw, ImageFont

    ims = [Image.open(p) for p in paths]
    w, h = ims[0].size
    s = Image.new("RGB", (w * len(ims), h + 70), (22, 24, 34))
    d = ImageDraw.Draw(s)
    try:
        font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 34)
    except Exception:
        font = ImageFont.load_default()
    for i, (im, lab) in enumerate(zip(ims, labels)):
        s.paste(im, (i * w, 0))
        tw = d.textlength(lab, font=font)
        d.text((i * w + (w - tw) / 2, h + 16), lab, fill=(235, 235, 240), font=font)
    s.save(out)


def pose_test(arm_ob):
    """A punch pose to show the rig and the skin weights work."""
    pb = arm_ob.pose.bones
    arm_ob.data.pose_position = "POSE"
    for b in pb:
        b.rotation_mode = "XYZ"
    pb["UpperArm.R"].rotation_euler = Euler((math.radians(-70), 0, math.radians(-20)))
    pb["LowerArm.R"].rotation_euler = Euler((math.radians(-60), 0, 0))
    pb["UpperArm.L"].rotation_euler = Euler((math.radians(30), 0, math.radians(15)))
    pb["LowerArm.L"].rotation_euler = Euler((math.radians(-50), 0, 0))
    pb["Chest"].rotation_euler = Euler((0, 0, math.radians(18)))
    pb["Head"].rotation_euler = Euler((0, 0, math.radians(-12)))
    pb["UpperLeg.L"].rotation_euler = Euler((math.radians(25), 0, 0))
    pb["LowerLeg.L"].rotation_euler = Euler((math.radians(-35), 0, 0))
    pb["UpperLeg.R"].rotation_euler = Euler((math.radians(-15), 0, 0))


def export_fbx(objs, arm_ob, path):
    # Roblox front = -Z. Blender +Y exports as -Z, so turn the character (facing -Y) around first.
    bpy.ops.object.select_all(action="DESELECT")
    arm_ob.rotation_euler = (0, 0, math.pi)
    for o in objs + [arm_ob]:
        o.select_set(True)
    bpy.context.view_layer.objects.active = arm_ob
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    for img in bpy.data.images:
        if img.filepath_raw:
            img.filepath = img.filepath_raw
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs + [arm_ob]:
        o.select_set(True)
    bpy.ops.export_scene.fbx(
        filepath=path, use_selection=True, axis_forward="-Z", axis_up="Y", path_mode="COPY", embed_textures=True,
        mesh_smooth_type="FACE", apply_scale_options="FBX_SCALE_ALL", bake_anim=False, add_leaf_bones=False,
        use_armature_deform_only=False, armature_nodetype="NULL", primary_bone_axis="Y", secondary_bone_axis="X",
        use_tspace=True, object_types={"ARMATURE", "MESH"},
    )


def main():
    bake = sys.argv[1] if len(sys.argv) > 1 else "/tmp/hero/bake"
    tex = sys.argv[2] if len(sys.argv) > 2 else "/tmp/hero/tex"
    out = sys.argv[3] if len(sys.argv) > 3 else "/tmp/hero/out"
    hero = importlib.import_module(sys.argv[4] if len(sys.argv) > 4 else "solar_striker")
    size = int(os.environ.get("RENDER_SIZE", "1200"))
    samples = int(os.environ.get("RENDER_SAMPLES", "64"))
    os.makedirs(out, exist_ok=True)
    t0 = time.time()
    bpy.ops.wm.open_mainfile(filepath=os.path.join(bake, "lowpoly.blend"))
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.use_denoising = True
    sc.view_settings.view_transform = "Standard"
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    for o in meshes:
        o.data.materials.clear()
        tint = hero.PREVIEW_TEAM if o.name == "TeamColor" else None
        o.data.materials.append(pbr_material(f"M_{o.name}", tex, o.name, tint=tint))
    tris = {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in meshes}
    print("tris:", tris, "total", sum(tris.values()), flush=True)

    arm_ob = build_armature(hero)
    rig(meshes, arm_ob)
    arm_ob.hide_render = True

    stage(sc)
    labels = {"front": "Voor", "threequarter": "Driekwart", "side": "Zij", "back": "Achter"}
    paths = render_views(sc, out, (size, size), samples)
    sheet(paths, os.path.join(out, "sheet.png"), [labels[k] for k in bl.VIEWS])
    # close-up of the face
    for o in [o for o in bpy.data.objects if o.type == "CAMERA"]:
        bpy.data.objects.remove(o)
    bl.view_cam(sc, -22, 6, dist=2.2, target=(0, 0, 1.56), lens=70)
    bl.render(sc, os.path.join(out, "_raw_face.png"), size=(size, size), samples=samples, transparent=True)
    composite(os.path.join(out, "_raw_face.png"), os.path.join(out, "face.png"))
    os.remove(os.path.join(out, "_raw_face.png"))
    # pose test (rig + weights)
    pose_test(arm_ob)
    for o in [o for o in bpy.data.objects if o.type == "CAMERA"]:
        bpy.data.objects.remove(o)
    bl.view_cam(sc, -30, 8, dist=6.2, target=(0, 0, 1.0), lens=70)
    bl.render(sc, os.path.join(out, "_raw_pose.png"), size=(size, size), samples=samples, transparent=True)
    composite(os.path.join(out, "_raw_pose.png"), os.path.join(out, "pose_test.png"))
    os.remove(os.path.join(out, "_raw_pose.png"))
    for b in arm_ob.pose.bones:
        b.rotation_euler = (0, 0, 0)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, f"{hero.NAME}.blend"))

    # export: plain materials (the team colour is applied in the game)
    tm = bpy.data.objects.get("TeamColor")
    if tm is not None:
        tm.data.materials.clear()
        tm.data.materials.append(pbr_material("M_TeamColor_export", tex, "TeamColor"))
    sg = bpy.data.objects.get("ShadowCatcher")
    if sg:
        bpy.data.objects.remove(sg)
    export_fbx(meshes, arm_ob, os.path.join(out, f"{hero.NAME}.fbx"))
    print(f"assemble done in {time.time() - t0:.0f} s -> {out}", flush=True)


if __name__ == "__main__":
    main()
