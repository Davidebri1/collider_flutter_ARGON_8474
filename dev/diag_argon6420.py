import os, subprocess, sys
FLUTTER = r"C:\Users\D\flutter\bin\flutter.bat"
wt = r"C:\Users\D\Documents\collider_flutter_ARGON_6420"
log = os.path.join(os.environ["TEMP"], "argon6420_build_full.log")
r = subprocess.run([FLUTTER, "build", "web", "--release"], cwd=wt,
                   capture_output=True, text=True, errors="replace")
with open(log, "w", encoding="utf-8") as f:
    f.write("=== STDOUT ===\n")
    f.write(r.stdout or "")
    f.write("\n=== STDERR ===\n")
    f.write(r.stderr or "")
    f.write(f"\n=== rc={r.returncode} ===\n")
print("rc", r.returncode, "->", log)
