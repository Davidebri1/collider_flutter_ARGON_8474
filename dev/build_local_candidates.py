"""Build the remaining local Collider candidates to web, one at a time (RAM-safe).

- session-41923-flash: the ONLY branch in the ARGON repo with code the checked-out
  tree lacks -> a git worktree, so the ARGON repo's own working tree is untouched.
- Everything else: built in place, because those directories carry uncommitted
  work (40-44 dirty files) and the in-place build captures what the tree IS.
"""
import os, subprocess, sys

FLUTTER = r"C:\Users\D\flutter\bin\flutter.bat"
DOCS = r"C:\Users\D\Documents"
ARGON_REPO = os.path.join(DOCS, "collider_flutter_ARGON_8474")

WTS = os.path.join(DOCS, "collider_source_builds")

# (name, kind, path)
TARGETS = [
    ("flash41923",   "wt",   "session-41923-flash"),
    ("commandcode",  "inplace", os.path.join(DOCS, "collider_commandcode")),
    ("claude0927",   "inplace", os.path.join(DOCS, "collider_flutter__CLAUDE_live-models-consensus_20260927")),
    ("argon6420",    "inplace", os.path.join(DOCS, "collider_flutter_ARGON_6420")),
    ("flash5180",    "inplace", os.path.join(DOCS, "collider_flutter_FLASH_5180")),
    ("deepseek",     "inplace", os.path.join(DOCS, "collider_flutter__DEEPSEEK-V4.1-FLASH_config-form-reorderable_20261023")),
]

os.makedirs(WTS, exist_ok=True)
for name, kind, arg in TARGETS:
    if kind == "wt":
        wt = os.path.join(WTS, name)
        if not os.path.exists(wt):
            r = subprocess.run(["git", "-C", ARGON_REPO, "worktree", "add", "--detach", wt, arg],
                               capture_output=True, text=True)
            print(f"worktree {name}: {(r.stderr or r.stdout).strip()[-160:]}", flush=True)
    else:
        wt = arg
        if not os.path.isdir(wt):
            print(f"SKIP {name}: {wt} missing", flush=True)
            continue
    pub = os.path.join(wt, "pubspec.yaml")
    if not os.path.exists(pub):
        print(f"SKIP {name}: no pubspec.yaml", flush=True)
        continue
    print(f"--- pub get {name}", flush=True)
    r = subprocess.run([FLUTTER, "pub", "get"], cwd=wt, capture_output=True, text=True)
    if r.returncode != 0:
        print(f"PUBGET_FAIL {name}: {(r.stderr or '')[-600:]}", flush=True)
        continue
    print(f"--- build web {name}", flush=True)
    r = subprocess.run([FLUTTER, "build", "web", "--release"], cwd=wt, capture_output=True, text=True)
    idx = os.path.join(wt, "build", "web", "index.html")
    ok = os.path.exists(idx)
    print(f"BUILD {name} rc={r.returncode} index={ok}", flush=True)
    if not ok:
        print(((r.stdout or "")[-300:] + (r.stderr or "")[-600:]), flush=True)
print("ALL_DONE", flush=True)
