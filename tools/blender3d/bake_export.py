import sys, os
import os
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from common import *
src, outdir, specs = sys.argv[-3], sys.argv[-2], sys.argv[-1]
bpy.ops.wm.open_mainfile(filepath=src)
os.makedirs(outdir, exist_ok=True)
for spec in specs.split(","):
    name, size = spec.split(":")
    o = bpy.data.objects[name]
    bake_to_texture(o, int(size), os.path.join(outdir, name + ".png"))
    print("baked", name, tri_count(o))
bpy.ops.wm.save_as_mainfile(filepath=src.replace("_raw", "_baked"))
