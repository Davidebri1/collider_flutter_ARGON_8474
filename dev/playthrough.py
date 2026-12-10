"""Play the whole product and take notes as you go.

Drives the app through an ordered journey, and at every stop records:
  * a screenshot
  * every semantics label with its bounding box  -> hit areas, spacing,
    alignment, and what is actually reachable
  * the console state

Output: one PNG per stop, plus a JSON note file. The JSON is the notes; the
PNGs are the evidence. Written so a stop that fails still leaves a note.
"""
import asyncio, json, os, subprocess, sys, time, socket
from playwright.async_api import async_playwright

CHROME = r"C:\Program Files\Google\Chrome\Application\chrome.exe"
DOCS = r"C:\Users\D\Documents"
DEV = os.path.join(DOCS, "collider_flutter_ARGON_8474", "dev")
ARGON = os.path.join(DOCS, "collider_flutter_ARGON_8474")
WTS = os.path.join(DOCS, "collider_source_builds")

TARGET = sys.argv[1] if len(sys.argv) > 1 else "gh_main_9d86"
WEB = {
    "gh_main_9d86": os.path.join(WTS, "gh_main_9d86", "build", "web"),
    "ARGON_8474": os.path.join(DOCS, "collider_flutter_ARGON_8474", "build", "web"),
    "live_916h": os.path.join(WTS, "live_916h", "build", "web"),
}[TARGET]

OUT = os.path.join(DEV, "journey_" + TARGET)
NOTES = os.path.join(OUT, "notes.json")
os.makedirs(OUT, exist_ok=True)

# ---- the journey -------------------------------------------------------
# Each stop: a name, and a list of taps to reach it (applied in order).
# "taps" entries are regexes matched against semantics labels.
JOURNEY = [
    ("01_home",        []),
    ("02_apps",        [r"^Apps"]),
    ("03_smartgen",    [r"^Apps", r"^Smart Gen"]),
    # The 13 Smart Gen board stops live in playthrough_sg.py: they need a
    # seeded board, which the shipped app never gives a customer.
    ("17_discover",    [r"^Apps", r"^Market"]),
    ("18_gallery",     [r"^Apps", r"^Themes"]),
    ("19_premium",     [r"^Apps", r"^Premium"]),
    ("20_files",       [r"^Apps", r"^Files"]),
    ("21_music",       [r"^Apps", r"^Music"]),
    ("22_browser",     [r"^Apps", r"^Browser"]),
    ("23_more_menu",  [r"^More"]),
    ("23_history",    [r"^More", r"^History"]),
    ("24_settings",    [r"^Settings"]),
    ("25_consensus",   [r"^Apps", r"^Consensus"]),
    ("26_search",      [r"^Apps", r"^Search"]),
    ("27_roundup",     [r"^Roundup"]),
    ("28_local",       [r"^Local"]),
    ("29_newchat",     [r"^New"]),
    ("30_models",      [r"^Models"]),
    # The consensus topology map is reachable from the Roundup rail item.
    ("31_consensus_map", [r"^Roundup", r"^Open 3D"]),
]


def free_port():
    s = socket.socket()
    s.bind(("127.0.0.1", 0))
    p = s.getsockname()[1]
    s.close()
    return p


async def resolve(pg, rx, timeout=3500):
    try:
        await pg.wait_for_function(
            """(src) => { const rx = new RegExp(src,'i');
                return [...document.querySelectorAll('flt-semantics')].some(el => {
                    const t = (el.getAttribute('aria-label')||el.textContent||'').trim();
                    return t && rx.test(t); }); }""",
            arg=rx, timeout=timeout)
    except Exception:
        return None
    box = await pg.evaluate(
        """(src) => { const rx = new RegExp(src,'i'); let best=null;
            for (const el of document.querySelectorAll('flt-semantics')) {
                const t = (el.getAttribute('aria-label')||el.textContent||'').trim();
                if (t && rx.test(t)) { const r = el.getBoundingClientRect();
                    if (r.width>0 && r.height>0 && (!best || r.width*r.height < best.a))
                        best = {x:r.x+r.width/2, y:r.y+r.height/2, a:r.width*r.height}; } }
            return best; }""", rx)
    return box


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
    if os.path.exists(NOTES):
        try:
            notes = json.load(open(NOTES, encoding="utf-8"))
        except Exception:
            notes = []
    by_stop = {n["stop"]: n for n in notes}
    notes = []
    async with async_playwright() as pw:
        b = await pw.chromium.launch(executable_path=CHROME, headless=True, args=["--mute-audio"])
        ctx = await b.new_context(viewport={"width": 402, "height": 874},
                                  device_scale_factor=2, is_mobile=True, has_touch=True)
        pg = await ctx.new_page()
        errs = []
        pg.on("pageerror", lambda e: errs.append(str(e)[:140]))
        await pg.goto(f"http://127.0.0.1:{port}/", wait_until="load", timeout=120000)
        await pg.wait_for_timeout(14000)
        for _ in range(6):
            await pg.evaluate("""() => { const p = document.querySelector('flt-semantics-placeholder');
                                      if (p) { p.click(); return true; } return false; }""")
            await pg.wait_for_timeout(700)
            if await pg.evaluate("() => document.querySelectorAll('flt-semantics').length"):
                break
        await pg.wait_for_timeout(1200)

        for name, taps in JOURNEY:
            shot = os.path.join(OUT, name + ".png")
            if os.path.exists(shot) and name in by_stop:
                print(f"{name:<16} skip (already captured)", flush=True)
                notes.append(by_stop[name])
                continue
            # every stop starts from a clean load, so a stop never depends on
            # the previous one and a failed tap cannot cascade
            if name != "01_home":
                await pg.goto(f"http://127.0.0.1:{port}/", wait_until="load", timeout=120000)
                await pg.wait_for_timeout(11000)
                for _ in range(4):
                    await pg.evaluate("""() => { const p = document.querySelector('flt-semantics-placeholder');
                                              if (p) { p.click(); return true; } return false; }""")
                    await pg.wait_for_timeout(600)
                    if await pg.evaluate("() => document.querySelectorAll('flt-semantics').length"):
                        break
                await pg.wait_for_timeout(900)
            hit = []
            for rx in taps:
                box = await resolve(pg, rx)
                if not box:
                    hit.append({"tap": rx, "ok": False})
                    continue
                await pg.mouse.click(box["x"], box["y"])
                await pg.wait_for_timeout(2600)
                hit.append({"tap": rx, "ok": True})
            await pg.wait_for_timeout(1800)
            shot = os.path.join(OUT, name + ".png")
            await pg.screenshot(path=shot)
            lb = await labels(pg)
            notes.append({"stop": name, "taps": hit, "labels": lb,
                          "errors": errs[-2:] if errs else []})
            print(f"{name:<16} taps={sum(1 for h in hit if h['ok'])}/{len(taps)}  "
                  f"labels={len(lb)}", flush=True)
            with open(NOTES, "w", encoding="utf-8") as f:
                json.dump(notes, f, indent=1)
        await b.close()
    srv.terminate()
    print("JOURNEY_DONE", flush=True)


asyncio.run(main())
