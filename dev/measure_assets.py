import json, urllib.request, urllib.parse, os, subprocess, tempfile, collections
from PIL import Image

UA = {"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"}
M = "https://collider-media.ebridavid.workers.dev/"
listing = json.loads(urllib.request.urlopen(urllib.request.Request("https://collider-themes.ebridavid.workers.dev/", headers=UA), timeout=45).read())

kinds = collections.Counter(o.get("kind") for o in listing)
print("KINDS:", dict(kinds))
tags = collections.Counter(t for o in listing for t in (o.get("tags") or []))
print("TOP TAGS:", tags.most_common(12))

def fetch(name, out):
    url = M + urllib.parse.quote(name)
    data = urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=180).read()
    open(out, "wb").write(data)
    return len(data)

tmp = tempfile.mkdtemp()
img = next(o for o in listing if o.get("kind") == "image")
vid = next(o for o in listing if o.get("kind") == "video")
aud = next((o for o in listing if o.get("kind") == "audio"), None)

p = os.path.join(tmp, "img")
n = fetch(img["name"], p)
with Image.open(p) as im:
    print("POSTER:", img["name"], "| bytes", n, "| px", im.size, "| mode", im.mode)

# a few more posters to see if low res is systemic
for o in [x for x in listing if x.get("kind") == "image"][:6]:
    p2 = os.path.join(tmp, "i2")
    nn = fetch(o["name"], p2)
    with Image.open(p2) as im:
        print("   poster px", im.size, "bytes", nn, "|", o["name"][:46], "| tags", o.get("tags"))

p3 = os.path.join(tmp, "v.mp4")
nv = fetch(vid["name"], p3)
print("VIDEO FILE:", vid["name"], "bytes", nv)
out = subprocess.run(["ffprobe","-v","error","-print_format","json","-show_streams","-show_format", p3], capture_output=True, text=True)
info = json.loads(out.stdout or "{}")
for s in info.get("streams", []):
    if s.get("codec_type") == "video":
        print("   V:", s.get("codec_name"), s.get("profile"), "|", s.get("width"), "x", s.get("height"),
              "| fps", s.get("r_frame_rate"), "| pix", s.get("pix_fmt"), "| bitrate", s.get("bit_rate"),
              "| frames", s.get("nb_frames"), "| dur", s.get("duration"))
    if s.get("codec_type") == "audio":
        print("   A:", s.get("codec_name"), "|", s.get("sample_rate"), "| ch", s.get("channels"))
fm = info.get("format", {})
print("   container", fm.get("format_name"), "| dur", fm.get("duration"), "| bitrate", fm.get("bit_rate"))

if aud:
    p4 = os.path.join(tmp, "a.m4a")
    na = fetch(aud["name"], p4)
    o2 = subprocess.run(["ffprobe","-v","error","-print_format","json","-show_streams","-show_format", p4], capture_output=True, text=True)
    i2 = json.loads(o2.stdout or "{}")
    print("AUDIO FILE:", aud["name"], "bytes", na, "|", i2.get("format",{}).get("format_name"),
          "| dur", i2.get("format",{}).get("duration"))

# free wallpapers
for nm in ["free/starbridge.jpg","free/sanctuary.jpg","free/ocean.jpg"]:
    p5 = os.path.join(tmp, "f.jpg")
    try:
        nf = fetch(nm, p5)
        with Image.open(p5) as im:
            print("FREE:", nm, "| px", im.size, "| bytes", nf)
    except Exception as e:
        print("FREE:", nm, "ERR", e)
