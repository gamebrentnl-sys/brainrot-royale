"""In-game check: the hero on the baked arena, at game size, seen through the game camera.

Two copies: a blue one walking away from you (you see the back, like your own troops) and a red one
coming towards you (the front, like enemy troops). Arena textures are shown unlit, like in Roblox
(GameConfig.BakedArena: bright ambient + weak sun); the hero gets that ambient + weak sun.

    /tmp/bpyenv/bin/python render_ingame.py [hero.blend] [out.png] [hero]
"""
import importlib
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, HERE)

import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Vector  # noqa: E402

import bl  # noqa: E402

G, FW, FL = 0.6, 27.0, 48.0  # floor height, half width, half length (tools/arena3d/kit.py)
PITCH, FOV = 55.0, 14.0  # GameConfig.BakedArena
TILE, VISUAL_SCALE = 3.0, 1.5  # ArenaLayout.TileSize, CharacterModels.VisualScale
TEAM = {1: (60, 140, 255), 2: (240, 70, 80)}  # GameConfig.TeamColors


def fit_camera(pitch_deg, fov_deg, aspect, top=0.1, bottom=0.8):
    p = math.radians(pitch_deg)
    fwd = Vector((0, math.cos(p), -math.sin(p)))
    up = Vector((0, math.sin(p), math.cos(p)))
    tv = math.tan(math.radians(fov_deg) / 2)
    th = tv * aspect
    corners = [Vector((sx * FW, sy * FL, G)) for sx in (-1, 1) for sy in (-1, 1)]
    for dist in np.arange(100, 2000, 2.0):
        for fy in np.arange(-30, 30, 0.5):
            cam = Vector((0, fy, G)) - fwd * dist
            vs, us = [], []
            for c in corners:
                v = c - cam
                z = v.dot(fwd)
                vs.append((1 - v.dot(up) / z / tv) / 2)
                us.append(abs(v.x / z / th))
            if min(vs) >= top and max(vs) <= bottom and max(us) <= 0.97:
                return cam, dist
    raise RuntimeError("no camera fit")


def unlit_arena():
    for m in bpy.data.materials:
        nt = m.node_tree
        if nt is None:
            continue
        bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        out = next((n for n in nt.nodes if n.type == "OUTPUT_MATERIAL"), None)
        if not bsdf or not out or not bsdf.inputs["Base Color"].links:
            continue
        src = bsdf.inputs["Base Color"].links[0].from_socket
        em = nt.nodes.new("ShaderNodeEmission")
        nt.links.new(src, em.inputs["Color"])
        if bsdf.inputs["Alpha"].links:
            tr = nt.nodes.new("ShaderNodeBsdfTransparent")
            mx = nt.nodes.new("ShaderNodeMixShader")
            nt.links.new(bsdf.inputs["Alpha"].links[0].from_socket, mx.inputs["Fac"])
            nt.links.new(tr.outputs[0], mx.inputs[1])
            nt.links.new(em.outputs[0], mx.inputs[2])
            nt.links.new(mx.outputs[0], out.inputs["Surface"])
        else:
            nt.links.new(em.outputs[0], out.inputs["Surface"])


def append_hero(path, hero):
    with bpy.data.libraries.load(path, link=False) as (src, dst):
        dst.objects = [n for n in src.objects if n in ("Head", "Body", "TeamColor", hero.NAME + "Rig")]
    objs = [o for o in dst.objects if o is not None]
    for o in objs:
        bpy.context.scene.collection.objects.link(o)
    arm = next(o for o in objs if o.type == "ARMATURE")
    meshes = [o for o in objs if o.type == "MESH"]
    return arm, meshes


def place(arm, meshes, tile, facing_away, team):
    zs = []
    for m in meshes:
        for c in m.bound_box:
            zs.append((m.matrix_world @ Vector(c)).z)
    height = max(zs) - min(zs)
    want = 1.2 * TILE * VISUAL_SCALE  # Cards.Sokkolino.Troop.Height * TileSize * VisualScale = 5.4 studs
    s = want / height
    arm.scale = (s, s, s)
    arm.location = ((tile[0] - 9) * TILE, (tile[1] - 16) * TILE, G)
    arm.rotation_euler = (0, 0, math.pi if facing_away else 0.0)
    tm = next((m for m in meshes if m.name.startswith("TeamColor")), None)
    if tm is not None:
        mat = tm.data.materials[0].copy()
        tm.data.materials[0] = mat
        for n in mat.node_tree.nodes:
            if n.type == "MIX":
                n.inputs[7].default_value = (*bl.srgb_to_lin(TEAM[team]), 1)
    # blob shadow like the game (CastShadow is off): a dark soft disc under the feet
    bpy.ops.mesh.primitive_circle_add(vertices=48, radius=want * 0.3, fill_type="TRIFAN", location=(arm.location.x, arm.location.y, G + 0.02))
    disc = bpy.context.active_object
    m = bpy.data.materials.new("Blob")
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    tr = nt.nodes.new("ShaderNodeBsdfTransparent")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (0.02, 0.03, 0.08, 1)
    mx = nt.nodes.new("ShaderNodeMixShader")
    grad = nt.nodes.new("ShaderNodeTexGradient")
    grad.gradient_type = "SPHERICAL"
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (1 / (want * 0.3),) * 3
    nt.links.new(tc.outputs["Object"], mp.inputs[0])
    nt.links.new(mp.outputs[0], grad.inputs[0])
    ramp = nt.nodes.new("ShaderNodeMath")
    ramp.operation = "MULTIPLY"
    ramp.inputs[1].default_value = 0.45
    nt.links.new(grad.outputs["Fac"], ramp.inputs[0])
    nt.links.new(ramp.outputs[0], mx.inputs["Fac"])
    nt.links.new(tr.outputs[0], mx.inputs[1])
    nt.links.new(em.outputs[0], mx.inputs[2])
    nt.links.new(mx.outputs[0], out.inputs["Surface"])
    disc.data.materials.append(m)


def main():
    hero_blend = sys.argv[1] if len(sys.argv) > 1 else "/tmp/hero/out/Sokkolino.blend"
    out = sys.argv[2] if len(sys.argv) > 2 else "/tmp/hero/out/ingame.png"
    hero = importlib.import_module(sys.argv[3] if len(sys.argv) > 3 else "solar_striker")
    size = (1080, 1920)
    sc = bl.reset()
    bpy.ops.import_scene.gltf(filepath=os.path.join(REPO, "assets", "arenas", "arena1", "Arena1.glb"))
    for o in list(bpy.data.objects):
        if o.name.startswith(("Mark_", "RefPlane", "Rubble_")):
            bpy.data.objects.remove(o)
    # the game copies the left side towers to the right
    for o in list(bpy.data.objects):
        if o.name.startswith("SideTower_"):
            cp = o.copy()
            cp.data = o.data
            cp.location.x += 33.0
            sc.collection.objects.link(cp)
    unlit_arena()
    # ground outside the kit
    bpy.ops.mesh.primitive_plane_add(size=900, location=(0, 0, G - 2.5))
    gnd = bpy.context.active_object
    gm = bpy.data.materials.new("Outside")
    gm.node_tree.nodes.clear()
    o_ = gm.node_tree.nodes.new("ShaderNodeOutputMaterial")
    e_ = gm.node_tree.nodes.new("ShaderNodeEmission")
    e_.inputs["Color"].default_value = (0.09, 0.16, 0.07, 1)
    gm.node_tree.links.new(e_.outputs[0], o_.inputs["Surface"])
    gnd.data.materials.append(gm)

    arm, meshes = append_hero(hero_blend, hero)
    place(arm, meshes, (3.6, 11.5), facing_away=True, team=1)
    arm2, meshes2 = append_hero(hero_blend, hero)
    place(arm2, meshes2, (14.0, 20.0), facing_away=False, team=2)

    # Roblox-like light for the hero: bright even ambient + weak sun from back-right, high
    w = sc.world.node_tree
    bg = w.nodes.get("Background")
    bg.inputs["Color"].default_value = (*bl.srgb_to_lin((236, 236, 240)), 1)
    bg.inputs["Strength"].default_value = 0.85
    sun_d = bpy.data.lights.new("Sun", "SUN")
    sun_d.energy = 1.6
    sun_d.color = tuple(bl.srgb_to_lin((255, 240, 220)))
    sun = bpy.data.objects.new("Sun", sun_d)
    sc.collection.objects.link(sun)
    d = Vector((0.45, 0.38, 1.0)).normalized()  # Roblox SunDirection (0.45, 1, -0.38) in Blender axes
    sun.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()

    cd = bpy.data.cameras.new("SpelCamera")
    cd.lens_unit = "FOV"
    cd.sensor_fit = "VERTICAL"
    cd.angle = math.radians(FOV)
    cd.clip_start = 5
    cd.clip_end = 5000
    cam = bpy.data.objects.new("SpelCamera", cd)
    sc.collection.objects.link(cam)
    pos, dist = fit_camera(PITCH, FOV, size[0] / size[1])
    cam.location = pos
    cam.rotation_euler = (math.radians(90 - PITCH), 0, 0)
    sc.camera = cam
    sc.view_settings.view_transform = "Standard"
    bl.render(sc, out, size=size, samples=int(os.environ.get("RENDER_SAMPLES", "48")))
    # 1:1 crops around both heroes + a 3x enlargement, so the real pixel size is visible
    from PIL import Image

    im = Image.open(out).convert("RGB")
    crops = []
    for a in (arm, arm2):
        p = a.location
        from bpy_extras.object_utils import world_to_camera_view

        co = world_to_camera_view(sc, cam, Vector((p.x, p.y, p.z + 2.7)))
        cx, cy = co.x * size[0], (1 - co.y) * size[1]
        box = (int(cx - 90), int(cy - 110), int(cx + 90), int(cy + 110))
        crops.append(im.crop(box))
    w_, h_ = crops[0].size
    sheet = Image.new("RGB", (w_ * 2 * 3 + 30, h_ * 3), (18, 20, 28))
    for i, c in enumerate(crops):
        sheet.paste(c.resize((w_ * 3, h_ * 3), Image.NEAREST), (i * (w_ * 3 + 30), 0))
    sheet.save(out.replace(".png", "_zoom3x.png"))
    print("in-game render", out, "camera distance", round(dist), flush=True)


if __name__ == "__main__":
    main()
