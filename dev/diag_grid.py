import asyncio, os
from playwright.async_api import async_playwright

CHROME = r"C:\Program Files\Google\Chrome\Application\chrome.exe"
ROOT = r"C:\Users\D\Documents\collider_flutter_ARGON_8474\dev\review"


async def main():
    async with async_playwright() as pw:
        b = await pw.chromium.launch(executable_path=CHROME, headless=True)
        pg = await b.new_page(viewport={"width": 1680, "height": 1200}, device_scale_factor=1)
        await pg.goto("file:///" + os.path.join(ROOT, "index.html").replace("\\", "/"),
                      wait_until="load", timeout=90000)
        await pg.wait_for_timeout(3500)
        rows = await pg.evaluate(
            """() => {
              const out = [];
              document.querySelectorAll('.screens').forEach((g, gi) => {
                g.querySelectorAll('.shot').forEach((f, i) => {
                  const img = f.querySelector('img');
                  const ev = f.querySelector('.ev');
                  const p = f.querySelector('p');
                  const r = f.getBoundingClientRect();
                  out.push({
                    grid: gi, i,
                    src: img.getAttribute('src'),
                    figH: Math.round(r.height),
                    figW: Math.round(r.width),
                    imgH: Math.round(img.getBoundingClientRect().height),
                    nat: img.naturalWidth + 'x' + img.naturalHeight,
                    pH: p ? Math.round(p.getBoundingClientRect().height) : -1,
                    evH: ev ? Math.round(ev.getBoundingClientRect().height) : -1,
                  });
                });
              });
              return out;
            }"""
        )
        for r in rows:
            flag = "  <<< TALL" if r["figH"] > 1200 else ""
            print(f"g{r['grid']} #{r['i']:<2} {r['src']:<28} fig {r['figW']}x{r['figH']:<6} "
                  f"img {r['imgH']:<5} nat {r['nat']:<10} p {r['pH']:<4} ev {r['evH']:<5}{flag}")
        await b.close()


asyncio.run(main())
