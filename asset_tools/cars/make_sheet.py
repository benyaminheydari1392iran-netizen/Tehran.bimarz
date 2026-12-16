# Compose renders/sheet_cars.png from renders/tiles/<name>_a.png (closed, front 3/4) and _b.png (doors open, rear 3/4)
import json, os, sys
from PIL import Image, ImageDraw
D = os.path.dirname(os.path.abspath(__file__))
rep = json.load(open(f"{D}/cars_report.json"))
names = sys.argv[1].split(",") if len(sys.argv) > 1 else [v["name"] for v in rep["vehicles"]]
info = {v["name"]: v for v in rep["vehicles"]}
TW, TH = 320, 240
cols = 4 if len(names) > 2 else len(names)
rows = (len(names) + cols - 1) // cols
cw, ch = TW * 2, TH + 20
sh = Image.new("RGB", (cols * cw, rows * ch), (36, 38, 42))
d = ImageDraw.Draw(sh)
for i, n in enumerate(names):
    x, y = (i % cols) * cw, (i // cols) * ch
    for k, suf in enumerate("ab"):
        p = f"{D}/renders/tiles/{n}_{suf}.png"
        if os.path.exists(p):
            sh.paste(Image.open(p).convert("RGB"), (x + k * TW, y))
    v = info.get(n, {})
    dm = v.get("dimensions_m", {})
    d.text((x + 6, y + TH + 4), f"{n}  {v.get('triangles','?')} tris  L{dm.get('length_z','?')} W{dm.get('width_x','?')} H{dm.get('height_y','?')}  doors:{len(v.get('doors',[]))}", fill=(235, 235, 235))
out = f"{D}/renders/sheet_cars.png" if len(sys.argv) < 3 else sys.argv[2]
sh.save(out)
print("sheet", out, len(names))
