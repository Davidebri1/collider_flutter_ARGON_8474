import pathlib, re

pairs = [
    ("theme_asset_pipeline\\.py", "mavis_theme_pipeline.py"),
    ("check_theme_assets\\.py", "mavis_check_theme_assets.py"),
    ("build_theme_catalog\\.py", "mavis_build_theme_catalog.py"),
    ("theme_catalog\\.mjs", "mavis_theme_catalog.mjs"),
    ("THEME_ASSETS\\.md", "mavis-theme-assets.md"),
    ("serve_web\\.mjs", "mavis_serve_web.mjs"),
]

files = []
for pat in ["docs/*.md", "tools/*.py", "tools/*.mjs", "dev/*.py", "dev/*.mjs", "dev/*.md"]:
    files += list(pathlib.Path(".").glob(pat))

for p in files:
    if not p.is_file():
        continue
    text = p.read_text(encoding="utf-8", errors="ignore")
    orig = text
    text = text.replace("mavis_", "mavis_")
    for old, new in pairs:
        text = re.sub(r"(?<!mavis_)" + old, new, text)
    if text != orig:
        p.write_text(text, encoding="utf-8")
        print("updated", p)