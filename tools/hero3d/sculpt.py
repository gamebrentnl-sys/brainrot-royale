"""Step 1: sculpt the hero from distance fields and save the dense meshes (.npz per group).

    /tmp/bpyenv/bin/python sculpt.py [voxel] [outdir]

voxel 0.006 = quick look (~1 min), 0.004 = normal, 0.003 = final detail.
"""
import importlib
import os
import sys
import time

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import sdf  # noqa: E402


def main():
    voxel = float(sys.argv[1]) if len(sys.argv) > 1 else 0.006
    out = sys.argv[2] if len(sys.argv) > 2 else "/tmp/hero/sculpt"
    hero = sys.argv[3] if len(sys.argv) > 3 else "solar_striker"
    os.makedirs(out, exist_ok=True)
    mod = importlib.import_module(hero)
    t0 = time.time()
    groups = mod.build(voxel)
    only = os.environ.get("ONLY", "")
    for g in groups:
        if only and g.name not in only.split(","):
            continue
        lo, hi = mod.BOUNDS[g.name]
        v, f = sdf.mesh(g, lo, hi)
        v = sdf.taubin(v, f, iters=3)
        mat_idx, names = g.classify(v)
        np.savez_compressed(os.path.join(out, f"{g.name}.npz"), verts=v.astype(np.float32), faces=f.astype(np.int32),
                            mat=mat_idx, names=np.array(names))
    print(f"sculpt done in {time.time() - t0:.0f} s -> {out}", flush=True)


if __name__ == "__main__":
    main()
