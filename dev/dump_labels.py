"""Dump every semantics label on a served Collider build, so taps can be aimed
at what is actually on screen instead of at a guessed string."""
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
    out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(DEV, "labels_dump.txt")
    port = free_port()
    srv = subprocess.Popen([sys.executable, os.path.join(DEV, "serve_any.py"), ARGON, str(port), web],
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(8)
    async with async_playwright() as pw:
        b = await pw.chromium.launch(executable_path=CHROME, headless=True, args=["--mute-audio"])
        ctx = await b.new_context(viewport={"width": 402, "height": 874},
                                  device_scale_factor=2, is_mobile=True, has_touch=True)
        pg = await ctx.new_page()
        await pg.goto(f"http://127.0.0.1:{port}/", wait_until="load", timeout=120000)
        await pg.wait_for_timeout(13000)
        for _ in range(6):
            await pg.evaluate("""() => { const p = document.querySelector('flt-semantics-placeholder');
                                      if (p) { p.click(); return true; } return false; }""")
            await pg.wait_for_timeout(700)
            if await pg.evaluate("() => document.querySelectorAll('flt-semantics').length"):
                break
        await pg.wait_for_timeout(1200)
        labels = await pg.evaluate(
            """() => [...document.querySelectorAll('flt-semantics')].map(el => {
                const t = (el.getAttribute('aria-label') || el.textContent || '').trim();
                const r = el.getBoundingClientRect();
                return t ? `${Math.round(r.width)}x${Math.round(r.height)} @${Math.round(r.x)},${Math.round(r.y)} :: ${t}` : '';
            }).filter(Boolean)""")
        with open(out, "w", encoding="utf-8") as f:
            f.write("\n".join(labels))
        print(f"{len(labels)} labels -> {out}")
        await b.close()
    srv.terminate()


asyncio.run(main())
