"""Verify the single-file deliverable stands alone: no asset folder, no server."""
import asyncio, os, sys
from playwright.async_api import async_playwright

CHROME = r"C:\Program Files\Google\Chrome\Application\chrome.exe"
ROOT = r"C:\Users\D\Documents\collider_flutter_ARGON_8474\dev\review"
TARGET = sys.argv[1] if len(sys.argv) > 1 else "Collider_Review_SINGLE.html"


async def main():
    async with async_playwright() as pw:
        b = await pw.chromium.launch(executable_path=CHROME, headless=True)
        pg = await b.new_page(viewport={"width": 1680, "height": 1200}, device_scale_factor=2)
        await pg.goto("file:///" + os.path.join(ROOT, TARGET).replace("\\", "/"),
                      wait_until="load", timeout=90000)
        await pg.wait_for_timeout(4000)
        broken = await pg.evaluate(
            """() => [...document.images].filter(i => !i.complete || i.naturalWidth === 0)
                 .map(i => i.getAttribute('src') && i.getAttribute('src').slice(0, 60))"""
        )
        print("BROKEN_IMAGES:", broken)
        print("IMAGES:", await pg.evaluate("() => document.images.length"))
        print("PAGE_HEIGHT:", await pg.evaluate("() => document.body.scrollHeight"))
        print("TEXT_LEN:", await pg.evaluate("() => document.body.innerText.length"))
        print("TITLES:", await pg.evaluate(
            """() => [...document.querySelectorAll('h2')].map(h => h.innerText).slice(0,10)"""))
        await b.close()


asyncio.run(main())
