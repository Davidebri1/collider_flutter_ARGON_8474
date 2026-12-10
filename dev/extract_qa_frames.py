"""Extract committed QA frames from the collider-source repo, binary-safe."""
import os, subprocess, sys

REPO = r"C:\Users\D\Documents\collider-source-Mimo"
REF = "origin/main"
DEST = r"C:\Users\D\Documents\Collider_Review_2026-10-30\assets"
os.makedirs(DEST, exist_ok=True)

names = subprocess.run(
    ["git", "-C", REPO, "ls-tree", "-r", REF, "--name-only"],
    capture_output=True, text=True, encoding="utf-8", errors="replace").stdout.splitlines()
targets = [n for n in names if n.startswith("docs/branch-review/") and n.lower().endswith((".png", ".jpg", ".jpeg"))]

ok = 0
for t in targets:
    raw = subprocess.run(["git", "-C", REPO, "cat-file", "blob", f"{REF}:{t}"],
                         capture_output=True).stdout
    if len(raw) < 2000:
        continue
    flat = t.replace("docs/branch-review/", "").replace("/", "__")
    with open(os.path.join(DEST, flat), "wb") as f:
        f.write(raw)
    ok += 1
print(f"extracted {ok} of {len(targets)} committed QA frames")
