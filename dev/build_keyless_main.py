"""Build the new main WITHOUT any key, in its own worktree.

The dummy-key build replaced the keyless build in gh_main_9d86, so the honest
cold-start test (no keys, as a production web build is shipped) needs its own
tree. Same commit, no --dart-define.
"""
import os, subprocess

FLUTTER = r"C:\Users\D\flutter\bin\flutter.bat"
DOCS = r"C:\Users\D\Documents"
REPO = os.path.join(DOCS, "collider-source-Mimo")
WTS = os.path.join(DOCS, "collider_source_builds")
WT = os.path.join(WTS, "gh_main_keyless")

if not os.path.exists(WT):
    r = subprocess.run(["git", "-C", REPO, "worktree", "add", "--detach", WT, "origin/main"],
                       capture_output=True, text=True)
    print("worktree:", (r.stderr or r.stdout or "").strip().splitlines()[-1:], flush=True)

r = subprocess.run([FLUTTER, "pub", "get"], cwd=WT, capture_output=True, text=True)
print("pub get rc=", r.returncode, flush=True)
r = subprocess.run([FLUTTER, "build", "web", "--release"], cwd=WT,
                   capture_output=True, text=True, errors="replace")
idx = os.path.join(WT, "build", "web", "main.dart.js")
ok = os.path.exists(idx)
print(f"BUILD keyless rc={r.returncode} mainjs={ok}", flush=True)
print("KEYLESS_DONE", flush=True)
