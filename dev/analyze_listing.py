import json, re, collections
data = json.load(open("dev/themes_listing.json", encoding="utf-8"))
num = re.compile(r"^(\d{3}) (.+)\.([A-Za-z0-9]+)$")
groups = collections.defaultdict(dict)
for o in data:
    if not num.match(o["name"]): continue
    n, title, ext = num.match(o["name"]).groups()
    groups[n].setdefault(ext, []).append(o)
print("numbered groups", len(groups))
dups = {n: {e: len(v) for e, v in d.items()} for n, d in groups.items() if any(len(v) > 1 for v in d.values())}
print("dups", json.dumps(dups, indent=1)[:1500])
counts = collections.Counter()
for n, d in groups.items():
    for e, v in d.items(): counts[e] += 1
print("ext counts", counts)
print("numbers range", min(groups), max(groups))
print("missing", [i for i in range(1, 120) if f"{i:03d}" not in groups])
for n in ["002", "062", "118"]:
    if n in groups:
        print(n, json.dumps({e: [(o["name"], o["size"], o["tags"]) for o in v] for e, v in groups[n].items()}, indent=1))