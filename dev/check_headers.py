import json, urllib.request, urllib.parse, subprocess
UA = {"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"}
M = "https://collider-media.ebridavid.workers.dev/"

def head(url, rng=None):
    req = urllib.request.Request(url, headers=UA, method="HEAD")
    if rng: req.add_header("Range", rng)
    r = urllib.request.urlopen(req, timeout=45)
    return dict(r.headers), r.status

for nm in ["002 Corner Store at Night.mp4", "002 Corner Store at Night.jpg", "019 Gold Dust.m4a", "free/starbridge.jpg"]:
    h, s = head(M + urllib.parse.quote(nm))
    print(f"{nm[:36]:38} CT={h.get('Content-Type')!s:30} CL={h.get('Content-Length')} AC={h.get('Accept-Ranges')} CC={str(h.get('Cache-Control'))[:40]}")

print()
# what the deployed app worker actually serves at /api/themes
for u in ["https://collider-themes.ebridavid.workers.dev/api/themes"]:
    try:
        raw = urllib.request.urlopen(urllib.request.Request(u, headers=UA), timeout=45).read()
        d = json.loads(raw)
        print(u, "->", type(d).__name__, len(d))
        print("  first:", json.dumps(d[0])[:220] if isinstance(d, list) and d else str(d)[:220])
        if isinstance(d, list) and d:
            keys = set()
            for x in d: keys |= set(x.keys())
            print("  union keys:", sorted(keys))
            print("  entries with 'video' key:", sum(1 for x in d if isinstance(x, dict) and "video" in x))
    except Exception as e:
        print(u, "ERR", e)
