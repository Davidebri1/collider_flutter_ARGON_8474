"""Build the newly-appeared GitHub states of collider-source.

main moved to 9d86a02 (31 Oct) and two deploy/* branches appeared. The old
v9.2.0-smartgen build is stale. Build:
  gh_main_9d86   origin/main          (tag v9.2.0-smartgen was force-moved here)
  gh_v920n       origin/deploy/v920n
  gh_v920o1      origin/deploy/v920o1
  gh_mvl         origin/cursor/main-vs-live-78be   (never built before)
"""
import os, subprocess, sys, time

FLUTTER = r"C:\Users\D\flutter\bin\flutter.bat"
DOCS = r"C:\Users\D\Documents"
REPO = os.path.join(DOCS, "collider-source-Mimo")
WTS = os.path.join(DOCS, "collider_source_builds")

TARGETS = [
    ("gh_main_9d86", "origin/main"),
    ("gh_v920n", "origin/deploy/v920n"),
    ("gh_v920o1", "origin/deploy/v920o1"),
    ("gh_mvl", "origin/cursor/main-vs-live-78be"),
]

os.makedirs(WTS, exist_ok=True)
for name, ref in TARGETS:
    wt = os.path.join(WTS, name)
    if not os.path.exists(wt):
        r = subprocess.run(["git", "-C", REPO, "worktree", "add", "--detach", wt, ref],
                           capture_output=True, text=True)
        msg = (r.stderr or r.stdout or "").strip().splitlines()
        print(f"worktree {name}: {msg[-1] if msg else 'ok'}", flush=True)
    head = subprocess.run(["git", "-C", wt, "rev-parse", "--short", "HEAD"],
                          capture_output=True, text=True).stdout.strip()
    print(f"--- build {name} @ {head}", flush=True)
    r = subprocess.run([FLUTTER, "build", "web", "--release"], cwd=wt,
                       capture_output=True, text=True, errors="replace")
    idx = os.path.join(wt, "build", "web", "main.dart.js")
    ok = os.path.exists(idx)
    print(f"BUILD {name} rc={r.returncode} mainjs={ok}", flush=True)
    if not ok:
        log = os.path.join(os.environ["TEMP"], f"build_{name}.log")
        with open(log, "w", encoding="utf-8") as f:
            f.write((r.stdout or "") + "\n===STDERR===\n" + (r.stderr or ""))
        print("  log:", log, flush=True)
        tail = (r.stderr or "")
        for ln in tail.splitlines():
            if "Error:" in ln:
                print("   ", ln.strip(), flush=True)
                break
    else:
        print(f"  size={os.path.getsize(idx)}", flush=True)
print("GH_BUILDS_DONE", flush=True)
