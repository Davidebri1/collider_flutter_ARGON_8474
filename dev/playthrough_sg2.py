"""Smart Gen surface tour, take two.

Tapping the view chip only works for the chips that happen to be on screen; the
row is a horizontal scroller and its later chips cannot be reached by wheel or
drag. The board's chosen surface is persisted in IndexedDB
(`collider_files` / `blobs` / key `smartgen/boards.json`), so this tour writes
the surface into the stored board and opens the pane: one clean page load per
surface, the same seeded board every time.
"""
import asyncio, json, os, subprocess, sys, time, socket
from playwright.async_api import async_playwright

CHROME = r"C:\Program Files\Google\Chrome\Application\chrome.exe"
DOCS = r"C:\Users\D\Documents"
DEV = os.path.join(DOCS, "collider_flutter_ARGON_8474", "dev")
ARGON = os.path.join(DOCS, "collider_flutter_ARGON_8474")
WTS = os.path.join(DOCS, "collider_source_builds")
TARGET = sys.argv[1] if len(sys.argv) > 1 else "gh_main_9d86"
WEB = os.path.join(WTS, "gh_main_9d86", "build", "web")

OUT = os.path.join(DEV, "journey_" + TARGET)
NOTES = os.path.join(OUT, "notes_sg.json")
os.makedirs(OUT, exist_ok=True)

SURFACES = [
    ("kanban", "kanban"), ("calendar", "calendar"), ("notebook", "notebook"),
    ("photo_album", "album"), ("storyboard", "storyboard"),
    ("vision_board", "vision"), ("swimlane", "swimlane"),
    ("portfolio_desk", "portfolio"), ("us_map", "usMap"), ("world_map", "worldMap"),
    ("files", "files"), ("corkboard", "corkboard"), ("clipboard", "clipboard"),
    ("ledger", "ledger"), ("desk", "desk"), ("binder", "binder"), ("slate", "slate"),
    ("whiteboard", "whiteboard"), ("canvas", "canvas"),
]

PATCH = """(surface) => new Promise((resolve) => {
  const req = indexedDB.open('collider_files', 1);
  req.onerror = () => resolve('OPENERR');
  req.onsuccess = () => {
    const db = req.result;
    if (!db.objectStoreNames.contains('blobs')) { resolve('NOSTORE'); return; }
    const tx = db.transaction('blobs', 'readwrite');
    const store = tx.objectStore('blobs');
    const g = store.get('smartgen/boards.json');
    g.onerror = () => resolve('GETERR');
    g.onsuccess = () => {
      try {
        if (!g.result) { resolve('NOBLOB'); return; }
        const j = JSON.parse(new TextDecoder().decode(g.result));
        if (!j.boards || !j.boards.length) { resolve('NOBOARDS'); return; }
        const b = j.boards.find(x => x.id === j.activeBoardId) || j.boards[0];
        b.surface = surface;
        store.put(new TextEncoder().encode(JSON.stringify(j)), 'smartgen/boards.json');
        resolve('OK:' + b.name + ':' + (b.cards ? b.cards.length : 0));
      } catch (e) { resolve('ERR:' + e); }
    };
  };
})"""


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


SEED_URL = ("?cap=1&fresh=1&board=Launch%20Plan&rich=1"
            "&c1=Ship%20the%20board%20polish%20pass"
            "&c2=Book%20the%20design%20review"
            "&c3=Fix%20the%20empty%20state"
            "&c4=Write%20the%20launch%20notes"
            "&c5=Plan%20the%20beta")


async def boot(pg, url):
    """Load a URL and switch the semantics tree on."""
    await pg.goto(url, wait_until="load", timeout=120000)
    await pg.wait_for_timeout(11000)
    for _ in range(5):
        await pg.evaluate("""() => { const p = document.querySelector('flt-semantics-placeholder');
                                  if (p) { p.click(); return true; } return false; }""")
        await pg.wait_for_timeout(600)
        if await pg.evaluate("() => document.querySelectorAll('flt-semantics').length"):
            break
    await pg.wait_for_timeout(900)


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

        # seed once: the pane reads the capture params on first open and commits
        # the board to IndexedDB, where the tour can then rewrite its surface
        await boot(pg, f"http://127.0.0.1:{port}/index.html{SEED_URL}")
        await resolve(pg, r"^Apps")
        await resolve(pg, r"^Smart Gen")
        await pg.wait_for_timeout(2200)
        seeded = await pg.evaluate(PATCH, "kanban")
        print("seed:", seeded, flush=True)

        for name, surface in SURFACES:
            if name in done:
                print(f"sg_{name:<16} skip (already captured)", flush=True)
                continue
            patched = await pg.evaluate(PATCH, surface)
            await boot(pg, f"http://127.0.0.1:{port}/index.html")
            await resolve(pg, r"^Apps")
            await resolve(pg, r"^Smart Gen")
            await pg.wait_for_timeout(2200)

            shot = os.path.join(OUT, "sg_" + name + ".png")
            await pg.screenshot(path=shot)
            lb = await labels(pg)
            notes.append({"stop": "sg_" + name, "surface": surface, "patch": patched,
                          "labels": lb, "errors": errs[-2:] if errs else []})
            with open(NOTES, "w", encoding="utf-8") as f:
                json.dump(notes, f, indent=1)
            print(f"sg_{name:<16} patch={patched:<22} labels={len(lb)}", flush=True)
        await b.close()
    srv.terminate()
    print("SG2_DONE", flush=True)


asyncio.run(main())
