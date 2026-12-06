"""Write the theme catalog the edge falls back to when the bucket listing cannot be read.

    python tools/mavis_build_theme_catalog.py

The pairing is the edge's own (tools/mavis_theme_catalog.mjs calls tools/cloudflare_worker.js), so the
fallback and the live list are the same list.
"""

from __future__ import annotations

import json
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "data" / "themes_cache.json"
LISTING = "https://collider-themes.ebridavid.workers.dev/"


def main() -> int:
    import urllib.request
    req = urllib.request.Request(LISTING, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(req, timeout=60) as r:
        listing = json.loads(r.read().decode("utf-8"))
    OUT.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        raw = Path(tmp) / "listing.json"
        raw.write_text(json.dumps(listing), encoding="utf-8")
        out = subprocess.run(["node", str(ROOT / "tools" / "mavis_theme_catalog.mjs"), str(raw), str(OUT)],
                             capture_output=True, text=True, encoding="utf-8", errors="replace")
        print((out.stdout + out.stderr).strip())
        if out.returncode:
            return out.returncode
    return 0


if __name__ == "__main__":
    raise SystemExit(main())