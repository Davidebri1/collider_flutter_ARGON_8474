import os, time, json
from playwright.sync_api import sync_playwright

ROOT = r"C:\Users\D\Documents\collider_flutter_ARGON_8474"
SHOTS = os.path.join(ROOT, "docs", "shots")
os.makedirs(SHOTS, exist_ok=True)
BASE = "https://collider-8474.pages.dev/"

api = {}
errors = []

with sync_playwright() as p:
    browser = p.chromium.launch(headless=True, args=["--autoplay-policy=no-user-gesture-required"])
    for name, viewport, scale in [("desktop", {"width": 1440, "height": 900}, 1), ("phone", {"width": 402, "height": 874}, 2)]:
        ctx = browser.new_context(viewport=viewport, device_scale_factor=scale,
                                 is_mobile=(scale > 1), has_touch=(scale > 1))
        def on_response(resp, api=api):
            if "/api/themes" in resp.url:
                try:
                    api["body"] = resp.json()
                    api["url"] = resp.url
                except Exception as e:
                    api["error"] = str(e)
        ctx.on("response", on_response)
        page = ctx.new_page()
        page.on("console", lambda m: errors.append(m.text) if m.type == "error" else None)
        page.goto(BASE + "?drawer=premium", wait_until="load", timeout=90000)
        time.sleep(18)
        path = os.path.join(SHOTS, "mavis-live-market-after-" + name + ".png")
        page.screenshot(path=path)
        print("captured", path)
        page.close()
        ctx.close()
    browser.close()

body = api.get("body")
if isinstance(body, list):
    import re
    wall = [o for o in body if re.match(r"^\d{3}\s+.*\.(mp4|jpg)$", o.get("name", ""))]
    nums = sorted(set(o["name"][:3] for o in wall))
    print("live /api/themes entries:", len(body))
    print("wallpaper entries:", len(wall), "themes:", len(nums))
    print("names carrying a version:", sum(1 for o in body if "(v" in o.get("name", "")))
    print("sample names:", [o["name"] for o in wall[:4]])
else:
    print("no api payload:", api.get("error"), api.get("url"))
print("console errors:", len(errors))
for e in errors[:8]:
    print("  ", e[:180])
json.dump({"api_entries": len(body) if isinstance(body, list) else None, "console_errors": errors[:20]},
          open(os.path.join(ROOT, "dev", "capture_live_market.json"), "w", encoding="utf-8"), indent=1)