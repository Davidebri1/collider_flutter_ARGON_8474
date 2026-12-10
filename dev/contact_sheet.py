"""Build a contact sheet from a folder of screenshots so a whole surface set can
be judged at once, then still zoom into the few that matter.

usage: python dev/contact_sheet.py <folder> <out.png> [cols] [cell_w]
"""
import os, sys
from PIL import Image

folder = sys.argv[1]
out = sys.argv[2]
cols = int(sys.argv[3]) if len(sys.argv) > 3 else 5
cell = int(sys.argv[4]) if len(sys.argv) > 4 else 260

files = sorted(f for f in os.listdir(folder) if f.lower().endswith(".png"))
files = [f for f in files if not f.startswith("_")]

ims = []
for f in files:
    im = Image.open(os.path.join(folder, f)).convert("RGB")
    h = round(im.height * cell / im.width)
    ims.append((f, im.resize((cell, h), Image.LANCZOS)))

rows = (len(ims) + cols - 1) // cols
row_h = [0] * rows
for i, (_, im) in enumerate(ims):
    row_h[i // cols] = max(row_h[i // cols], im.height)

sheet = Image.new("RGB", (cols * cell, sum(row_h)), (10, 12, 16))
y = 0
for r in range(rows):
    x = 0
    for c in range(cols):
        i = r * cols + c
        if i < len(ims):
            sheet.paste(ims[i][1], (x, y))
        x += cell
    y += row_h[r]
sheet.save(out, "JPEG", quality=82)
print(out, sheet.size, len(ims), "tiles")
