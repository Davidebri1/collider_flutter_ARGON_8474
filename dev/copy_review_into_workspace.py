"""Copy the review deliverable into the current workspace so it can be opened
and added from there. Nothing tracked is touched: it all lands under dev/review/."""
import os, shutil

SRC = r"C:\Users\D\Documents\Collider_Review_2026-10-30"
DST = r"C:\Users\D\Documents\collider_flutter_ARGON_8474\dev\review"

os.makedirs(DST, exist_ok=True)
os.makedirs(os.path.join(DST, "assets"), exist_ok=True)

for name in ("index.html", "Collider_Review_SINGLE.html", "Collider_Review.pdf",
             "Collider_Review_full.png", "canvas_hero.png"):
    s = os.path.join(SRC, name)
    if os.path.exists(s):
        shutil.copy2(s, os.path.join(DST, name))
        print("copied", name)

src_assets = os.path.join(SRC, "assets")
dst_assets = os.path.join(DST, "assets")
n = 0
for fn in os.listdir(src_assets):
    s = os.path.join(src_assets, fn)
    if os.path.isfile(s):
        shutil.copy2(s, os.path.join(dst_assets, fn))
        n += 1
print("copied assets:", n)

for root, dirs, files in os.walk(DST):
    if files:
        print(root, "->", len(files), "files")
