"""Crops and enlarges a region of a screenshot so small type can be judged.

    python dev/zoom.py <png> <x> <y> <w> <h> [scale] [out]
"""

import sys

from PIL import Image

src = sys.argv[1]
x, y, w, h = (int(v) for v in sys.argv[2:6])
scale = int(sys.argv[6]) if len(sys.argv) > 6 else 3
out = sys.argv[7] if len(sys.argv) > 7 else "zoom.png"

im = Image.open(src).crop((x, y, x + w, y + h))
im = im.resize((im.width * scale, im.height * scale), Image.LANCZOS)
im.save(out)
print(f"{out} {im.width}x{im.height}")
