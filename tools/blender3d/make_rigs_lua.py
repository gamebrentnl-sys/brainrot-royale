"""Writes src/client/ModelRigs.luau from out/*_rig.json (hinges for animated parts)."""
import glob, json, os
HERE = os.path.dirname(os.path.abspath(__file__))
rigs = [json.load(open(f)) for f in sorted(glob.glob(os.path.join(HERE, "out", "*_rig.json")))]
v = lambda a: "Vector3.new(%s, %s, %s)" % tuple(a)
lines = ["--!strict", "-- GEGENEREERD door tools/blender3d/make_rigs_lua.py: niet met de hand aanpassen.",
         "-- Per 3D-model de bewegende delen: draaipunt (Hinge) en as (Axis), als deel van de modelhoogte,",
         "-- gemeten vanaf midden-onder van het model. Role zegt hoe het deel beweegt (zie Juice).", "",
         "export type Part = { Role: string, Hinge: Vector3, Axis: Vector3, Phase: number }", "",
         "local ModelRigs: { [string]: { [string]: Part } } = {"]
for r in rigs:
    if not r["Parts"]: continue
    lines.append("\t%s = {" % r["Model"])
    for name, p in r["Parts"].items():
        lines.append("\t\t%s = { Role = %s, Hinge = %s, Axis = %s, Phase = %s }," % (name, json.dumps(p["Role"]), v(p["Hinge"]), v(p["Axis"]), p["Phase"]))
    lines.append("\t},")
lines += ["}", "", "return ModelRigs", ""]
open(os.path.join(HERE, "..", "..", "src", "client", "ModelRigs.luau"), "w").write("\n".join(lines))
print("ok", [r["Model"] for r in rigs])
