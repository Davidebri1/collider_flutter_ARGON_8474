import importlib.util, pathlib, urllib.request
spec = importlib.util.spec_from_file_location("pipe", "tools/mavis_theme_pipeline.py")
pipe = importlib.util.module_from_spec(spec); spec.loader.exec_module(pipe)
dst = pathlib.Path("dev/theme_work/upload_probe.mp4")
key = "zz_pipeline_probe (v2).mp4"
pipe.upload(key, dst, "video/mp4")
print("uploaded", key)
import urllib.parse
url = pipe.MEDIA_EDGE + urllib.parse.quote(key)
req = urllib.request.Request(url, method="HEAD", headers={"User-Agent":"Mozilla/5.0"})
with urllib.request.urlopen(req, timeout=60) as r:
    print("HEAD", r.status, dict(r.headers))