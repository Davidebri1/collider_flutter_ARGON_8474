"""Inject the two screenshot grids into the canvas.

Reads dev/canvas_manifest.json (curated per-screen notes) and replaces the
<!--GRID:JOURNEY--> / <!--GRID:SMARTGEN--> markers in dev/review/index.html.
Every image referenced must exist in dev/review/assets; missing ones are
reported loudly rather than silently dropped.
"""
import json, os, sys

DEV = os.path.join(r"C:\Users\D\Documents\collider_flutter_ARGON_8474", "dev")
REVIEW = os.path.join(DEV, "review")
MANIFEST = os.path.join(DEV, "canvas_manifest.json")
INDEX = os.path.join(REVIEW, "index.html")
ASSETS = os.path.join(REVIEW, "assets")

SEV = {"P0": "p0", "P1": "p1", "P2": "p2", "OK": "ok"}


def esc(s):
    return (s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;"))


def tile(t):
    img = t["img"]
    path = os.path.join(ASSETS, img)
    if not os.path.exists(path):
        print("  MISSING ASSET:", img)
        return ""
    sev = t.get("sev")
    pill = f'<span class="pill {SEV[sev]}">{sev}</span>' if sev else ""
    return f"""    <figure class="shot">
      <img src="assets/{esc(img)}" alt="{esc(t['title'])} — Collider surface" />
      <figcaption class="body">
        <div class="top"><div class="nm">{pill}{esc(t['title'])}</div><div class="fn">{esc(t.get('fn',''))}</div></div>
        <p>{t['note']}</p>
        <div class="ev"><b>Evidence</b> — {t['evidence']}</div>
      </figcaption>
    </figure>"""


def grid(items):
    return ('<div class="screens">\n' + "\n".join(x for x in (tile(t) for t in items) if x)
            + "\n  </div>")


def main():
    man = json.load(open(MANIFEST, encoding="utf-8"))
    html = open(INDEX, encoding="utf-8").read()
    for key, marker in (("journey", "<!--GRID:JOURNEY-->"), ("smartgen", "<!--GRID:SMARTGEN-->")):
        items = man[key]
        if not items:
            print(f"{key}: empty, marker left in place")
            continue
        if marker not in html:
            print("marker missing:", marker)
            sys.exit(1)
        html = html.replace(marker, grid(items))
        print(f"{key}: {len(items)} tiles")
    open(INDEX, "w", encoding="utf-8").write(html)
    print("wrote", INDEX, os.path.getsize(INDEX), "bytes")


main()
