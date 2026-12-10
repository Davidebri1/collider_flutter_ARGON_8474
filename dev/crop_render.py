"""Crop a region of the rendered full-page PNG for visual inspection."""
import os, sys
from PIL import Image

ROOT = r"C:\Users\D\Documents\collider_flutter_ARGON_8474\dev\review"
src = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "Collider_Review_full.png")
out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(ROOT, "_crop.png")
y0 = int(sys.argv[3]) if len(sys.argv) > 3 else 0
y1 = int(sys.argv[4]) if len(sys.argv) > 4 else 3000
maxw = int(sys.argv[5]) if len(sys.argv) > 5 else 1300

im = Image.open(src).convert("RGB")
print("full size:", im.size)
y1 = min(y1, im.height)
crop = im.crop((0, y0, im.width, y1))
if crop.width > maxw:
    crop = crop.resize((maxw, round(crop.height * maxw / crop.width)), Image.LANCZOS)
crop.save(out, "JPEG", quality=86)
print("wrote", out, crop.size)
