"""Decisive test of the new main's blank-screen regression.

The Home screen's field initialiser calls MediaGen.hasCredentials() for every
model in every category. For a CrazyRouter-routed media model that reaches
_wire(), which throws MediaGenError('no-key') whenever the embedded
CRAZYROUTER_KEY is empty. Production web builds ship no embedded keys, so the
Home screen throws while it is being constructed and the app renders nothing.

Rebuild the SAME commit with a dummy CRAZYROUTER_KEY. If it now renders, the
diagnosis is proven and the UI becomes capturable.
"""
import os, subprocess

FLUTTER = r"C:\Users\D\flutter\bin\flutter.bat"
WT = r"C:\Users\D\Documents\collider_source_builds\gh_main_9d86"

r = subprocess.run([FLUTTER, "build", "web", "--release",
                    "--dart-define=CRAZYROUTER_KEY=dummy-not-a-real-key"],
                   cwd=WT, capture_output=True, text=True, errors="replace")
idx = os.path.join(WT, "build", "web", "main.dart.js")
ok = os.path.exists(idx)
print(f"BUILD main+key rc={r.returncode} mainjs={ok}", flush=True)
if not ok:
    log = os.path.join(os.environ["TEMP"], "build_mainkey.log")
    with open(log, "w", encoding="utf-8") as f:
        f.write((r.stdout or "") + "\n==STDERR==\n" + (r.stderr or ""))
    print("log:", log, flush=True)
else:
    print("  size=", os.path.getsize(idx), flush=True)
print("MAINKEY_DONE", flush=True)
