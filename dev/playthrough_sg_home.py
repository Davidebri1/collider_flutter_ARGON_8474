"""The two boards-home stops: what a customer sees when Smart Gen opens.

sg_home_empty  - the real first-run state: no boards at all.
sg_home_boards - the same screen with the app's own three seeded boards, which
                 is the design the author intended for it.
"""
import asyncio, json, os, subprocess, sys, time, socket
from playwright.async_api import async_playwright

CHROME = r"C:\Program Files\Google\Chrome\Application\chrome.exe"
DOCS = r"C:\Users\D\Documents"
DEV = os.path.join(DOCS, "collider_flutter_ARGON_8474", "dev")
ARGON = os.path.join(DOCS, "collider_flutter_ARGON_8474")
WEB = os.path.join(DOCS, "collider_source_builds", "gh_main_9d86", "build", "web")
OUT = os.path.join(DEV, "journey_gh_main_9d86")
NOTES = os.path.join(OUT, "notes_sg_home.json")

STOPS = [("sg_home_empty", ""),
         ("sg_home_boards", "?cap=1&multiboard=1")]


def free_port():
    s = socket.socket()
    s.bind(("127.0.0.1", 0))
    p = s.getsockname()[1]
    s.close()
    return p


async def resolve(pg, rx, timeout=6000):
    try:
        await pg.wait_for_function(
            """(src) => { const rx = new RegExp(src,'i');
                return [...document.querySelectorAll('flt-semantics')].some(el => {
                    const t = (el.getAttribute('aria-label')||el.textContent||'').trim();
                    return t && rx.test(t); }); }""",
            arg=rx, timeout=timeout)
    except Exception:
        return False
    box = await pg.evaluate(
        """(src) => { const rx = new RegExp(src,'i'); let best=null;
            for (const el of document.querySelectorAll('flt-semantics')) {
                const t = (el.getAttribute('aria-label')||el.textContent||'').trim();
                if (t && rx.test(t)) { const r = el.getBoundingClientRect();
                    if (r.width>0 && r.height>0 && (!best || r.width*r.height < best.a))
                        best = {x:r.x+r.width/2, y:r.y+r.height/2, a:r.width*r.height}; } }
            return best; }""", rx)
    if not box:
        return False
    await pg.mouse.click(box["x"], box["y"])
    await pg.wait_for_timeout(2200)
    return True


async def labels(pg):
    return await pg.evaluate(
        """() => [...document.querySelectorAll('flt-semantics')].map(el => {
            const t = (el.getAttribute('aria-label') || el.textContent || '').trim();
            if (!t) return null;
            const r = el.getBoundingClientRect();
            return {label: t.replace(/\\s+/g,' ').slice(0,90),
                    x: Math.round(r.x), y: Math.round(r.y),
                    w: Math.round(r.width), h: Math.round(r.height)};
        }).filter(Boolean).filter(o => o.w > 0 && o.h > 0)""")


async def main():
    port = free_port()
    srv = subprocess.Popen([sys.executable, os.path.join(DEV, "serve_any.py"), ARGON, str(port), WEB],
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(8)
    notes = []
    async with async_playwright() as pw:
        b = await pw.chromium.launch(executable_path=CHROME, headless=True, args=["--mute-audio"])
        ctx = await b.new_context(viewport={"width": 402, "height": 874},
                                  device_scale_factor=2, is_mobile=True, has_touch=True)
        pg = await ctx.new_page()
        for name, query in STOPS:
            url = f"http://127.0.0.1:{port}/index.html{query}"
            await pg.goto(url, wait_until="load", timeout=120000)
            await pg.wait_for_timeout(11000)
            for _ in range(5):
                await pg.evaluate("""() => { const p = document.querySelector('flt-semantics-placeholder');
                                          if (p) { p.click(); return true; } return false; }""")
                await pg.wait_for_timeout(600)
                if await pg.evaluate("() => document.querySelectorAll('flt-semantics').length"):
                    break
            await pg.wait_for_timeout(900)
            await resolve(pg, r"^Apps")
            await resolve(pg, r"^Smart Gen")
            await pg.wait_for_timeout(2000)
            if name == "sg_home_empty":
                # the board may be remembered from a previous session: go to the
                # boards list so this stop really shows the empty first-run state
                await resolve(pg, r"^Boards")
                await pg.wait_for_timeout(1500)
            shot = os.path.join(OUT, name + ".png")
            await pg.screenshot(path=shot)
            lb = await labels(pg)
            notes.append({"stop": name, "url": url, "labels": lb})
            print(f"{name:<18} labels={len(lb)}", flush=True)
        await b.close()
    srv.terminate()
    json.dump(notes, open(NOTES, "w", encoding="utf-8"), indent=1)
    print("SG_HOME_DONE", flush=True)


asyncio.run(main())
