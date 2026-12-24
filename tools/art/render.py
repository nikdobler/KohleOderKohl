"""Rendert Assets roh: Blender -b --factory-startup -P tools/art/render.py -- <ausgabeordner> [id ...]"""
import json
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit
from assets import ASSETS

args = sys.argv[sys.argv.index("--") + 1:]
out, wanted = args[0], args[1:]
kit.setup_scene()
meta_path = os.path.join(out, "meta.json")
meta = json.load(open(meta_path)) if os.path.exists(meta_path) else {}
for name, a in ASSETS.items():
    if wanted and not any(name == w or (w.endswith("*") and name.startswith(w[:-1])) for w in wanted):
        continue
    t = time.time()
    if a["frames"] > 1:
        for i in range(a["frames"]):
            k = kit.Kit(a["seed"])
            a["fn"](k, i / a["frames"])
            kit.render(k, os.path.join(out, "%s.%d.png" % (name, i)), a["w"], a["h"], a["foot"], a["ground"])
    else:
        k = kit.Kit(a["seed"])
        a["fn"](k)
        # Reserve fuer den Schattenwurf; pixelate.py schneidet knapp zu.
        kit.render(k, os.path.join(out, name + ".png"), a["w"] + 96, a["h"], a["foot"], a["ground"])
    meta[name] = {"foot": a["foot"], "frames": a["frames"], "fixed": a["fixed"], "base": a["base"] or name, "outline": a["outline"]}
    print("ASSET %s %d Flaechen %.1fs" % (name, len(k.faces), time.time() - t), flush=True)
json.dump(meta, open(meta_path, "w"))
