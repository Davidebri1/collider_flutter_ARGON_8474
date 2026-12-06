import pathlib, shutil
root = pathlib.Path(".")
stills = root / "assets" / "themes" / "stills"
n = 0
if stills.exists():
    for p in stills.glob("*.jpg"):
        p.unlink(); n += 1
    shutil.rmtree(stills, ignore_errors=True)
    pr = root / "assets" / "themes"
    if pr.exists() and not any(pr.iterdir()):
        pr.rmdir()
for f in ["lib/core/media/theme_stills_manifest.dart", "tools/ingest_theme_stills.py"]:
    p = root / f
    if p.exists():
        p.unlink(); print("removed", f)
print("stills removed:", n)