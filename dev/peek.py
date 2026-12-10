import io, re
p = r"C:\Users\D\Documents\collider_flutter_ARGON_8474\dev\review\index.html"
h = io.open(p, encoding="utf-8").read()

# find </figure> not preceded by an opening <figure> since the last close
pos = 0
n = 0
while True:
    c = h.find("</figure>", pos)
    if c < 0:
        break
    n += 1
    o = h.rfind("<figure", 0, c)
    pc = h.rfind("</figure>", 0, c)
    if o < pc:
        print(f"stray </figure> #{n} at {c}")
        print(repr(h[max(0, c - 500):c + 200]))
    pos = c + 9

# find the unbalanced </div>
depth = 0
for m in re.finditer(r"<div\b|</div>", h):
    if m.group(0) == "<div":
        depth += 1
    else:
        depth -= 1
        if depth < 0:
            print("unbalanced </div> at", m.start())
            print(repr(h[max(0, m.start() - 400):m.start() + 200]))
            break
