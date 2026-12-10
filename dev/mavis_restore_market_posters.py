import json, os, re, subprocess, urllib.request, urllib.parse, time

UA = {"User-Agent":"Mozilla/5.0 (Windows NT 10.0; Win64; x64)"}
CAT = "https://collider-themes.ebridavid.workers.dev/"
MEDIA = "https://collider-media.ebridavid.workers.dev/"
ROOT = r"C:\Users\D\mavis-outlier\mavis-market-poster-restore"
OUT = os.path.join(ROOT, "posters")
TMP = os.path.join(ROOT, "_tmp")
FLOOR = 1440
os.makedirs(OUT, exist_ok=True); os.makedirs(TMP, exist_ok=True)

def get(url, timeout=240):
    return urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=timeout).read()

def jpeg_size(data):
    i = 2
    while i < len(data) - 9:
        if data[i] != 0xFF:
            i += 1; continue
        m = data[i+1]
        if m in (0xC0,0xC1,0xC2,0xC3,0xC5,0xC6,0xC7,0xC9,0xCA,0xCB,0xCD,0xCE,0xCF):
            h = int.from_bytes(data[i+5:i+7],"big"); w = int.from_bytes(data[i+7:i+9],"big")
            return w, h
        if m in (0xD8,0xD9) or 0xD0 <= m <= 0xD7:
            i += 2; continue
        i += 2 + int.from_bytes(data[i+2:i+4],"big")
    return None

def probe(url):
    r = subprocess.run(["ffprobe","-v","error","-select_streams","v:0","-show_entries",
        "stream=width,height,r_frame_rate:format=duration","-of","json",url],
        capture_output=True, text=True, timeout=300)
    j = json.loads(r.stdout); s = j["streams"][0]
    return int(s["width"]), int(s["height"]), float(j["format"]["duration"]), s["r_frame_rate"]

def psnr(a, b):
    r = subprocess.run(["ffmpeg","-hide_banner","-loglevel","info","-i",a,"-i",b,
        "-lavfi","psnr","-f","null","-"], capture_output=True, text=True, timeout=300)
    m = re.search(r"PSNR y:[^\n]*", r.stderr)
    return m.group(0) if m else "n/a"

listing = json.loads(get(CAT, 60))
vids = {}; imgs = {}
for o in listing:
    stem = o["name"].rsplit("/",1)[-1].rsplit(".",1)[0]
    if o["name"].endswith(".mp4"): vids[stem] = o
    elif o["name"].endswith(".jpg"): imgs[stem] = o

report = {"floor_short_side": FLOOR, "made_at": time.strftime("%Y-%m-%dT%H:%M:%S"), "themes": []}
for stem, v in sorted(vids.items()):
    rec = {"slug": stem, "video_key": v["name"], "image_key": imgs.get(stem,{}).get("name"),
           "published_tags": v.get("tags"), "video_bytes": v.get("size")}
    try:
        vurl = MEDIA + urllib.parse.quote(v["name"])
        w, h, dur, fps = probe(vurl)
        rec["video_px"] = [w, h]; rec["video_fps"] = fps; rec["video_duration_s"] = round(dur,3)
        iurl = MEDIA + urllib.parse.quote(imgs[stem]["name"])
        pub = get(iurl)
        pubpath = os.path.join(TMP, "pub_" + stem + ".jpg")
        open(pubpath, "wb").write(pub)
        pw, ph = jpeg_size(pub)
        rec["published_px"] = [pw, ph]; rec["published_bytes"] = len(pub)
        rec["published_short_side"] = min(pw, ph)
        rec["published_short_side_ok"] = min(pw, ph) >= FLOOR
        # find the frame that the published poster came from
        best = (-1.0, None)
        for t in [round(x*0.05,2) for x in range(0, 41)]:
            if t > dur - 0.05: break
            f = os.path.join(TMP, "cand_%s_%.2f.jpg" % (stem, t))
            subprocess.run(["ffmpeg","-v","error","-y","-ss",str(t),"-i",vurl,"-frames:v","1",
                "-vf","scale=%d:%d:flags=lanczos" % (pw,ph),"-q:v","2",f],
                capture_output=True, timeout=300)
            if not os.path.exists(f): continue
            r = subprocess.run(["ffmpeg","-hide_banner","-loglevel","info","-i",pubpath,"-i",f,
                "-lavfi","psnr","-f","null","-"], capture_output=True, text=True, timeout=300)
            m = re.search(r"average:([\d.]+)", r.stderr)
            if m:
                v_ = float(m.group(1))
                if v_ > best[0]: best = (v_, t)
            os.remove(f)
        rec["matched_frame_s"] = best[1]; rec["match_psnr_db"] = round(best[0],2)
        # restore: the same frame, at the video's own resolution
        t = best[1] if best[1] is not None else 0.0
        dest = os.path.join(OUT, imgs[stem]["name"].replace("/", os.sep))
        os.makedirs(os.path.dirname(dest), exist_ok=True)
        subprocess.run(["ffmpeg","-v","error","-y","-ss",str(t),"-i",vurl,"-frames:v","1",
            "-vf","scale=%d:%d:flags=lanczos" % (w,h),"-pix_fmt","yuvj444p","-q:v","2",dest],
            capture_output=True, timeout=300)
        nw, nh = jpeg_size(open(dest,"rb").read())
        rec["restored_px"] = [nw, nh]; rec["restored_bytes"] = os.path.getsize(dest)
        rec["restored_short_side"] = min(nw, nh)
        rec["restored_short_side_ok"] = min(nw, nh) >= FLOOR
        rec["restored_matches_video_px"] = (nw, nh) == (w, h)
        rec["restored_path"] = dest
        print(stem, rec["published_px"], "->", rec["restored_px"], "t=", t, "psnr", rec["match_psnr_db"], flush=True)
    except Exception as e:
        rec["error"] = repr(e)[:200]
        print("ERR", stem, rec["error"], flush=True)
    report["themes"].append(rec)
    json.dump(report, open(os.path.join(ROOT, "restore-report.json"),"w"), indent=1)

# the three originals that are still in the bucket but unlisted
orphans = []
for k in ("tier-2/images/cathedral-of-moss.jpg","tier-2/images/menorca-cove.jpg","tier-3/images/milford-sound-in-rain.jpg"):
    try:
        d = get("https://pub-6263d41408f145baa5b058378744d787.r2.dev/" + k.replace("/","%2F"))
        s = jpeg_size(d)
        orphans.append({"key": k, "px": list(s) if s else None, "bytes": len(d),
                        "short_side": min(s) if s else None})
    except Exception as e:
        orphans.append({"key": k, "error": repr(e)[:120]})
report["originals_still_in_bucket"] = orphans
json.dump(report, open(os.path.join(ROOT, "restore-report.json"),"w"), indent=1)
print("DONE", len(report["themes"]), "themes", flush=True)
