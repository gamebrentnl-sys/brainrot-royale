"""Zet een referentie-screenshot en onze preview naast elkaar (zelfde hoogte), met een label erboven.

    python compare.py referentie.png preview.png uit.png [--crop x0,y0,x1,y1]

--crop knipt eerst een stuk uit de preview (bijvoorbeeld alleen het speelveld, zonder de lege grond onderaan
die in de game achter de kaarten valt).
"""

import argparse

from PIL import Image, ImageDraw, ImageFont

FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("reference")
    ap.add_argument("preview")
    ap.add_argument("out")
    ap.add_argument("--crop", default="")
    ap.add_argument("--height", type=int, default=1100)
    ap.add_argument("--labels", default="Clash Royale,Onze gebakken arena")
    args = ap.parse_args()

    ref = Image.open(args.reference).convert("RGB")
    ours = Image.open(args.preview).convert("RGB")
    if args.crop:
        ours = ours.crop(tuple(int(v) for v in args.crop.split(",")))
    h = args.height
    ref = ref.resize((round(ref.width * h / ref.height), h), Image.LANCZOS)
    ours = ours.resize((round(ours.width * h / ours.height), h), Image.LANCZOS)
    pad, top = 24, 70
    canvas = Image.new("RGB", (ref.width + ours.width + pad * 3, h + top + pad), (24, 26, 34))
    canvas.paste(ref, (pad, top))
    canvas.paste(ours, (pad * 2 + ref.width, top))
    draw = ImageDraw.Draw(canvas)
    try:
        font = ImageFont.truetype(FONT, 30)
    except OSError:
        font = ImageFont.load_default()
    left, right = args.labels.split(",")
    draw.text((pad, 20), left, fill=(240, 240, 245), font=font)
    draw.text((pad * 2 + ref.width, 20), right, fill=(240, 240, 245), font=font)
    canvas.save(args.out, optimize=True)


if __name__ == "__main__":
    main()
