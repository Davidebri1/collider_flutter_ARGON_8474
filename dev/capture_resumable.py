"""Resumable capture pipeline for every local Collider candidate.

Design: ONE fresh page load per screenshot. Each surface is reached by
opening the Apps drawer and tapping its entry, so no shot depends on the
previous one. That makes the run interruptible: every shot that already
exists on disk is skipped, so killing the process and starting it again
resumes exactly where it stopped instead of starting over.

State lives on disk:
    dev/shots_<name>/NN_<slug>.png     the shot itself
    dev/capture_state.json              the manifest
"""
import asyncio, json, os, subprocess, sys, time, socket
from playwright.async_api import async_playwright

CHROME = r"C:\Program Files\Google\Chrome\Application\chrome.exe"
DOCS = r"C:\Users\D\Documents"
DEV = os.path.join(DOCS, "collider_flutter_ARGON_8474", "dev")
ARGON = os.path.join(DOCS, "collider_flutter_ARGON_8474")
BUILDS = os.path.join(DOCS, "collider_source_builds")
STATE = os.path.join(DEV, "capture_state.json")

CANDIDATES = {
    "flash41923":  os.path.join(BUILDS, "flash41923", "build", "web"),
    "commandcode": os.path.join(DOCS, "collider_commandcode", "build", "web"),
    "claude0927":  os.path.join(DOCS, "collider_flutter__CLAUDE_live-models-consensus_20260927", "build", "web"),
    "argon6420":   os.path.join(DOCS, "collider_flutter_ARGON_6420", "build", "web"),
    "flash5180":   os.path.join(DOCS, "collider_flutter_FLASH_5180", "build", "web"),
    "deepseek":    os.path.join(DOCS, "collider_flutter__DEEPSEEK-V4.1-FLASH_config-form-reorderable_20261023", "build", "web"),
}

# slug -> (label patterns to try, whether the Apps drawer must be opened first)
# slug -> (label patterns, whether the Apps drawer must be opened first)
# History lives in the left rail of the home screen, which the Apps drawer covers,
# so it is reached WITHOUT opening the drawer.
# Skills is not attempted: nothing in any ARGON-family tree sets that route.
SURFACES = [
    ("02_smart_gen", [r"^Smart Gen"], True),
    ("03_discover",  [r"^Discover Market"], True),
    ("04_gallery",   [r"^Theme Gallery"], True),
    ("05_premium",   [r"^Premium Theme Market"], True),
    ("06_files",     [r"^Files"], True),
    ("07_music",     [r"^Music Player"], True),
    ("08_browser",   [r"^Browser"], True),
    ("09_history",   [r"^History"], False),
    ("10_settings",  [r"^Settings"], False),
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


async def shoot(pw, port, outdir, slug, patterns, url_path="/", open_apps=True, no_tap=False):
    b = await pw.chromium.launch(executable_path=CHROME, headless=True, args=["--mute-audio"])
    try:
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
        if open_apps:
            rx, box = await resolve(pg, APPS)
            if box:
                await pg.mouse.click(box["x"], box["y"])
                print(f"    apps: {rx}", flush=True)
                await pg.wait_for_timeout(2200)
        if no_tap:
            await pg.screenshot(path=os.path.join(outdir, slug + ".png"))
            return True
        rx, box = await resolve(pg, patterns)
        if not box:
            print(f"    MISS {slug}", flush=True)
            return False
        await pg.mouse.click(box["x"], box["y"])
        print(f"    hit {slug} via {rx}", flush=True)
        await pg.wait_for_timeout(4200)
        await pg.screenshot(path=os.path.join(outdir, slug + ".png"))
        return True
    finally:
        await b.close()


async def main():
    state = load_state()
    only = sys.argv[1:] if len(sys.argv) > 1 else list(CANDIDATES.keys())
    async with async_playwright() as pw:
        for name in only:
            web = CANDIDATES.get(name)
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
                home = os.path.join(outdir, "01_home.png")
                if "01_home" not in done:
                    b = await pw.chromium.launch(executable_path=CHROME, headless=True, args=["--mute-audio"])
                    ctx = await b.new_context(viewport={"width": 402, "height": 874},
                                              device_scale_factor=2, is_mobile=True, has_touch=True)
                    pg = await ctx.new_page()
                    await pg.goto(f"http://127.0.0.1:{port}/", wait_until="load", timeout=120000)
                    await pg.wait_for_timeout(13000)
                    await pg.screenshot(path=home)
                    await b.close()
                    done.append("01_home")
                    state[name] = done
                    save_state(state)
                    print("    SHOT 01_home", flush=True)

                for slug, pats, need_apps in SURFACES:
                    if slug in done:
                        continue
                    ok = False
                    try:
                        ok = await shoot(pw, port, outdir, slug, pats, open_apps=need_apps)
                    except Exception as e:
                        print(f"    ERR {slug}: {e}", flush=True)
                    if ok:
                        done.append(slug)
                        state[name] = done
                        save_state(state)
                        print(f"    SHOT {slug}", flush=True)

                if name == "commandcode" and "18_alt_home" not in done:
                    try:
                        await shoot(pw, port, outdir, "18_alt_home", [], url_path="/?home=alt", no_tap=True)
                        done.append("18_alt_home")
                        state[name] = done
                        save_state(state)
                    except Exception as e:
                        print(f"    ERR alt: {e}", flush=True)
            except Exception as e:
                print(f"  FAILED {name}: {e}", flush=True)
            finally:
                srv.terminate()
                time.sleep(2)
            print(f"== {name} done: {len(done)} shots", flush=True)
    print("CAPTURES_DONE", flush=True)


asyncio.run(main())
