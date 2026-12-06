import json, urllib.request, pathlib
url = "https://collider-themes.ebridavid.workers.dev/"
req = urllib.request.Request(url, headers={"User-Agent":"Mozilla/5.0"})
with urllib.request.urlopen(req, timeout=60) as r:
    data = json.loads(r.read().decode("utf-8"))
pathlib.Path("dev/themes_listing.json").write_text(json.dumps(data, indent=1), encoding="utf-8")
print("objects", len(data))
print("keys", sorted({k for o in data for k in o}))
kinds = {}
for o in data:
    kinds[o.get("kind")] = kinds.get(o.get("kind"), 0) + 1
print("kinds", kinds)
tagset = {}
for o in data:
    for t in (o.get("tags") or []):
        tagset[t] = tagset.get(t, 0) + 1
print("tags", sorted(tagset.items(), key=lambda kv: -kv[1])[:40])
print("audio sample", [o for o in data if o.get("kind") == "audio"][:3])
print("prefixless sample", [o["name"] for o in data if not o["name"][:3].isdigit()][:15])