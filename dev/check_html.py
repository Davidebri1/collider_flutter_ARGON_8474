import io, sys
p = sys.argv[1] if len(sys.argv) > 1 else r"C:\Users\D\Documents\collider_flutter_ARGON_8474\dev\review\index.html"
h = io.open(p, encoding="utf-8").read()
print("bytes:", len(h))
print("screens divs:", h.count('<div class="screens">'))
print("figure open/close:", h.count("<figure"), h.count("</figure>"))
print("markers:", h.count("<!--GRID:JOURNEY-->"), h.count("<!--GRID:SMARTGEN-->"))
print("shot tiles:", h.count('class="shot"'))
for tag in ("<section", "</section>", "<figure", "</figure>", "<div", "</div>"):
    print(f"  {tag:<12} {h.count(tag)}")
