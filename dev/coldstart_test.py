"""Cold-start test: does each build actually open, with nothing set up?

Definition used on the canvas:
  A build "cold starts" if, served with no API keys, no config and no
  backend of its own, it renders its main screen within 20 seconds.

Measured, not judged:
  * semantics nodes exposed after the tree is enabled
  * the rendered frame: is it a single flat colour (blank) or a real UI
  * the first uncaught exception in the console, if any
"""
import asyncio, os, subprocess, sys, time, socket
from playwright.async_api import async_playwright

CHROME = r"C:\Program Files\Google\Chrome\Application\chrome.exe"
DOCS = r"C:\Users\D\Documents"
DEV = os.path.join(DOCS, "collider_flutter_ARGON_8474", "dev")
ARGON = os.path.join(DOCS, "collider_flutter_ARGON_8474")
WTS = os.path.join(DOCS, "collider_source_builds")
OUT = os.path.join(DEV, "coldstart")
os.makedirs(OUT, exist_ok=True)

BUILDS = {
    "gh_main_keyless": os.path.join(WTS, "gh_main_keyless", "build", "web"),
    "gh_v920o1":  os.path.join(WTS, "gh_v920o1", "build", "web"),
    "gh_v920n":   os.path.join(WTS, "gh_v920n", "build", "web"),
    "gh_mvl":     os.path.join(WTS, "gh_mvl", "build", "web"),
    "restore_live": os.path.join(WTS, "restore_live", "build", "web"),
    "main_v920":  os.path.join(WTS, "main_v920", "build", "web"),
    "live_916h":  os.path.join(WTS, "live_916h", "build", "web"),
    "release_v920": os.path.join(DOCS, "collider-source_v9_2_0", "build", "web"),
    "ARGON_8474": os.path.join(DOCS, "collider_flutter_ARGON_8474", "build", "web"),
    "commandcode": os.path.join(DOCS, "collider_commandcode", "build", "web"),
    "flash41923": os.path.join(WTS, "flash41923", "build", "web"),
    "claude0927": os.path.join(DOCS, "collider_flutter__CLAUDE_live-models-consensus_20260927", "build", "web"),
    "argon6420":  os.path.join(DOCS, "collider_flutter_ARGON_6420", "build", "web"),
    "flash5180":  os.path.join(DOCS, "collider_flutter_FLASH_5180", "build", "web"),
    "deepseek":   os.path.join(DOCS, "collider_flutter__DEEPSEEK-V4.1-FLASH_config-form-reorderable_20261023", "build", "web"),
}


def free_port():
    s = socket.socket()
    s.bind(("127.0.0.1", 0))
    p = s.getsockname()[1]
    s.close()
    return p


def flatness(path):
    """Is the frame one flat colour? Uses PIL if present, else file size."""
    try:
        from PIL import Image
        im = Image.open(path).convert("RGB").resize((60, 120))
        cols = im.getcolors(60 * 120)
        return len(cols) if cols else 0
    except Exception:
        return -1


async def test_one(pw, name, web):
    port = free_port()
    srv = subprocess.Popen([sys.executable, os.path.join(DEV, "serve_any.py"), ARGON, str(port), web],
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(7)
    errs = []
    try:
        b = await pw.chromium.launch(executable_path=CHROME, headless=True, args=["--mute-audio"])
        ctx = await b.new_context(viewport={"width": 402, "height": 874},
                                  device_scale_factor=2, is_mobile=True, has_touch=True)
        pg = await ctx.new_page()
        pg.on("pageerror", lambda e: errs.append(str(e)[:160]))
        await pg.goto(f"http://127.0.0.1:{port}/", wait_until="load", timeout=120000)
        await pg.wait_for_timeout(17000)
        for _ in range(6):
            await pg.evaluate("""() => { const p = document.querySelector('flt-semantics-placeholder');
                                      if (p) { p.click(); return true; } return false; }""")
            await pg.wait_for_timeout(600)
            if await pg.evaluate("() => document.querySelectorAll('flt-semantics').length"):
                break
        await pg.wait_for_timeout(1200)
        nodes = await pg.evaluate("() => document.querySelectorAll('flt-semantics').length")
        shot = os.path.join(OUT, f"{name}.png")
        await pg.screenshot(path=shot)
        await b.close()
        return nodes, flatness(shot), errs[:2]
    finally:
        srv.terminate()
        time.sleep(1)


async def main():
    only = sys.argv[1:] if len(sys.argv) > 1 else list(BUILDS.keys())
    print(f"{'build':<24} {'nodes':>6} {'flatcolours':>12}  first_error", flush=True)
    async with async_playwright() as pw:
        for name in only:
            web = BUILDS.get(name)
            if not web or not os.path.exists(os.path.join(web, "main.dart.js")):
                print(f"{name:<24} {'-':>6} {'NOT BUILT':>12}", flush=True)
                continue
            try:
                nodes, flat, errs = await test_one(pw, name, web)
                e = errs[0].replace("\n", " ") if errs else ""
                print(f"{name:<24} {nodes:>6} {flat:>12}  {e}", flush=True)
            except Exception as ex:
                print(f"{name:<24} ERROR {ex}", flush=True)
    print("COLDSTART_DONE", flush=True)


asyncio.run(main())
