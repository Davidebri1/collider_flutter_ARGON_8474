"""Repair the canvas: remove every injected screenshot grid and put the markers
back, so inject_grids.py can rebuild them from the manifest.

Scans with a depth counter rather than a regex, because the grid markup
contains nested <div>s.
"""
import io, sys

p = sys.argv[1] if len(sys.argv) > 1 else r"C:\Users\D\Documents\collider_flutter_ARGON_8474\dev\review\index.html"
h = io.open(p, encoding="utf-8").read()

MARKERS = ["<!--GRID:JOURNEY-->", "<!--GRID:SMARTGEN-->"]
out = h
pos = 0
order = []
while True:
    i = out.find('<div class="screens">', pos)
    if i < 0:
        break
    # walk forward to the matching </div>
    d = 0
    j = i
    while j < len(out):
        nxt_open = out.find("<div", j)
        nxt_close = out.find("</div>", j)
        if nxt_close < 0:
            break
        if 0 <= nxt_open < nxt_close:
            d += 1
            j = nxt_open + 4
            continue
        d -= 1
        j = nxt_close + 6
        if d == 0:
            break
    out = out[:i] + "@@GRID@@" + out[j:]
    pos = i + 8
    order.append(i)

# put the markers back in document order
for k, marker in enumerate(MARKERS):
    idx = out.find("@@GRID@@")
    if idx < 0:
        print("only", k, "grids found")
        break
    out = out[:idx] + marker + out[idx + 8:]

io.open(p, "w", encoding="utf-8").write(out)
print("grids removed:", len(order))
print("markers:", out.count("<!--GRID:JOURNEY-->"), out.count("<!--GRID:SMARTGEN-->"))
print("figures left:", out.count("<figure"))
