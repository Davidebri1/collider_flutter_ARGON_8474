import json, urllib.request, os, subprocess, io, sys

UA = {"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"}
CAT = "https://collider-themes.ebridavid.workers.dev/"

def get(url, rng=None):
    req = urllib.request.Request(url, headers=UA)
    if rng:
        req.add_header("Range", rng)
    return urllib.request.urlopen(req, timeout=45).read()

raw = get(CAT)
print("CATALOG BYTES", len(raw))
data = json.loads(raw)
print("THEME COUNT", len(data))
print("FIRST ENTRY:")
print(json.dumps(data[0], indent=1)[:1500])

keys = {}
for t in data:
    for k in t:
        keys[k] = keys.get(k, 0) + 1
print("KEY FREQ:", keys)

def fname(u):
    return u.split("/")[-1].split("?")[0]

exts = {}
for t in data:
    for u in [t.get("video"), t.get("poster")] + [s.get("url") for s in (t.get("tracks") or [])]:
        if not u: continue
        e = os.path.splitext(fname(u))[1].lower()
        exts[e] = exts.get(e, 0) + 1
print("EXT COUNTS:", exts)

print("SAMPLE NAMES:")
for t in data[:6]:
    print("  id=", t.get("id"), "| video=", fname(t.get("video","")), "| poster=", fname(t.get("poster","")), "| tracks=", len(t.get("tracks") or []))

print("POSTER SAMPLE NAMES (first 12):", [fname(t["poster"]) for t in data[:12] if t.get("poster")])
print("VIDEO SAMPLE NAMES (first 12):", [fname(t["video"]) for t in data[:12] if t.get("video")])
