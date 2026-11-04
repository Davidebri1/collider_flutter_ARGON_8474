# Prints the permanent phone link and makes sure the worker knows where this PC is right now.
# Usage: python dev/phone_link.py [port]
import os, sys, time, urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import collider_config as ccfg
import collider_tunnel as ctunnel

port = int(sys.argv[1]) if len(sys.argv) > 1 else 8474
cfg = ccfg.load(os.path.join(ROOT, "data"))
phone = next((r for r in cfg.get("api_providers_and_keys", []) if ccfg.is_phone(r)), None)
if not phone:
    raise SystemExit("no phone relay row in data/collider_config.json")

t = ctunnel.Tunnel(ROOT, port, phone)
if not t.start():
    raise SystemExit("cloudflared not found")
print("waiting for the tunnel address...", flush=True)
for _ in range(60):
    if t.url:
        break
    time.sleep(1)
if not t.url:
    raise SystemExit("tunnel never reported an address")
print("tunnel:", t.url, flush=True)
t._announce()
print("link:", t.link(), flush=True)
