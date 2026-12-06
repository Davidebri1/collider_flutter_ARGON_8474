import json, urllib.request, urllib.parse, subprocess, tempfile, pathlib, re
UA = {"User-Agent": "Mozilla/5.0"}
req = urllib.request.Request("https://collider-themes.ebridavid.workers.dev/", headers=UA)
with urllib.request.urlopen(req, timeout=60) as r:
    listing = json.loads(r.read().decode("utf-8"))
v2 = [o["name"] for o in listing if "(v2)" in o["name"] and o["name"].endswith(".mp4")]
print("published v2 videos:", len(v2))
picks = [v2[0], v2[len(v2)//2], v2[-1]]
for name in picks:
    url = "https://collider-media.ebridavid.workers.dev/" + urllib.parse.quote(name)
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=180) as r:
        b = r.read()
    p = pathlib.Path(tempfile.gettempdir()) / "probe.mp4"
    p.write_bytes(b)
    out = subprocess.run(["ffprobe","-v","quiet","-print_format","json","-show_streams","-show_format",str(p)], capture_output=True, text=True)
    d = json.loads(out.stdout)
    vs = [s for s in d["streams"] if s["codec_type"]=="video"]
    au = [s for s in d["streams"] if s["codec_type"]=="audio"]
    v = vs[0]
    print(name)
    print("   ", v["codec_name"], v.get("profile"), v.get("pix_fmt"), f'{v["width"]}x{v["height"]}',
          "| streams:", len(vs), "| audio:", len(au),
          "| dur:", round(float(d["format"]["duration"]),2),
          "| kbps:", round(int(d["format"]["bit_rate"])/1000),
          "| bytes:", len(b),
          "| moov in the first 4k:", b"moov" in b[:4096])
    p.unlink()