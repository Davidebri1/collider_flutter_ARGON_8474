"""Diagnose a served Collider web build: screenshot + console + network + DOM."""
import asyncio, os, subprocess, sys, time, socket
from playwright.async_api import async_playwright

CHROME = r"C:\Program Files\Google\Chrome\Application\chrome.exe"
DOCS = r"C:\Users\D\Documents"
DEV = os.path.join(DOCS, "collider_flutter_ARGON_8474", "dev")
ARGON = os.path.join(DOCS, "collider_flutter_ARGON_8474")


def free_port():
    s = socket.socket()
    s.bind(("127.0.0.1", 0))
    p = s.getsockname()[1]
    s.close()
    return p


async def main():
    web = sys.argv[1]
    tag = sys.argv[2] if len(sys.argv) > 2 else "diag"
    outdir = os.path.join(DEV, "diag_" + tag)
    os.makedirs(outdir, exist_ok=True)
    port = free_port()
    srv = subprocess.Popen([sys.executable, os.path.join(DEV, "serve_any.py"), ARGON, str(port), web],
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(8)
    async with async_playwright() as pw:
        b = await pw.chromium.launch(executable_path=CHROME, headless=True, args=["--mute-audio"])
        ctx = await b.new_context(viewport={"width": 402, "height": 874},
                                  device_scale_factor=2, is_mobile=True, has_touch=True)
        pg = await ctx.new_page()
        errors = []
        pg.on("console", lambda m: errors.append(f"[{m.type}] {m.text}"[:300]))
        pg.on("pageerror", lambda e: errors.append(f"[pageerror] {e}"[:300]))
        resp = await pg.goto(f"http://127.0.0.1:{port}/", wait_until="load", timeout=120000)
        print("HTTP:", resp.status if resp else None, flush=True)
        await pg.wait_for_timeout(16000)
        await pg.screenshot(path=os.path.join(outdir, "01_raw.png"))
        print("SHOT 01_raw", flush=True)
        for _ in range(6):
            await pg.evaluate("""() => { const p = document.querySelector('flt-semantics-placeholder');
                                      if (p) { p.click(); return true; } return false; }""")
            await pg.wait_for_timeout(700)
            if await pg.evaluate("() => document.querySelectorAll('flt-semantics').length"):
                break
        await pg.wait_for_timeout(1500)
        await pg.screenshot(path=os.path.join(outdir, "02_semantics.png"))
        print("SHOT 02_semantics", flush=True)
        n = await pg.evaluate("() => document.querySelectorAll('flt-semantics').length")
        print("semantics nodes:", n, flush=True)
        html = await pg.evaluate("() => document.body.innerHTML.length")
        print("body innerHTML length:", html, flush=True)
        with open(os.path.join(outdir, "console.txt"), "w", encoding="utf-8") as f:
            f.write("\n".join(errors))
        for e in errors[:25]:
            print("  ", e, flush=True)
        await b.close()
    srv.terminate()


asyncio.run(main())
