"""Build a single self-contained HTML file from the canvas.

All images are downscaled and inlined as data URIs, so the result is ONE file
that opens by double-click with no assets folder, no server and no link.
"""
import base64, io, os, re, sys

DOCS = r"C:\Users\D\Documents"
ROOT = sys.argv[3] if len(sys.argv) > 3 else os.path.join(
    DOCS, "collider_flutter_ARGON_8474", "dev", "review")
INDEX = os.path.join(ROOT, "index.html")
OUT = os.path.join(ROOT, "Collider_Review_SINGLE.html")
ASSETS = os.path.join(ROOT, "assets")

MAX_W = int(sys.argv[1]) if len(sys.argv) > 1 else 620
QUALITY = int(sys.argv[2]) if len(sys.argv) > 2 else 72

from PIL import Image

with open(INDEX, encoding="utf-8") as f:
    html = f.read()

srcs = sorted(set(re.findall(r'src="(assets/[^"]+)"', html)))
print(f"{len(srcs)} images referenced")

inlined = 0
total_bytes = 0
for rel in srcs:
    path = os.path.join(ROOT, rel.replace("/", os.sep))
    if not os.path.exists(path):
        print("  missing:", rel)
        continue
    try:
        im = Image.open(path).convert("RGB")
    except Exception as e:
        print("  unreadable:", rel, e)
        continue
    if im.width > MAX_W:
        h = round(im.height * MAX_W / im.width)
        im = im.resize((MAX_W, h), Image.LANCZOS)
    buf = io.BytesIO()
    im.save(buf, format="JPEG", quality=QUALITY, optimize=True, progressive=True)
    b = buf.getvalue()
    total_bytes += len(b)
    uri = "data:image/jpeg;base64," + base64.b64encode(b).decode("ascii")
    html = html.replace(f'src="{rel}"', f'src="{uri}"')
    inlined += 1
    if inlined % 25 == 0:
        print(f"  {inlined}/{len(srcs)} inlined, {total_bytes/1e6:.1f} MB of image data", flush=True)

with open(OUT, "w", encoding="utf-8") as f:
    f.write(html)

print(f"inlined {inlined}/{len(srcs)}")
print(f"image data {total_bytes/1e6:.1f} MB")
print("output:", OUT, f"{os.path.getsize(OUT)/1e6:.1f} MB")
