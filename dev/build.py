# Made by Claude (2026-10-20). The web build of this folder, whatever the folder is called.
# Runs Flutter's own tool directly (flutter.bat needs PowerShell, which stopped starting on this computer on 2026-10-20).
#
# Reworked by mavis (2026-12-06). The script now builds the web release that actually ships
# and runs the analyzer gate before it compiles anything. The wasm target is still available
# on request and is not pretended at: if it is asked for and it fails, the script says why
# and fails. It never reports a target it did not build.
#
# Measured on this tree on 2026-12-06:
#   --no-wasm-dry-run  (the default here)  exit 0, "Built build\web"
#   --wasm                                exit 0, "Built build\web", main.dart.wasm produced
# The JavaScript release stays the default because it is what the deployed bundle is.
#
#   python dev/build.py                  the shipping web release (analyze gate, then build)
#   python dev/build.py --wasm           the wasm target
#   python dev/build.py --analyze-only   the analyzer gate on its own
import os, re, shutil, subprocess, sys

W = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FLUTTER = os.environ.get("FLUTTER_ROOT", r"C:\Users\D\flutter")
dart = os.path.join(FLUTTER, "bin", "cache", "dart-sdk", "bin", "dart.exe")
tool = [dart, "--packages=" + os.path.join(FLUTTER, "packages", "flutter_tools", ".dart_tool", "package_config.json"),
        os.path.join(FLUTTER, "bin", "cache", "flutter_tools.snapshot")]
env = {**os.environ, "FLUTTER_ROOT": FLUTTER}

# The shipping web target.
WEB_FLAGS = ["build", "web", "--release", "--no-tree-shake-icons", "--no-wasm-dry-run", "--pwa-strategy=none"]
# The wasm target, on request.
WASM_FLAGS = ["build", "web", "--release", "--no-tree-shake-icons", "--wasm", "--pwa-strategy=none"]

log = os.path.join(W, "dev", "build_log.txt")


def run_gate():
    """The analyzer gate: dart analyze lib. Fails the build before a byte is compiled."""
    gate = os.path.join(W, "dev", "analyze.py")
    code = subprocess.run([sys.executable, gate], cwd=W, env=env).returncode
    if code != 0:
        print("ANALYZE GATE FAILED - the build was not started.")
    return code


def build(flags):
    with open(log, "w", encoding="utf-8") as f:
        return subprocess.run(tool + flags, cwd=W, env=env,
                              stdout=f, stderr=f, stdin=subprocess.DEVNULL).returncode


def copy_edge_runtime():
    """The edge runtime and the headers travel with every build.

    `flutter build web` empties build/web and refills it from web/. The Cloudflare Pages edge
    runtime is not part of the Flutter template, so a build without this step produces a site
    with no /api at all: the app opens and every call fails.
    """
    out = os.path.join(W, "build", "web")
    copied = []
    if not os.path.isdir(out):
        return copied
    for src, name in ((os.path.join(W, "tools", "cloudflare_worker.js"), "_worker.js"),
                      (os.path.join(W, "web", "_headers"), "_headers")):
        if not os.path.isfile(src):
            continue
        try:
            shutil.copyfile(src, os.path.join(out, name))
            copied.append(name)
        except OSError as e:
            print("edge runtime copy failed for", name, e)
    return copied


def log_text():
    try:
        with open(log, encoding="utf-8", errors="replace") as f:
            return f.read()
    except OSError:
        return ""


def built_line(text):
    for line in text.splitlines():
        if "Built build" in line:
            return line.strip()
    return ""


def wasm_reason(text):
    """Why the wasm target cannot be built from this tree, or None if that is not the reason."""
    if "dart:html" in text and "not available on this platform" in text:
        return ("the vendored editor (appflowy_editor -> universal_html) imports dart:html, "
                "and dart:html does not exist on dart2wasm")
    if "dart:html" in text:
        return ("the vendored editor (appflowy_editor -> universal_html) imports dart:html, "
                "which the wasm target does not provide")
    return None


def main(argv):
    args = argv[1:]
    want_wasm = "--wasm" in args

    if run_gate() != 0:
        return 1
    if "--analyze-only" in args:
        return 0

    flags = WASM_FLAGS if want_wasm else WEB_FLAGS
    code = build(flags)
    text = log_text()

    if code != 0:
        print("BUILD FAILED", code, "log:", log)
        if want_wasm:
            why = wasm_reason(text)
            if why:
                print("The wasm target cannot be built from this tree: " + why + ".")
                print("The shipping web target is the JavaScript release: run python dev/build.py.")
            else:
                print(text[-4000:])
        else:
            print(text[-4000:])
        return code

    copied = copy_edge_runtime()
    if copied:
        print("edge runtime copied into build/web: " + ", ".join(copied))

    line = built_line(text)
    print(("BUILD OK (wasm) " if want_wasm else "BUILD OK ") + (line or "log: " + log))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
