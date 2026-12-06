import json, urllib.request
UA = {"User-Agent": "Mozilla/5.0"}
for u in ["https://collider-8474.pages.dev/assets/assets/data/themes_cache.json",
          "https://collider-8474.pages.dev/assets/data/themes_cache.json"]:
    try:
        req = urllib.request.Request(u, headers=UA)
        with urllib.request.urlopen(req, timeout=30) as r:
            b = r.read()
        d = json.loads(b.decode("utf-8"))
        print("OK", u, len(d), "first:", json.dumps(d[0])[:300])
        open("dev/themes_cache_asset.json","w",encoding="utf-8").write(json.dumps(d, indent=1))
        break
    except Exception as e:
        print("FAIL", u, e)