"""Emit the R1-R25 coverage matrix as HTML and inject it into the canvas."""
import os, re, importlib.util

DEV = r"C:\Users\D\Documents\collider_flutter_ARGON_8474\dev"
INDEX = r"C:\Users\D\Documents\Collider_Review_2026-10-30\index.html"

spec = importlib.util.spec_from_file_location("cov", os.path.join(DEV, "coverage_real_rows.py"))
cov = importlib.util.module_from_spec(spec)
# stop the module from running its own main output
src = open(os.path.join(DEV, "coverage_real_rows.py"), encoding="utf-8-sig").read()
src = src.split('names = list(TREES.keys())')[0]
ns = {}
exec(compile(src, "coverage_real_rows.py", "exec"), ns)

ROWS, TREES, text_of = ns["ROWS"], ns["TREES"], ns["text_of"]
EXTRA = ns["EXTRA"]

COLS = [
    ("ghmain", "main 9d86a02"),
    ("gh920o1", "deploy/v920o1"),
    ("gh920n", "deploy/v920n"),
    ("ghrest", "restore-live"),
    ("gh916h", "live v9.1.6h"),
    ("ARGON", "ARGON 8474"),
    ("cmdcode", "commandcode"),
    ("cl0927", "CLAUDE 0927"),
    ("deepsk", "DEEPSEEK 1023"),
]

cache = {k: text_of(TREES[k], EXTRA) for k, _ in COLS}

out = []
for code, label, rx in ROWS:
    cells = []
    for k, _ in COLS:
        hit = bool(re.search(rx, cache[k], re.I))
        cells.append('<td class="p">y</td>' if hit else '<td class="no">·</td>')
    out.append(f'<tr><td class="n">{code} · {label}</td>' + "".join(cells) + "</tr>")

rows_html = "\n    ".join(out)

with open(INDEX, encoding="utf-8") as f:
    html = f.read()

new_html = html.replace('<tbody id="matrix">\n    </tbody>',
                        '<tbody>\n    ' + rows_html + '\n    </tbody>')
if new_html == html:
    # tolerate whitespace differences
    new_html = re.sub(r'<tbody id="matrix">.*?</tbody>',
                      '<tbody>\n    ' + rows_html + '\n    </tbody>', html, flags=re.S)

with open(INDEX, "w", encoding="utf-8") as f:
    f.write(new_html)

print("matrix rows injected:", len(out))
print("matrix present:", 'id="matrix"' not in new_html)
