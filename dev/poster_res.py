import json, urllib.request, urllib.parse, re, struct, collections, subprocess, os

UA = {"User-Agent": "Mozilla/5.0"}
CAT = "https://collider-themes.ebridavid.workers.dev/"
M = "https://collider-media.ebridavid.workers.dev/"
listing = json.loads(urllib.request.urlopen(urllib.request.Request(CAT, headers=UA), timeout=45).read())
NUMBERED = re.compile(r"^(\d{3}) (.+)\.([A-Za-z0-9]+)$")

parts = {}
for o in listing:
    m = NUMBERED.match(o["name"])
    if m:
        parts.setdefault(m.group(1), {})[o["kind"]] = o

def jpeg_size(data):
    i = 2
    while i < len(data) - 9:
        if data[i] != 0xFF:
            i += 1; continue
        marker = data[i+1]
        if marker in (0xC0,0xC1,0xC2,0xC3,0xC5,0xC6,0xC7,0xC9,0xCA,0xCB,0xCD,0xCE,0xCF):
            h, w = struct.unpack(">HH", data[i+5:i+9])
            return w, h
        if marker in (0xD8,0xD9) or 0xD0 <= marker <= 0xD7:
            i += 2; continue
        seglen = struct.unpack(">H", data[i+2:i+4])[0]
        i += 2 + seglen
    return None

def head_bytes(name, n=98304):
    req = urllib.request.Request(M + urllib.parse.quote(name), headers={**UA, "Range": f"bytes=0-{n}"})
    try:
        return urllib.request.urlopen(req, timeout=60).read()
    except Exception:
        return b""

themes = {n: p for n, p in parts.items() if p.get("video") and p.get("image")}
print("numbered themes:", len(themes))

orient = collections.Counter()
res = collections.Counter()
portrait_w = []
for num, p in themes.items():
    data = head_bytes(p["image"]["name"])
    s = jpeg_size(data)
    if not s:
        continue
    w, h = s
    o = "portrait" if h > w else ("landscape" if w > h else "square")
    orient[o] += 1
    res[(w, h)] += 1
    if o == "portrait":
        portrait_w.append(w)
    tags = p["video"].get("tags") or []
    p["_px"] = (w, h); p["_orient"] = o

print("POSTER ORIENTATION:", dict(orient))
print("POSTER RESOLUTIONS:", res.most_common(14))
if portrait_w:
    portrait_w.sort()
    print("portrait poster widths: min", portrait_w[0], "median", portrait_w[len(portrait_w)//2], "max", portrait_w[-1])
land = [(n, p["_px"], p["video"].get("tags")) for n, p in themes.items() if p.get("_orient") == "landscape"]
print("LANDSCAPE POSTERS:", len(land))
for n, px, tg in land[:8]:
    print("   ", n, px, tg)

json.dump({n: {"px": p.get("_px"), "orient": p.get("_orient"), "video": p["video"]["name"],
               "poster": p["image"]["name"], "tags": p["video"].get("tags")} for n, p in themes.items()},
          open(r"C:\Users\D\Documents\collider_flutter_ARGON_8474\dev\themes_px.json", "w"), indent=1)
