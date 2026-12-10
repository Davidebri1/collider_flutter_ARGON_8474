"""Render the review canvas to PDF + PNG."""
import asyncio, os, sys
from playwright.async_api import async_playwright

CHROME = r"C:\Program Files\Google\Chrome\Application\chrome.exe"
ROOT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
    r"C:\Users\D\Documents\collider_flutter_ARGON_8474", "dev", "review")


async def main():
    async with async_playwright() as pw:
        b = await pw.chromium.launch(executable_path=CHROME, headless=True)
        pg = await b.new_page(viewport={"width": 1680, "height": 1200}, device_scale_factor=2)
        await pg.goto("file:///" + ROOT.replace("\\", "/") + "/index.html", wait_until="load", timeout=90000)
        await pg.wait_for_timeout(4000)

        # sanity: report any image that failed to load
        broken = await pg.evaluate(
            """() => [...document.images].filter(i => !i.complete || i.naturalWidth === 0)
                 .map(i => i.getAttribute('src'))"""
        )
        print("BROKEN_IMAGES:", broken, flush=True)
        h = await pg.evaluate("() => document.body.scrollHeight")
        print("PAGE_HEIGHT:", h, flush=True)

        await pg.pdf(path=os.path.join(ROOT, "Collider_Review.pdf"), format="A3",
                     print_background=True, margin={"top": "10mm", "bottom": "10mm",
                                                   "left": "10mm", "right": "10mm"})
        print("PDF_OK", flush=True)

        await pg.screenshot(path=os.path.join(ROOT, "Collider_Review_full.png"), full_page=True)
        print("PNG_OK", flush=True)

        # hero viewport shot for quick viewing
        await pg.set_viewport_size({"width": 1680, "height": 1150})
        await pg.wait_for_timeout(800)
        await pg.screenshot(path=os.path.join(ROOT, "canvas_hero.png"))
        print("HERO_OK", flush=True)
        await b.close()


asyncio.run(main())
