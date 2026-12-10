"""Fix the interrupted edit in argon6420's main.dart and rebuild.

The compiler reports an unbalanced bracket: an extra `),` closes the Stack
before `children: [` is closed, so `if (_activeDrawer == 'themes')` lands
outside the children list and `Scaffold(` loses its argument. The stray line
is removed by position (the `),` immediately before the `if (_activeDrawer ==
'themes')` guard inside the `children: [` block), nothing else is touched.
"""
import os, subprocess

FLUTTER = r"C:\Users\D\flutter\bin\flutter.bat"
WT = r"C:\Users\D\Documents\collider_flutter_ARGON_6420"
MAIN = os.path.join(WT, "lib", "main.dart")

with open(MAIN, "r", encoding="utf-8", newline="") as f:
    lines = f.readlines()

guard = "if (_activeDrawer == 'themes')"
target = None
for i, ln in enumerate(lines):
    if ln.strip() == guard:
        # walk back to the nearest '),' before the guard
        j = i - 1
        while j >= 0 and lines[j].strip() == "":
            j -= 1
        if j >= 0 and lines[j].strip() == "),":
            target = j
        break

if target is None:
    print("PATTERN_NOT_FOUND", flush=True)
else:
    print(f"removing line {target+1}: {lines[target].rstrip()!r}", flush=True)
    print(f"  context before: {lines[target-1].rstrip()!r}", flush=True)
    print(f"  context after : {lines[target+1].rstrip()!r}", flush=True)
    del lines[target]
    with open(MAIN, "w", encoding="utf-8", newline="") as f:
        f.writelines(lines)
    r = subprocess.run([FLUTTER, "build", "web", "--release"], cwd=WT,
                       capture_output=True, text=True, errors="replace")
    idx = os.path.join(WT, "build", "web", "main.dart.js")
    ok = os.path.exists(idx)
    print(f"BUILD argon6420 rc={r.returncode} mainjs={ok}", flush=True)
    if not ok:
        log = os.path.join(os.environ["TEMP"], "argon6420_build2.log")
        with open(log, "w", encoding="utf-8") as f:
            f.write((r.stdout or "") + "\n===STDERR===\n" + (r.stderr or ""))
        print("log:", log, flush=True)
    else:
        print("  size=", os.path.getsize(idx), flush=True)
print("FIX_DONE", flush=True)
