import os
# Compose contact sheets from tiles: python3 sheet.py <category>
import sys, json, os
from PIL import Image, ImageDraw
D = os.environ.get("TB_ITEMS_OUT", os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "out"))
rep = json.load(open(f"{D}/items_report.json"))
cat = sys.argv[1]
items = [v for v in rep.values() if v['category'] == cat]
cols = 4; T = 256
rows = (len(items) + cols - 1) // cols
sh = Image.new("RGB", (cols * T, rows * (T + 18)), (40, 40, 44))
d = ImageDraw.Draw(sh)
for i, it in enumerate(items):
    n = it['file'][:-4]
    p = f"{D}/renders/tiles/{n}.png"
    if not os.path.exists(p): continue
    x, y = (i % cols) * T, (i // cols) * (T + 18)
    sh.paste(Image.open(p).convert("RGB"), (x, y))
    d.text((x + 4, y + T + 3), f"{n}  {it['tris']}t", fill=(240, 240, 240))
sh.save(f"{D}/renders/sheet_{cat}.png")
print("sheet", cat, len(items))
