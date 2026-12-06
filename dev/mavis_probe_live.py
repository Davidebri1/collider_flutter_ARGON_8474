import os, time
from playwright.sync_api import sync_playwright
SHOTS = r"C:\Users\D\Documents\collider_flutter_ARGON_8474\docs\shots"
errors = []

with sync_playwright() as p:
    browser = p.chromium.launch(headless=True, args=["--autoplay-policy=no-user-gesture-required"])
    phone = browser.new_context(viewport={"width": 402, "height": 874}, device_scale_factor=2, is_mobile=True, has_touch=True)
    page = phone.new_page()
    page.on("console", lambda m: errors.append("[%s] %s" % (m.type, m.text)) if m.type == "error" else None)
    page.goto("https://collider-8474.pages.dev/?drawer=premium", wait_until="load", timeout=90000)
    time.sleep(18)
    path = os.path.join(SHOTS, "live-market-before-deploy.png")
    page.screenshot(path=path)
    print("captured", path)
    text = page.evaluate("() => document.body.innerText")
    print("--- visible text ---")
    print(text[:1500])
    phone.close()
    browser.close()
print("console errors:", len(errors))