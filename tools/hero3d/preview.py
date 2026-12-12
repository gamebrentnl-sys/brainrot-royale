"""Quick look at the sculpt: renders the dense meshes with flat material colours.

    /tmp/bpyenv/bin/python preview.py [sculptdir] [out.png] [views] [hero]
"""
import importlib
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import bpy  # noqa: E402
import numpy as np  # noqa: E402

import bl  # noqa: E402


def paint_eyes(hero, verts, mask, cols):
    """Rough iris/pupil for previews (the real texture paints this per pixel)."""
    for e in hero.EYES:
        v = verts - e["center"]
        dist = np.linalg.norm(v, axis=1)
        g = e["gaze"]
        r = np.linalg.norm(v - (v @ g)[:, None] * g, axis=1)
        near = mask & (dist < 0.08) & ((v @ g) > 0)
        cols[near & (r < 0.025)] = bl.srgb_to_lin((150, 60, 14))
        cols[near & (r < 0.021)] = bl.srgb_to_lin((236, 150, 30))
        cols[near & (r < 0.011)] = bl.srgb_to_lin((26, 14, 12))


def main():
    src = sys.argv[1] if len(sys.argv) > 1 else "/tmp/hero/sculpt"
    out = sys.argv[2] if len(sys.argv) > 2 else "/tmp/hero/preview.png"
    views = (sys.argv[3] if len(sys.argv) > 3 else "front,threequarter,side,back").split(",")
    hero = importlib.import_module(sys.argv[4] if len(sys.argv) > 4 else "solar_striker")
    size = int(os.environ.get("PREVIEW_SIZE", "700"))
    hero.build(0.01)  # fills hero.EYES for the iris preview
    sc = bl.reset()
    colors = dict(hero.COLORS)
    colors["sash"] = colors["knot"] = hero.PREVIEW_TEAM
    for fn in sorted(os.listdir(src)):
        if not fn.endswith(".npz"):
            continue
        d = np.load(os.path.join(src, fn))
        ob = bl.mesh_from_arrays(fn[:-4], d["verts"], d["faces"])
        names = [str(n) for n in d["names"]]
        lut = np.array([bl.srgb_to_lin(colors[n]) for n in names])
        cols = lut[d["mat"]].copy()
        if "eye" in names:
            paint_eyes(hero, d["verts"], d["mat"] == names.index("eye"), cols)
        bl.set_vertex_colors(ob, cols)
        ob.data.materials.append(bl.vcol_material("M_" + fn[:-4], rough=0.55))
    bl.studio(sc)
    paths = []
    for v in views:
        az, el = bl.VIEWS[v]
        for o in [o for o in bpy.data.objects if o.type == "CAMERA"]:
            bpy.data.objects.remove(o)
        dist = float(os.environ.get("PREVIEW_DIST", "5.6"))
        tz = float(os.environ.get("PREVIEW_TZ", "1.02"))
        bl.view_cam(sc, az, el, dist=dist, target=(0, 0, tz), lens=70)
        p = out.replace(".png", f"_{v}.png")
        bl.render(sc, p, size=(size, size), samples=int(os.environ.get("PREVIEW_SAMPLES", "24")))
        paths.append(p)
    # side-by-side sheet
    from PIL import Image

    ims = [Image.open(p) for p in paths]
    sheet = Image.new("RGB", (sum(i.width for i in ims), ims[0].height))
    x = 0
    for i in ims:
        sheet.paste(i, (x, 0))
        x += i.width
    sheet.save(out)
    print("preview", out)


if __name__ == "__main__":
    main()
