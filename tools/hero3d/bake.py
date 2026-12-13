"""Step 2: game meshes + baked data maps.

For every sculpted group (Head, Body, TeamColor):
  1. ambient occlusion is baked onto the dense sculpt (vertex colours, all groups shadow each other),
  2. a light game mesh is made (decimate) and unwrapped (UV islands; the face gets extra pixels),
  3. from sculpt to game mesh we bake: tangent-space normal map, surface position, surface normal and AO.
The painter (paint.py) turns those data maps into the hand-painted colour texture.

    /tmp/bpyenv/bin/python bake.py [sculptdir] [outdir] [hero]
"""
import importlib
import json
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import bpy  # noqa: E402
import numpy as np  # noqa: E402

import bl  # noqa: E402

_res = int(os.environ.get("BAKE_RES", 2048))
_res_tc = int(os.environ.get("BAKE_RES", 1024))
_tris = int(os.environ.get("BAKE_TRIS", 9000))
TARGET_TRIS = {"Head": _tris, "Body": int(_tris * 9500 / 9000), "TeamColor": max(400, _tris // 5)}
BAKE_RES = {"Head": _res, "Body": _res, "TeamColor": max(256, _res // 2)}
FACE_UV_BOOST = 1.7  # face islands get this much more texture space


def emission_material(name, lo, hi):
    """Material for the sculpt: emits position / normal / AO depending on the switch node."""
    m = bpy.data.materials.new(name)
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    # position normalised to 0..1 inside the bounds
    sub = nt.nodes.new("ShaderNodeVectorMath")
    sub.operation = "SUBTRACT"
    sub.inputs[1].default_value = lo
    div = nt.nodes.new("ShaderNodeVectorMath")
    div.operation = "DIVIDE"
    div.inputs[1].default_value = [h - l for h, l in zip(hi, lo)]
    nt.links.new(geo.outputs["Position"], sub.inputs[0])
    nt.links.new(sub.outputs[0], div.inputs[0])
    # normal to 0..1
    mul = nt.nodes.new("ShaderNodeVectorMath")
    mul.operation = "MULTIPLY_ADD"
    mul.inputs[1].default_value = (0.5, 0.5, 0.5)
    mul.inputs[2].default_value = (0.5, 0.5, 0.5)
    nt.links.new(geo.outputs["Normal"], mul.inputs[0])
    ao = nt.nodes.new("ShaderNodeVertexColor")
    ao.layer_name = "AO"
    em.name = "EMIT"
    div.name = "POS"
    mul.name = "NRM"
    ao.name = "AOC"
    nt.links.new(em.outputs[0], out.inputs["Surface"])
    return m


def set_emit(m, which):
    nt = m.node_tree
    em = nt.nodes["EMIT"]
    src = {"pos": nt.nodes["POS"].outputs[0], "nrm": nt.nodes["NRM"].outputs[0], "ao": nt.nodes["AOC"].outputs[0]}[which]
    for lk in list(em.inputs["Color"].links):
        nt.links.remove(lk)
    nt.links.new(src, em.inputs["Color"])


def target_material(name, img):
    m = bpy.data.materials.new(name)
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs[0], out.inputs["Surface"])
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    nt.nodes.active = tex
    return m


def select_only(objs, active):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = active


def img_to_np(img):
    w, h = img.size
    a = np.empty(w * h * 4, np.float32)
    img.pixels.foreach_get(a)
    return a.reshape(h, w, 4)


def bake_ao_vertex(hi_objs, samples):
    sc = bpy.context.scene
    sc.cycles.samples = samples
    sc.render.bake.target = "VERTEX_COLORS"
    sc.render.bake.use_selected_to_active = False
    sc.world.light_settings.distance = 0.35  # AO distance (units = model ~2 tall)
    for o in hi_objs:
        me = o.data
        attr = me.color_attributes.new("AO", "FLOAT_COLOR", "POINT")
        me.color_attributes.active_color = attr
        select_only([o], o)
        t0 = time.time()
        bpy.ops.object.bake(type="AO", target="VERTEX_COLORS")
        print(f"  AO on {o.name}: {time.time() - t0:.0f} s", flush=True)


def make_low(hi, target):
    me = hi.data.copy()
    lo = bpy.data.objects.new(hi.name.replace("_hi", ""), me)
    bpy.context.scene.collection.objects.link(lo)
    for a in list(me.color_attributes):
        me.color_attributes.remove(a)
    lo.data.materials.clear()
    n0 = len(me.polygons)
    mod = lo.modifiers.new("dec", "DECIMATE")
    mod.decimate_type = "COLLAPSE"
    mod.ratio = min(1.0, target / n0)
    mod.use_collapse_triangulate = True
    select_only([lo], lo)
    bpy.ops.object.modifier_apply(modifier=mod.name)
    lo.data.shade_smooth()
    print(f"  {lo.name}: {n0} -> {len(lo.data.polygons)} tris", flush=True)
    return lo


def unwrap(lo, face_region=None):
    select_only([lo], lo)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.004, area_weight=0.0, correct_aspect=True, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    me = lo.data
    if face_region is not None:
        # give the face more texture space: scale its UV islands up before packing
        uv = me.uv_layers.active.data
        co = np.empty(len(me.vertices) * 3, np.float32)
        me.vertices.foreach_get("co", co)
        co = co.reshape(-1, 3)
        loops_v = np.empty(len(me.loops), np.int32)
        me.loops.foreach_get("vertex_index", loops_v)
        uvs = np.empty(len(me.loops) * 2, np.float32)
        uv.foreach_get("uv", uvs)
        uvs = uvs.reshape(-1, 2)
        inside = face_region(co[loops_v])
        # scale every island that touches the face region around its own centre
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.object.mode_set(mode="OBJECT")
        islands = uv_islands(me)
        for isl in islands:
            if inside[isl].mean() > 0.3:
                c = uvs[isl].mean(axis=0)
                uvs[isl] = c + (uvs[isl] - c) * FACE_UV_BOOST
        uv.foreach_set("uv", uvs.ravel())
    select_only([lo], lo)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, margin=0.004, scale=True)
    bpy.ops.object.mode_set(mode="OBJECT")


def uv_islands(me):
    """Loop indices per UV island (connected by shared UV coordinates)."""
    import scipy.sparse as sp
    from scipy.sparse.csgraph import connected_components

    nl = len(me.loops)
    uvs = np.empty(nl * 2, np.float32)
    me.uv_layers.active.data.foreach_get("uv", uvs)
    uvs = uvs.reshape(-1, 2)
    lv = np.empty(nl, np.int32)
    me.loops.foreach_get("vertex_index", lv)
    ls = np.empty(len(me.polygons), np.int32)
    me.polygons.foreach_get("loop_start", ls)
    # loops of one polygon are connected; loops sharing vertex + uv are connected
    rows, cols = [], []
    for k in range(3):
        rows.append(ls + k)
        cols.append(ls + (k + 1) % 3)
    key = np.round(uvs * 1e5).astype(np.int64)
    kk = lv.astype(np.int64) * 1_000_003_000 + key[:, 0] * 100_003 + key[:, 1]
    order = np.argsort(kk)
    same = kk[order][1:] == kk[order][:-1]
    rows.append(order[1:][same])
    cols.append(order[:-1][same])
    r = np.concatenate(rows)
    c = np.concatenate(cols)
    A = sp.coo_matrix((np.ones(len(r)), (r, c)), shape=(nl, nl))
    n, lab = connected_components(A, directed=False)
    return [np.nonzero(lab == i)[0] for i in range(n)]


def main():
    src = sys.argv[1] if len(sys.argv) > 1 else "/tmp/hero/sculpt"
    out = sys.argv[2] if len(sys.argv) > 2 else "/tmp/hero/bake"
    hero = importlib.import_module(sys.argv[3] if len(sys.argv) > 3 else "solar_striker")
    quick = os.environ.get("QUICK") == "1"
    os.makedirs(out, exist_ok=True)
    t_all = time.time()
    sc = bl.reset()
    sc.cycles.use_denoising = False
    groups = [g for g in ("Head", "Body", "TeamColor") if os.path.exists(os.path.join(src, f"{g}.npz"))]
    hi_objs = {}
    for name in groups:
        d = np.load(os.path.join(src, f"{name}.npz"))
        o = bl.mesh_from_arrays(f"{name}_hi", d["verts"], d["faces"])
        hi_objs[name] = o
    # world for AO: plain white
    sc.world.node_tree.nodes["Background"].inputs["Color"].default_value = (1, 1, 1, 1)

    print("1) AO on the sculpt", flush=True)
    bake_ao_vertex(list(hi_objs.values()), samples=16 if quick else 96)

    print("2) game meshes + UVs", flush=True)
    low = {}
    for name in groups:
        lo = make_low(hi_objs[name], TARGET_TRIS[name])
        region = None
        if name == "Head":
            region = lambda p: (p[:, 1] < -0.08) & (p[:, 2] > 1.24) & (p[:, 2] < 1.6) & (np.abs(p[:, 0]) < 0.2)  # noqa: E731
        unwrap(lo, region)
        low[name] = lo

    print("3) bake data maps", flush=True)
    bounds = {}
    sc.render.bake.target = "IMAGE_TEXTURES"
    sc.render.bake.use_selected_to_active = True
    sc.render.bake.cage_extrusion = 0.02
    sc.render.bake.max_ray_distance = 0.06
    sc.render.bake.margin = 12
    sc.render.bake.margin_type = "EXTEND"
    for name in groups:
        hi, lo = hi_objs[name], low[name]
        d = np.load(os.path.join(src, f"{name}.npz"))
        v = d["verts"]
        lo_b = (v.min(axis=0) - 0.05).tolist()
        hi_b = (v.max(axis=0) + 0.05).tolist()
        bounds[name] = (lo_b, hi_b)
        em = emission_material(f"E_{name}", lo_b, hi_b)
        hi.data.materials.clear()
        hi.data.materials.append(em)
        res = BAKE_RES[name] // (2 if quick else 1)
        maps = {}
        for kind in ("pos", "nrm", "ao", "normal"):
            img = bpy.data.images.new(f"{name}_{kind}", res, res, float_buffer=(kind != "normal"), alpha=False)
            img.colorspace_settings.name = "Non-Color"
            lo.data.materials.clear()
            lo.data.materials.append(target_material(f"T_{name}_{kind}", img))
            select_only([hi, lo], lo)
            t0 = time.time()
            if kind == "normal":
                sc.cycles.samples = 1
                bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT", use_selected_to_active=True)
            else:
                set_emit(em, kind)
                sc.cycles.samples = 1
                bpy.ops.object.bake(type="EMIT", use_selected_to_active=True)
            maps[kind] = img
            print(f"  {name} {kind} {res}px: {time.time() - t0:.0f} s", flush=True)
        # coverage mask: where the bake hit something (position alpha is 1 everywhere, so use a UV raster)
        arrs = {k: img_to_np(maps[k]) for k in maps}
        np.savez_compressed(os.path.join(out, f"{name}_maps.npz"), pos=arrs["pos"][..., :3], nrm=arrs["nrm"][..., :3],
                            ao=arrs["ao"][..., 0], normal=arrs["normal"][..., :3])
        maps["normal"].filepath_raw = os.path.join(out, f"{name}_normal.png")
        maps["normal"].file_format = "PNG"
        maps["normal"].save()
    # coverage masks from UV triangles
    for name in groups:
        lo = low[name]
        res = BAKE_RES[name] // (2 if quick else 1)
        np.save(os.path.join(out, f"{name}_cover.npy"), uv_coverage(lo, res))
    json.dump({"bounds": bounds, "groups": groups}, open(os.path.join(out, "info.json"), "w"))
    # keep the game meshes
    for o in hi_objs.values():
        bpy.data.objects.remove(o)
    for lo in low.values():
        lo.data.materials.clear()
    for img in list(bpy.data.images):
        bpy.data.images.remove(img)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, "lowpoly.blend"))
    print(f"bake done in {time.time() - t_all:.0f} s -> {out}", flush=True)


def uv_coverage(lo, res):
    """Boolean mask of texels covered by UV triangles (plus a 2 px border)."""
    from PIL import Image, ImageDraw

    me = lo.data
    nl = len(me.loops)
    uvs = np.empty(nl * 2, np.float32)
    me.uv_layers.active.data.foreach_get("uv", uvs)
    uvs = uvs.reshape(-1, 3, 2) * res
    im = Image.new("L", (res, res), 0)
    dr = ImageDraw.Draw(im)
    for tri in uvs:
        pts = [(float(x), float(res - y)) for x, y in tri]
        dr.polygon(pts, fill=255, outline=255)
    a = np.asarray(im)[::-1] > 0  # back to bottom-up rows (Blender pixel order)
    return a


if __name__ == "__main__":
    main()
