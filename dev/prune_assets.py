import os, re, subprocess, sys

root = r"C:\Users\D\Documents\collider_flutter_ARGON_8474\dev\review"
ad = os.path.join(root, "assets")
html = open(os.path.join(root, "index.html"), encoding="utf-8").read()

refs = set()
for m in re.finditer(r"assets/([^\"'\)\s>]+)", html):
    refs.add(m.group(1))
for m in re.finditer(r"url\(([^)]*)\)", html):
    for tok in re.findall(r"assets/([^\"'\)\s>]+)", m.group(1)):
        refs.add(tok)

unused = sorted(f for f in os.listdir(ad) if f not in refs)
targets = [os.path.join(ad, f) for f in unused]
print("to delete:", len(targets))

BATCH = 70
for i in range(0, len(targets), BATCH):
    chunk = targets[i:i + BATCH]
    r = subprocess.run(["rm", "--"] + chunk, capture_output=True, text=True, shell=True)
    print(i, "rc", r.returncode, r.stdout.strip()[:200], r.stderr.strip()[:200])

left = os.listdir(ad)
print("REMAINING", len(left))
print("REMAINING_MB", round(sum(os.path.getsize(os.path.join(ad, f)) for f in left) / 1048576, 2))
