import os, re

root = r"C:\Users\D\Documents\collider_flutter_ARGON_8474\dev\review"
ad = os.path.join(root, "assets")
html = open(os.path.join(root, "index.html"), encoding="utf-8").read()

refs = set()
for m in re.finditer(r"assets/([^\"'\)\s>]+)", html):
    refs.add(m.group(1))
for m in re.finditer(r"url\(([^)]*)\)", html):
    for tok in re.findall(r"assets/([^\"'\)\s>]+)", m.group(1)):
        refs.add(tok)

on_disk = set(os.listdir(ad))
missing = sorted(r for r in refs if r not in on_disk)
unused = sorted(f for f in on_disk if f not in refs)
unused_bytes = sum(os.path.getsize(os.path.join(ad, f)) for f in unused)

print("REFS", len(refs))
print("MISSING", missing)
print("UNUSED_COUNT", len(unused))
print("UNUSED_MB", round(unused_bytes / 1048576, 2))
print("USED_MB", round((sum(os.path.getsize(os.path.join(ad, f)) for f in refs if f in on_disk)) / 1048576, 2))
