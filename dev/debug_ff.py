import subprocess, sys, urllib.request, shutil, json
sys.path.insert(0, "tools")
import importlib.util
spec = importlib.util.spec_from_file_location("pipe", "tools/mavis_theme_pipeline.py")
pipe = importlib.util.module_from_spec(spec)
spec.loader.exec_module(pipe)
listing = pipe.fetch_listing()
parts = pipe.pair(listing)
for num in ["003", "118"]:
    part = parts[num]
    src = pipe.WORK / f"{num}_source.mp4"
    pipe.WORK.mkdir(parents=True, exist_ok=True)
    pipe.download(pipe.media_url(part["files"]["mp4"]["name"]), src)
    info = pipe.probe(src)
    filt, mode = pipe.plan_filter(info["width"], info["height"])
    print("==", num, info["width"], info["height"], "mode", mode)
    print("   filter:", filt)
    dst = pipe.WORK / f"{num}_new.mp4"
    cmd = ["ffmpeg","-y","-loglevel","error","-i",str(src),"-map",f"0:{info['stream_index']}","-an","-t","6.0","-vf",filt+",format=yuv420p","-c:v","libx264","-profile:v","high","-level","4.1","-preset","medium","-crf","23","-maxrate","3800k","-bufsize","7600k","-g","48","-pix_fmt","yuv420p","-movflags","+faststart",str(dst)]
    out = subprocess.run(cmd, capture_output=True, text=True)
    print("   exit", out.returncode)
    print("   stderr:", out.stderr.strip()[:800])
    for p in (src, dst):
        if p.exists(): p.unlink()