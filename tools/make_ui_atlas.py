"""Tekent alle UI-plaatjes van Brainrot Royale in één sprite-sheet (assets/ui/ui_atlas.png).

Eén plaatje = één upload in Roblox Studio en één asset-ID. De code knipt de onderdelen eruit met
ImageRectOffset/ImageRectSize (posities staan in src/client/UIAssets.luau; houd die gelijk met RECTS hieronder).
Grijze onderdelen (plate, balken, knop) worden in het spel ingekleurd met ImageColor3.

Gebruik: python3 tools/make_ui_atlas.py
"""

from PIL import Image, ImageDraw, ImageFilter

S = 4  # we tekenen 4x zo groot en verkleinen daarna: gladde randen
W, H = 512, 320
INK = (28, 18, 44, 255)

# naam: (x, y, breedte, hoogte) in pixels van het eindplaatje
RECTS = {
    "plate": (0, 0, 96, 96),
    "barBack": (100, 0, 64, 32),
    "barFill": (100, 36, 64, 32),
    "tower": (168, 0, 64, 64),
    "gem": (236, 0, 96, 96),
    "crownOn": (336, 0, 96, 80),
    "crownOff": (436, 0, 72, 60),
    "button": (0, 100, 192, 96),
    "cardFrame": (196, 100, 160, 200),
    "badge": (360, 100, 64, 64),
}

atlas = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))


def box(name):
    x, y, w, h = RECTS[name]
    return x * S, y * S, w * S, h * S


def vgrad(w, h, stops):
    """Verticaal verloop: stops = [(t, (r,g,b,a)), ...]"""
    img = Image.new("RGBA", (w, h))
    px = img.load()
    for yy in range(h):
        t = yy / max(1, h - 1)
        for i in range(len(stops) - 1):
            t0, c0 = stops[i]
            t1, c1 = stops[i + 1]
            if t0 <= t <= t1:
                k = (t - t0) / max(1e-6, t1 - t0)
                c = tuple(int(c0[j] + (c1[j] - c0[j]) * k) for j in range(4))
                break
        for xx in range(w):
            px[xx, yy] = c
    return img


def rrect_mask(w, h, r, inset=0):
    m = Image.new("L", (w, h), 0)
    ImageDraw.Draw(m).rounded_rectangle((inset, inset, w - 1 - inset, h - 1 - inset), r, fill=255)
    return m


def paste(layer, x, y, mask=None):
    atlas.alpha_composite(layer if mask is None else masked(layer, mask), (x, y))


def masked(img, mask):
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    out.paste(img, (0, 0), mask)
    return out


def rounded_panel(name, radius, stroke, stops, bevel=True, lip=0):
    x, y, w, h = box(name)
    r, st = radius * S, stroke * S
    # buitenrand (inkt)
    paste(Image.new("RGBA", (w, h), INK), x, y, rrect_mask(w, h, r))
    # onderlip (donkerder strook onderin, alsof het vlak dik is)
    inner_h = h - lip * S
    face = vgrad(w, inner_h, stops)
    paste(face, x, y, rrect_mask(w, inner_h, r - st, st))
    if lip:
        lipimg = Image.new("RGBA", (w, h), (110, 110, 120, 255))
        m = rrect_mask(w, h, r - st, st)
        top_cut = Image.new("L", (w, h), 0)
        ImageDraw.Draw(top_cut).rectangle((0, inner_h - r, w, h), fill=255)
        from PIL import ImageChops

        paste(lipimg, x, y, ImageChops.multiply(m, top_cut))
        paste(face, x, y, rrect_mask(w, inner_h, r - st, st))
    if bevel:
        from PIL import ImageChops

        face_mask = rrect_mask(w, inner_h, r - st, st)
        full = Image.new("L", (w, h), 0)
        full.paste(face_mask, (0, 0))
        hl = Image.new("RGBA", (w, h), (255, 255, 255, 150))
        m = Image.new("L", (w, h), 0)
        ImageDraw.Draw(m).rounded_rectangle(
            (st + r // 2, st + 2 * S, w - st - r // 2, st + 4 * S), 2 * S, fill=255
        )
        paste(hl, x, y, ImageChops.multiply(m, full))
        sh = Image.new("RGBA", (w, h), (0, 0, 0, 60))
        m = Image.new("L", (w, h), 0)
        ImageDraw.Draw(m).rounded_rectangle(
            (st + 2 * S, inner_h - st - 6 * S, w - st - 2 * S, inner_h - st - 1 * S), 3 * S, fill=255
        )
        paste(sh, x, y, m)


# Grijze panelen (worden ingekleurd)
rounded_panel("plate", 14, 3, [(0, (255, 255, 255, 255)), (1, (196, 196, 206, 255))])
rounded_panel("badge", 12, 3, [(0, (255, 255, 255, 255)), (1, (190, 190, 200, 255))])
rounded_panel("button", 22, 4, [(0, (255, 255, 255, 255)), (1, (208, 208, 216, 255))], lip=10)

# Balken
x, y, w, h = box("barBack")
paste(Image.new("RGBA", (w, h), INK), x, y, rrect_mask(w, h, 10 * S))
paste(
    vgrad(w, h, [(0, (12, 8, 22, 255)), (0.5, (30, 24, 46, 255)), (1, (40, 34, 58, 255))]),
    x,
    y,
    rrect_mask(w, h, 8 * S, 3 * S),
)
x, y, w, h = box("barFill")
paste(
    vgrad(
        w,
        h,
        [
            (0, (255, 255, 255, 255)),
            (0.38, (255, 255, 255, 255)),
            (0.42, (222, 222, 228, 255)),
            (0.8, (200, 200, 210, 255)),
            (1, (150, 150, 165, 255)),
        ],
    ),
    x,
    y,
    rrect_mask(w, h, 8 * S),
)
# lichte glansstreep
m = Image.new("L", (w, h), 0)
ImageDraw.Draw(m).rounded_rectangle((4 * S, 4 * S, w - 4 * S, 9 * S), 3 * S, fill=255)
paste(Image.new("RGBA", (w, h), (255, 255, 255, 120)), x, y, m)


def poly_layer(w, h, polys, fill, outline=None, width=0):
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for p in polys:
        if outline:
            d.polygon(p, fill=outline)
    for p in polys:
        d.polygon(p, fill=fill)
    return img


def outlined(shape_mask, fill_img, stroke_px):
    """shape_mask: L-mask van de vorm. Geeft vorm met inktrand terug."""
    w, h = shape_mask.size
    grown = shape_mask.filter(ImageFilter.MaxFilter(stroke_px * 2 + 1))
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    out.paste(Image.new("RGBA", (w, h), INK), (0, 0), grown)
    out.alpha_composite(masked(fill_img, shape_mask))
    return out


def scaled(points, sx, sy, ox=0, oy=0):
    return [(ox + px * sx, oy + py * sy) for px, py in points]


# Torentje (wit, wordt niet ingekleurd)
x, y, w, h = box("tower")
m = Image.new("L", (w, h), 0)
d = ImageDraw.Draw(m)
u = w / 64
d.rounded_rectangle((14 * u, 26 * u, 50 * u, 56 * u), 4 * u, fill=255)
for cx in (17, 32, 47):
    d.rounded_rectangle(((cx - 6) * u, 10 * u, (cx + 6) * u, 30 * u), 3 * u, fill=255)
d.rounded_rectangle((10 * u, 24 * u, 54 * u, 32 * u), 3 * u, fill=255)
face = vgrad(w, h, [(0, (255, 255, 255, 255)), (1, (205, 210, 230, 255))])
layer = outlined(m, face, int(3 * u))
door = Image.new("L", (w, h), 0)
ImageDraw.Draw(door).rounded_rectangle((27 * u, 40 * u, 37 * u, 56 * u), 5 * u, fill=255)
layer.alpha_composite(masked(Image.new("RGBA", (w, h), INK), door))
atlas.alpha_composite(layer, (x, y))

# Aura-gem (paarse ruit met facetten)
x, y, w, h = box("gem")
u = w / 96
c = (48 * u, 48 * u)
outer = [(48 * u, 6 * u), (90 * u, 48 * u), (48 * u, 90 * u), (6 * u, 48 * u)]
m = Image.new("L", (w, h), 0)
ImageDraw.Draw(m).polygon(outer, fill=255)
m = m.filter(ImageFilter.GaussianBlur(1.5 * u)).point(lambda v: 255 if v > 128 else 0)
face = vgrad(w, h, [(0, (250, 160, 255, 255)), (0.5, (190, 80, 255, 255)), (1, (110, 30, 190, 255))])
layer = outlined(m, face, int(4 * u))
overlay = Image.new("RGBA", (w, h), (0, 0, 0, 0))
fac = ImageDraw.Draw(overlay)
fac.polygon([(48 * u, 12 * u), (12 * u, 48 * u), (48 * u, 48 * u)], fill=(255, 220, 255, 70))
fac.polygon([(48 * u, 48 * u), (84 * u, 48 * u), (48 * u, 84 * u)], fill=(70, 10, 130, 55))
fac.polygon([(28 * u, 36 * u), (44 * u, 20 * u), (48 * u, 24 * u), (32 * u, 40 * u)], fill=(255, 255, 255, 210))
layer.alpha_composite(masked(overlay, m))
atlas.alpha_composite(layer, (x, y))


# Kronen
def crown(name, band, band_dark, gem1, gem2):
    x, y, w, h = box(name)
    u = w / 96
    pts = [
        (8, 24), (28, 44), (48, 10), (68, 44), (88, 24), (82, 70), (14, 70),
    ]
    m = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(m)
    d.polygon(scaled(pts, u, u), fill=255)
    for px, py in ((8, 22), (48, 8), (88, 22)):
        d.ellipse(((px - 6) * u, (py - 6) * u, (px + 6) * u, (py + 6) * u), fill=255)
    face = vgrad(w, h, [(0, band), (1, band_dark)])
    layer = outlined(m, face, int(4 * u))
    d2 = ImageDraw.Draw(layer)
    d2.rounded_rectangle((16 * u, 54 * u, 80 * u, 66 * u), 4 * u, fill=band_dark)
    for gx, col in ((30, gem2), (48, gem1), (66, gem2)):
        d2.ellipse(((gx - 5) * u, (55 * u), (gx + 5) * u, 65 * u), fill=col, outline=INK, width=int(2 * u))
    atlas.alpha_composite(layer, (x, y))


crown("crownOn", (255, 226, 90, 255), (232, 150, 30, 255), (255, 70, 110, 255), (90, 170, 255, 255))
crown("crownOff", (88, 82, 112, 255), (58, 52, 80, 255), (70, 66, 92, 255), (70, 66, 92, 255))

# Kaartlijst: goud met inktrand, binnenin doorzichtig (daar komt het plaatje)
x, y, w, h = box("cardFrame")
u = w / 160
outer = rrect_mask(w, h, int(16 * u))
inner = rrect_mask(w, h, int(9 * u), int(11 * u))
from PIL import ImageChops

ring = ImageChops.subtract(outer, inner)
paste(Image.new("RGBA", (w, h), INK), x, y, ring)
gold_ring = ImageChops.subtract(rrect_mask(w, h, int(13 * u), int(3 * u)), rrect_mask(w, h, int(9 * u), int(9 * u)))
paste(
    vgrad(w, h, [(0, (255, 240, 170, 255)), (0.5, (246, 196, 92, 255)), (1, (200, 128, 50, 255))]),
    x,
    y,
    gold_ring,
)
hl = ImageChops.subtract(rrect_mask(w, h, int(13 * u), int(4 * u)), rrect_mask(w, h, int(12 * u), int(6 * u)))
paste(Image.new("RGBA", (w, h), (255, 255, 255, 150)), x, y, hl)

final = atlas.resize((W, H), Image.LANCZOS)
final.save("assets/ui/ui_atlas.png")

# Voorbeeldplaatje: onderdelen op een donkere achtergrond, ingekleurd zoals in het spel.
preview = Image.new("RGBA", (W, H), (60, 70, 90, 255))
preview.alpha_composite(final)
preview.save("/tmp/ui_atlas_preview.png")
print("ok", final.size)
