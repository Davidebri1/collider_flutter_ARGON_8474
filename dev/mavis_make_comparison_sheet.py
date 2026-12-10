import json, os
from PIL import Image, ImageDraw, ImageFont

ROOT = r"C:\Users\D\mavis-outlier\mavis-market-poster-restore"
rep = json.load(open(os.path.join(ROOT, "restore-report.json")))
themes = [t for t in rep["themes"] if t.get("restored_path")]
themes.sort(key=lambda t: t["slug"])

CELL_W, CELL_H = 460, 300
COLS = 4
try:
    font = ImageFont.truetype("C:/Windows/Fonts/segoeui.ttf", 15)
    fontb = ImageFont.truetype("C:/Windows/Fonts/segoeuib.ttf", 20)
except Exception:
    font = fontb = ImageFont.load_default()

def fit(im, box):
    im = im.copy(); im.thumbnail(box, Image.LANCZOS)
    return im

rows = (len(themes) + COLS - 1) // COLS
W = COLS * CELL_W
H = rows * CELL_H + 70
sheet = Image.new("RGB", (W, H), (14, 14, 16))
d = ImageDraw.Draw(sheet)
d.text((18, 14), "Collide theme market  -  published poster  vs  restored poster", font=fontb, fill=(240,240,245))
d.text((18, 40), "left: live R2 object (1280x720)   right: restored from the same video frame at its own resolution", font=font, fill=(150,150,160))

for i, t in enumerate(themes):
    cx = (i % COLS) * CELL_W
    cy = (i // COLS) * CELL_H + 70
    try:
        pub = Image.open(os.path.join(ROOT, "_tmp", "pub_" + t["slug"] + ".jpg")).convert("RGB")
    except Exception:
        pub = None
    try:
        new = Image.open(t["restored_path"]).convert("RGB")
    except Exception:
        new = None
    for k, (im, lab) in enumerate(((pub, "published"), (new, "restored"))):
        bx = cx + 6 + k * (CELL_W // 2)
        if im is not None:
            im2 = fit(im, (CELL_W // 2 - 16, CELL_H - 70))
            sheet.paste(im2, (bx + 8, cy + 6))
        d.text((bx + 8, cy + CELL_H - 60), lab, font=font, fill=(120,200,255) if k == 0 else (140,230,160))
    d.text((cx + 8, cy + CELL_H - 40), t["slug"][:26], font=font, fill=(235,235,240))
    d.text((cx + 8, cy + CELL_H - 22), "%s  ->  %s   (%.1f dB)" % ("x".join(map(str,t["published_px"])), "x".join(map(str,t["restored_px"])), t.get("match_psnr_db",0)), font=font, fill=(160,160,170))

out = os.path.join(ROOT, "mavis-market-posters-before-after.png")
sheet.save(out)
print("saved", out, sheet.size)
