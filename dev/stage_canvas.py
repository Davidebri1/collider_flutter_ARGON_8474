"""Stage the screenshots the canvas uses into dev/review/assets as web-sized JPEGs.

Phone shots are 804x1748 (402x874 @2x). The canvas shows them at ~300-360 css px,
so 560 px wide is already past the point of visible gain and keeps the folder light.
Prints the mapping so the HTML can be written against real filenames.
"""
import os, shutil
from PIL import Image

DEV = os.path.join(r"C:\Users\D\Documents\collider_flutter_ARGON_8474", "dev")
OUT = os.path.join(DEV, "review", "assets")
JOURNEY = os.path.join(DEV, "journey_gh_main_9d86")
os.makedirs(OUT, exist_ok=True)

W = 560
Q = 84

# source file -> asset name
WANTED = []
for f in sorted(os.listdir(JOURNEY)):
    if not f.endswith(".png"):
        continue
    stem = f[:-4]
    if stem.startswith("sg_"):
        WANTED.append((os.path.join(JOURNEY, f), stem + ".jpg"))
    else:
        WANTED.append((os.path.join(JOURNEY, f), "j_" + stem + ".jpg"))

made = []
for src, name in WANTED:
    dst = os.path.join(OUT, name)
    if os.path.exists(dst):
        made.append((name, os.path.getsize(dst)))
        continue
    try:
        im = Image.open(src).convert("RGB")
    except Exception as e:
        print("  skip (unreadable):", src, e)
        continue
    if im.width > W:
        h = round(im.height * W / im.width)
        im = im.resize((W, h), Image.LANCZOS)
    im.save(dst, "JPEG", quality=Q, optimize=True, progressive=True)
    made.append((name, os.path.getsize(dst)))

for n, s in made:
    print(f"  {n:<32} {s/1024:7.0f} KB")
print(f"{len(made)} assets, {sum(s for _, s in made)/1e6:.2f} MB total")
