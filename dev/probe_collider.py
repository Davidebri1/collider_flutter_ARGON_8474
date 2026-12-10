"""Probe: tap through a sequence of surfaces, dump the semantics labels found
on each, and screenshot it. This maps the app before the final evidence tour.

Usage: python probe_collider.py <port> <outdir> <prefix> <json-steps>
"""
import asyncio, json, os, re, sys

from playwright.async_api import async_playwright

CHROME = r"C:\Program Files\Google\Chrome\Application\chrome.exe"
VW, VH = 402, 874


async def enable_semantics(page):
    for _ in range(6):
        await page.evaluate(
            """() => { const ph = document.querySelector('flt-semantics-placeholder');
                        if (ph) { ph.click(); return true; } return false; }"""
        )
        await page.wait_for_timeout(700)
        if await page.evaluate("() => document.querySelectorAll('flt-semantics').length"):
            return True
    return False


async def dump_labels(page):
    return await page.evaluate(
        """() => { const out = [];
            document.querySelectorAll('flt-semantics').forEach(el => {
                const label = (el.getAttribute('aria-label') || el.textContent || '').trim();
                const r = el.getBoundingClientRect();
                if (label && r.width > 0)
                    out.push({label: label.slice(0, 90), role: el.getAttribute('role') || '',
                              x: Math.round(r.x), y: Math.round(r.y),
                              w: Math.round(r.width), h: Math.round(r.height)});
            }); return out; }"""
    )


async def tap_label(page, pattern, timeout=7000):
    rx = re.compile(pattern, re.I)
    try:
        await page.wait_for_function(
            """(src) => { const rx = new RegExp(src, 'i');
                return [...document.querySelectorAll('flt-semantics')].some(el => {
                    const t = (el.getAttribute('aria-label') || el.textContent || '').trim();
                    return t && rx.test(t); }); }""",
            arg=pattern, timeout=timeout)
    except Exception:
        return False
    box = await page.evaluate(
        """(src) => { const rx = new RegExp(src, 'i');
            let best = null;
            for (const el of document.querySelectorAll('flt-semantics')) {
                const t = (el.getAttribute('aria-label') || el.textContent || '').trim();
                if (t && rx.test(t)) {
                    const r = el.getBoundingClientRect();
                    if (r.width > 0 && r.height > 0 &&
                        (!best || r.width * r.height < best.area))
                        best = {x: r.x + r.width/2, y: r.y + r.height/2,
                                area: r.width * r.height, label: t};
                }
            } return best; }""", pattern)
    if not box:
        return False
    await page.mouse.click(box["x"], box["y"])
    return True


async def main():
    port, outdir, prefix = sys.argv[1], sys.argv[2], sys.argv[3]
    steps = json.load(open(sys.argv[4], encoding="utf-8"))
    os.makedirs(outdir, exist_ok=True)
    async with async_playwright() as pw:
        browser = await pw.chromium.launch(executable_path=CHROME, headless=True,
                                           args=["--mute-audio"])
        ctx = await browser.new_context(viewport={"width": VW, "height": VH},
                                        device_scale_factor=2, is_mobile=True, has_touch=True)
        page = await ctx.new_page()
        errs = []
        page.on("pageerror", lambda e: errs.append(str(e)[:140]))
        await page.goto(f"http://127.0.0.1:{port}/", wait_until="load", timeout=90000)
        await page.wait_for_timeout(14000)
        await enable_semantics(page)
        await page.wait_for_timeout(1200)

        report = {}
        for i, st in enumerate(steps):
            if st.get("tap"):
                hit = await tap_label(page, st["tap"])
                print(f"[{i}] TAP {st['tap']!r} -> {hit}", flush=True)
            await page.wait_for_timeout(st.get("wait", 2600))
            name = st.get("shot", f"{prefix}_p{i:02d}")
            await page.screenshot(path=os.path.join(outdir, name + ".png"))
            labels = await dump_labels(page)
            report[name] = labels
            print(f"[{i}] SHOT {name} ({len(labels)} labels)", flush=True)
            for l in labels[:60]:
                print(f"      {l['role']:<14} {l['label'][:64]!r} @({l['x']},{l['y']})", flush=True)
        json.dump(report, open(os.path.join(outdir, f"{prefix}_probe.json"), "w", encoding="utf-8"),
                  indent=1)
        print("ERRORS", json.dumps(errs[:10]), flush=True)
        await browser.close()


asyncio.run(main())
