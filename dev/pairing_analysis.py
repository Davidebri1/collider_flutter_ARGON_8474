import json, urllib.request, re, collections
UA = {"User-Agent": "Mozilla/5.0"}
listing = json.loads(urllib.request.urlopen(urllib.request.Request("https://collider-themes.ebridavid.workers.dev/", headers=UA), timeout=45).read())

NUMBERED = re.compile(r"^(\d{3}) (.+)\.([A-Za-z0-9]+)$")
matched, unmatched = {}, []
for o in listing:
    m = NUMBERED.match(o["name"])
    if not m:
        unmatched.append(o["name"])
        continue
    num, title, ext = m.group(1), m.group(2), m.group(3)
    matched.setdefault(num, {"title": title, "kinds": {}})["kinds"].setdefault(o.get("kind"), []).append(o)

print("LISTING TOTAL", len(listing), "| matched numbered", len(matched), "| unmatched", len(unmatched))
print("UNMATCHED sample:", unmatched[:8])

with_video = {n: t for n, t in matched.items() if t["kinds"].get("video")}
no_poster = [n for n, t in with_video.items() if not t["kinds"].get("image")]
with_audio = [n for n, t in with_video.items() if t["kinds"].get("audio")]
orphan_posters = [n for n, t in matched.items() if not t["kinds"].get("video") and t["kinds"].get("image")]
dupes = {n: {k: len(v) for k, v in t["kinds"].items()} for n, t in matched.items() if any(len(v) > 1 for v in t["kinds"].values())}

print("themes with video:", len(with_video))
print("  of those, NO poster:", len(no_poster), no_poster[:12])
print("  of those, WITH m4a:", len(with_audio), with_audio[:12])
print("posters with NO video (orphans):", len(orphan_posters), orphan_posters[:12])
print("number-prefix collisions:", dupes)

# resolution spread by kind, using the extension in the name
exts = collections.Counter()
for o in listing:
    m = NUMBERED.match(o["name"])
    if m: exts[(o.get("kind"), m.group(3).lower())] += 1
print("KIND x EXT:", dict(exts))

# how many themes are portrait vs landscape posters, by tag
portrait = sum(1 for n, t in with_video.items() if t["kinds"].get("image") and "portrait" in (t["kinds"]["image"][0].get("tags") or []))
print("posters tagged portrait:", portrait, "of", len(with_video))
tagcount = collections.Counter()
for n, t in with_video.items():
    v = t["kinds"]["video"][0]
    for tg in (v.get("tags") or []): tagcount[tg] += 1
print("VIDEO TAG SPREAD:", tagcount.most_common())
