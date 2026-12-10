"""Log every failing request URL for a served build."""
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
    port = free_port()
    srv = subprocess.Popen([sys.executable, os.path.join(DEV, "serve_any.py"), ARGON, str(port), web],
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(8)
    fails = []
    async with async_playwright() as pw:
        b = await pw.chromium.launch(executable_path=CHROME, headless=True, args=["--mute-audio"])
        ctx = await b.new_context(viewport={"width": 402, "height": 874},
                                  device_scale_factor=2, is_mobile=True, has_touch=True)
        pg = await ctx.new_page()
        pg.on("response", lambda r: fails.append(f"{r.status} {r.url}") if r.status >= 400 else None)
        await pg.goto(f"http://127.0.0.1:{port}/", wait_until="load", timeout=120000)
        await pg.wait_for_timeout(20000)
        seen = set()
        for f in fails:
            u = f.split(" ", 1)[1]
            key = u.replace(f"http://127.0.0.1:{port}", "")
            if key in seen:
                continue
            seen.add(key)
            print(" ", f[:170], flush=True)
        print("total failing requests:", len(fails), flush=True)
        await b.close()
    srv.terminate()


asyncio.run(main())
