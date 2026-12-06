import json
from playwright.sync_api import sync_playwright

BASE = "https://collider-8474.pages.dev/"
log = []
console = []

with sync_playwright() as p:
    browser = p.chromium.launch(headless=True, args=["--autoplay-policy=no-user-gesture-required"])
    ctx = browser.new_context(viewport={"width": 1440, "height": 900})
    def on_response(resp):
        u = resp.url
        if u.startswith('data:') or 'fonts.gstatic' in u:
            return
        entry = {"u": u[:110], "st": resp.status, "ct": (resp.headers.get('content-type') or '')[:30]}
        try:
            body = resp.json()
            if isinstance(body, list):
                entry["n"] = len(body)
                entry["first"] = [o.get('name') for o in body[:2]]
            elif isinstance(body, dict):
                entry["k"] = list(body.keys())[:8]
        except Exception:
            try:
                entry["b"] = len(resp.body())
            except Exception:
                pass
        log.append(entry)
    ctx.on("response", on_response)
    page = ctx.new_page()
    page.on("console", lambda m: console.append(m.type + ': ' + m.text[:160]))
    page.goto(BASE + "?drawer=premium", wait_until="load", timeout=90000)
    page.wait_for_timeout(22000)
    print('responses:', len(log))
    for e in log:
        print(json.dumps(e)[:240])
    print('console lines:', len(console))
    for c in console[:15]:
        print('  ', c)
    browser.close()