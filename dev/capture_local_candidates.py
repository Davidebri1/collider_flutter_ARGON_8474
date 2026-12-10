"""Serve + capture every built local candidate, one at a time.

Each step accepts a LIST of candidate regexes; the first one that actually
resolves to a semantics node wins. This makes one tour work across the whole
ARGON lineage, where a label is sometimes 'Settings' and sometimes
'Settings & Account'.
"""
import asyncio, os, subprocess, sys, time, socket
from playwright.async_api import async_playwright

CHROME = r"C:\Program Files\Google\Chrome\Application\chrome.exe"
DOCS = r"C:\Users\D\Documents"
DEV = os.path.join(DOCS, "collider_flutter_ARGON_8474", "dev")
ARGON = os.path.join(DOCS, "collider_flutter_ARGON_8474")
BUILDS = os.path.join(DOCS, "collider_source_builds")

CANDIDATES = {
    "flash41923":  os.path.join(BUILDS, "flash41923", "build", "web"),
    "commandcode": os.path.join(DOCS, "collider_commandcode", "build", "web"),
    "claude0927":  os.path.join(DOCS, "collider_flutter__CLAUDE_live-models-consensus_20260927", "build", "web"),
    "argon6420":   os.path.join(DOCS, "collider_flutter_ARGON_6420", "build", "web"),
    "flash5180":   os.path.join(DOCS, "collider_flutter_FLASH_5180", "build", "web"),
    "deepseek":    os.path.join(DOCS, "collider_flutter__DEEPSEEK-V4.1-FLASH_config-form-reorderable_20261023", "build", "web"),
}

APPS = ["^Apps$", "^Apps\\b"]


def steps_for(name):
    s = [{"shot": "01_home", "wait": 1500}]
    plan = [
        ("02_smart_gen",    ["^Smart Gen$"],                      4500),
        ("03_discover",     ["^Discover Market$"],                4500),
        ("04_gallery",      ["^Theme Gallery$"],                  4500),
        ("05_premium",      ["^Premium Theme Market$"],           4500),
        ("06_files",        ["^Files$"],                          4500),
        ("07_music",        ["^Music Player$"],                   4500),
        ("08_browser",      ["^Browser$"],                        4500),
        ("09_history",      ["^History$"],                        3800),
        ("10_settings",     ["^Settings & Account$", "^Settings$"], 3800),
    ]
    for shot, pats, wait in plan:
        s.append({"shot": shot, "tap": pats, "wait": wait})
        s.append({"shot": shot.replace("0", "0") + "_back", "tap": APPS, "wait": 2200})
    return s


def free_port():
    s = socket.socket()
    s.bind(("127.0.0.1", 0))
    p = s.getsockname()[1]
    s.close()
    return p


async def resolve(pg, patterns):
    for rx in patterns:
        try:
            await pg.wait_for_function(
                """(src) => { const rx = new RegExp(src,'i');
                    return [...document.querySelectorAll('flt-semantics')].some(el => {
                        const t = (el.getAttribute('aria-label')||el.textContent||'').trim();
                        return t && rx.test(t); }); }""",
                arg=rx, timeout=5000)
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


async def capture(port, outdir, prefix, steps, url_path="/"):
    os.makedirs(outdir, exist_ok=True)
    async with async_playwright() as pw:
        b = await pw.chromium.launch(executable_path=CHROME, headless=True, args=["--mute-audio"])
        ctx = await b.new_context(viewport={"width": 402, "height": 874},
                                  device_scale_factor=2, is_mobile=True, has_touch=True)
        pg = await ctx.new_page()
        await pg.goto(f"http://127.0.0.1:{port}{url_path}", wait_until="load", timeout=120000)
        await pg.wait_for_timeout(14000)
        for _ in range(6):
            await pg.evaluate("""() => { const p = document.querySelector('flt-semantics-placeholder');
                                          if (p) { p.click(); return true; } return false; }""")
            await pg.wait_for_timeout(700)
            if await pg.evaluate("() => document.querySelectorAll('flt-semantics').length"):
                break
        await pg.wait_for_timeout(1200)
        for st in steps:
            name = st.get("shot")
            if st.get("tap"):
                rx, box = await resolve(pg, st["tap"])
                if box:
                    await pg.mouse.click(box["x"], box["y"])
                    print(f"  TAP {rx} -> hit", flush=True)
                else:
                    print(f"  TAP {st['tap']} -> miss", flush=True)
                await pg.wait_for_timeout(st.get("wait", 2600))
            await pg.screenshot(path=os.path.join(outdir, name + ".png"))
            print(f"  SHOT {name}", flush=True)
        await b.close()


async def main():
    only = sys.argv[1:] if len(sys.argv) > 1 else list(CANDIDATES.keys())
    for name in only:
        web = CANDIDATES.get(name)
        if not web or not os.path.exists(os.path.join(web, "index.html")):
            print(f"== {name}: NOT BUILT", flush=True)
            continue
        port = free_port()
        srv = subprocess.Popen([sys.executable, os.path.join(DEV, "serve_any.py"), ARGON, str(port), web],
                               stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        time.sleep(8)
        print(f"== {name} on :{port}", flush=True)
        try:
            await capture(port, os.path.join(DEV, "shots_" + name), name, steps_for(name))
            if name == "commandcode":
                await capture(port, os.path.join(DEV, "shots_" + name), name + "_alt",
                              [{"shot": "18_alt_home", "wait": 2500}], "/?home=alt")
        except Exception as e:
            print(f"  FAILED {name}: {e}", flush=True)
        finally:
            srv.terminate()
            time.sleep(2)
    print("CAPTURES_DONE", flush=True)


asyncio.run(main())
