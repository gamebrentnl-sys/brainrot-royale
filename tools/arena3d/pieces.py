"""Alle stukken van de arena: vloer met dambordgras en stenen paden, rivier met oevers, bruggen, muren, de rand
eromheen en de torens (blauw onder, rood boven). Elke functie geeft Blender-objecten terug met verf-materialen.

Vormregels uit het onderzoek (Clash Royale-look): dikke afgeronde randen (bevel ~8-12 % van de kleinste maat),
stoere, iets taps toelopende vormen, rustige vlakken met weinig kleine details, gras alleen als rustig dambord.
"""

import math
import random

import bpy  # eerst bpy: dat maakt bmesh en mathutils beschikbaar
import bmesh
from mathutils import Vector

from kit import FL, FW, G, RIVER, T, Mesh, flat, lin, paint, shade, add_mask, _node, _math, _mix, PAINTS
from themes import TEAM

PITCH = 55.0  # hoek van de spelcamera boven de grond (Clash Royale ~54)


# --------------------------------------------------------------------------------------------------------------
# Verf per arena
# --------------------------------------------------------------------------------------------------------------


def water_paint(t):
    """Water: diep in het midden, lichter langs de oevers, zachte rimpelstrepen en schuimlijntjes."""
    m = bpy.data.materials.new("Water")
    try:
        m.use_nodes = True
    except Exception:
        pass
    nt = m.node_tree
    nt.nodes.clear()
    out = _node(nt, "ShaderNodeOutputMaterial", (1600, 0))
    geo = _node(nt, "ShaderNodeNewGeometry", (-1400, 0))
    sep = _node(nt, "ShaderNodeSeparateXYZ", (-1200, 0))
    nt.links.new(geo.outputs["Position"], sep.inputs[0])
    # v = 0 bij de oever dichtbij, 1 bij de verre oever.
    v = _math(nt, "DIVIDE", _math(nt, "ADD", sep.outputs[1], RIVER), 2 * RIVER)
    edge = _math(nt, "ABSOLUTE", _math(nt, "SUBTRACT", v, 0.5))  # 0 midden, 0.5 oever
    ramp = _node(nt, "ShaderNodeValToRGB", (-600, 0))
    ramp.color_ramp.interpolation = "EASE"
    river = t["River"]
    e0 = ramp.color_ramp.elements[0]
    e0.position = 0.0
    e0.color = (*lin(shade(river, -0.18)), 1)
    e1 = ramp.color_ramp.elements[1]
    e1.position = 0.42
    e1.color = (*lin(shade(river, 0.06)), 1)
    e2 = ramp.color_ramp.elements.new(0.5)
    e2.color = (*lin(shade(river, 0.28)), 1)
    nt.links.new(edge, ramp.inputs[0])
    base = ramp.outputs[0]
    # Rimpels: uitgerekte ruis langs de stroomrichting (x), alleen de toppen worden lichte streepjes.
    vm = _node(nt, "ShaderNodeVectorMath", (-1000, -300), operation="MULTIPLY")
    vm.inputs[1].default_value = (0.16, 1.5, 0.0)
    nt.links.new(geo.outputs["Position"], vm.inputs[0])
    noise = _node(nt, "ShaderNodeTexNoise", (-800, -300))
    noise.inputs["Scale"].default_value = 1.0
    noise.inputs["Detail"].default_value = 1.0
    nt.links.new(vm.outputs[0], noise.inputs["Vector"])
    mr = _node(nt, "ShaderNodeMapRange", (-600, -300))
    mr.inputs[1].default_value = 0.6
    mr.inputs[2].default_value = 0.68
    nt.links.new(noise.outputs["Fac"], mr.inputs[0])
    ripple = _math(nt, "MULTIPLY", mr.outputs[0], _math(nt, "SUBTRACT", 0.62, edge, clamp=True))
    base = _mix(nt, "MIX", _math(nt, "MULTIPLY", ripple, 0.55), base, lin(shade(river, 0.55)), (-200, 0))
    # Schuimlijntje vlak langs beide oevers.
    foam = _math(nt, "GREATER_THAN", edge, 0.455)
    base = _mix(nt, "MIX", _math(nt, "MULTIPLY", foam, 0.65), base, lin(shade(river, 0.75)), (0, 0))
    emit = _node(nt, "ShaderNodeEmission", (1300, 200), name="PaintEmit")
    nt.links.new(base, emit.inputs["Color"])
    dif = _node(nt, "ShaderNodeBsdfDiffuse", (1300, -100), name="PaintDiffuse")
    nt.links.new(base, dif.inputs["Color"])
    add_mask(nt, False)
    nt.links.new(emit.outputs[0], out.inputs["Surface"])
    m["paint"] = True
    PAINTS.append(m)
    return m


class Paints:
    def __init__(self, t):
        self.t = t
        stone_hi = t["TowerStone"]
        self.grass = paint("Gras", t["FloorA"], t["FloorB"], checker=(T, -FW, -FL), noise=0.05, noise_scale=0.09,
                           edge=0.0)
        self.grout = paint("Voeg", t["Grout"], shade(t["Grout"], -0.12), var=1.0, noise=0.1, edge=0.0)
        self.path = paint("Pad", t["PathA"], t["PathB"], var=1.0, noise=0.07, noise_scale=0.4, edge=0.45,
                          edge_radius=0.1, cavity=0.12)
        self.plaza = paint("Plein", t["PlazaA"], t["PlazaB"], var=1.0, noise=0.07, noise_scale=0.4, edge=0.45,
                           edge_radius=0.1, cavity=0.12)
        self.kerb = paint("Rand", shade(t["TowerStoneMid"], 0.08), shade(t["TowerStoneMid"], -0.06), var=1.0,
                          noise=0.06, edge=0.45, cavity=0.15)
        self.bank = paint("Oever", shade(t["TowerStoneMid"], -0.2), shade(t["TowerStoneDark"], 0.08), var=1.0,
                          edge=0.35, cavity=0.2)
        self.water = water_paint(t)
        self.wood = paint("Brugplank", t["BridgeA"], t["BridgeB"], var=1.0, noise=0.08, noise_scale=0.6, edge=0.4)
        self.wood_dark = paint("Brugbalk", t["BridgeDark"], shade(t["BridgeDark"], 0.1), var=1.0, edge=0.35)
        self.gold = paint("Goud", t["TowerAccent"], shade(t["TowerAccent"], -0.15), var=0.5, edge=0.7,
                          edge_color=(255, 252, 230), noise=0.03)
        self.plaster = paint("Pleister", t["Wall"], t["WallCap"], var=0.25, noise=0.05, edge=0.3,
                             height_grad=(G, G + 3.0, 0.1))
        self.wall_stone = paint("Muursteen", t["TowerStoneMid"], shade(t["TowerStoneDark"], 0.1), var=1.0,
                                edge=0.4, cavity=0.2)
        self.roof = paint("Dakpan", t["Roof"], shade(t["Roof"], 0.12), var=1.0, edge=0.4)
        self.post = paint("Paal", t["TowerWood"], shade(t["TowerWood"], 0.1), var=1.0, edge=0.35)
        self.outside = paint("Buiten", t["Outside"], shade(t["Outside"], -0.06), var=0.0, noise=0.09,
                             noise_scale=0.05, edge=0.0, spots=t.get("Spots"))
        self.stone = paint("Torensteen", stone_hi, t["TowerStoneMid"], var=1.0, noise=0.05, edge=0.45,
                           cavity=0.18, height_grad=(G, G + 7.0, 0.14))
        self.stone_mid = paint("Torensteen2", t["TowerStoneMid"], shade(t["TowerStoneMid"], -0.08), var=1.0,
                               edge=0.45, cavity=0.18)
        self.stone_dark = paint("Torensteen3", t["TowerStoneDark"], shade(t["TowerStoneDark"], 0.1), var=1.0,
                                edge=0.4, cavity=0.2)
        self.tower_wood = paint("Torenhout", t["TowerWood"], shade(t["TowerWood"], 0.12), var=1.0, edge=0.35)
        self.glow = flat("Gloed", t["TowerGlow"], strength=4.0)
        self.team = {k: paint("Team" + k, v, shade(v, -0.08), var=0.7, noise=0.04, edge=0.45) for k, v in TEAM.items()}
        self.team_roof = {
            k: paint("Dak" + k, v, shade(v, -0.1), var=0.6, noise=0.05, edge=0.35, rows=(0.34, 0.22))
            for k, v in TEAM.items()
        }
        self.tuft = paint("Graspol", shade(t["FloorA"], 0.18), shade(t["FloorA"], 0.32), var=1.0, noise=0.05, edge=0.0,
                          height_grad=(G, G + 0.9, 0.08))
        self.team_dark = {
            k: paint("TeamDonker" + k, shade(v, -0.38), shade(v, -0.28), var=0.6, edge=0.35) for k, v in TEAM.items()
        }
        self.leaf = paint("Blad", (255, 176, 206), (246, 140, 186), var=1.0, noise=0.12, noise_scale=0.5, edge=0.3)
        self.bark = paint("Schors", (110, 74, 64), (92, 62, 54), var=1.0, edge=0.2)
        self.bush = paint("Struik", shade(t["Outside"], -0.12), shade(t["Outside"], 0.05), var=1.0, noise=0.1,
                          noise_scale=0.6, edge=0.35)


# --------------------------------------------------------------------------------------------------------------
# Vloer
# --------------------------------------------------------------------------------------------------------------


def is_path(xi, yi):
    """Smalle padenlus zoals in Clash Royale (één tegel breed): van de koning opzij naar de zijtorens en daar
    rechtdoor naar de brug."""
    ly = yi if yi < 15 else 31 - yi
    lane = xi in (3, 14) and 3 <= ly <= 14
    cross = 3 <= xi <= 14 and ly == 3
    landing = (2 <= xi <= 4 or 13 <= xi <= 15) and 13 <= ly <= 14  # zo breed als de brug
    return (lane or cross or landing) and not is_plaza(xi, yi)


def is_plaza(xi, yi):
    """Stenen vloer onder en rond de koningstoren."""
    ly = yi if yi < 15 else 31 - yi
    return 6 <= xi <= 11 and 0 <= ly <= 5


def raised_cell(mesh, x0, y0, x1, y1, gap, height, top_mat, gap_mat, bevel, rng, tilt=0.015):
    """Een steen die uit de vloer omhoog komt: voeg rondom (gap_mat), daarboven een afgeronde steen.
    Alles is één doorlopend oppervlak, zodat de bovenaanzicht-UV nergens overlapt."""
    bm = mesh.bm
    a = bm.verts.new((x0, y0, G))
    b = bm.verts.new((x1, y0, G))
    c = bm.verts.new((x1, y1, G))
    d = bm.verts.new((x0, y1, G))
    f = bm.faces.new((a, b, c, d))
    # Materiaal en toevalsgetal vóór het insetten/extruderen zetten: alle nieuwe vlakken erven het.
    ti = mesh.mi(top_mat)
    r = rng.random()
    f.material_index = ti
    f[mesh.rnd] = r
    res = bmesh.ops.inset_individual(bm, faces=[f], thickness=gap, depth=0.0, use_even_offset=True)
    ring = res["faces"]
    gi = mesh.mi(gap_mat)
    for rf in ring:
        rf.material_index = gi
        rf[mesh.rnd] = rng.random()
    ext = bmesh.ops.extrude_face_region(bm, geom=[f])
    top_verts = [e for e in ext["geom"] if isinstance(e, bmesh.types.BMVert)]
    # Iets scheef en verschillend hoog: met de hand gelegd.
    hx, hy = rng.uniform(-tilt, tilt), rng.uniform(-tilt, tilt)
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    for v in top_verts:
        v.co.z = G + height + (v.co.x - cx) * hx + (v.co.y - cy) * hy
    bm.normal_update()
    side_and_top = {fc for v in top_verts for fc in v.link_faces}
    top_edges = [e for e in {e for v in top_verts for e in v.link_edges} if all(v in top_verts for v in e.verts)]
    res = bmesh.ops.bevel(bm, geom=top_edges, offset=bevel, offset_type="OFFSET", segments=2, profile=0.5,
                          affect="EDGES", clamp_overlap=True)
    side_and_top |= set(res["faces"])
    side_and_top |= {fc for v in top_verts if v.is_valid for fc in v.link_faces}
    for fc in side_and_top:
        if fc.is_valid:
            fc.material_index = ti
            fc[mesh.rnd] = r


def stones_in_tile(mesh, x0, y0, mat, gap_mat, rng):
    """1, 2 of 4 stenen per tegel, net als een met de hand gelegd pad."""
    r = rng.random()
    if r < 0.72:
        cells = [(0, 0, 1, 1)]
    elif r < 0.95:
        if rng.random() < 0.5:
            cells = [(0, 0, 0.5, 1), (0.5, 0, 0.5, 1)]
        else:
            cells = [(0, 0, 1, 0.5), (0, 0.5, 1, 0.5)]
    else:
        cells = [(0, 0, 0.5, 0.5), (0.5, 0, 0.5, 0.5), (0, 0.5, 0.5, 0.5), (0.5, 0.5, 0.5, 0.5)]
    for cx, cy, cw, ch in cells:
        raised_cell(mesh, x0 + cx * T, y0 + cy * T, x0 + (cx + cw) * T, y0 + (cy + ch) * T,
                    gap=rng.uniform(0.11, 0.15), height=rng.uniform(0.15, 0.2), top_mat=mat, gap_mat=gap_mat,
                    bevel=0.16, rng=rng)


def field_chunk(P, half, side, rng):
    """Een kwart van het veld: dambordgras, paden, plein en de stenen rand langs de rivier."""
    name = f"Floor_{'Bottom' if half < 0 else 'Top'}_{'L' if side < 0 else 'R'}"
    mesh = Mesh(name)
    xs = range(0, 9) if side < 0 else range(9, 18)
    ys = range(0, 15) if half < 0 else range(17, 32)
    kerb_depth = 1.1
    for xi in xs:
        for yi in ys:
            x0, y0 = (xi - 9) * T, (yi - 16) * T
            x1, y1 = x0 + T, y0 + T
            # Rij langs de rivier: het laatste stukje is een stenen rand.
            if half < 0 and yi == 14:
                y1 = -RIVER - kerb_depth
            if half > 0 and yi == 17:
                y0 = RIVER + kerb_depth
            if is_path(xi, yi) or is_plaza(xi, yi):
                if y1 - y0 < T - 0.01:
                    raised_cell(mesh, x0, y0, x1, y1, 0.08, 0.14, P.path if is_path(xi, yi) else P.plaza,
                                P.grout, 0.1, rng)
                else:
                    stones_in_tile(mesh, x0, y0, P.path if is_path(xi, yi) else P.plaza, P.grout, rng)
            else:
                mesh.quad_grid(x0, x1, y0, y1, G, 1, 1, lambda i, j: P.grass)
    # Stenen rand langs de rivier (blokken van verschillende lengte).
    ky0, ky1 = (-RIVER - kerb_depth, -RIVER) if half < 0 else (RIVER, RIVER + kerb_depth)
    x = (xs[0] - 9) * T
    x_end = (xs[-1] + 1 - 9) * T
    while x < x_end - 0.01:
        length = min(rng.uniform(2.2, 3.6), x_end - x)
        if x_end - (x + length) < 1.0:
            length = x_end - x
        raised_cell(mesh, x, ky0, x + length, ky1, 0.08, 0.24, P.kerb, P.grout, 0.13, rng, tilt=0.01)
        x += length
    ob = mesh.to_object()
    x0, x1 = (xs[0] - 9) * T, (xs[-1] + 1 - 9) * T
    y0, y1 = (ys[0] - 16) * T, (ys[-1] + 1 - 16) * T
    return ob, (x0, x1, y0, y1)


# --------------------------------------------------------------------------------------------------------------
# Rivier
# --------------------------------------------------------------------------------------------------------------


def river_piece(P, side, rng, x_out=39.0):
    """Water van oever tot oever plus de stenen oevermuur aan de overkant (die kijkt naar de camera)."""
    name = f"River_{'L' if side < 0 else 'R'}"
    mesh = Mesh(name)
    x0, x1 = (-x_out, 0.0) if side < 0 else (0.0, x_out)
    wl = G - 0.95  # waterlijn
    mesh.quad_grid(x0, x1, -RIVER, RIVER, wl, 12, 2, lambda i, j: P.water, rnd=0.5)
    # Oevermuur aan de verre kant: twee lagen blokken, alleen de voorkant is te zien.
    for z0, z1 in ((wl, G - 0.45), (G - 0.45, G + 0.02)):
        x = x0
        while x < x1 - 0.01:
            length = min(rng.uniform(1.8, 3.2), x1 - x)
            if x1 - (x + length) < 0.8:
                length = x1 - x
            inset = rng.uniform(0.0, 0.06)
            mesh.box(((x + x + length) / 2, RIVER + 0.4 + inset, (z0 + z1) / 2), (length - 0.08, 0.8, z1 - z0 - 0.04),
                     P.bank, bevel=0.12, segs=2)
            x += length
    ob = mesh.to_object()
    # Wat van de camera af wijst (achterkant, bovenkanten onder de rand) bestaat in de game niet.
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.normal_update()
    gone = [f for f in bm.faces if f.normal.y > 0.3 or (f.normal.z > 0.6 and f.calc_center_median().z > wl + 0.05)]
    bmesh.ops.delete(bm, geom=gone, context="FACES")
    bm.to_mesh(ob.data)
    bm.free()
    return ob, (x0, x1)


# --------------------------------------------------------------------------------------------------------------
# Bruggen
# --------------------------------------------------------------------------------------------------------------


def bridge(P, cx, rng):
    name = f"Bridge_{'L' if cx < 0 else 'R'}"
    mesh = Mesh(name)
    half = 4.5
    y0, y1 = -4.6, 4.6
    deck = G + 0.32
    n = 10
    step = (y1 - y0) / n
    for i in range(n):
        a = y0 + i * step
        length = 2 * half - rng.uniform(0.0, 0.25)
        mesh.box((cx + rng.uniform(-0.08, 0.08), a + step / 2, deck - 0.16), (length, step - 0.07, 0.32), P.wood,
                 bevel=0.1, segs=2, rot=(0, 0, rng.uniform(-0.012, 0.012)))
    # Randbalken onder de planken.
    for sx in (-1, 1):
        mesh.box((cx + sx * (half - 0.15), 0, deck - 0.45), (0.55, y1 - y0 + 0.2, 0.6), P.wood_dark, bevel=0.14)
    # Palen met gouden "uienkapjes" en twee leuningen (Japanse brug).
    for sx in (-1, 1):
        px = cx + sx * (half - 0.2)
        for py in (y0 + 0.35, 0.0, y1 - 0.35):
            mesh.box((px, py, deck + 1.0), (0.7, 0.7, 2.0), P.wood_dark, bevel=0.14)
            mesh.cyl((px, py, deck + 2.0), 0.42, 0.18, P.gold, sides=12, bevel=0.06)
            mesh.sphere((px, py, deck + 2.45), 0.42, P.gold, scale=(1, 1, 1.05), segs=12, rings=8)
            mesh.cyl((px, py, deck + 2.8), 0.16, 0.4, P.gold, sides=8, r_top=0.02)
        for h in (0.85, 1.7):
            mesh.box((px, 0, deck + h), (0.32, y1 - y0 - 0.7, 0.3), P.wood, bevel=0.1)
    return mesh.to_object()


# --------------------------------------------------------------------------------------------------------------
# Muren rondom: stenen voet, wit pleisterwerk met houten stijlen, dakje met pannen (Japanse tuinmuur)
# --------------------------------------------------------------------------------------------------------------


def roof_prism(mesh, a, b, along_x, width, z, height, mat, mid=0.0):
    """Puntdakje over de lengte van een muur (`mid` = midden van de muur dwars op de lengte)."""
    bm = mesh.bm
    hw = width / 2

    def p(t, u, h):
        return (t, mid + u, h) if along_x else (mid + u, t, h)

    prof = [(-hw, z), (hw, z), (hw, z + 0.18), (0.0, z + height), (-hw, z + 0.18)]
    v0 = [bm.verts.new(p(a, u, h)) for u, h in prof]
    v1 = [bm.verts.new(p(b, u, h)) for u, h in prof]
    faces = [bm.faces.new(list(reversed(v0)) if along_x else v0), bm.faces.new(v1 if along_x else list(reversed(v1)))]
    nprof = len(prof)
    for i in range(nprof):
        j = (i + 1) % nprof
        quad = (v0[i], v0[j], v1[j], v1[i]) if along_x else (v0[i], v1[i], v1[j], v0[j])
        faces.append(bm.faces.new(quad))
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    return mesh._finish(v0 + v1, mat, None, 0.12, 2, 0.5, True)


def wall(P, name, x0, x1, y0, y1, rng, river_gap=False):
    mesh = Mesh(name)
    along_x = (x1 - x0) > (y1 - y0)
    length = (x1 - x0) if along_x else (y1 - y0)
    depth = (y1 - y0) if along_x else (x1 - x0)
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    a0 = x0 if along_x else y0

    def at(t, u, z):
        return (t, u, z) if along_x else (u, t, z)

    def size(l, d, h):
        return (l, d, h) if along_x else (d, l, h)

    u_mid = cy if along_x else cx
    # Stenen voet.
    t = a0
    while t < a0 + length - 0.01:
        l = min(rng.uniform(2.0, 3.4), a0 + length - t)
        if a0 + length - (t + l) < 0.8:
            l = a0 + length - t
        mesh.box(at(t + l / 2, u_mid, G + 0.35), size(l - 0.08, depth + 0.3, 0.9), P.wall_stone, bevel=0.14)
        t += l
    # Pleistermuur met houten stijlen.
    mesh.box(at(a0 + length / 2, u_mid, G + 1.6), size(length - 0.2, depth - 0.2, 1.6), P.plaster, bevel=0.12)
    n = max(2, int(length / 6.5))
    for i in range(n + 1):
        t = a0 + 0.35 + (length - 0.7) * i / n
        mesh.box(at(t, u_mid, G + 1.6), size(0.55, depth - 0.02, 1.7), P.post, bevel=0.1)
    # Dakje.
    roof_prism(mesh, a0 - 0.2, a0 + length + 0.2, along_x, depth + 0.9, G + 2.4, 0.9, P.roof, mid=u_mid)
    mesh.box(at(a0 + length / 2, u_mid, G + 3.3), size(length + 0.3, 0.42, 0.32), P.roof, bevel=0.12)
    return mesh.to_object()


def corner_pillar(mesh, P, x, y, h=4.6):
    mesh.box((x, y, G + 0.45), (3.4, 3.4, 1.0), P.wall_stone, bevel=0.25)
    mesh.box((x, y, G + 0.95 + (h - 1.6) / 2), (2.7, 2.7, h - 1.6), P.plaster, bevel=0.2, top_scale=(0.94, 0.94))
    mesh.box((x, y, G + h - 0.4), (3.5, 3.5, 0.55), P.roof, bevel=0.18)
    mesh.cyl((x, y, G + h - 0.15), 1.0, 0.9, P.roof, sides=4, r_top=0.2, rot=(0, 0, math.pi / 4))
    mesh.sphere((x, y, G + h + 0.95), 0.5, P.gold, segs=12, rings=8)


# --------------------------------------------------------------------------------------------------------------
# Rand buiten de muren
# --------------------------------------------------------------------------------------------------------------


def rim(P, name, x0, x1, y0, y1, cell=3.0):
    mesh = Mesh(name)
    nx = max(1, round((x1 - x0) / cell))
    ny = max(1, round((y1 - y0) / cell))

    def keep(i, j):
        yc = y0 + (j + 0.5) * (y1 - y0) / ny
        return None if -RIVER < yc < RIVER else P.outside

    mesh.quad_grid(x0, x1, y0, y1, G, nx, ny, keep)
    return mesh.to_object()


def sakura_tree(mesh, P, x, y, s, rng):
    mesh.cyl((x, y, G - 0.1), 0.55 * s, 3.2 * s, P.bark, sides=8, r_top=0.35 * s, bevel=0.05)
    for _ in range(6):
        ox, oy, oz = rng.uniform(-1.6, 1.6) * s, rng.uniform(-1.2, 1.2) * s, rng.uniform(3.0, 4.6) * s
        r = rng.uniform(1.4, 2.0) * s
        mesh.sphere((x + ox, y + oy, G + oz), r, P.leaf, scale=(1.1, 1.0, 0.8), segs=10, rings=7)


def bush(mesh, P, x, y, s, rng):
    for _ in range(3):
        mesh.sphere((x + rng.uniform(-0.7, 0.7) * s, y + rng.uniform(-0.5, 0.5) * s, G + 0.4 * s),
                    rng.uniform(0.8, 1.1) * s, P.bush, scale=(1.2, 1.0, 0.8), segs=10, rings=6)


# --------------------------------------------------------------------------------------------------------------
# Torens (voorkant = richting de tegenstander; blauw kijkt naar +y, rood naar -y)
# --------------------------------------------------------------------------------------------------------------


def pagoda_roof(mesh, P, x, y, z, w, h, team, top=0.16, curl=0.55, n=8):
    """Pagodedak in de teamkleur: holle (klokvormige) hellingen, opkrullende hoeken en een dikke rand.
    z = hoogte van de dakrand, h = hoogte tot de top, top = deel van de breedte dat plat blijft (voor een
    verdieping die erdoorheen steekt, of de voet van de spits)."""
    tm, td = P.team_roof[team], P.team_dark[team]
    bm = mesh.bm
    hw = w / 2

    def height(s, t):
        r = max(abs(s), abs(t))
        u = min(1.0, max(0.0, (r - top) / (1.0 - top)))
        zz = z + h * (1.0 - u) ** 1.7
        corner = (abs(s) * abs(t)) ** 2.5
        return zz + curl * corner * u ** 2.2

    N = 2 * n
    verts = {}
    for i in range(N + 1):
        for j in range(N + 1):
            s, t = -1 + i / n, -1 + j / n
            verts[i, j] = bm.verts.new((x + s * hw, y + t * hw, height(s, t)))
    ti, di = mesh.mi(tm), mesh.mi(td)
    faces = []
    for i in range(N):
        for j in range(N):
            f = bm.faces.new((verts[i, j], verts[i + 1, j], verts[i + 1, j + 1], verts[i, j + 1]))
            f.material_index = ti
            f[mesh.rnd] = 0.5
            faces.append(f)
    # Dikke dakrand: de buitenste rij een stukje naar beneden doortrekken.
    loop = [verts[i, 0] for i in range(N)] + [verts[N, j] for j in range(N)]
    loop += [verts[i, N] for i in range(N, 0, -1)] + [verts[0, j] for j in range(N, 0, -1)]
    low = []
    for v in loop:
        c = v.co
        k = 0.97
        low.append(bm.verts.new((x + (c.x - x) * k, y + (c.y - y) * k, c.z - 0.42)))
    for a in range(len(loop)):
        b = (a + 1) % len(loop)
        f = bm.faces.new((loop[b], loop[a], low[a], low[b]))
        f.material_index = di
        f[mesh.rnd] = 0.3
        faces.append(f)
    f = bm.faces.new(list(reversed(low)))
    f.material_index = di
    f[mesh.rnd] = 0.3
    faces.append(f)
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    # Hoekgraten in de donkere teamkleur, van de top naar elke opkrullende hoek.
    steps = 7
    for sx in (-1, 1):
        for sy in (-1, 1):
            yaw = math.atan2(sy, sx)
            for k in range(steps):
                a = top + (1.0 - top) * (k + 0.5) / steps
                b = top + (1.0 - top) * (k + 1.0) / steps
                za, zb = height(sx * a, sy * a), height(sx * b, sy * b)
                run = (b - a) * hw * math.sqrt(2)
                pitch = math.atan2(zb - za, run)
                cx = x + sx * (a + b) / 2 * hw
                cy = y + sy * (a + b) / 2 * hw
                mesh.box((cx, cy, (za + zb) / 2 + 0.1), (run * 1.9, 0.42, 0.26), td, bevel=0.08,
                         rot=(0, -pitch, yaw), delete_bottom=False)
    return faces


def tuft(mesh, P, x, y, s, rng):
    """Graspolletje: een paar dikke sprietjes (Clash Royale heeft ze alleen langs de randen)."""
    for _ in range(6):
        ox, oy = rng.uniform(-0.35, 0.35) * s, rng.uniform(-0.28, 0.28) * s
        mesh.cyl((x + ox, y + oy, G - 0.05), 0.24 * s, rng.uniform(0.7, 1.1) * s, P.tuft, sides=5, r_top=0.03,
                 rot=(rng.uniform(-0.4, 0.4), rng.uniform(-0.4, 0.4), 0), rnd=rng.random())


def side_tower(P, team, base, facing, rng):
    """Zijtoren: chunky stenen lantaarn (toro) met dak in de teamkleur. ~3 x 3 tegels, ~12 studs hoog."""
    x, y = base
    m = Mesh(f"SideTower_{team}")
    z = G
    m.box((x, y, z + 0.45), (9.0, 9.0, 0.9), P.stone_dark, bevel=0.32, top_scale=(0.97, 0.97))
    m.box((x, y, z + 1.08), (8.2, 8.2, 0.36), P.team[team], bevel=0.12)
    m.box((x, y, z + 1.75), (7.0, 7.0, 1.0), P.stone_mid, bevel=0.3, top_scale=(0.95, 0.95))
    m.cyl((x, y, z + 2.2), 2.15, 3.2, P.stone, sides=14, r_top=1.95, bevel=0.14)
    for h in (2.55, 4.75):
        m.cyl((x, y, z + h), 2.45, 0.4, P.stone_mid, sides=14, bevel=0.12)
    m.box((x, y, z + 5.75), (6.3, 6.3, 0.8), P.stone_mid, bevel=0.28, top_scale=(1.04, 1.04))
    m.box((x, y, z + 6.28), (5.7, 5.7, 0.3), P.team[team], bevel=0.1)
    # Lichtkastje met vier gloeiende ramen.
    m.box((x, y, z + 7.75), (4.5, 4.5, 2.7), P.stone, bevel=0.2)
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.box((x + sx * 2.15, y + sy * 2.15, z + 7.75), (0.85, 0.85, 2.85), P.tower_wood, bevel=0.14)
    for d in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        wx, wy = x + d[0] * 2.27, y + d[1] * 2.27
        m.box((wx, wy, z + 7.8), (2.3 if d[0] == 0 else 0.16, 0.16 if d[0] == 0 else 2.3, 1.7), P.glow)
        for k in (-0.55, 0.0, 0.55):
            bx, by = (wx + k, wy + d[1] * 0.06) if d[0] == 0 else (wx + d[0] * 0.06, wy + k)
            m.box((bx, by, z + 7.8), (0.13 if d[0] == 0 else 0.14, 0.14 if d[0] == 0 else 0.13, 1.75), P.tower_wood)
    # Gouden lijst boven het raam aan de voorkant.
    m.box((x, y + facing * 2.35, z + 8.8), (3.0, 0.3, 0.28), P.gold, bevel=0.08)
    m.box((x, y, z + 9.2), (5.6, 5.6, 0.4), P.team_dark[team], bevel=0.12)
    pagoda_roof(m, P, x, y, z + 9.55, 9.0, 2.5, team, top=0.14, curl=0.65)
    m.cyl((x, y, z + 11.85), 0.62, 0.4, P.gold, sides=12, bevel=0.08)
    m.sphere((x, y, z + 12.6), 0.62, P.gold, segs=14, rings=9)
    m.sphere((x, y, z + 13.3), 0.3, P.gold, segs=10, rings=7)
    return m.to_object()


def king_tower(P, team, base, facing, rng):
    """Koningstoren: pagode met drie daken in de teamkleur. ~4 x 4 tegels, ~16 studs hoog.
    Geeft (toren, luikjes) terug: de luikjes ("Lid") gaan in de game weg als de koning wakker wordt."""
    x, y = base
    m = Mesh(f"KingTower_{team}")
    z = G
    f = facing
    m.box((x, y, z + 0.55), (12.0, 12.0, 1.1), P.stone_dark, bevel=0.35, top_scale=(0.97, 0.97))
    m.box((x, y, z + 1.27), (11.2, 11.2, 0.36), P.team[team], bevel=0.12)
    m.box((x, y, z + 1.95), (10.4, 10.4, 1.0), P.stone_mid, bevel=0.3, top_scale=(0.96, 0.96))
    for i in range(3):  # trapje aan de voorkant
        m.box((x, y + f * (5.35 + 0.45 * i), z + 1.65 - 0.4 * i), (3.6, 0.9, 0.5), P.stone_mid, bevel=0.12)
    # Verdieping 1.
    m.box((x, y, z + 3.95), (8.6, 8.6, 3.0), P.plaster, bevel=0.2)
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.box((x + sx * 4.1, y + sy * 4.1, z + 3.95), (0.85, 0.85, 3.1), P.tower_wood, bevel=0.14)
    m.box((x, y, z + 5.55), (9.1, 9.1, 0.45), P.tower_wood, bevel=0.14)
    m.box((x, y + f * 4.35, z + 3.55), (2.6, 0.3, 2.3), P.tower_wood, bevel=0.1)
    m.box((x, y + f * 4.45, z + 4.8), (3.2, 0.3, 0.32), P.gold, bevel=0.08)
    for sx in (-1, 1):
        m.box((x + sx * 2.7, y + f * 4.42, z + 3.9), (1.3, 0.2, 2.3), P.team[team], bevel=0.06)
        m.box((x + sx * 2.7, y + f * 4.47, z + 5.1), (1.5, 0.26, 0.26), P.gold, bevel=0.06)
    pagoda_roof(m, P, x, y, z + 6.05, 12.6, 1.7, team, top=0.52, curl=0.7)
    # Verdieping 2.
    m.box((x, y, z + 7.95), (6.4, 6.4, 1.9), P.plaster, bevel=0.18)
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.box((x + sx * 3.0, y + sy * 3.0, z + 7.95), (0.7, 0.7, 2.0), P.tower_wood, bevel=0.12)
    m.box((x, y, z + 8.95), (6.8, 6.8, 0.36), P.tower_wood, bevel=0.12)
    pagoda_roof(m, P, x, y, z + 9.35, 9.6, 1.4, team, top=0.5, curl=0.6)
    # Verdieping 3 met het raam van de koning.
    m.box((x, y, z + 11.1), (4.6, 4.6, 1.7), P.plaster, bevel=0.16)
    for sx in (-1, 1):
        for sy in (-1, 1):
            m.box((x + sx * 2.15, y + sy * 2.15, z + 11.1), (0.6, 0.6, 1.8), P.tower_wood, bevel=0.1)
    m.box((x, y + f * 2.28, z + 11.1), (2.5, 0.16, 1.2), P.glow)
    pagoda_roof(m, P, x, y, z + 12.25, 7.4, 2.2, team, top=0.12, curl=0.6)
    # Gouden spits.
    m.cyl((x, y, z + 14.2), 0.28, 2.3, P.gold, sides=10, bevel=0.05)
    for i in range(3):
        m.cyl((x, y, z + 14.45 + i * 0.55), 0.75 - i * 0.15, 0.2, P.gold, sides=12, bevel=0.06)
    m.sphere((x, y, z + 16.75), 0.55, P.gold, segs=12, rings=8)
    tower = m.to_object()
    lid = Mesh(f"KingTower_{team}_Lid")
    for sx in (-1, 1):
        lid.box((x + sx * 0.64, y + f * 2.36, z + 11.1), (1.24, 0.22, 1.32), P.tower_wood, bevel=0.06)
    lid.box((x, y + f * 2.42, z + 11.1), (0.16, 0.24, 1.36), P.gold, bevel=0.04)
    return tower, lid.to_object()


def shadow_card(name, x0, x1, y0, y1):
    """Plat vlak rond een toren waarop zijn schaduw komt (half doorzichtig plaatje in de game).
    Ligt net boven de stenen van de paden (G + 0.3), zodat niets er doorheen steekt."""
    mesh = Mesh(name)
    mesh.quad_grid(x0, x1, y0, y1, G + 0.3, 1, 1, lambda i, j: CARD_PAINT[0], rnd=0.5)
    return mesh.to_object()


CARD_PAINT = []


def card_paint():
    """Witte verf voor de schaduwkaarten (de kleur doet niet mee, alleen het licht dat erop valt)."""
    if not CARD_PAINT:
        CARD_PAINT.append(paint("Kaart", (255, 255, 255), noise=0.0, edge=0.0))
    return CARD_PAINT[0]


def rubble(P, kind, base, rng):
    """Puin van een verwoeste toren: gebroken voet met losse brokken steen en een paar balken (geen teamkleur)."""
    x, y = base
    m = Mesh(f"Rubble_{kind}")
    size = 9.0 if kind == "Side" else 12.0
    m.box((x, y, G + 0.45), (size, size, 0.9), P.stone_dark, bevel=0.32, top_scale=(0.97, 0.97))
    m.box((x, y, G + 1.15), (size - 1.6, size - 1.6, 0.6), P.stone_mid, bevel=0.24, top_scale=(0.92, 0.92))
    n = 16 if kind == "Side" else 24
    for _ in range(n):
        a = rng.uniform(0, 2 * math.pi)
        r = rng.uniform(0.3, size * 0.4)
        s = rng.uniform(0.7, 1.5) * (1.0 if kind == "Side" else 1.2)
        cx, cy = x + math.cos(a) * r, y + math.sin(a) * r
        z = G + 1.45 + s * 0.25 + rng.uniform(0.0, 0.5) * (1 - r / (size * 0.4))
        mat = rng.choice([P.stone, P.stone, P.stone_mid, P.stone_dark])
        m.box((cx, cy, z), (s * 1.3, s * 1.0, s * 0.75), mat, bevel=0.16 * s,
              rot=(rng.uniform(-0.45, 0.45), rng.uniform(-0.45, 0.45), rng.uniform(0, math.pi)))
    for _ in range(3 if kind == "Side" else 4):
        a = rng.uniform(0, 2 * math.pi)
        cx, cy = x + math.cos(a) * size * 0.2, y + math.sin(a) * size * 0.2
        m.box((cx, cy, G + 1.9), (size * 0.55, 0.55, 0.5), P.tower_wood, bevel=0.12,
              rot=(rng.uniform(-0.3, 0.3), rng.uniform(-0.25, 0.25), rng.uniform(0, math.pi)))
    return m.to_object()
