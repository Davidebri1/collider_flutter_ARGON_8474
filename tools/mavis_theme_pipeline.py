"""Publish the live wallpapers to the spec the phone can show without stretching them.

What was wrong: the bucket held landscape clips (69 of 117) in a portrait-only app, each with a second
video stream and an unused audio track at 8.5 Mbps. The app scaled a 1280x720 frame up into a 804x1748
stage, so every wallpaper was soft and letterboxed.

What this does, per theme:
  1. reads the bucket listing and pairs the files (NNN Title -> video, poster, songs)
  2. downloads the current video
  3. re-encodes it to the device spec: 1080x2340, H.264 High, yuv420p, one video stream, no audio,
     faststart, <=6 s, <=4 Mbps. A wide source keeps its own picture sharp in the middle and fills the
     rest with a blurred copy of itself; a tall source is cropped to fill.
  4. writes the poster: frame 0 of the new video, 810x1755 JPEG
  5. uploads both under a NEW name ("NNN Title (v2).mp4"): the media edge keeps files for a year, so the
     old name would keep serving the old bytes to every device that already fetched them
  6. writes what it did to dev/theme_pipeline_report.json

    python tools/mavis_theme_pipeline.py --all            # every theme, upload included
    python tools/mavis_theme_pipeline.py --only 002 --dry-run
"""

from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import time
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
WORK = ROOT / "dev" / "theme_work"
LISTING_URL = "https://collider-themes.ebridavid.workers.dev/raw"
MEDIA_EDGE = "https://collider-media.ebridavid.workers.dev/"
BUCKET = "collider-themes"

# The device: 804 x 1748 device pixels (402 x 874 points).
VIDEO_W, VIDEO_H = 1080, 2340
POSTER_W, POSTER_H = 810, 1755
MAX_SECONDS = 6.0
MAX_KBPS = 3800
CRF = 23
PRESET = "medium"

NUMBERED = re.compile(r"^(\d{3})\s+(.+)\.([A-Za-z0-9]+)$")
VERSIONED = re.compile(r"^(.*?)\s*\(v(\d+)\)$")
UA = {"User-Agent": "Mozilla/5.0 (compatible; Collider asset pipeline)"}


def log(msg: str) -> None:
    print(msg, flush=True)


def fetch_listing() -> list[dict]:
    req = urllib.request.Request(LISTING_URL, headers=UA)
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.loads(r.read().decode("utf-8"))


def pair(listing: list[dict]) -> dict[str, dict]:
    """One theme per number: the newest file of each kind wins."""
    parts: dict[str, dict] = {}
    for o in listing:
        name = o.get("name") or ""
        m = NUMBERED.match(name)
        if not m:
            continue
        num, raw, ext = m.group(1), m.group(2), m.group(3).lower()
        vm = VERSIONED.match(raw)
        title = vm.group(1) if vm else raw
        version = int(vm.group(2)) if vm else 1
        part = parts.setdefault(num, {"num": num, "title": title, "files": {}})
        prev = part["files"].get(ext)
        if not prev or version > prev["version"]:
            part["files"][ext] = {"version": version, "name": name, "title": title}
        if ext == "mp4" and version >= part["files"].get("mp4", {}).get("version", 0):
            part["title"] = title
    return parts


def media_url(name: str) -> str:
    return MEDIA_EDGE + urllib.parse.quote(name)


def download(url: str, dest: Path, expect: int = 0) -> None:
    """Fetch a file whole. A truncated file decodes into green blocks, so the size is checked."""
    got = 0
    for attempt in range(3):
        req = urllib.request.Request(url, headers=UA)
        with urllib.request.urlopen(req, timeout=180) as r, open(dest, "wb") as f:
            shutil.copyfileobj(r, f, length=1 << 20)
        got = dest.stat().st_size
        if not expect or got == expect:
            return
        time.sleep(1 + attempt)
    raise RuntimeError(f"download incomplete: {got} of {expect} bytes")


def probe(path: Path) -> dict:
    out = subprocess.run(["ffprobe", "-v", "quiet", "-print_format", "json", "-show_streams", "-show_format", str(path)],
                         capture_output=True, text=True, check=True).stdout
    data = json.loads(out)
    videos = []
    audio = []
    for s in data.get("streams", []):
        if s.get("codec_type") == "video":
            videos.append(s)
        elif s.get("codec_type") == "audio":
            audio.append(s)
    # A clip can carry a second picture stream (mjpeg) next to the real one: the H.264 stream is the one to keep.
    video = next((s for s in videos if s.get("codec_name") == "h264"), videos[0] if videos else None)
    v = video or {}
    fmt = data.get("format", {})
    size = int(fmt.get("size") or 0)
    duration = float(fmt.get("duration") or v.get("duration") or 0)
    bitrate = int(fmt.get("bit_rate") or 0)
    return {
        "width": int(v.get("width") or 0),
        "height": int(v.get("height") or 0),
        "codec": v.get("codec_name"),
        "profile": v.get("profile"),
        "pix_fmt": v.get("pix_fmt"),
        "fps": v.get("avg_frame_rate"),
        "video_streams": len(videos),
        "audio_streams": len(audio),
        "audio_codecs": sorted({a.get("codec_name") for a in audio}),
        "size": size,
        "duration": round(duration, 3),
        "bitrate_kbps": round(bitrate / 1000) if bitrate else 0,
        "stream_index": next((i for i, s in enumerate(data.get("streams", [])) if s is video), 0),
    }


def plan_filter(w: int, h: int) -> tuple[str, str]:
    """How the source fills the device frame.

    A source that is close to the frame is cropped to fill it. A source that is far from it (a wide clip in a
    tall frame) keeps its own picture whole in the middle and fills the rest with a blurred copy of itself,
    so nothing is stretched and nothing is invented.
    """
    if not w or not h:
        return f"scale={VIDEO_W}:{VIDEO_H}:force_original_aspect_ratio=increase,crop={VIDEO_W}:{VIDEO_H}", "crop"
    cover = max(VIDEO_W / w, VIDEO_H / h)
    if cover <= 2.0:
        return f"scale={VIDEO_W}:{VIDEO_H}:force_original_aspect_ratio=increase,crop={VIDEO_W}:{VIDEO_H}", "crop"
    if w >= h:
        main = f"scale={VIDEO_W}:-2"
    else:
        main = f"scale=-2:{VIDEO_H}"
    bg = f"scale={VIDEO_W}:{VIDEO_H}:force_original_aspect_ratio=increase,crop={VIDEO_W}:{VIDEO_H},gblur=sigma=40"
    return (f"split=2[bg][fg];[bg]{bg}[b];[fg]{main}[f];[b][f]overlay=(W-w)/2:(H-h)/2", "blur-fill")


def transcode(src: Path, dst: Path, info: dict) -> None:
    filt, _mode = plan_filter(info["width"], info["height"])
    cmd = [
        "ffmpeg", "-y", "-loglevel", "error",
        "-i", str(src),
        "-map", f"0:{info['stream_index']}",
        "-an",
        "-t", str(MAX_SECONDS),
        "-vf", filt + ",format=yuv420p",
        "-c:v", "libx264",
        "-profile:v", "high",
        "-level", "4.1",
        "-preset", PRESET,
        "-threads", "2",
        "-crf", str(CRF),
        "-maxrate", f"{MAX_KBPS}k",
        "-bufsize", f"{MAX_KBPS * 2}k",
        "-g", "48",
        "-pix_fmt", "yuv420p",
        "-movflags", "+faststart",
        str(dst),
    ]
    subprocess.run(cmd, check=True, capture_output=True, text=True, timeout=900)


def poster(video: Path, dst: Path) -> None:
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(video), "-frames:v", "1",
                    "-vf", f"scale={POSTER_W}:{POSTER_H}:force_original_aspect_ratio=increase,crop={POSTER_W}:{POSTER_H}",
                    "-q:v", "4", str(dst)], check=True, capture_output=True, text=True, timeout=300)


WRANGLER_JS = Path(r"C:\Users\D\AppData\Roaming\npm\node_modules\wrangler\bin\wrangler.js")


def upload(key: str, path: Path, content_type: str) -> None:
    # wrangler is a node script: run it with node so a key with spaces and brackets needs no shell quoting.
    cmd = ["node", str(WRANGLER_JS), "r2", "object", "put", f"{BUCKET}/{key}", "-f", str(path),
           "--content-type", content_type, "--remote"]
    out = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=900)
    if out.returncode:
        raise RuntimeError((out.stdout + out.stderr)[-600:])


def next_name(num: str, title: str, ext: str, files: dict) -> tuple[str, int]:
    """The name a new file gets: the next version of the same theme."""
    version = 1
    for ext_name in files:
        version = max(version, files[ext_name]["version"] + 1)
    return f"{num} {title} (v{version}).{ext}", version


def run_theme(num: str, part: dict, upload_it: bool, listing: list[dict]) -> dict:
    files = part["files"]
    if "mp4" not in files:
        return {"num": num, "skipped": "no video"}
    title = part["title"]
    WORK.mkdir(parents=True, exist_ok=True)
    src = WORK / f"{num}_source.mp4"
    dst = WORK / f"{num}_new.mp4"
    jpg = WORK / f"{num}_new.jpg"
    video_name, version = next_name(num, title, "mp4", files)
    poster_name, _ = next_name(num, title, "jpg", files)
    if poster_name.rsplit(".", 1)[0] != video_name.rsplit(".", 1)[0]:
        poster_name = video_name.rsplit(".", 1)[0] + ".jpg"
    before = {}
    try:
        expect = 0
        for o in listing:
            if o.get("name") == files["mp4"]["name"]:
                expect = int(o.get("size") or 0)
        download(media_url(files["mp4"]["name"]), src, expect)
        before = probe(src)
        if (before["width"] == VIDEO_W and before["height"] == VIDEO_H
                and before["video_streams"] == 1 and before["audio_streams"] == 0):
            return {"num": num, "title": title, "skipped": "already at the spec", "before": before,
                    "after": before, "video_name": files["mp4"]["name"],
                    "poster_name": files.get("jpg", {}).get("name", ""), "uploaded": False,
                    "video_bytes": before["size"], "poster_bytes": 0}
        transcode(src, dst, before)
        poster(dst, jpg)
        after = probe(dst)
        if upload_it:
            upload(video_name, dst, "video/mp4")
            upload(poster_name, jpg, "image/jpeg")
        return {"num": num, "title": title, "version": version, "before": before, "after": after,
                "video_name": video_name, "poster_name": poster_name,
                "uploaded": bool(upload_it),
                "video_bytes": dst.stat().st_size, "poster_bytes": jpg.stat().st_size}
    except Exception as exc:  # noqa: BLE001 - one bad theme must not stop the run
        detail = str(exc)
        stderr = getattr(exc, "stderr", "")
        if stderr:
            detail += " | " + stderr.strip()[-1200:]
        return {"num": num, "title": title, "error": detail[:3000], "before": before}
    finally:
        for p in (src, dst, jpg):
            if p.exists():
                p.unlink()


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--all", action="store_true", help="every theme in the bucket")
    ap.add_argument("--only", action="append", default=[], help="theme number (repeatable)")
    ap.add_argument("--dry-run", action="store_true", help="encode, do not upload")
    ap.add_argument("--jobs", type=int, default=1, help="one at a time: the encoder needs the memory")
    args = ap.parse_args()

    if not args.all and not args.only:
        ap.error("say --all or --only NNN")

    listing = fetch_listing()
    parts = pair(listing)
    wanted = sorted(args.only) if args.only else sorted(parts)
    log(f"themes in the bucket: {len(parts)}   working on: {len(wanted)}")
    results = []
    started = time.time()
    with ThreadPoolExecutor(max_workers=max(1, args.jobs)) as pool:
        futures = {pool.submit(run_theme, num, parts[num], not args.dry_run, listing): num for num in wanted}
        for fut, num in futures.items():
            res = fut.result()
            results.append(res)
            if res.get("skipped"):
                log(f"  = {num} {res.get('title', '')}: {res['skipped']}")
            elif res.get("error"):
                log(f"  ! {num} {res.get('title','')}: {res['error']}")
            else:
                b, a = res["before"], res["after"]
                log(f"  + {num} {res['title']}: {b['width']}x{b['height']} {b['bitrate_kbps']}kbps"
                    f" -> {a['width']}x{a['height']} {a['bitrate_kbps']}kbps"
                    f" {(b['size'] or 0)//1024}kB -> {res['video_bytes']//1024}kB")
    results.sort(key=lambda r: r["num"])
    report = ROOT / "dev" / "theme_pipeline_report.json"
    report.write_text(json.dumps(results, indent=1), encoding="utf-8")
    ok = sum(1 for r in results if not r.get("error"))
    log(f"done: {ok}/{len(results)} in {time.time() - started:.0f}s   report: {report}")
    return 0 if ok == len(results) else 2


if __name__ == "__main__":
    raise SystemExit(main())