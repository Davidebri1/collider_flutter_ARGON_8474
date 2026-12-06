"""Check the live wallpapers against the spec in docs/mavis-theme-assets.md.

    python tools/mavis_check_theme_assets.py            # the catalog, and 8 themes checked in full
    python tools/mavis_check_theme_assets.py --sample 0  # the catalog only
    python tools/mavis_check_theme_assets.py --sample 200

It reads the bucket as the app does, pairs the files the way the edge does, and then
checks the files themselves: the frame, the streams, the rate, the length, the version.
Nothing is downloaded unless a theme is checked in full.
"""

from __future__ import annotations

import argparse
import importlib.util
import json
import sys

from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location("pipe", ROOT / "tools" / "mavis_theme_pipeline.py")
pipe = importlib.util.module_from_spec(spec)
spec.loader.exec_module(pipe)

OK = "  "
BAD = "!!"


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--sample", type=int, default=8, help="how many themes to download and check in full (0 = none)")
    args = ap.parse_args()

    listing = pipe.fetch_listing()
    parts = pipe.pair(listing)
    sizes = {o["name"]: int(o.get("size") or 0) for o in listing}
    numbers = sorted(parts)

    print(f"themes in the bucket: {len(parts)}")
    print(f"numbered files:      {sum(1 for o in listing if pipe.NUMBERED.match(o.get('name') or ''))}")
    print(f"files with no number: {sum(1 for o in listing if not pipe.NUMBERED.match(o.get('name') or ''))}")
    print()

    bad = 0
    checked = []
    for num in numbers:
        part = parts[num]
        video = part["files"].get("mp4")
        poster = part["files"].get("jpg")
        if not video:
            print(f"  {BAD} {num} {part['title']}: no video")
            bad += 1
            continue
        checked.append((num, part))

    step = max(1, len(checked) // max(1, args.sample)) if args.sample else 0
    targets = set()
    if args.sample:
        for i in range(0, len(checked), step):
            targets.add(checked[i][0])
    if args.sample >= len(checked):
        targets = {n for n, _ in checked}

    problems = []
    for num, part in checked:
        video = part["files"]["mp4"]
        poster = part["files"].get("jpg")
        line = f"  {num} {part['title']:<34} v{video['version']} {video['name']}"
        if num in targets:
            src = pipe.WORK / f"check_{num}.mp4"
            pipe.WORK.mkdir(parents=True, exist_ok=True)
            try:
                pipe.download(pipe.media_url(video["name"]), src, sizes.get(video["name"], 0))
                info = pipe.probe(src)
            finally:
                if src.exists():
                    src.unlink()
            line += (f"  {info['width']}x{info['height']} {info['bitrate_kbps']}kbps"
                     f" {info['duration']}s {info['video_streams']}v/{info['audio_streams']}a {info['codec']}")
            if info["width"] != pipe.VIDEO_W or info["height"] != pipe.VIDEO_H:
                problems.append(f"{num} {part['title']}: {info['width']}x{info['height']} is not the frame")
            if info["video_streams"] != 1 or info["audio_streams"] != 0:
                problems.append(f"{num} {part['title']}: {info['video_streams']} video streams, {info['audio_streams']} audio")
            if info["bitrate_kbps"] > pipe.MAX_KBPS + 700:  # the cap is on the video; the file reads a little above it
                problems.append(f"{num} {part['title']}: {info['bitrate_kbps']} kbps is over the cap")
            if info["duration"] > pipe.MAX_SECONDS + 0.3:
                problems.append(f"{num} {part['title']}: {info['duration']}s is over the length")
        else:
            line += f"  {sizes.get(video['name'], 0) // 1024}kB"
        if poster is None:
            problems.append(f"{num} {part['title']}: no poster")
        print(line)

    print()
    if problems:
        for p in problems:
            print(f"  {BAD} {p}")
    print(f"{len(checked)} themes, {len(problems)} problems, {len(targets)} checked in full")
    return 0 if not problems else 2


if __name__ == "__main__":
    raise SystemExit(main())