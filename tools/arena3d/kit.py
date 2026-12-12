"""Bouwdoos voor de arena in Clash Royale-stijl (Blender als Python-pakket, Cycles op de CPU).

Zo maakt Supercell het (zie het onderzoeksrapport): alles in 3D bouwen, één keer met een echte lichtopstelling
laten uitrekenen en het licht vastleggen in de plaatjes. In de game brandt dan geen lamp meer: de vloer, de
rivier, de bruggen, de muren en de torens tonen gewoon hun gebakken kleur.

Werkwijze per stuk:
  1. "Verf"-bak (EMIT): de kleur zonder licht (dambord, steentjes, ruis, lichte randjes).
  2. "Licht"-bak (DIFFUSE, direct + indirect, zonder kleur): zon, lucht, zachte schaduw, hoekschaduw en
     kaatslicht van alles eromheen. Op halve resolutie: licht is zacht, dat scheelt veel rekentijd.
  3. Eindkleur = verf x licht (in lineaire kleur), daarna als sRGB-PNG opgeslagen.

Maten zijn in studs (1 Blender-eenheid = 1 stud). Blender x = (tegel-x - 9) * 3, Blender y = (tegel-y - 16) * 3
(y omhoog = richting de tegenstander), z = hoogte. Bij FBX-export wordt dat Roblox (X, Y, Z) = (x, z, -y),
precies zoals ArenaLayout.toWorld.
"""

import math
import os
import random

import bpy  # eerst bpy: dat maakt bmesh en mathutils beschikbaar
import bmesh
import numpy as np
from mathutils import Euler, Matrix, Vector

T = 3.0  # studs per tegel (ArenaLayout.TileSize)
G = 0.6  # bovenkant van de vloer (ArenaLayout.GroundHeight)
FW = 27.0  # halve breedte van het veld (9 tegels)
FL = 48.0  # halve lengte van het veld (16 tegels)
RIVER = 3.0  # rivier van y = -3 tot y = 3 (tegelrijen 15 en 16)


def tx(x_tile: float) -> float:
    return (x_tile - 9.0) * T


def ty(y_tile: float) -> float:
    return (y_tile - 16.0) * T


# --------------------------------------------------------------------------------------------------------------
# Scene
# --------------------------------------------------------------------------------------------------------------


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.use_adaptive_sampling = False
    sc.cycles.use_denoising = False
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    try:
        sc.render.compositor_device = "CPU"
    except Exception:
        pass
    sc.render.bake.margin_type = "EXTEND"
    return sc


def lin(c):
    """sRGB (0-255 of 0-1) naar lineair (0-1)."""

    def f(v):
        v = v / 255.0 if v > 1.0 else v
        return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4

    return tuple(f(v) for v in c[:3])


def mix_rgb(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def shade(c, t):
    """Kleur (0-255) lichter (t > 0) of donkerder (t < 0), net als ArenaParts.shade."""
    if t >= 0:
        return mix_rgb(c, (255, 255, 255), t)
    return mix_rgb(c, (0, 0, 0), -t)


def to_srgb8(arr):
    a = np.clip(arr, 0.0, 1.0)
    s = np.where(a <= 0.0031308, a * 12.92, 1.055 * np.power(a, 1 / 2.4) - 0.055)
    return np.clip(np.round(s * 255.0), 0, 255).astype(np.uint8)


# --------------------------------------------------------------------------------------------------------------
# Meshes bouwen met bmesh (afgeronde randen, per steen een eigen toevalsgetal voor kleurvariatie)
# --------------------------------------------------------------------------------------------------------------


class Mesh:
    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.rnd = self.bm.faces.layers.float.new("rnd")
        self.mats = []

    def mi(self, mat):
        if mat not in self.mats:
            self.mats.append(mat)
        return self.mats.index(mat)

    def _bevel(self, verts, bevel, segs, profile, angle):
        if bevel <= 0:
            return set()
        self.bm.normal_update()
        edges = set()
        for v in verts:
            if not v.is_valid:
                continue
            for e in v.link_edges:
                if len(e.link_faces) == 2:
                    if e.link_faces[0].normal.angle(e.link_faces[1].normal, 0.0) > angle:
                        edges.add(e)
        if not edges:
            return set()
        res = bmesh.ops.bevel(
            self.bm,
            geom=list(edges),
            offset=bevel,
            offset_type="OFFSET",
            segments=segs,
            profile=profile,
            affect="EDGES",
            clamp_overlap=True,
        )
        return set(res["faces"])

    def _finish(self, verts, mat, rnd, bevel, segs, profile, delete_bottom, angle=math.radians(35)):
        idx = self.mi(mat)
        r = random.random() if rnd is None else rnd

        def paint_faces(faces):
            for f in faces:
                if f.is_valid:
                    f.material_index = idx
                    f[self.rnd] = r

        # Eerst kleuren, dan afronden: nieuwe vlakken van de bevel nemen het materiaal van hun buren over.
        paint_faces({f for v in verts if v.is_valid for f in v.link_faces})
        new_faces = self._bevel(verts, bevel, segs, profile, angle)
        faces = {f for v in verts if v.is_valid for f in v.link_faces} | new_faces
        faces = {f for f in faces if f.is_valid}
        paint_faces(faces)
        self.bm.normal_update()
        if delete_bottom:
            bottom = [f for f in faces if f.normal.z < -0.98]
            if bottom:
                bmesh.ops.delete(self.bm, geom=bottom, context="FACES")
                faces = {f for f in faces if f.is_valid}
        return faces

    def box(self, center, size, mat, bevel=0.0, segs=2, rot=(0, 0, 0), rnd=None, delete_bottom=True,
            profile=0.5, top_scale=(1.0, 1.0), angle=math.radians(35)):
        res = bmesh.ops.create_cube(self.bm, size=1.0)
        verts = res["verts"]
        for v in verts:
            if v.co.z > 0:
                v.co.x *= top_scale[0]
                v.co.y *= top_scale[1]
        m = Matrix.Translation(Vector(center)) @ Euler(rot).to_matrix().to_4x4() @ Matrix.Diagonal((*size, 1.0))
        bmesh.ops.transform(self.bm, matrix=m, verts=verts)
        return self._finish(verts, mat, rnd, bevel, segs, profile, delete_bottom, angle)

    def cyl(self, base, r, h, mat, sides=12, r_top=None, bevel=0.0, segs=2, rnd=None, delete_bottom=True,
            rot=(0, 0, 0), profile=0.5, angle=math.radians(35)):
        """Staande cilinder (of afgeknotte kegel) met de onderkant op `base`."""
        res = bmesh.ops.create_cone(
            self.bm, cap_ends=True, cap_tris=False, segments=sides, radius1=r,
            radius2=r if r_top is None else r_top, depth=h,
        )
        verts = res["verts"]
        m = Matrix.Translation(Vector(base)) @ Euler(rot).to_matrix().to_4x4() @ Matrix.Translation((0, 0, h / 2))
        bmesh.ops.transform(self.bm, matrix=m, verts=verts)
        return self._finish(verts, mat, rnd, bevel, segs, profile, delete_bottom, angle)

    def sphere(self, center, r, mat, scale=(1, 1, 1), segs=12, rings=8, rnd=None):
        res = bmesh.ops.create_uvsphere(self.bm, u_segments=segs, v_segments=rings, radius=r)
        verts = res["verts"]
        m = Matrix.Translation(Vector(center)) @ Matrix.Diagonal((*scale, 1.0))
        bmesh.ops.transform(self.bm, matrix=m, verts=verts)
        return self._finish(verts, mat, rnd, 0.0, 1, 0.5, False)

    def quad_grid(self, x0, x1, y0, y1, z, nx, ny, mat_fn, rnd=None):
        """Plat raster (bijvoorbeeld de vloer), één vlak per cel; mat_fn(i, j) kiest het materiaal per cel."""
        verts = {}
        for i in range(nx + 1):
            for j in range(ny + 1):
                verts[i, j] = self.bm.verts.new((x0 + (x1 - x0) * i / nx, y0 + (y1 - y0) * j / ny, z))
        faces = []
        for i in range(nx):
            for j in range(ny):
                m = mat_fn(i, j)
                if m is None:
                    continue
                f = self.bm.faces.new((verts[i, j], verts[i + 1, j], verts[i + 1, j + 1], verts[i, j + 1]))
                f.material_index = self.mi(m)
                f[self.rnd] = random.random() if rnd is None else rnd
                faces.append(f)
        return faces

    def poly_prism(self, pts, z0, z1, mat, bevel=0.0, segs=2, rnd=None, delete_bottom=True):
        """Prisma met een willekeurige (bolle) veelhoek als grondvlak, bijv. een onregelmatige tegel."""
        bottom = [self.bm.verts.new((p[0], p[1], z0)) for p in pts]
        top = [self.bm.verts.new((p[0], p[1], z1)) for p in pts]
        n = len(pts)
        self.bm.faces.new(list(reversed(bottom)))
        self.bm.faces.new(top)
        for i in range(n):
            j = (i + 1) % n
            self.bm.faces.new((bottom[i], bottom[j], top[j], top[i]))
        return self._finish(bottom + top, mat, rnd, bevel, segs, 0.5, delete_bottom)

    def to_object(self, collection=None, sharp_angle=40):
        me = bpy.data.meshes.new(self.name)
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=1e-5)
        self.bm.to_mesh(me)
        self.bm.free()
        for m in self.mats:
            me.materials.append(m)
        ob = bpy.data.objects.new(self.name, me)
        (collection or bpy.context.scene.collection).objects.link(ob)
        me.shade_smooth()
        try:
            me.set_sharp_from_angle(angle=math.radians(sharp_angle))
        except Exception:
            pass
        select_only(ob)
        mod = ob.modifiers.new("wn", "WEIGHTED_NORMAL")
        mod.keep_sharp = True
        mod.mode = "FACE_AREA"
        bpy.ops.object.modifier_apply(modifier=mod.name)
        return ob


def select_only(ob):
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob


def tri_count(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


# --------------------------------------------------------------------------------------------------------------
# "Verf": een materiaal dat de kleur zonder licht berekent (dambord, toeval per steen, ruis, lichte randjes).
# Elke verf heeft twee uitgangen: Emission (voor de verf-bak) en Diffuse (voor de licht-bak, zodat het
# kaatslicht de goede kleur heeft). set_mode() kiest welke aan de Material Output hangt.
# --------------------------------------------------------------------------------------------------------------

PAINTS = []


def _node(nt, kind, loc, **props):
    n = nt.nodes.new(kind)
    n.location = loc
    for k, v in props.items():
        setattr(n, k, v)
    return n


def _math(nt, op, a, b=None, loc=(0, 0), clamp=False):
    n = _node(nt, "ShaderNodeMath", loc, operation=op, use_clamp=clamp)
    for i, v in enumerate((a, b)):
        if v is None:
            continue
        if isinstance(v, (int, float)):
            n.inputs[i].default_value = v
        else:
            nt.links.new(v, n.inputs[i])
    return n.outputs[0]


def _mix(nt, blend, fac, a, b, loc=(0, 0)):
    n = _node(nt, "ShaderNodeMix", loc, data_type="RGBA", blend_type=blend)
    n.clamp_result = False
    for idx, v in ((0, fac), (6, a), (7, b)):
        if isinstance(v, (int, float)):
            n.inputs[idx].default_value = v
        elif isinstance(v, tuple):
            n.inputs[idx].default_value = (*v[:3], 1.0)
        else:
            nt.links.new(v, n.inputs[idx])
    return n.outputs[2]


def paint(name, a, b=None, *, var=0.0, checker=None, noise=0.08, noise_scale=0.15, edge=0.22,
          edge_color=(255, 246, 225), edge_radius=0.08, cavity=0.0, top_light=0.0, height_grad=None,
          spots=None, rows=None):
    """Maakt een verf-materiaal.

    a, b        : sRGB-kleuren 0-255. Zonder `checker` mengt het toevalsgetal per steen (var) tussen a en b.
    checker     : (tegelgrootte, x0, y0): dambord over de wereld, a en b om en om (zoals het gras).
    noise       : sterkte van de grote zachte vlekken (handgeschilderd gevoel), noise_scale in 1/stud.
    edge        : sterkte van de lichte randjes op afgeronde hoeken (Bevel-node), vooral op bovenranden.
    cavity      : extra donker in naden en hoekjes (AO-node binnen het object zelf).
    height_grad : (z0, z1, donker): onderkant donkerder dan de bovenkant (torens, muren).
    spots       : (kleur, schaal, drempel): kleine vlekjes (bloemetjes, blaadjes) op het oppervlak.
    """
    m = bpy.data.materials.new(name)
    try:
        m.use_nodes = True
    except Exception:
        pass
    nt = m.node_tree
    nt.nodes.clear()
    out = _node(nt, "ShaderNodeOutputMaterial", (1600, 0))
    geo = _node(nt, "ShaderNodeNewGeometry", (-1400, 200))
    sep = _node(nt, "ShaderNodeSeparateXYZ", (-1200, 200))
    nt.links.new(geo.outputs["Position"], sep.inputs[0])
    attr = _node(nt, "ShaderNodeAttribute", (-1400, -100), attribute_name="rnd")

    la, lb = lin(a), lin(b if b is not None else a)
    if checker:
        size, x0, y0 = checker
        cx = _math(nt, "FLOOR", _math(nt, "DIVIDE", _math(nt, "SUBTRACT", sep.outputs[0], x0), size))
        cy = _math(nt, "FLOOR", _math(nt, "DIVIDE", _math(nt, "SUBTRACT", sep.outputs[1], y0), size))
        fac = _math(nt, "FLOORED_MODULO", _math(nt, "ADD", cx, cy), 2.0)
        if var > 0:
            fac = _math(nt, "ADD", _math(nt, "MULTIPLY", fac, 1.0 - var),
                        _math(nt, "MULTIPLY", attr.outputs["Fac"], var))
    else:
        fac = _math(nt, "MULTIPLY", attr.outputs["Fac"], var if b is not None else 0.0)
    base = _mix(nt, "MIX", fac, la, lb, (-600, 0))

    # Grote zachte vlekken: kleurvariatie zoals bij met de hand geschilderde textures.
    if noise > 0:
        tex = _node(nt, "ShaderNodeTexNoise", (-1000, -300))
        tex.inputs["Scale"].default_value = noise_scale
        tex.inputs["Detail"].default_value = 2.0
        tex.inputs["Roughness"].default_value = 0.55
        nt.links.new(geo.outputs["Position"], tex.inputs["Vector"])
        mr = _node(nt, "ShaderNodeMapRange", (-800, -300))
        mr.inputs[1].default_value = 0.3
        mr.inputs[2].default_value = 0.7
        mr.inputs[3].default_value = 1.0 - noise
        mr.inputs[4].default_value = 1.0 + noise
        nt.links.new(tex.outputs["Fac"], mr.inputs[0])
        base = _mix(nt, "MULTIPLY", 1.0, base, mr.outputs[0], (-400, 0))

    if spots:
        scol, sscale, thr = spots
        vor = _node(nt, "ShaderNodeTexVoronoi", (-1000, -600))
        vor.inputs["Scale"].default_value = sscale
        vor.inputs["Randomness"].default_value = 1.0
        nt.links.new(geo.outputs["Position"], vor.inputs["Vector"])
        # Klein rondje rond elk Voronoi-punt, alleen bij een deel van de punten (drempel op de celkleur).
        dot = _math(nt, "LESS_THAN", vor.outputs["Distance"], 0.16)
        sep2 = _node(nt, "ShaderNodeSeparateColor", (-800, -650))
        nt.links.new(vor.outputs["Color"], sep2.inputs[0])
        keep = _math(nt, "GREATER_THAN", sep2.outputs[0], thr)
        base = _mix(nt, "MIX", _math(nt, "MULTIPLY", dot, keep), base, lin(scol), (-200, -200))

    if height_grad:
        z0, z1, dark = height_grad
        mr = _node(nt, "ShaderNodeMapRange", (-600, 400))
        mr.inputs[1].default_value = z0
        mr.inputs[2].default_value = z1
        mr.inputs[3].default_value = 1.0 - dark
        mr.inputs[4].default_value = 1.0
        nt.links.new(sep.outputs[2], mr.inputs[0])
        base = _mix(nt, "MULTIPLY", 1.0, base, mr.outputs[0], (-100, 200))

    if rows:
        # Rijen dakpannen: lijnen op vaste hoogtes (op een schilddak lopen die als vierkanten rond).
        spacing, dark = rows
        fr = _math(nt, "FRACT", _math(nt, "DIVIDE", sep.outputs[2], spacing))
        line = _node(nt, "ShaderNodeMapRange", (-300, 300))
        line.inputs[1].default_value = 0.72
        line.inputs[2].default_value = 1.0
        line.inputs[3].default_value = 1.0
        line.inputs[4].default_value = 1.0 - dark
        nt.links.new(fr, line.inputs[0])
        base = _mix(nt, "MULTIPLY", 1.0, base, line.outputs[0], (-50, 300))

    diffuse_color = base  # voor het kaatslicht: geen dure randjes/AO nodig

    if edge > 0:
        bev = _node(nt, "ShaderNodeBevel", (-600, 700), samples=6)
        bev.inputs["Radius"].default_value = edge_radius
        dot = _node(nt, "ShaderNodeVectorMath", (-400, 700), operation="DOT_PRODUCT")
        nt.links.new(bev.outputs[0], dot.inputs[0])
        nt.links.new(geo.outputs["Normal"], dot.inputs[1])
        mr = _node(nt, "ShaderNodeMapRange", (-200, 700))
        mr.inputs[1].default_value = 0.995
        mr.inputs[2].default_value = 0.88
        nt.links.new(dot.outputs["Value"], mr.inputs[0])
        # Vooral op naar boven gerichte randen (daar valt het licht op).
        nz = _node(nt, "ShaderNodeSeparateXYZ", (-600, 900))
        nt.links.new(geo.outputs["Normal"], nz.inputs[0])
        up = _math(nt, "ADD", _math(nt, "MULTIPLY", nz.outputs[2], 0.6), 0.4, clamp=True)
        f = _math(nt, "MULTIPLY", _math(nt, "MULTIPLY", mr.outputs[0], up), edge)
        base = _mix(nt, "SCREEN", f, base, lin(edge_color), (100, 500))

    if cavity > 0:
        ao = _node(nt, "ShaderNodeAmbientOcclusion", (-400, 1000), samples=8, only_local=True)
        ao.inputs["Distance"].default_value = 0.35
        mr = _node(nt, "ShaderNodeMapRange", (-200, 1000))
        mr.inputs[1].default_value = 0.2
        mr.inputs[2].default_value = 1.0
        mr.inputs[3].default_value = 1.0 - cavity
        mr.inputs[4].default_value = 1.0
        nt.links.new(ao.outputs["AO"], mr.inputs[0])
        base = _mix(nt, "MULTIPLY", 1.0, base, mr.outputs[0], (300, 700))

    emit = _node(nt, "ShaderNodeEmission", (1300, 200), name="PaintEmit")
    nt.links.new(base, emit.inputs["Color"])
    emit.inputs["Strength"].default_value = 1.0
    dif = _node(nt, "ShaderNodeBsdfDiffuse", (1300, -100), name="PaintDiffuse")
    nt.links.new(diffuse_color, dif.inputs["Color"])
    add_mask(nt, False)
    nt.links.new(emit.outputs[0], out.inputs["Surface"])
    m["paint"] = True
    PAINTS.append(m)
    return m


def add_mask(nt, glowing):
    """Zwart/wit-masker: wit = dit stukje geeft zelf licht (raampjes), daar telt het gebakken licht niet."""
    mk = _node(nt, "ShaderNodeEmission", (1300, -300), name="MaskEmit")
    mk.inputs["Color"].default_value = (1, 1, 1, 1) if glowing else (0, 0, 0, 1)
    mk.inputs["Strength"].default_value = 1.0


def flat(name, rgb, strength=1.0):
    """Effen kleur die zelf licht geeft (gloeiende ramen, lava): in de licht-bak telt hij als lamp."""
    m = bpy.data.materials.new(name)
    try:
        m.use_nodes = True
    except Exception:
        pass
    nt = m.node_tree
    nt.nodes.clear()
    out = _node(nt, "ShaderNodeOutputMaterial", (400, 0))
    emit = _node(nt, "ShaderNodeEmission", (200, 100), name="PaintEmit")
    emit.inputs["Color"].default_value = (*lin(rgb), 1)
    emit.inputs["Strength"].default_value = 1.0
    dif = _node(nt, "ShaderNodeEmission", (200, -100), name="PaintDiffuse")
    dif.inputs["Color"].default_value = (*lin(rgb), 1)
    dif.inputs["Strength"].default_value = strength
    add_mask(nt, True)
    nt.links.new(emit.outputs[0], out.inputs["Surface"])
    m["paint"] = True
    m["glow"] = True
    PAINTS.append(m)
    return m


def set_mode(mode):
    """'emit' = verf zonder licht, 'diffuse' = wit-grijs oppervlak dat licht ontvangt en kaatst."""
    for m in PAINTS:
        nt = m.node_tree
        out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
        src = nt.nodes[{"emit": "PaintEmit", "diffuse": "PaintDiffuse", "mask": "MaskEmit"}[mode]]
        nt.links.new(src.outputs[0], out.inputs["Surface"])


# --------------------------------------------------------------------------------------------------------------
# Licht zoals in Clash Royale (gemeten op een Clash Royale-screenshot): de schaduwen van de torens vallen naar
# linksvoor, dus de zon staat rechtsachter en hoog (~60 graden). Bovenkanten zijn licht, voorkanten in de schaduw.
# Een sterke blauwe lucht vult de schaduwen: daardoor zijn ze blauw-paars in plaats van zwart.
# --------------------------------------------------------------------------------------------------------------

SUN_DIR = (0.45, 0.38, 1.0)  # richting náár de zon (x = rechts, y = naar achteren, z = omhoog)


def light_rig(sun_dir=SUN_DIR, sun_color=(255, 236, 205), sun_strength=3.0, sun_angle=6.0,
              sky_color=(165, 190, 255), sky_strength=1.64):
    sc = bpy.context.scene
    sun = bpy.data.lights.new("Zon", "SUN")
    sun.energy = sun_strength
    sun.color = lin(sun_color)
    sun.angle = math.radians(sun_angle)
    ob = bpy.data.objects.new("Zon", sun)
    sc.collection.objects.link(ob)
    # Een zonnelamp schijnt langs zijn eigen -Z: draai -Z naar de grond, dus +Z naar de zon.
    ob.rotation_euler = Vector(sun_dir).normalized().to_track_quat("Z", "Y").to_euler()
    world = bpy.data.worlds.new("Lucht")
    sc.world = world
    try:
        world.use_nodes = True
    except Exception:
        pass
    bg = world.node_tree.nodes.get("Background") or world.node_tree.nodes.new("ShaderNodeBackground")
    bg.inputs["Color"].default_value = (*lin(sky_color), 1)
    bg.inputs["Strength"].default_value = sky_strength
    outs = [n for n in world.node_tree.nodes if n.type == "OUTPUT_WORLD"]
    wout = outs[0] if outs else world.node_tree.nodes.new("ShaderNodeOutputWorld")
    world.node_tree.links.new(bg.outputs[0], wout.inputs["Surface"])
    world.light_settings.distance = 6.0
    cy = sc.cycles
    cy.max_bounces = 3
    cy.diffuse_bounces = 2
    cy.glossy_bounces = 0
    cy.transmission_bounces = 0
    cy.volume_bounces = 0
    cy.transparent_max_bounces = 2
    cy.sample_clamp_indirect = 2.0
    return ob


# --------------------------------------------------------------------------------------------------------------
# UV's
# --------------------------------------------------------------------------------------------------------------


def uv_planar(ob, x0, x1, y0, y1):
    """Bovenaanzicht-projectie: elke stud op de vloer krijgt evenveel pixels (zoals een geschilderde vloerplaat)."""
    me = ob.data
    bm = bmesh.new()
    bm.from_mesh(me)
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        for lp in f.loops:
            co = lp.vert.co
            lp[uv].uv = ((co.x - x0) / (x1 - x0), (co.y - y0) / (y1 - y0))
    bm.to_mesh(me)
    bm.free()


def uv_view(ob, pitch_deg, x0, x1, w0, w1):
    """Projectie vanuit de spelcamera (schuin van voren): wat de camera ziet, krijgt de pixels."""
    s, c = math.sin(math.radians(pitch_deg)), math.cos(math.radians(pitch_deg))
    me = ob.data
    bm = bmesh.new()
    bm.from_mesh(me)
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        for lp in f.loops:
            co = lp.vert.co
            w = co.y * s + co.z * c
            lp[uv].uv = ((co.x - x0) / (x1 - x0), (w - w0) / (w1 - w0))
    bm.to_mesh(me)
    bm.free()


def view_bounds(ob, pitch_deg):
    s, c = math.sin(math.radians(pitch_deg)), math.cos(math.radians(pitch_deg))
    xs = [v.co.x for v in ob.data.vertices]
    ws = [v.co.y * s + v.co.z * c for v in ob.data.vertices]
    return min(xs), max(xs), min(ws), max(ws)


def uv_smart(ob, margin=0.006, angle=66):
    select_only(ob)
    me = ob.data
    while me.uv_layers:
        me.uv_layers.remove(me.uv_layers[0])
    me.uv_layers.new(name="UVMap")
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(angle), island_margin=margin, correct_aspect=True)
    try:
        bpy.ops.uv.average_islands_scale()
    except Exception:
        pass
    bpy.ops.uv.pack_islands(margin=margin)
    bpy.ops.object.mode_set(mode="OBJECT")


def delete_faces_facing(ob, direction, limit=0.08):
    """Haalt vlakken weg die van de camera af wijzen (die zie je in de game nooit)."""
    d = Vector(direction).normalized()
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.normal_update()
    gone = [f for f in bm.faces if f.normal.dot(d) > limit]
    if gone:
        bmesh.ops.delete(bm, geom=gone, context="FACES")
    bm.to_mesh(ob.data)
    bm.free()


# --------------------------------------------------------------------------------------------------------------
# Bakken
# --------------------------------------------------------------------------------------------------------------


def _target(ob, img):
    for m in ob.data.materials:
        nt = m.node_tree
        node = nt.nodes.get("BakeTarget")
        if node is None:
            node = nt.nodes.new("ShaderNodeTexImage")
            node.name = "BakeTarget"
            node.location = (1300, -400)
        node.image = img
        for n in nt.nodes:
            n.select = False
        node.select = True
        nt.nodes.active = node


def _pixels(img):
    w, h = img.size
    a = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(a)
    return a.reshape(h, w, 4)


def bake(ob, kind, w, h, samples, margin=8):
    sc = bpy.context.scene
    sc.cycles.samples = samples
    img = bpy.data.images.new(f"{ob.name}_{kind}", w, h, alpha=False, float_buffer=True)
    try:
        img.colorspace_settings.name = "Linear Rec.709"
    except Exception:
        img.colorspace_settings.is_data = True
    _target(ob, img)
    select_only(ob)
    if kind in ("paint", "mask"):
        set_mode("emit" if kind == "paint" else "mask")
        bpy.ops.object.bake(type="EMIT", margin=margin, use_clear=True)
        set_mode("emit")
    else:
        set_mode("diffuse")
        bpy.ops.object.bake(type="DIFFUSE", pass_filter={"DIRECT", "INDIRECT"}, margin=margin, use_clear=True)
        set_mode("emit")
    arr = _pixels(img)[:, :, :3].copy()
    bpy.data.images.remove(img)
    return arr


def upsample(arr, w, h):
    """Bilineair vergroten (licht wordt op halve resolutie gebakken)."""
    sh, sw = arr.shape[:2]
    ys = (np.arange(h) + 0.5) * sh / h - 0.5
    xs = (np.arange(w) + 0.5) * sw / w - 0.5
    y0 = np.clip(np.floor(ys).astype(int), 0, sh - 1)
    x0 = np.clip(np.floor(xs).astype(int), 0, sw - 1)
    y1 = np.clip(y0 + 1, 0, sh - 1)
    x1 = np.clip(x0 + 1, 0, sw - 1)
    fy = np.clip(ys - y0, 0, 1)[:, None, None]
    fx = np.clip(xs - x0, 0, 1)[None, :, None]
    a = arr[y0][:, x0]
    b = arr[y0][:, x1]
    c = arr[y1][:, x0]
    d = arr[y1][:, x1]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def soften(arr, passes=1):
    """Kleine 3x3-vervaging tegen ruis in het gebakken licht."""
    out = arr
    for _ in range(passes):
        p = np.pad(out, ((1, 1), (1, 1), (0, 0)), mode="edge")
        out = (p[:-2, :-2] + 2 * p[:-2, 1:-1] + p[:-2, 2:] + 2 * p[1:-1, :-2] + 4 * p[1:-1, 1:-1] + 2 * p[1:-1, 2:]
               + p[2:, :-2] + 2 * p[2:, 1:-1] + p[2:, 2:]) / 16.0
    return out


def save_png(arr_lin, path, alpha=None):
    from PIL import Image

    rgb = to_srgb8(arr_lin)
    if alpha is not None:
        a = np.clip(np.round(alpha * 255), 0, 255).astype(np.uint8)
        img = Image.fromarray(np.dstack([rgb, a])[::-1], "RGBA")
    else:
        img = Image.fromarray(rgb[::-1], "RGB")
    img.save(path, optimize=True)


def png_has_alpha(path):
    """Kijkt in de PNG-kop of het plaatje echt een alfakanaal heeft (Blender meldt altijd 4 kanalen)."""
    with open(path, "rb") as f:
        head = f.read(26)
    return len(head) == 26 and head[25] in (4, 6)


def fix_alpha_links():
    """Oudere .blend-bestanden: haalt de alfa weg bij materialen waarvan de PNG geen alfakanaal heeft,
    zodat alleen de schaduwkaarten doorzichtig worden (anders zet de importer alles op 'transparant')."""
    for m in bpy.data.materials:
        if not m.get("baked"):
            continue
        nt = m.node_tree
        tex = next((n for n in nt.nodes if n.type == "TEX_IMAGE" and n.image), None)
        if tex is None or png_has_alpha(bpy.path.abspath(tex.image.filepath)):
            continue
        pr = nt.nodes["BakedPrincipled"]
        for link in list(pr.inputs["Alpha"].links):
            nt.links.remove(link)
        pr.inputs["Alpha"].default_value = 1.0
        for n in list(nt.nodes):
            if n.name == "BakedMix" or n.type == "BSDF_TRANSPARENT":
                nt.nodes.remove(n)


def baked_material(name, png_path):
    """Eindmateriaal met de gebakken PNG: Emission (voor previews) en Principled (voor de FBX-export)."""
    m = bpy.data.materials.new(name)
    try:
        m.use_nodes = True
    except Exception:
        pass
    nt = m.node_tree
    nt.nodes.clear()
    out = _node(nt, "ShaderNodeOutputMaterial", (600, 0))
    tex = _node(nt, "ShaderNodeTexImage", (-300, 0))
    tex.image = bpy.data.images.load(png_path, check_existing=True)
    emit = _node(nt, "ShaderNodeEmission", (200, 150), name="BakedEmit")
    nt.links.new(tex.outputs["Color"], emit.inputs["Color"])
    pr = _node(nt, "ShaderNodeBsdfPrincipled", (200, -150), name="BakedPrincipled")
    nt.links.new(tex.outputs["Color"], pr.inputs["Base Color"])
    if png_has_alpha(png_path):
        nt.links.new(tex.outputs["Alpha"], pr.inputs["Alpha"])
        mix = _node(nt, "ShaderNodeMixShader", (400, 300), name="BakedMix")
        tr = _node(nt, "ShaderNodeBsdfTransparent", (200, 350))
        nt.links.new(tex.outputs["Alpha"], mix.inputs[0])
        nt.links.new(tr.outputs[0], mix.inputs[1])
        nt.links.new(emit.outputs[0], mix.inputs[2])
        nt.links.new(mix.outputs[0], out.inputs["Surface"])
    else:
        nt.links.new(emit.outputs[0], out.inputs["Surface"])
    pr.inputs["Roughness"].default_value = 1.0
    m["baked"] = True
    return m


def baked_mode(mode):
    """'preview' = emissie (precies de gebakken kleur), 'export' = Principled met textuur (voor FBX)."""
    for m in bpy.data.materials:
        if not m.get("baked"):
            continue
        nt = m.node_tree
        out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
        if mode == "export":
            nt.links.new(nt.nodes["BakedPrincipled"].outputs[0], out.inputs["Surface"])
        elif "BakedMix" in nt.nodes:
            nt.links.new(nt.nodes["BakedMix"].outputs[0], out.inputs["Surface"])
        else:
            nt.links.new(nt.nodes["BakedEmit"].outputs[0], out.inputs["Surface"])
