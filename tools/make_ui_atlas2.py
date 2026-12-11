"""Tweede sprite-sheet van Brainrot Royale (assets/ui/ui_atlas2.png): de onderdelen uit stap 6 van de HUD-analyse.

- shield: schildje achter het icoon bij de hp-balken (grijs, wordt in het spel in de teamkleur gekleurd)
- drop: Aura-druppel voor de kosten op de kaarten en de Aura-teller
- frameCommon/Rare/Epic/Legendary: kaartlijsten per zeldzaamheid (9-slice, midden doorzichtig)
- hud: donker doorschijnend vlakje voor klok en namen (9-slice)
- orb: rond Aura-icoon (achter "x2")

Posities staan ook in src/client/UIAssets.luau (Pieces met Sheet = 2): houd die gelijk met RECTS hieronder.
Gebruik: python3 tools/make_ui_atlas2.py
"""

import math

from PIL import Image, ImageDraw, ImageFilter

S = 4  # 4x groter tekenen en daarna verkleinen: gladde randen
W, H = 512, 256
INK = (26, 18, 38, 255)

RECTS = {
    "shield": (0, 0, 56, 64),
    "drop": (60, 0, 64, 80),
    "orb": (128, 0, 64, 64),
    "hud": (196, 0, 48, 48),
    "frameCommon": (0, 84, 120, 144),
    "frameRare": (124, 84, 120, 144),
    "frameEpic": (248, 84, 120, 144),
    "frameLegendary": (372, 84, 120, 144),
}

atlas = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))


def big(name):
    x, y, w, h = RECTS[name]
    return x * S, y * S, w * S, h * S


def vgrad(w, h, stops):
    img = Image.new("RGBA", (w, h))
    d = ImageDraw.Draw(img)
    for yy in range(h):
        t = yy / max(1, h - 1)
        for i in range(len(stops) - 1):
            t0, c0 = stops[i]
            t1, c1 = stops[i + 1]
            if t0 <= t <= t1:
                k = (t - t0) / max(1e-6, t1 - t0)
                c = tuple(int(c0[j] + (c1[j] - c0[j]) * k) for j in range(4))
                break
        d.line([(0, yy), (w, yy)], fill=c)
    return img


def hgrad(w, h, colors):
    img = Image.new("RGBA", (w, h))
    d = ImageDraw.Draw(img)
    n = len(colors) - 1
    for xx in range(w):
        t = xx / max(1, w - 1) * n
        i = min(int(t), n - 1)
        k = t - i
        c = tuple(int(colors[i][j] + (colors[i + 1][j] - colors[i][j]) * k) for j in range(4))
        d.line([(xx, 0), (xx, h)], fill=c)
    return img


def place(img, name):
    x, y, _, _ = big(name)
    atlas.alpha_composite(img, (x, y))


def layered(w, h, shape, layers):
    """shape(draw, inset, fill) tekent de vorm; layers = [(inset_px, fill_image_or_color)] van buiten naar binnen."""
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for inset, fill in layers:
        m = Image.new("L", (w, h), 0)
        shape(ImageDraw.Draw(m), inset * S, 255)
        src = fill if isinstance(fill, Image.Image) else Image.new("RGBA", (w, h), fill)
        layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        layer.paste(src, (0, 0), m)
        out.alpha_composite(layer)
    return out


# Schildje: grijs (wordt gekleurd), donkere rand, lichte bovenkant en donkere onderkant.
def shield_shape(w, h):
    def shape(d, i, fill):
        top = i
        pts = [
            (i + 2 * S, top),
            (w - i - 2 * S, top),
            (w - i, top + 2 * S),
            (w - i, h * 0.52),
            (w / 2, h - i),
            (i, h * 0.52),
            (i, top + 2 * S),
        ]
        d.polygon(pts, fill=fill)

    return shape


_, _, w, h = big("shield")
place(
    layered(
        w,
        h,
        shield_shape(w, h),
        [
            (0, INK),
            (3, vgrad(w, h, [(0, (255, 255, 255, 255)), (1, (180, 180, 190, 255))])),
            (6, vgrad(w, h, [(0, (238, 238, 244, 255)), (0.55, (214, 214, 224, 255)), (1, (160, 160, 172, 255))])),
        ],
    ),
    "shield",
)


# Aura-druppel: punt boven, rond onder, roze-paars met glans.
def drop_shape(w, h):
    def shape(d, i, fill):
        cx = w / 2
        r = w / 2 - i
        cy = h - r - i
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=fill)
        tip = i * 1.6
        d.polygon([(cx, tip), (cx + r * 0.86, cy - r * 0.5), (cx - r * 0.86, cy - r * 0.5)], fill=fill)

    return shape


_, _, w, h = big("drop")
drop = layered(
    w,
    h,
    drop_shape(w, h),
    [
        (0, INK),
        (3, vgrad(w, h, [(0, (255, 170, 255, 255)), (1, (160, 60, 220, 255))])),
        (6, vgrad(w, h, [(0, (246, 120, 255, 255)), (0.6, (206, 72, 240, 255)), (1, (140, 40, 200, 255))])),
    ],
)
gl = Image.new("RGBA", (w, h), (0, 0, 0, 0))
ImageDraw.Draw(gl).ellipse((w * 0.26, h * 0.42, w * 0.44, h * 0.62), fill=(255, 255, 255, 150))
drop.alpha_composite(gl.filter(ImageFilter.GaussianBlur(S)))
place(drop, "drop")

# Rond Aura-icoon.
_, _, w, h = big("orb")
orb = layered(
    w,
    h,
    lambda d, i, f: d.ellipse((i, i, w - 1 - i, h - 1 - i), fill=f),
    [
        (0, INK),
        (3, vgrad(w, h, [(0, (255, 190, 255, 255)), (1, (170, 70, 230, 255))])),
        (6, vgrad(w, h, [(0, (230, 110, 255, 255)), (1, (120, 36, 190, 255))])),
    ],
)
place(orb, "orb")

# Donker HUD-vlakje: zwart 55%, 1 px lichte lijn bovenin, hoeken 6.
_, _, w, h = big("hud")
hud = layered(
    w,
    h,
    lambda d, i, f: d.rounded_rectangle((i, i, w - 1 - i, h - 1 - i), 6 * S - i, fill=f),
    [(0, (255, 255, 255, 60)), (1, (0, 0, 0, 150))],
)
place(hud, "hud")


# Kaartlijsten: donkere buitenrand, gekleurde lijst van 7 px met lichte bovenkant, dunne donkere binnenrand,
# midden doorzichtig.
def card_frame(name, fill):
    _, _, w, h = big(name)
    rr = lambda d, i, f: d.rounded_rectangle((i, i, w - 1 - i, h - 1 - i), max(1, 10 * S - i), fill=f)
    img = layered(w, h, rr, [(0, INK), (2, fill), (9, INK)])
    hole = Image.new("L", (w, h), 0)
    rr(ImageDraw.Draw(hole), 10.5 * S, 255)
    img.putalpha(Image.composite(Image.new("L", (w, h), 0), img.getchannel("A"), hole))
    shine = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(shine).rounded_rectangle((3 * S, 3 * S, w - 3 * S, 5 * S), 2 * S, fill=(255, 255, 255, 110))
    img.alpha_composite(shine)
    place(img, name)


def frame_fill(name, top, bottom):
    _, _, w, h = big(name)
    return vgrad(w, h, [(0, top), (1, bottom)])


card_frame("frameCommon", frame_fill("frameCommon", (226, 232, 244, 255), (150, 160, 184, 255)))
card_frame("frameRare", frame_fill("frameRare", (255, 196, 110, 255), (222, 112, 30, 255)))
card_frame("frameEpic", frame_fill("frameEpic", (226, 150, 255, 255), (150, 50, 220, 255)))
_, _, w, h = big("frameLegendary")
rainbow = hgrad(
    w,
    h,
    [(255, 236, 150, 255), (150, 240, 255, 255), (236, 160, 255, 255), (255, 190, 150, 255), (255, 236, 150, 255)],
)
rainbow.alpha_composite(vgrad(w, h, [(0, (255, 255, 255, 90)), (0.5, (255, 255, 255, 0)), (1, (0, 0, 0, 60))]))
card_frame("frameLegendary", rainbow)

out = atlas.resize((W, H), Image.LANCZOS)
out.save("assets/ui/ui_atlas2.png")
print("assets/ui/ui_atlas2.png", out.size)
