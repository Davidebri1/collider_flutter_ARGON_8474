import urllib.request, urllib.parse, json, subprocess, tempfile, pathlib
UA = {"User-Agent": "Mozilla/5.0"}
listing = json.load(open("dev/themes_listing.json", encoding="utf-8"))
aud = [o for o in listing if o["name"].endswith(".m4a")]
silent = []
rows = []
for o in aud:
    url = "https://collider-media.ebridavid.workers.dev/" + urllib.parse.quote(o["name"])
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=60) as r:
        b = r.read()
    p = pathlib.Path(tempfile.gettempdir()) / "probe.m4a"
    p.write_bytes(b)
    out = subprocess.run(["ffprobe","-v","quiet","-print_format","json","-show_format",str(p)], capture_output=True, text=True)
    d = json.loads(out.stdout)
    dur = float(d["format"]["duration"])
    kbps = round(int(d["format"]["bit_rate"])/1000)
    rows.append((o["name"], round(dur,1), kbps, len(b)//1024))
    if kbps < 30: silent.append(o["name"])
    p.unlink()
for r in sorted(rows):
    print(f"  {r[0]:<46} {r[1]:6.1f}s {r[2]:5d}kbps {r[3]:6d}kB" + ("   <- silence" if r[2] < 30 else ""))
print()
print("total m4a:", len(rows), "| silent:", len(silent), "| with sound:", len(rows)-len(silent))