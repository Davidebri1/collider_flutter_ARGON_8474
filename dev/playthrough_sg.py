"""Smart Gen deep tour: every board surface, with content.

The shipped app opens Smart Gen to an empty board list ("No boards yet"), so
every board surface (19 of them) is unreachable for a real customer. The app
ships its own capture harness (?cap=1&board=..&rich=1) which seeds a board
with cards, so this tour uses it to reach and photograph each surface.

Stops:
  sg_home_empty   - exactly what a customer sees on first open
  sg_home_boards  - the boards home with the app's own seeded boards
  sg_<surface>    - each of the 19 SgSurface values, board populated

Each stop: fresh page load -> screenshot + every semantics label with box +
console errors. Notes land in notes_sg.json, resumable per stop.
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
}[TARGET]

OUT = os.path.join(DEV, "journey_" + TARGET)
NOTES = os.path.join(OUT, "notes_sg.json")
os.makedirs(OUT, exist_ok=True)

# SgSurface.values labels, in source order (sg_model.dart SgSurfaceX.label)
SURFACES = [
    "Kanban", "Calendar", "Notebook", "Photo album", "Storyboard",
    "Vision board", "Swimlane", "Portfolio desk", "US map", "World map",
    "Files", "Corkboard", "Clipboard", "Ledger", "Desk", "Binder",
    "Slate", "Whiteboard", "Canvas",
]

SEED = ("?cap=1&fresh=1&board=Launch%20Plan&rich=1"
        "&c1=Ship%20the%20board%20polish%20pass"
        "&c2=Book%20the%20design%20review"
        "&c3=Fix%20the%20empty%20state"
        "&c4=Write%20the%20launch%20notes"
        "&c5=Plan%20the%20beta")

STOPS = [("sg_home_empty", ""),
         ("sg_home_boards", "?cap=1&multiboard=1")]
STOPS += [("sg_" + s.lower().replace(" ", "_"), SEED + "&s=" + s.replace(" ", "%20"))
          for s in SURFACES]


def free_port():
    s = socket.socket()
    s.bind(("127.0.0.1", 0))
    p = s.getsockname()[1]
    s.close()
    return p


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


async def find_exact(pg, text):
    """Locate a semantics node whose label is exactly `text` (smallest box)."""
    return await pg.evaluate(
        """(t) => { let best=null;
            for (const el of document.querySelectorAll('flt-semantics')) {
                const l = (el.getAttribute('aria-label')||'').trim();
                if (l === t) { const r = el.getBoundingClientRect();
                    if (r.width>0 && r.height>0 && (!best || r.width*r.height < best.a))
                        best = {x:r.x+r.width/2, y:r.y+r.height/2, a:r.width*r.height}; } }
            return best; }""", text)


async def resolve(pg, rx, timeout=6000):
    """Wait for a label matching the regex, then click the smallest match."""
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


async def open_smartgen(pg):
    """The capture harness only seeds when the Smart Gen pane is actually opened,
    so the pane has to be opened before anything else."""
    await resolve(pg, r"^Apps")
    await resolve(pg, r"^Smart Gen")
    await pg.wait_for_timeout(1800)


async def chip_row_geometry(pg):
    """Where is the horizontal chip row? Chips are ~11px labels at y under the header."""
    return await pg.evaluate(
        """() => { const cands=[...document.querySelectorAll('flt-semantics')]
              .map(el => { const l=(el.getAttribute('aria-label')||'').trim();
                           const r=el.getBoundingClientRect();
                           return {l, x:r.x, y:r.y, w:r.width, h:r.height}; })
              .filter(o => o.w>0 && o.h>0);
            const chips = cands.filter(o => ['Kanban','Calendar','Notebook'].includes(o.l));
            if (!chips.length) return null;
            const ys = chips.map(o=>o.y);
            return {y: Math.round(Math.min(...ys)), x: Math.round(Math.min(...chips.map(o=>o.x)))}; }""")


async def drag_chip_row(pg, geo):
    """Drag the horizontal chip row leftwards to bring later chips on screen."""
    y = geo["y"]
    x0 = 330
    await pg.mouse.move(x0, y)
    await pg.mouse.down()
    for i in range(12):
        await pg.mouse.move(x0 - (i + 1) * 22, y, steps=2)
        await pg.wait_for_timeout(60)
    await pg.mouse.up()
    await pg.wait_for_timeout(700)


async def tap_surface(pg, label):
    """Tap the view chip for `label`, scrolling the chip row if needed."""
    box = await find_exact(pg, label)
    if box:
        await pg.mouse.click(box["x"], box["y"])
        await pg.wait_for_timeout(1500)
        return True
    geo = await chip_row_geometry(pg)
    if not geo:
        return False
    for _ in range(14):
        await pg.mouse.move(180, geo["y"])
        await pg.mouse.wheel(160, 0)
        await pg.wait_for_timeout(500)
        box = await find_exact(pg, label)
        if box:
            await pg.mouse.click(box["x"], box["y"])
            await pg.wait_for_timeout(1500)
            return True
    # wheel did not move it: drag the row instead
    for _ in range(8):
        await drag_chip_row(pg, geo)
        box = await find_exact(pg, label)
        if box:
            await pg.mouse.click(box["x"], box["y"])
            await pg.wait_for_timeout(1500)
            return True
    return False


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
    done = {n["stop"] for n in notes}
    async with async_playwright() as pw:
        b = await pw.chromium.launch(executable_path=CHROME, headless=True, args=["--mute-audio"])
        ctx = await b.new_context(viewport={"width": 402, "height": 874},
                                  device_scale_factor=2, is_mobile=True, has_touch=True)
        pg = await ctx.new_page()
        errs = []
        pg.on("pageerror", lambda e: errs.append(str(e)[:140]))

        for name, query in STOPS:
            if name in done:
                print(f"{name:<22} skip (already captured)", flush=True)
                continue
            url = f"http://127.0.0.1:{port}/index.html{query}" if query else f"http://127.0.0.1:{port}/"
            await pg.goto(url, wait_until="load", timeout=120000)
            await pg.wait_for_timeout(12000)
            for _ in range(5):
                await pg.evaluate("""() => { const p = document.querySelector('flt-semantics-placeholder');
                                          if (p) { p.click(); return true; } return false; }""")
                await pg.wait_for_timeout(600)
                if await pg.evaluate("() => document.querySelectorAll('flt-semantics').length"):
                    break
            await pg.wait_for_timeout(1200)
            await open_smartgen(pg)

            tapped = None
            if name.startswith("sg_") and name not in ("sg_home_empty", "sg_home_boards"):
                surface = [s for s in SURFACES
                           if name == "sg_" + s.lower().replace(" ", "_")][0]
                ok = await tap_surface(pg, surface)
                tapped = {"surface": surface, "ok": ok}
                await pg.wait_for_timeout(1600)

            shot = os.path.join(OUT, name + ".png")
            await pg.screenshot(path=shot)
            lb = await labels(pg)
            notes.append({"stop": name, "url": url, "tap": tapped, "labels": lb,
                          "errors": errs[-2:] if errs else []})
            with open(NOTES, "w", encoding="utf-8") as f:
                json.dump(notes, f, indent=1)
            print(f"{name:<22} labels={len(lb):<4} tap={(tapped or {}).get('ok','-')}", flush=True)
        await b.close()
    srv.terminate()
    print("SG_JOURNEY_DONE", flush=True)


asyncio.run(main())
