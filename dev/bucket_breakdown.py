import json, urllib.request, re, collections
UA = {"User-Agent": "Mozilla/5.0"}
listing = json.loads(urllib.request.urlopen(urllib.request.Request("https://collider-themes.ebridavid.workers.dev/", headers=UA), timeout=45).read())

free = [o for o in listing if o["name"].lower().startswith("free/") or "free/" in o["name"]]
print("free/ entries in listing:", len(free))
for o in free[:6]:
    print("   ", o["name"], "| kind", o.get("kind"), "| tags", o.get("tags"))

posters = [o for o in listing if o["name"].startswith("posters/")]
print("posters/ entries:", len(posters))

NUMBERED = re.compile(r"^(\d{3}) (.+)\.([A-Za-z0-9]+)$")
unmatched = [o for o in listing if not NUMBERED.match(o["name"])]
buckets = collections.Counter()
for o in unmatched:
    n = o["name"]
    b = "posters/" if n.startswith("posters/") else ("free/" if n.startswith("free/") else ("uuid" if re.match(r"^[0-9a-f-]{36}_", n) else ("0_" if n.startswith("0_") else "other")))
    buckets[b] += 1
print("UNMATCHED breakdown:", dict(buckets))
print("sample 'other':", [o["name"] for o in unmatched if not o["name"].startswith(("posters/","free/")) and not re.match(r"^[0-9a-f-]{36}_", o["name"]) and not o["name"].startswith("0_")][:10])

# do the tags live in R2 customMetadata? listing tags prove they are stored per object.
t = next(o for o in listing if o.get("kind")=="video")
print("sample video entry:", json.dumps(t))
