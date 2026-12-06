import pathlib, shutil

renames = {
    "tools/mavis_theme_pipeline.py": "tools/mavis_theme_pipeline.py",
    "tools/mavis_check_theme_assets.py": "tools/mavis_check_theme_assets.py",
    "tools/mavis_build_theme_catalog.py": "tools/mavis_build_theme_catalog.py",
    "tools/mavis_theme_catalog.mjs": "tools/mavis_theme_catalog.mjs",
    "docs/mavis-theme-assets.md": "docs/mavis-theme-assets.md",
    "dev/mavis_serve_web.mjs": "dev/mavis_serve_web.mjs",
}

# every text file that may name one of them
targets = []
for p in list(pathlib.Path("docs").rglob("*.md")) + list(pathlib.Path("tools").glob("*.py")) + list(pathlib.Path("tools").glob("*.mjs")) + list(pathlib.Path("dev").glob("*.py")) + list(pathlib.Path("dev").glob("*.mjs")) + [pathlib.Path("README_CLAUDE.md")]:
    if p.is_file():
        targets.append(p)

for old, new in renames.items():
    o, n = pathlib.Path(old), pathlib.Path(new)
    if not o.exists():
        print("skip (gone):", old); continue
    n.parent.mkdir(parents=True, exist_ok=True)
    shutil.move(str(o), str(n))
    print("moved", old, "->", new)

for p in targets:
    text = p.read_text(encoding="utf-8", errors="ignore")
    orig = text
    for old, new in renames.items():
        text = text.replace(old, new)
        text = text.replace(pathlib.Path(old).name, pathlib.Path(new).name)
    if text != orig:
        p.write_text(text, encoding="utf-8")
        print("updated", p)