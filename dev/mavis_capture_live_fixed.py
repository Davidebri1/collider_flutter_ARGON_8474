import os, time, json
from playwright.sync_api import sync_playwright

ROOT = r"C:\Users\D\Documents\collider_flutter_ARGON_8474"
SHOTS = os.path.join(ROOT, "docs", "shots")
BASE = "https://collider-8474.pages.dev/"

attempts = []
good = None

with sync_playwright() as p:
    browser = p.chromium.launch(headless=True, args=["--autoplay-policy=no-user-gesture-required"])
    for attempt in range(6):
        ctx = browser.new_context(viewport={"width": 1440, "height": 900})
        seen = {}
        def on_response(resp, seen=seen):
            if "/api/themes" in resp.url:
                try:
                    body = resp.json()
                    if isinstance(body, list):
                        seen["n"] = len(body)
                        seen["names"] = [o.get("name") for o in body[:4]]
                except Exception:
                    pass
        ctx.on("response", on_response)
        page = ctx.new_page()
        page.goto(BASE + "?drawer=premium", wait_until="load", timeout=90000)
        time.sleep(16)
        n = seen.get("n")
        attempts.append(n)
        print("attempt", attempt + 1, "list entries served to the app:", n, seen.get("names"))
        if n == 248:
            path = os.path.join(SHOTS, "mavis-live-market-corrected-desktop.png")
            page.screenshot(path=path)
            print("captured", path)
            good = path
            page.close()
            ctx.close()
            break
        page.close()
        ctx.close()
    browser.close()

print("attempts:", attempts)
print("proof shot:", good)