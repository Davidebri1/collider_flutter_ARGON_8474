import os, time, json
from playwright.sync_api import sync_playwright
ROOT = r"C:\Users\D\Documents\collider_flutter_ARGON_8474"
SHOTS = os.path.join(ROOT, "docs", "shots")
BASE = "http://localhost:8756/"
errors = []

def capture(context, name, url, wait):
    page = context.new_page()
    page.on("console", lambda m: errors.append(f"[{m.type}] {m.text}") if m.type == "error" else None)
    page.goto(url, wait_until="load")
    time.sleep(wait)
    path = os.path.join(SHOTS, name + ".png")
    page.screenshot(path=path)
    print("captured", path)
    page.close()

with sync_playwright() as p:
    browser = p.chromium.launch(headless=True, args=["--autoplay-policy=no-user-gesture-required"])
    phone = browser.new_context(viewport={"width": 402, "height": 874}, device_scale_factor=2, is_mobile=True, has_touch=True)
    desktop = browser.new_context(viewport={"width": 1440, "height": 900})
    capture(phone, "mavis-gallery-strip-phone", BASE + "?drawer=themes", 12)
    capture(desktop, "mavis-gallery-strip-desktop", BASE + "?drawer=themes", 12)
    phone.close(); desktop.close(); browser.close()
print("console errors:", len(errors))
for e in errors[:10]: print("  ", e[:180])