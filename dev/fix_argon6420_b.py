"""Second repair pass for argon6420: two isolated API errors, then rebuild.

1. `ImageFilter` is used by the DOF bokeh block in main.dart but `dart:ui` is
   never imported. Fix: `import 'dart:ui' as ui;` and `ui.ImageFilter.blur`.
2. `VType.title2(weight: ...)` — material_ui 1.8.0's title2 takes only a color.
   Fix: `VType.title2().copyWith(fontWeight: FontWeight.w600)`.

Both are faithful to what the code obviously meant; nothing else is changed.
"""
import os, subprocess

FLUTTER = r"C:\Users\D\flutter\bin\flutter.bat"
WT = r"C:\Users\D\Documents\collider_flutter_ARGON_6420"
MAIN = os.path.join(WT, "lib", "main.dart")
SCROLLER = os.path.join(WT, "lib", "features", "wallpaper", "widgets", "windowless_theme_scroller.dart")


def patch(path, pairs):
    with open(path, "r", encoding="utf-8", newline="") as f:
        src = f.read()
    for old, new in pairs:
        if old not in src:
            print(f"  NOT FOUND in {os.path.basename(path)}: {old[:60]!r}", flush=True)
            continue
        src = src.replace(old, new, 1)
        print(f"  patched {os.path.basename(path)}: {old[:52]!r}", flush=True)
    with open(path, "w", encoding="utf-8", newline="") as f:
        f.write(src)


patch(MAIN, [
    ("import 'package:material_ui/material_ui.dart';",
     "import 'dart:ui' as ui;\nimport 'package:material_ui/material_ui.dart';"),
    ("filter: ImageFilter.blur(", "filter: ui.ImageFilter.blur("),
])

patch(SCROLLER, [
    ("style: VType.title2(weight: FontWeight.w600),",
     "style: VType.title2().copyWith(fontWeight: FontWeight.w600),"),
])

r = subprocess.run([FLUTTER, "build", "web", "--release"], cwd=WT,
                   capture_output=True, text=True, errors="replace")
idx = os.path.join(WT, "build", "web", "main.dart.js")
ok = os.path.exists(idx)
print(f"BUILD argon6420 rc={r.returncode} mainjs={ok}", flush=True)
if not ok:
    log = os.path.join(os.environ["TEMP"], "argon6420_build3.log")
    with open(log, "w", encoding="utf-8") as f:
        f.write((r.stdout or "") + "\n===STDERR===\n" + (r.stderr or ""))
    print("log:", log, flush=True)
else:
    print("  size=", os.path.getsize(idx), flush=True)
print("FIX2_DONE", flush=True)
