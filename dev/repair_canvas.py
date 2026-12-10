import io
p = r"C:\Users\D\Documents\collider_flutter_ARGON_8474\dev\review\index.html"
h = io.open(p, encoding="utf-8").read()

anchor = "about 36% of the screen"
i = h.find(anchor)
assert i > 0, "old tail not found"
start = h.rfind('<div class="fn">01_home</div></div>', 0, i)
assert start > 0, "tail start not found"
end = h.find("</figure>", i)
assert end > 0, "tail end not found"
end += len("</figure>")
h = h[:start] + h[end:]
io.open(p, "w", encoding="utf-8").write(h)
print("removed old grid tail:", end - start, "chars")
print("figures:", h.count("<figure"), h.count("</figure>"))
print("divs:", h.count("<div"), h.count("</div>"))
print("old text gone:", "about 36% of the screen" not in h)
