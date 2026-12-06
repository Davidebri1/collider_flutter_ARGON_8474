import os, time, json
from playwright.sync_api import sync_playwright

ROOT = r"C:\Users\D\Documents\collider_flutter_ARGON_8474"
SHOTS = os.path.join(ROOT, "docs", "shots")
os.makedirs(SHOTS, exist_ok=True)
BASE = "http://localhost:8756/"

shots = []
console_errors = []

def capture(context, name, url, wait=6.0, viewport=None):
    page = context.new_page()
    page.on("console", lambda m: console_errors.append(f"[{m.type}] {m.text}") if m.type == "error" else None)
    page.goto(url, wait_until="load")
    time.sleep(wait)
    path = os.path.join(SHOTS, name + ".png")
    page.screenshot(path=path)
    shots.append(path)
    print("captured", path)
    page.close()

with sync_playwright() as p:
    browser = p.chromium.launch(headless=True, args=["--autoplay-policy=no-user-gesture-required"])
    desktop = browser.new_context(viewport={"width": 1440, "height": 900})
    phone = browser.new_context(viewport={"width": 402, "height": 874}, device_scale_factor=2, is_mobile=True, has_touch=True)

    capture(desktop, "mavis-premium-market-desktop", BASE + "?drawer=premium", wait=12)
    capture(phone, "mavis-premium-market-phone", BASE + "?drawer=premium", wait=12)
    capture(desktop, "mavis-wallpaper-drawer-desktop", BASE + "?drawer=wallpaper", wait=12)
    capture(phone, "mavis-wallpaper-drawer-phone", BASE + "?drawer=wallpaper", wait=12)

    desktop.close()
    phone.close()
    browser.close()

print("console errors:", len(console_errors))
for e in console_errors[:12]:
    print("  ", e[:200])
json.dump({"shots": shots, "console_errors": console_errors[:40]}, open(os.path.join(ROOT, "dev", "capture_wallpapers.json"), "w", encoding="utf-8"), indent=1)