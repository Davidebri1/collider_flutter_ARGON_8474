import os, sys
from http.server import ThreadingHTTPServer

APP = os.path.abspath(sys.argv[1])          # repo that owns tools/ + data/
PORT = int(sys.argv[2])
WEB = os.path.abspath(sys.argv[3]) if len(sys.argv) > 3 else os.path.join(APP, "build", "web")

DATA = os.path.join(APP, "data")
os.makedirs(DATA, exist_ok=True)
os.makedirs(WEB, exist_ok=True)
sys.path.insert(0, os.path.join(APP, "tools"))
import collider_config as ccfg
import collider_server as cs

cfg = ccfg.load(DATA)
cs.setup(APP, WEB, DATA, PORT, cfg)
server = ThreadingHTTPServer(("0.0.0.0", PORT), cs.Handler)
print(f"Collider online on http://127.0.0.1:{PORT}/  (web={WEB})", flush=True)
server.serve_forever()
