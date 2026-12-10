"""Evidence capture harness for Collider web builds.

Loads the app in headless Chrome, turns on Flutter's semantics tree so the
canvas-rendered UI becomes queryable DOM (aria-labels), then walks a tour of
named surfaces, screenshotting each.

Usage:  python capture_collider.py <port> <outdir> <prefix> [--recon]
"""
import asyncio, json, os, sys, re

from playwright.async_api import async_playwright

CHROME = r"C:\Program Files\Google\Chrome\Application\chrome.exe"
VW, VH = 402, 874


async def enable_semantics(page):
    """Flutter web renders to canvas; enabling accessibility exposes a DOM tree."""
    for _ in range(6):
        ok = await page.evaluate(
            """() => {
                const ph = document.querySelector('flt-semantics-placeholder');
                if (ph) { ph.click(); return true; }
                return false;
            }"""
        )
        await page.wait_for_timeout(800)
        n = await page.evaluate("() => document.querySelectorAll('flt-semantics').length")
        if n:
            return True
    return False


async def dump_labels(page):
    return await page.evaluate(
        """() => {
            const out = [];
            document.querySelectorAll('flt-semantics').forEach(el => {
                const label = el.getAttribute('aria-label') || el.textContent || '';
                const role = el.getAttribute('role') || el.tagName.toLowerCase();
                const r = el.getBoundingClientRect();
                if (label.trim()) {
                    out.push({label: label.trim().slice(0, 70), role,
                              x: Math.round(r.x), y: Math.round(r.y),
                              w: Math.round(r.width), h: Math.round(r.height)});
                }
            });
            return out;
        }"""
    )


async def tap_label(page, pattern, timeout=8000):
    """Tap the semantics node whose label matches the regex."""
    rx = re.compile(pattern, re.I)
    try:
        await page.wait_for_function(
            """(src) => {
                const rx = new RegExp(src, 'i');
                return [...document.querySelectorAll('flt-semantics')]
                    .some(el => {
                        const t = (el.getAttribute('aria-label') || el.textContent || '').trim();
                        return t && rx.test(t);
                    });
            }""",
            arg=pattern,
            timeout=timeout,
        )
    except Exception:
        return False
    node = page.locator("flt-semantics").filter(has_text=rx).first
    if node.count() == 0:
        node = page.locator(f'flt-semantics[aria-label*="{pattern.split("|")[0]}"]').first
    try:
        await node.click(timeout=4000)
        return True
    except Exception:
        # fall back to a coordinate tap on the matching node's box
        box = await page.evaluate(
            """(src) => {
                const rx = new RegExp(src, 'i');
                for (const el of document.querySelectorAll('flt-semantics')) {
                    const t = (el.getAttribute('aria-label') || el.textContent || '').trim();
                    if (t && rx.test(t)) {
                        const r = el.getBoundingClientRect();
                        if (r.width > 0) return {x: r.x + r.width/2, y: r.y + r.height/2};
                    }
                }
                return null;
            }""",
            pattern,
        )
        if box:
            await page.mouse.click(box["x"], box["y"])
            return True
    return False


async def shoot(page, outdir, name):
    path = os.path.join(outdir, f"{name}.png")
    await page.screenshot(path=path)
    print("SHOT", path, flush=True)
    return path


async def run(port, outdir, prefix, recon=False):
    os.makedirs(outdir, exist_ok=True)
    async with async_playwright() as pw:
        browser = await pw.chromium.launch(
            executable_path=CHROME, headless=True,
            args=["--autoplay-policy=no-user-gesture-required", "--mute-audio"],
        )
        ctx = await browser.new_context(
            viewport={"width": VW, "height": VH},
            device_scale_factor=2, is_mobile=True, has_touch=True,
        )
        page = await ctx.new_page()
        errs = []
        page.on("pageerror", lambda e: errs.append("pageerror: " + str(e)[:160]))
        page.on("console", lambda m: errs.append("console: " + str(m.text)[:160]) if m.type == "error" else None)

        await page.goto(f"http://127.0.0.1:{port}/", wait_until="load", timeout=90000)
        await page.wait_for_timeout(14000)
        await enable_semantics(page)
        await page.wait_for_timeout(1500)

        await shoot(page, outdir, f"{prefix}_01_home")
        labels = await dump_labels(page)
        with open(os.path.join(outdir, f"{prefix}_labels.json"), "w", encoding="utf-8") as f:
            json.dump(labels, f, indent=1)
        print(f"LABELS {len(labels)}", flush=True)
        for l in labels[:120]:
            print(f"  [{l['role']}] {l['label']} @({l['x']},{l['y']}) {l['w']}x{l['h']}", flush=True)

        if recon:
            print("RECON_DONE", flush=True)
            await browser.close()
            return

        # ---- tour: (shot_name, label_regex, settle_ms) ----
        TOUR = json.load(open(sys.argv[5], encoding="utf-8")) if len(sys.argv) > 5 else []
        for step in TOUR:
            name, pattern = step["shot"], step.get("tap")
            if pattern:
                hit = await tap_label(page, pattern)
                print(f"TAP {pattern} -> {hit}", flush=True)
                await page.wait_for_timeout(step.get("wait", 2600))
            await shoot(page, outdir, name)
        print("ERRORS", json.dumps(errs[:12]), flush=True)
        await browser.close()


if __name__ == "__main__":
    port, outdir, prefix = sys.argv[1], sys.argv[2], sys.argv[3]
    asyncio.run(run(port, outdir, prefix, recon="--recon" in sys.argv))
