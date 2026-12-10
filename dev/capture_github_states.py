"""Resumable capture for the GitHub-side states of collider-source.

Same one-page-load-per-shot design as capture_resumable.py, so the run
survives interruption. Surfaces use the loose GitHub labels.
"""
import asyncio, json, os, subprocess, sys, time, socket
from playwright.async_api import async_playwright

CHROME = r"C:\Program Files\Google\Chrome\Application\chrome.exe"
DOCS = r"C:\Users\D\Documents"
DEV = os.path.join(DOCS, "collider_flutter_ARGON_8474", "dev")
ARGON = os.path.join(DOCS, "collider_flutter_ARGON_8474")
WTS = os.path.join(DOCS, "collider_source_builds")
STATE = os.path.join(DEV, "capture_state_gh.json")

REFS = {
    "gh_main_9d86": os.path.join(WTS, "gh_main_9d86", "build", "web"),
    "gh_v920o1":    os.path.join(WTS, "gh_v920o1", "build", "web"),
    "gh_v920n":     os.path.join(WTS, "gh_v920n", "build", "web"),
    "gh_mvl":       os.path.join(WTS, "gh_mvl", "build", "web"),
}

SURFACES = [
    ("02_apps",     [r"^Apps"]),
    ("03_smart_gen",[r"^Smart Gen"]),
    ("04_discover", [r"^Discover"]),
    ("05_gallery",  [r"^Gallery", r"^Theme Gallery"]),
    ("06_premium",  [r"^Premium"]),
    ("07_files",    [r"^Files"]),
    ("08_music",    [r"^Music"]),
    ("09_browser",  [r"^Browser"]),
    ("10_history",  [r"^Global", r"^History"]),
    ("11_settings", [r"^Settings"]),
]

APPS = [r"^Apps"]


def free_port():
    s = socket.socket()
    s.bind(("127.0.0.1", 0))
    p = s.getsockname()[1]
    s.close()
    return p


def load_state():
    if os.path.exists(STATE):
        try:
            with open(STATE, "r", encoding="utf-8") as f:
                return json.load(f)
        except Exception:
            pass
    return {}


def save_state(st):
    with open(STATE, "w", encoding="utf-8") as f:
        json.dump(st, f, indent=1)


async def resolve(pg, patterns, timeout=4000):
    for rx in patterns:
        try:
            await pg.wait_for_function(
                """(src) => { const rx = new RegExp(src,'i');
                    return [...document.querySelectorAll('flt-semantics')].some(el => {
                        const t = (el.getAttribute('aria-label')||el.textContent||'').trim();
                        return t && rx.test(t); }); }""",
                arg=rx, timeout=timeout)
        except Exception:
            continue
        box = await pg.evaluate(
            """(src) => { const rx = new RegExp(src,'i'); let best=null;
                for (const el of document.querySelectorAll('flt-semantics')) {
                    const t = (el.getAttribute('aria-label')||el.textContent||'').trim();
                    if (t && rx.test(t)) { const r = el.getBoundingClientRect();
                        if (r.width>0 && r.height>0 && (!best || r.width*r.height < best.a))
                            best = {x:r.x+r.width/2, y:r.y+r.height/2, a:r.width*r.height}; } }
                return best; }""", rx)
        if box:
            return rx, box
    return None, None


async def open_page(pw, port, url_path="/"):
    b = await pw.chromium.launch(executable_path=CHROME, headless=True, args=["--mute-audio"])
    ctx = await b.new_context(viewport={"width": 402, "height": 874},
                              device_scale_factor=2, is_mobile=True, has_touch=True)
    pg = await ctx.new_page()
    await pg.goto(f"http://127.0.0.1:{port}{url_path}", wait_until="load", timeout=120000)
    await pg.wait_for_timeout(13000)
    for _ in range(6):
        await pg.evaluate("""() => { const p = document.querySelector('flt-semantics-placeholder');
                                  if (p) { p.click(); return true; } return false; }""")
        await pg.wait_for_timeout(700)
        if await pg.evaluate("() => document.querySelectorAll('flt-semantics').length"):
            break
    await pg.wait_for_timeout(1000)
    return b, pg


async def shoot(pw, port, outdir, slug, patterns, open_apps=True):
    b, pg = await open_page(pw, port)
    try:
        if open_apps:
            rx, box = await resolve(pg, APPS)
            if box:
                await pg.mouse.click(box["x"], box["y"])
                print(f"    apps: {rx}", flush=True)
                await pg.wait_for_timeout(2200)
        rx, box = await resolve(pg, patterns)
        if not box:
            print(f"    MISS {slug}", flush=True)
            return False
        await pg.mouse.click(box["x"], box["y"])
        print(f"    hit {slug} via {rx}", flush=True)
        await pg.wait_for_timeout(4500)
        await pg.screenshot(path=os.path.join(outdir, slug + ".png"))
        return True
    finally:
        await b.close()


async def main():
    state = load_state()
    only = sys.argv[1:] if len(sys.argv) > 1 else list(REFS.keys())
    async with async_playwright() as pw:
        for name in only:
            web = REFS.get(name)
            if not web or not os.path.exists(os.path.join(web, "main.dart.js")):
                print(f"== {name}: NOT BUILT", flush=True)
                continue
            outdir = os.path.join(DEV, "shots_" + name)
            os.makedirs(outdir, exist_ok=True)
            done = state.get(name, [])
            port = free_port()
            srv = subprocess.Popen([sys.executable, os.path.join(DEV, "serve_any.py"), ARGON, str(port), web],
                                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            time.sleep(8)
            print(f"== {name} on :{port}", flush=True)
            try:
                if "01_home" not in done:
                    b, pg = await open_page(pw, port)
                    await pg.screenshot(path=os.path.join(outdir, "01_home.png"))
                    await b.close()
                    done.append("01_home")
                    state[name] = done
                    save_state(state)
                    print("    SHOT 01_home", flush=True)
                for slug, pats in SURFACES:
                    if slug in done:
                        continue
                    ok = False
                    try:
                        ok = await shoot(pw, port, outdir, slug, pats)
                    except Exception as e:
                        print(f"    ERR {slug}: {e}", flush=True)
                    if ok:
                        done.append(slug)
                        state[name] = done
                        save_state(state)
                        print(f"    SHOT {slug}", flush=True)
            except Exception as e:
                print(f"  FAILED {name}: {e}", flush=True)
            finally:
                srv.terminate()
                time.sleep(2)
            print(f"== {name} done: {len(done)} shots", flush=True)
    print("GH_CAPTURES_DONE", flush=True)


asyncio.run(main())
