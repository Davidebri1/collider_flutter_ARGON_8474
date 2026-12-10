"""Extract the author's main-vs-live comparison frames (binary-safe)."""
import os, subprocess

REPO = r"C:\Users\D\Documents\collider-source-Mimo"
REF = "origin/cursor/main-vs-live-78be"
DEST = r"C:\Users\D\Documents\Collider_Review_2026-10-30\assets"

names = subprocess.run(["git", "-C", REPO, "ls-tree", "-r", REF, "--name-only"],
                        capture_output=True, text=True, encoding="utf-8", errors="replace").stdout.splitlines()
targets = [n for n in names if "branch-review/main-vs-live/" in n and n.lower().endswith(".png")]

ok = 0
for t in targets:
    raw = subprocess.run(["git", "-C", REPO, "cat-file", "blob", f"{REF}:{t}"],
                         capture_output=True).stdout
    if len(raw) < 2000 or raw[:4] != b"\x89PNG":
        print("SKIP(bad)", t, len(raw))
        continue
    rel = t.split("branch-review/main-vs-live/")[1]
    out = os.path.join(DEST, "ab_" + rel.replace("/", "__"))
    with open(out, "wb") as f:
        f.write(raw)
    ok += 1
print(f"extracted {ok} of {len(targets)} main-vs-live frames")
for t in sorted(targets):
    print("  ", t)
