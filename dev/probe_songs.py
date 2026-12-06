import urllib.request, urllib.parse, json, subprocess, tempfile, pathlib
UA = {"User-Agent": "Mozilla/5.0"}
listing = json.load(open("dev/themes_listing.json", encoding="utf-8"))
aud = [o for o in listing if o["name"].endswith(".m4a")]
print("m4a objects:", len(aud))
for o in aud[:6]:
    url = "https://collider-media.ebridavid.workers.dev/" + urllib.parse.quote(o["name"])
    try:
        with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=60) as r:
            b = r.read()
    except Exception as e:
        print("  ", o["name"], "FAIL", e); continue
    p = pathlib.Path(tempfile.gettempdir()) / "probe.m4a"
    p.write_bytes(b)
    out = subprocess.run(["ffprobe","-v","quiet","-print_format","json","-show_format",str(p)], capture_output=True, text=True)
    try:
        d = json.loads(out.stdout)
        dur = float(d["format"]["duration"])
        kbps = round(int(d["format"]["bit_rate"])/1000)
        print(f'  {o["name"]:<44} {dur:6.2f}s {kbps:5d}kbps {len(b)//1024:6d}kB')
    except Exception as e:
        print("  ", o["name"], "probe failed", out.stderr[:120])
    p.unlink()