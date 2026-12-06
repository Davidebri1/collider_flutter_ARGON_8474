import json, urllib.request
UA = {"User-Agent": "Mozilla/5.0"}
req = urllib.request.Request("https://collider-themes.ebridavid.workers.dev/raw", headers=UA)
with urllib.request.urlopen(req, timeout=90) as r:
    listing = json.loads(r.read().decode("utf-8"))
v2v = [o["name"] for o in listing if o["name"].endswith(".mp4") and "(v2)" in o["name"]]
v2j = [o["name"] for o in listing if o["name"].endswith(".jpg") and "(v2)" in o["name"]]
print("objects:", len(listing))
print("v2 videos:", len(v2v))
print("v2 posters:", len(v2j))
nums = sorted(n[:3] for n in v2v)
print("numbers done:", len(nums), "last:", nums[-3:] if nums else None)
missing = [f"{i:03d}" for i in range(2,119) if f"{i:03d}" not in nums]
print("not yet:", missing)