import os, time, json
from playwright.sync_api import sync_playwright

BASE = "https://collider-8474.pages.dev/"
log = []

with sync_playwright() as p:
    browser = p.chromium.launch(headless=True, args=["--autoplay-policy=no-user-gesture-required"])
    ctx = browser.new_context(viewport={"width": 1440, "height": 900})
    def on_response(resp):
        u = resp.url
        if any(k in u for k in ("api/themes", "workers.dev", "r2.dev", "api/config", "api/store")):
            entry = {"url": u[:120], "status": resp.status, "ct": resp.headers.get("content-type")}
            try:
                body = resp.json()
                if isinstance(body, list):
                    entry["entries"] = len(body)
                    entry["sample"] = [o.get("name") for o in body[:3]]
                elif isinstance(body, dict):
                    entry["keys"] = list(body.keys())[:12]
            except Exception:
                try:
                    entry["bytes"] = len(resp.body())
                except Exception:
                    pass
            log.append(entry)
    ctx.on("response", on_response)
    page = ctx.new_page()
    page.goto(BASE + "?drawer=premium", wait_until="load", timeout=90000)
    time.sleep(20)
    for e in log:
        print(json.dumps(e)[:260])
    browser.close()