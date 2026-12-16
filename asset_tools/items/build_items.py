# Tehran Bi-Marz item builder (Blender 4.3 headless).
# Usage:  blender -b --factory-startup --python build_items.py -- <category> [item ...]
#   categories: weapons phones electronics personal home food   (or 'all')
# Writes GLBs + items_report.json to /workspace/work/assets_v3/items and preview tiles to renders/tiles.
import sys, os, importlib, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "src"))
import lib

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["all"]
cats = ["weapons", "phones", "electronics", "personal", "home", "food"] if args[0] == "all" else [args[0]]
only = set(args[1:])
for c in cats:
    mod = importlib.import_module("items_" + c)
    for fn in mod.ITEMS:
        if only and fn.__name__ not in only: continue
        t = time.time()
        lib.reset()
        try:
            fn()
        except Exception as e:
            import traceback; traceback.print_exc()
            print("FAIL", fn.__name__, e)
        print("TIME", fn.__name__, round(time.time() - t, 1))
