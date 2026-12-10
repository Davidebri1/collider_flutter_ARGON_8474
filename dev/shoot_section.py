"""Screenshot a named section of the canvas for a visual check."""
import asyncio, os, sys
from playwright.async_api import async_playwright

CHROME = r"C:\Program Files\Google\Chrome\Application\chrome.exe"
ROOT = r"C:\Users\D\Documents\collider_flutter_ARGON_8474\dev\review"
SECTION = sys.argv[1] if len(sys.argv) > 1 else "smartgen"
OUT = sys.argv[2] if len(sys.argv) > 2 else os.path.join(ROOT, "_check_section.png")


async def main():
    async with async_playwright() as pw:
        b = await pw.chromium.launch(executable_path=CHROME, headless=True)
        pg = await b.new_page(viewport={"width": 1680, "height": 1200}, device_scale_factor=1)
        await pg.goto("file:///" + os.path.join(ROOT, "index.html").replace("\\", "/"),
                      wait_until="load", timeout=90000)
        await pg.wait_for_timeout(3500)
        el = await pg.query_selector("#" + SECTION)
        if not el:
            print("no section", SECTION)
            return
        await el.scroll_into_view_if_needed()
        await pg.wait_for_timeout(800)
        await el.screenshot(path=OUT)
        print("wrote", OUT, os.path.getsize(OUT) // 1024, "KB")
        await b.close()


asyncio.run(main())
