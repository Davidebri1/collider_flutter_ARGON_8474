# Made by mavis (2026-12-06). The analyzer gate this repo runs before a build.
#
# Scope: lib/ - the app's own source is the thing that has to stay clean. third_party/ is
# excluded in analysis_options.yaml and sits outside this scope anyway, so a vendored test
# file can never fail the app's gate.
#
# Level: errors and warnings fail the gate. Info-level lints are reported and do not fail
# it, so a style hint cannot block a build.
#
#   python dev/analyze.py
import os, re, subprocess, sys

W = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FLUTTER = os.environ.get("FLUTTER_ROOT", r"C:\Users\D\flutter")
dart = os.path.join(FLUTTER, "bin", "cache", "dart-sdk", "bin", "dart.exe")
TARGET = "lib"

FATAL = re.compile(r"^\s*(error|warning)\s+-\s", re.MULTILINE)
INFO = re.compile(r"^\s*info\s+-\s", re.MULTILINE)


def main():
    if not os.path.exists(os.path.join(W, ".dart_tool", "package_config.json")):
        print("ANALYZE FAILED: no .dart_tool/package_config.json - run flutter pub get first.")
        return 2

    proc = subprocess.run([dart, "analyze", TARGET], cwd=W,
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                          stdin=subprocess.DEVNULL)
    text = (proc.stdout or b"").decode("utf-8", errors="replace")
    print(text.rstrip())

    fatal = FATAL.findall(text)
    infos = len(INFO.findall(text))
    if fatal:
        print("ANALYZE FAILED: %d error/warning(s) in %s." % (len(fatal), TARGET))
        return 1
    if proc.returncode != 0:
        print("ANALYZE FAILED: the analyzer itself failed (exit %d)." % proc.returncode)
        return proc.returncode
    print("ANALYZE OK: %s has no errors or warnings (%d info-level lints, not fatal)." % (TARGET, infos))
    return 0


if __name__ == "__main__":
    sys.exit(main())
