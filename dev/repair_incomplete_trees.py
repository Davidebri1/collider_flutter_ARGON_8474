"""Repair + build the two incomplete tree copies.

argon6420 and flash5180 each import models/ticker_item.dart and
features/browser/models/browser_tab.dart, but neither file exists anywhere in
those directories, so `flutter build web` fails. They are partial folder
copies of the ARGON lineage. This copies the two missing files from the ARGON
8474 tree (same lineage) and rebuilds, so the trees can actually be opened and
looked at. Any file it supplies is recorded in the output.
"""
import os, shutil, subprocess, sys

FLUTTER = r"C:\Users\D\flutter\bin\flutter.bat"
DOCS = r"C:\Users\D\Documents"
ARGON = os.path.join(DOCS, "collider_flutter_ARGON_8474")

NEEDED = [
    ("models", "ticker_item.dart"),
    (os.path.join("features", "browser", "models"), "browser_tab.dart"),
]

TARGETS = [
    ("argon6420", os.path.join(DOCS, "collider_flutter_ARGON_6420")),
    ("flash5180", os.path.join(DOCS, "collider_flutter_FLASH_5180")),
]

for name, wt in TARGETS:
    print(f"=== {name}", flush=True)
    for rel_dir, fname in NEEDED:
        src = os.path.join(ARGON, "lib", rel_dir, fname)
        dst_dir = os.path.join(wt, "lib", rel_dir)
        dst = os.path.join(dst_dir, fname)
        if not os.path.exists(src):
            print(f"  MISSING SOURCE {src}", flush=True)
            continue
        if os.path.exists(dst):
            print(f"  already present: {fname}", flush=True)
            continue
        os.makedirs(dst_dir, exist_ok=True)
        shutil.copy2(src, dst)
        print(f"  SUPPLIED {os.path.join('lib', rel_dir, fname)}", flush=True)
    r = subprocess.run([FLUTTER, "build", "web", "--release"], cwd=wt,
                       capture_output=True, text=True)
    idx = os.path.join(wt, "build", "web", "main.dart.js")
    ok = os.path.exists(idx)
    print(f"BUILD {name} rc={r.returncode} mainjs={ok}", flush=True)
    if not ok:
        tail = (r.stdout or "")[-1500:] + "\n---\n" + (r.stderr or "")[-2500:]
        print(tail, flush=True)
    else:
        print(f"  size={os.path.getsize(idx)}", flush=True)
print("REPAIR_DONE", flush=True)
