import urllib.request, io
from PIL import Image
UA = {"User-Agent":"Mozilla/5.0"}
for name in ["062%20Blue%20Cove.jpg", "063%20Blue%20Cove.jpg", "002%20Corner%20Store%20at%20Night.jpg"]:
    u = "https://collider-media.ebridavid.workers.dev/" + name
    try:
        req = urllib.request.Request(u, headers=UA)
        with urllib.request.urlopen(req, timeout=30) as r:
            b = r.read()
        im = Image.open(io.BytesIO(b))
        print(name, im.size, im.mode, len(b), "bytes")
    except Exception as e:
        print(name, "FAIL", e)