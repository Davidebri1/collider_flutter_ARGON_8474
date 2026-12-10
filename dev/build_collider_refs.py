"""Build several collider-source refs to web, one at a time (RAM-safe)."""
import os, subprocess, sys, shutil

REPO = r"C:\Users\D\Documents\collider-source-Mimo"
DOCS = r"C:\Users\D\Documents"
WTS = os.path.join(DOCS, "collider_source_builds")

REFS = [
    ("restore_live", "origin/cursor/restore-live-screens-78be"),
    ("main_v920",    "origin/main"),
    ("live_916h",    "origin/collider-9.1.6h-live"),
]

FLUTTER = r"C:\Users\D\flutter\bin\flutter.bat"
os.makedirs(WTS, exist_ok=True)
for name, ref in REFS:
    wt = os.path.join(WTS, name)
    if not os.path.exists(wt):
        print(f"--- worktree {name} <- {ref}", flush=True)
        r = subprocess.run(["git", "-C", REPO, "worktree", "add", "--detach", wt, ref],
                           capture_output=True, text=True)
        print(r.stdout.strip()[-300:], r.stderr.strip()[-300:], flush=True)
    print(f"--- pub get {name}", flush=True)
    r = subprocess.run([FLUTTER, "pub", "get"], cwd=wt, capture_output=True, text=True)
    if r.returncode != 0:
        print("PUBGET_FAIL", r.stderr[-800:], flush=True)
        continue
    print(f"--- build web {name}", flush=True)
    r = subprocess.run([FLUTTER, "build", "web", "--release"], cwd=wt,
                       capture_output=True, text=True)
    tail = (r.stdout or "")[-400:] + (r.stderr or "")[-400:]
    idx = os.path.join(wt, "build", "web", "index.html")
    ok = os.path.exists(idx)
    print(f"BUILD {name} rc={r.returncode} index={ok}", flush=True)
    if not ok:
        print(tail, flush=True)
print("ALL_DONE", flush=True)
