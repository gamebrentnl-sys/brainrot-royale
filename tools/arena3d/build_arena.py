"""Bouwt een arena in Clash Royale-stijl, bakt het licht in de plaatjes en exporteert één FBX voor Roblox.

Gebruik (Blender als Python-pakket, zie README.md):
    python build_arena.py 1                 # arena 1 (Sakura School) in volle kwaliteit (~1 uur op 4 cores)
    python build_arena.py 1 --quick         # snelle proef: kleine plaatjes, weinig samples (~5 minuten)
    python build_arena.py 1 --only Walls    # alleen deze stukken opnieuw bakken (rest uit de vorige run)

Uitvoer in assets/arenas/arena<N>/ (of --out):
    textures/<stuk>.png   gebakken plaatjes (verf x licht)
    Arena<N>.fbx          alle stukken met de plaatjes erin: dit importeer je in Roblox Studio
    preview.png           zo ziet het eruit vanuit de spelcamera

Hoe de stukken in de game samenkomen staat in src/client/BakedArena.luau. Torens, puin en schaduwkaarten zijn
sjablonen: ze zijn gebouwd op de plek van B_Left/B_King (blauw) en R_Left/R_King (rood) en worden in de game naar
elke torenplek gekopieerd.
"""

import argparse
import math
import os
import random
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import bpy  # noqa: E402  (eerst bpy: dat maakt bmesh en mathutils beschikbaar)
import bmesh  # noqa: E402,F401
import numpy as np  # noqa: E402
from mathutils import Vector  # noqa: E402

import kit  # noqa: E402
import pieces  # noqa: E402
import themes  # noqa: E402
from kit import FL, FW, G, RIVER, T  # noqa: E402

# Tegelposities uit ArenaLayout (x, y in tegels) en hun plek in Blender.
SPOTS = {
    "B_Left": (3.5, 6.5),
    "B_King": (9.0, 3.0),
    "R_Left": (3.5, 25.5),
    "R_King": (9.0, 29.0),
}


def spot(name):
    x, y = SPOTS[name]
    return kit.tx(x), kit.ty(y)


# Middens van alle zes torenplekken in Blender (voor het vrijhouden van versiering).
TOWER_XY = [(kit.tx(x), kit.ty(y)) for x, y in ((3.5, 6.5), (14.5, 6.5), (9, 3), (3.5, 25.5), (14.5, 25.5), (9, 29))]

# Rand van de kit: tot waar de gebakken wereld loopt (daarbuiten ligt in de game de gewone grondplaat).
RIM_X = 45.0
RIM_TOP = 75.0
RIM_BOTTOM = -60.0
WALL = 2.4  # dikte van de muur rond het veld


class Piece:
    """Eén stuk van de kit met zijn eigen plaatje."""

    def __init__(self, ob, size, group, *, light_res=0.5, light_samples=48, paint_samples=8, soften=1,
                 glow=False, owner=None):
        self.ob = ob
        self.name = ob.name
        self.size = size
        self.group = group  # "env", "tower" of "card"
        self.light_res = light_res
        self.light_samples = light_samples
        self.paint_samples = paint_samples
        self.soften = soften
        self.glow = glow
        self.owner = owner  # bij een kaart of luik: het stuk waar hij bij hoort
        self.fade_to = None  # (kleur, planaire grenzen): buitenrand loopt over in de gewone grondkleur


# --------------------------------------------------------------------------------------------------------------
# Scène bouwen
# --------------------------------------------------------------------------------------------------------------


def join(objs, name):
    kit.select_only(objs[0])
    for o in objs[1:]:
        o.select_set(True)
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = name
    ob.data.name = name
    return ob


def delete_back_faces(ob, limit=0.5):
    """Vlakken die naar achteren (+y) wijzen zie je vanuit de spel- en lobbycamera nooit: weg ermee."""
    kit.delete_faces_facing(ob, (0, 1, 0), limit)


def build_scene(t, rng):
    P = pieces.Paints(t)
    card = pieces.card_paint()
    out = []

    # Vloer: vier kwarten met bovenaanzicht-UV.
    for half in (-1, 1):
        for side in (-1, 1):
            ob, (x0, x1, y0, y1) = pieces.field_chunk(P, half, side, rng)
            kit.uv_planar(ob, x0, x1, y0, y1)
            out.append(Piece(ob, (640, 1024), "env", light_res=0.5, light_samples=48, soften=1))

    # Rivier: UV vanuit de spelcamera (dan krijgt de oevermuur aan de overkant genoeg pixels).
    for side in (-1, 1):
        ob, _ = pieces.river_piece(P, side, rng, x_out=RIM_X)
        kit.uv_view(ob, pieces.PITCH, *kit.view_bounds(ob, pieces.PITCH))
        out.append(Piece(ob, (1024, 256), "env", light_res=0.5, light_samples=48))

    # Bruggen.
    for cx in (spot("B_Left")[0], -spot("B_Left")[0]):
        ob = pieces.bridge(P, cx, rng)
        kit.uv_smart(ob, margin=0.008)
        out.append(Piece(ob, (512, 512), "env", light_res=0.5, light_samples=48))

    # Muren rond het veld (aan de zijkanten onderbroken voor de rivier) met pilaren op de hoeken en bij de rivier.
    # Twee helften (ver en dichtbij), elk met een eigen plaatje: meer pixels en onder de 20k driehoeken.
    for half, label in ((1, "Far"), (-1, "Near")):
        if half > 0:
            parts = [pieces.wall(P, "W_Top", -FW - WALL, FW + WALL, FL, FL + WALL, rng)]
        else:
            parts = [pieces.wall(P, "W_Bottom", -FW - WALL, FW + WALL, -FL - WALL, -FL, rng)]
        for sx in (-1, 1):
            xa, xb = (-FW - WALL, -FW) if sx < 0 else (FW, FW + WALL)
            if half > 0:
                parts.append(pieces.wall(P, f"W_{sx}_High", xa, xb, RIVER + 1.7, FL, rng))
            else:
                parts.append(pieces.wall(P, f"W_{sx}_Low", xa, xb, -FL, -RIVER - 1.7, rng))
        pm = kit.Mesh(f"W_Pillars_{label}")
        for sx in (-1, 1):
            pieces.corner_pillar(pm, P, sx * (FW + WALL / 2), half * (FL + WALL / 2))
            pieces.corner_pillar(pm, P, sx * (FW + WALL / 2), half * (RIVER + 1.7), h=4.0)
        parts.append(pm.to_object())
        walls = join(parts, f"Walls_{label}")
        delete_back_faces(walls)
        kit.uv_smart(walls, margin=0.004)
        out.append(Piece(walls, (1024, 1024), "env", light_res=0.5, light_samples=48))

    # Grond buiten de muren.
    rims = [
        (pieces.rim(P, "Rim_Top", -RIM_X, RIM_X, FL, RIM_TOP), (1024, 320)),
        (pieces.rim(P, "Rim_Bottom", -RIM_X, RIM_X, RIM_BOTTOM, -FL), (1024, 144)),
        (pieces.rim(P, "Rim_Left", -RIM_X, -FW, -FL, FL), (192, 1024)),
        (pieces.rim(P, "Rim_Right", FW, RIM_X, -FL, FL), (192, 1024)),
    ]
    for ob, size in rims:
        xs = [v.co.x for v in ob.data.vertices]
        ys = [v.co.y for v in ob.data.vertices]
        bounds = (min(xs), max(xs), min(ys), max(ys))
        kit.uv_planar(ob, *bounds)
        pc = Piece(ob, size, "env", light_res=0.5, light_samples=48)
        pc.fade_to = (t["Outside"], bounds)
        out.append(pc)

    # Bomen en struiken achter en naast de muren (twee stukken: achter het veld en ernaast).
    dm = kit.Mesh("Decor_Far")
    for i in range(7):
        x = -38 + i * 12.6 + rng.uniform(-2.5, 2.5)
        pieces.sakura_tree(dm, P, x, rng.uniform(58, 66), rng.uniform(1.05, 1.3), rng)
    for i in range(10):
        pieces.bush(dm, P, -42 + i * 9.3 + rng.uniform(-1.5, 1.5), rng.uniform(52.5, 54.5), rng.uniform(0.8, 1.1), rng)
    ds = kit.Mesh("Decor_Sides")
    for sx in (-1, 1):
        for y in (-40, -24, -10, 12, 26, 40):
            pieces.sakura_tree(ds, P, sx * rng.uniform(36, 40), y + rng.uniform(-3, 3), rng.uniform(0.9, 1.15), rng)
        for y in (-32, -17, 19, 33):
            pieces.bush(ds, P, sx * rng.uniform(31.5, 33), y + rng.uniform(-2, 2), rng.uniform(0.7, 0.95), rng)
    for m in (dm, ds):
        decor = m.to_object()
        delete_back_faces(decor, 0.85)
        kit.uv_smart(decor, margin=0.004)
        out.append(Piece(decor, (1024, 1024), "env", light_res=0.5, light_samples=40))

    # Graspolletjes en bloemetjes langs de muren en de randen van de paden (niet midden in het veld).
    fm = kit.Mesh("FieldDecor")
    count = 0
    tries = 0
    while count < 44 and tries < 4000:
        tries += 1
        x, y = rng.uniform(-FW + 0.5, FW - 0.5), rng.uniform(-FL + 0.5, FL - 0.5)
        if abs(y) < RIVER + 1.6:
            continue
        xi, yi = int((x + FW) // T), int((y + FL) // T)
        if pieces.is_path(xi, yi) or pieces.is_plaza(xi, yi):
            continue
        near_wall = min(FW - abs(x), FL - abs(y)) < 2.2
        near_path = any(pieces.is_path(xi + dx, yi + dy) or pieces.is_plaza(xi + dx, yi + dy)
                        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)) if 0 <= xi + dx < 18 and 0 <= yi + dy < 32)
        if not (near_wall or (near_path and rng.random() < 0.08)):
            continue
        if any(abs(x - tx_) < 6.5 and abs(y - ty_) < 6.5 for tx_, ty_ in TOWER_XY):
            continue
        pieces.tuft(fm, P, x, y, rng.uniform(0.8, 1.15), rng)
        if rng.random() < 0.3:
            fm.sphere((x + rng.uniform(-0.3, 0.3), y, G + 0.45), 0.2, P.leaf, segs=8, rings=5)
        count += 1
    fd = fm.to_object()
    kit.uv_smart(fd, margin=0.01)
    out.append(Piece(fd, (512, 512), "env", light_res=0.5, light_samples=40))

    # Torens (sjablonen), luikjes, puin en schaduwkaarten.
    def add_card(owner, name, x0, x1, y0, y1, size=(512, 512)):
        ob = pieces.shadow_card(name, x0, x1, y0, y1)
        kit.uv_planar(ob, x0, x1, y0, y1)
        out.append(Piece(ob, size, "card", light_res=0.5, light_samples=64, owner=owner))

    for team, sid, kid, facing in (("Blue", "B_Left", "B_King", 1), ("Red", "R_Left", "R_King", -1)):
        sx, sy = spot(sid)
        ob = pieces.side_tower(P, team, (sx, sy), facing, rng)
        kit.uv_smart(ob, margin=0.004)
        tw = Piece(ob, (1024, 1024), "tower", light_res=0.5, light_samples=64, glow=True)
        out.append(tw)
        add_card(tw, f"{ob.name}_Shadow", sx - 13.0, sx + 6.0, sy - 12.0, sy + 6.0)

        kx, ky = spot(kid)
        ob, lid = pieces.king_tower(P, team, (kx, ky), facing, rng)
        kit.uv_smart(ob, margin=0.004)
        kit.uv_smart(lid, margin=0.02)
        tw = Piece(ob, (1024, 1024), "tower", light_res=0.5, light_samples=64, glow=True)
        out.append(tw)
        out.append(Piece(lid, (128, 128), "tower", light_res=1.0, light_samples=32, owner=tw))
        add_card(tw, f"{ob.name}_Shadow", kx - 16.5, kx + 8.0, ky - 15.5, ky + 8.0)

    for kind, sid in (("Side", "B_Left"), ("King", "B_King")):
        x, y = spot(sid)
        ob = pieces.rubble(P, kind, (x, y), rng)
        kit.uv_smart(ob, margin=0.006)
        rb = Piece(ob, (512, 512), "tower", light_res=0.5, light_samples=48)
        out.append(rb)
        r = 4.5 if kind == "Side" else 6.0
        add_card(rb, f"{ob.name}_Shadow", x - r - 3.0, x + r + 1.0, y - r - 3.0, y + r + 1.0, size=(256, 256))

    # Ijkpunten: de game gebruikt ze om schaal en plek van de import precies goed te zetten.
    marks = []
    for name, pos in (("Mark_O", (0, 0, 0)), ("Mark_X", (30, 0, 0)), ("Mark_Z", (0, -30, 0))):
        mm = kit.Mesh(name)
        mm.box(pos, (0.4, 0.4, 0.4), card, delete_bottom=False)
        marks.append(mm.to_object())

    # Referentievlak ver weg: zo fel is "volle zon op een plat vlak". Alle licht wordt daardoor gedeeld.
    rm = kit.Mesh("RefPlane")
    rm.quad_grid(500, 504, 500, 504, G, 1, 1, lambda i, j: card, rnd=0.5)
    ref = rm.to_object()
    kit.uv_planar(ref, 500, 504, 500, 504)
    return out, marks, ref


# --------------------------------------------------------------------------------------------------------------
# Bakken
# --------------------------------------------------------------------------------------------------------------


def show_only(visible):
    for o in bpy.data.objects:
        if o.type == "MESH":
            o.hide_render = o not in visible


def env_objects(all_pieces):
    return [p.ob for p in all_pieces if p.group == "env"]


def measure_reference(ref, samples):
    show_only({ref})
    arr = kit.bake(ref, "light", 16, 16, samples, margin=2)
    val = arr[4:12, 4:12].reshape(-1, 3).mean(axis=0)
    return np.maximum(val, 1e-4)


SKY_TINT = np.array([0.74, 0.84, 1.0], dtype=np.float32)
WARM = np.array([1.03, 1.0, 0.93], dtype=np.float32)  # zonlicht iets warm, zoals de Clash Royale-arena's


def shape_light(light):
    """Licht boven 1 (vlakken die schuin naar de zon kijken) zacht afkappen, zodat er niets uitbijt, en de
    diepste schaduwen een beetje blauw optillen: in Clash Royale is niets echt zwart."""
    knee = 0.9
    over = np.maximum(light - knee, 0.0)
    out = np.minimum(light, knee) + over / (1.0 + over / 0.25)
    lum = (out * np.array([0.2126, 0.7152, 0.0722], dtype=np.float32)).sum(axis=2, keepdims=True)
    lift = 0.3 * np.clip(1.0 - lum / 0.6, 0.0, 1.0) ** 2
    return out + lift * SKY_TINT


def bake_color(p, ref, q, visible):
    w, h = max(8, int(p.size[0] * q.res)), max(8, int(p.size[1] * q.res))
    show_only(visible)
    t0 = time.time()
    paint = kit.bake(p.ob, "paint", w, h, max(1, int(p.paint_samples * q.samples)))
    lw, lh = max(8, int(w * p.light_res)), max(8, int(h * p.light_res))
    light = kit.bake(p.ob, "light", lw, lh, max(2, int(p.light_samples * q.samples)))
    light = kit.soften(light, p.soften)
    if (lw, lh) != (w, h):
        light = kit.upsample(light, w, h)
    light = shape_light(light / ref) * WARM
    final = paint * light
    if p.glow:
        mask = kit.bake(p.ob, "mask", w, h, max(1, int(4 * q.samples)))[:, :, :1]
        final = final * (1.0 - mask) + paint * mask
    if p.fade_to:
        color, (x0, x1, y0, y1) = p.fade_to
        xs = x0 + (np.arange(w) + 0.5) / w * (x1 - x0)
        ys = y0 + (np.arange(h) + 0.5) / h * (y1 - y0)
        X, Y = np.meshgrid(xs, ys)
        d = np.minimum.reduce([RIM_X - np.abs(X), RIM_TOP - Y, Y - RIM_BOTTOM])
        f = np.clip(d / 7.0, 0.0, 1.0)[:, :, None]
        f = f * f * (3 - 2 * f)
        final = final * f + np.array(kit.lin(color), dtype=np.float32) * (1 - f)
    print(f"  {p.name}: {w}x{h} in {time.time() - t0:.0f} s", flush=True)
    return final


def bake_card(p, ref, q, visible_with, visible_without):
    """Schaduwkaart: licht mét en zonder de toren; het verschil wordt de (blauwige) schaduw."""
    w, h = max(8, int(p.size[0] * q.res * p.light_res)), max(8, int(p.size[1] * q.res * p.light_res))
    t0 = time.time()
    samples = max(2, int(p.light_samples * q.samples))
    show_only(visible_with)
    lit_with = kit.bake(p.ob, "light", w, h, samples)
    show_only(visible_without)
    lit_without = kit.bake(p.ob, "light", w, h, samples)
    lum = np.array([0.2126, 0.7152, 0.0722], dtype=np.float32)
    a = (lit_with * lum).sum(axis=2)
    b = (lit_without * lum).sum(axis=2)
    ratio = np.clip(a / np.maximum(b, 1e-4), 0.0, 1.0)
    # Waar zonder toren ook al bijna geen licht komt (onder een muur), is de verhouding alleen ruis.
    ratio = np.where(b < 0.15 * float((ref * lum).sum()), 1.0, ratio)
    alpha = np.clip((1.0 - ratio ** (1 / 2.2)) * SHADOW_STRENGTH, 0.0, SHADOW_MAX)
    alpha = kit.soften(alpha[:, :, None], 2)[:, :, 0]
    W, H = max(8, int(p.size[0] * q.res)), max(8, int(p.size[1] * q.res))
    if (w, h) != (W, H):
        alpha = kit.upsample(alpha[:, :, None], W, H)[:, :, 0]
    # Randen van het kaartje altijd helemaal doorzichtig (anders zie je een rechthoek).
    fade = np.ones((H, W), dtype=np.float32)
    edge = max(2, W // 32)
    ramp = np.linspace(0.0, 1.0, edge, dtype=np.float32)
    fade[:edge, :] *= ramp[:, None]
    fade[-edge:, :] *= ramp[::-1][:, None]
    fade[:, :edge] *= ramp[None, :]
    fade[:, -edge:] *= ramp[::-1][None, :]
    alpha *= fade
    color = np.empty((H, W, 3), dtype=np.float32)
    color[:] = kit.lin(SHADOW_TINT)
    print(f"  {p.name}: {W}x{H} in {time.time() - t0:.0f} s", flush=True)
    return color, alpha


SHADOW_TINT = (44, 40, 120)  # blauw-paars, zoals de schaduwen in Clash Royale
SHADOW_STRENGTH = 2.0
SHADOW_MAX = 0.68


class Quality:
    def __init__(self, quick, scale=None):
        self.res = scale if scale else (0.25 if quick else 1.0)
        self.samples = scale if scale else (0.25 if quick else 1.0)


def bake_all(all_pieces, ref_ob, q, tex_dir, only):
    env = set(env_objects(all_pieces))
    ref = measure_reference(ref_ob, max(8, int(64 * q.samples)))
    print(f"referentielicht: {ref}", flush=True)
    for p in all_pieces:
        png = os.path.join(tex_dir, f"{p.name}.png")
        if only and p.name not in only and os.path.exists(png):
            continue
        if p.group == "env":
            final = bake_color(p, ref, q, env)
            kit.save_png(final, png)
        elif p.group == "tower":
            if p.owner is not None:  # luikje: met zijn toren erbij
                visible = env | {p.ob, p.owner.ob}
            else:
                visible = env | {p.ob}
            final = bake_color(p, ref, q, visible)
            kit.save_png(final, png)
        else:
            owner = p.owner
            extra = {o.ob for o in all_pieces if o.owner is owner and o.group == "tower"}
            color, alpha = bake_card(p, ref, q, env | {p.ob, owner.ob} | extra, env | {p.ob})
            kit.save_png(color, png, alpha=alpha)


# --------------------------------------------------------------------------------------------------------------
# Export en preview
# --------------------------------------------------------------------------------------------------------------


def apply_baked(all_pieces, tex_dir):
    for p in all_pieces:
        me = p.ob.data
        mat = kit.baked_material(f"M_{p.name}", os.path.join(tex_dir, f"{p.name}.png"))
        me.materials.clear()
        me.materials.append(mat)
        for poly in me.polygons:
            poly.material_index = 0
        # Het toevalsgetal per vlak is alleen voor het bakken: niet meenemen naar Roblox.
        if "rnd" in me.attributes:
            me.attributes.remove(me.attributes["rnd"])


def export_fbx(objs, path):
    kit.baked_mode("export")
    for o in bpy.data.objects:
        o.select_set(False)
    for o in objs:
        o.hide_render = False
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.fbx(
        filepath=path,
        use_selection=True,
        object_types={"MESH"},
        axis_forward="-Z",
        axis_up="Y",
        apply_scale_options="FBX_SCALE_ALL",
        path_mode="COPY",
        embed_textures=True,
        mesh_smooth_type="FACE",
        use_mesh_modifiers=True,
        bake_anim=False,
    )
    kit.baked_mode("preview")


def export_glb(objs, path):
    """Zelfde kit als glTF (.glb, texturen erin). Reserve voor als de Roblox-importer bij de FBX
    texturen kwijtraakt ("Surface appearance failed to load"); de markers vangen de andere assen op."""
    kit.baked_mode("export")
    for o in bpy.data.objects:
        o.select_set(False)
    for o in objs:
        o.hide_render = False
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_animations=False,
    )
    kit.baked_mode("preview")


def export_saved(out_dir, index):
    """--reexport: opent de opgeslagen Arena<N>.blend en schrijft FBX + GLB opnieuw, zonder te bakken."""
    bpy.ops.wm.open_mainfile(filepath=os.path.join(out_dir, f"Arena{index}.blend"))
    kit.fix_alpha_links()
    skip = ("RefPlane", "PreviewGround")
    objs = [o for o in bpy.data.objects if o.type == "MESH" and not o.name.startswith(skip)]
    objs.sort(key=lambda o: o.name)
    fbx = os.path.join(out_dir, f"Arena{index}.fbx")
    glb = os.path.join(out_dir, f"Arena{index}.glb")
    export_fbx(objs, fbx)
    export_glb(objs, glb)
    for f in (fbx, glb):
        print(f"{f} ({os.path.getsize(f) / 1e6:.1f} MB, {len(objs)} stukken)", flush=True)


def fit_camera(pitch_deg, fov_deg, aspect, top=0.1, bottom=0.8):
    """Zoekt afstand en verschuiving zodat het veld tussen `top` en `bottom` van het scherm past
    (zelfde idee als CameraController.focus in de game)."""
    p = math.radians(pitch_deg)
    fwd = Vector((0, math.cos(p), -math.sin(p)))
    up = Vector((0, math.sin(p), math.cos(p)))
    tv = math.tan(math.radians(fov_deg) / 2)
    th = tv * aspect
    corners = [Vector((sx * FW, sy * FL, G)) for sx in (-1, 1) for sy in (-1, 1)]
    best = None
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
                return cam, dist, fy
            if best is None:
                best = (cam, dist, fy)
    return best


def render_preview(path, t, pitch=pieces.PITCH, fov=14.0, size=(720, 1280)):
    sc = bpy.context.scene
    kit.baked_mode("preview")
    for o in bpy.data.objects:
        if o.type == "MESH":
            o.hide_render = o.name.startswith(("Mark_", "RefPlane", "Rubble_")) or o.name in PREVIEW_HIDE
    # Grond buiten de kit (in de game: de gewone grondplaat in de Outside-kleur).
    m = kit.Mesh("PreviewGround")
    mat = bpy.data.materials.new("PreviewGround")
    try:
        mat.use_nodes = True
    except Exception:
        pass
    nt = mat.node_tree
    nt.nodes.clear()
    o = nt.nodes.new("ShaderNodeOutputMaterial")
    e = nt.nodes.new("ShaderNodeEmission")
    e.inputs["Color"].default_value = (*kit.lin(t["Outside"]), 1)
    nt.links.new(e.outputs[0], o.inputs["Surface"])
    m.quad_grid(-400, 400, -400, 400, G - 2.5, 1, 1, lambda i, j: mat)
    ground = m.to_object()
    ground.hide_render = False
    cam_data = bpy.data.cameras.new("SpelCamera")
    cam_data.lens_unit = "FOV"
    cam_data.sensor_fit = "VERTICAL"
    cam_data.angle = math.radians(fov)
    cam_data.clip_start = 5
    cam_data.clip_end = 5000
    cam = bpy.data.objects.new("SpelCamera", cam_data)
    sc.collection.objects.link(cam)
    pos, dist, fy = fit_camera(pitch, fov, size[0] / size[1])
    cam.location = pos
    cam.rotation_euler = (math.radians(90 - pitch), 0, 0)
    sc.camera = cam
    sc.render.resolution_x, sc.render.resolution_y = size
    sc.render.resolution_percentage = 100
    sc.cycles.samples = 24
    sc.render.film_transparent = False
    sc.world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.0
    sc.render.filepath = path
    t0 = time.time()
    bpy.ops.render.render(write_still=True)
    print(f"preview {path} ({time.time() - t0:.0f} s, afstand {dist:.0f}, fov {fov})", flush=True)
    bpy.data.objects.remove(ground)
    bpy.data.objects.remove(cam)


PREVIEW_HIDE = set()


def place_template_copies(all_pieces):
    """Voor de preview: zet de torens (en kaarten) ook op de rechterplekken, zoals de game dat doet."""
    copies = []
    for p in all_pieces:
        if p.name.startswith("SideTower_"):
            for ob in [p.ob] + [c.ob for c in all_pieces if c.owner is p]:
                cp = ob.copy()
                cp.data = ob.data
                cp.location.x += 33.0
                bpy.context.scene.collection.objects.link(cp)
                copies.append(cp)
    return copies


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("index", type=int)
    ap.add_argument("--quick", action="store_true")
    ap.add_argument("--only", default="")
    ap.add_argument("--out", default="")
    ap.add_argument("--fov", type=float, default=14.0)
    ap.add_argument("--scale", type=float, default=0.0, help="resolutie en samples (1 = vol, 0.25 = --quick)")
    ap.add_argument("--reexport", action="store_true", help="alleen FBX/GLB opnieuw schrijven uit de .blend")
    args = ap.parse_args([a for a in sys.argv[1:]])

    out_dir = args.out or os.path.join(themes.REPO, "assets", "arenas", f"arena{args.index}")
    if args.reexport:
        export_saved(out_dir, args.index)
        return
    tex_dir = os.path.join(out_dir, "textures")
    os.makedirs(tex_dir, exist_ok=True)
    only = {s for s in args.only.split(",") if s}
    q = Quality(args.quick, args.scale)

    t0 = time.time()
    kit.reset()
    t = themes.load(args.index)
    rng = random.Random(1000 + args.index)
    kit.light_rig()
    all_pieces, marks, ref = build_scene(t, rng)
    tris = {p.name: kit.tri_count(p.ob) for p in all_pieces}
    print("driehoeken:", ", ".join(f"{k} {v}" for k, v in tris.items()), flush=True)
    too_big = [k for k, v in tris.items() if v > 19000]
    if too_big:
        raise SystemExit(f"Te veel driehoeken (max 20k per mesh in Roblox): {too_big}")
    print(f"scène gebouwd in {time.time() - t0:.0f} s", flush=True)

    bake_all(all_pieces, ref, q, tex_dir, only)
    apply_baked(all_pieces, tex_dir)
    for mk in marks:
        mk.data.materials.clear()
        mk.data.materials.append(kit.baked_material("M_Mark", os.path.join(tex_dir, f"{all_pieces[0].name}.png")))

    fbx = os.path.join(out_dir, f"Arena{args.index}.fbx")
    export_fbx([p.ob for p in all_pieces] + marks, fbx)
    print(f"FBX: {fbx} ({os.path.getsize(fbx) / 1e6:.1f} MB)", flush=True)
    glb = os.path.join(out_dir, f"Arena{args.index}.glb")
    export_glb([p.ob for p in all_pieces] + marks, glb)
    print(f"GLB: {glb} ({os.path.getsize(glb) / 1e6:.1f} MB)", flush=True)

    copies = place_template_copies(all_pieces)
    render_preview(os.path.join(out_dir, "preview.png"), t, fov=args.fov)
    for c in copies:
        bpy.data.objects.remove(c)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out_dir, f"Arena{args.index}.blend"))
    print(f"klaar in {(time.time() - t0) / 60:.1f} minuten", flush=True)


if __name__ == "__main__":
    main()
