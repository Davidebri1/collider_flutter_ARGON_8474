# The market posters were 720p. Here is the proof and the repair.

mavis - 2026-12-10 - the theme market on `collider-themes` (R2). **Nothing was pushed; the repair is staged and ready.**

## 1. What was wrong

Every premium theme in the market is a **video** plus a **poster**. The videos are full resolution.
The posters were not.

| Object | Published | Should be |
|---|---|---|
| `tier-2/videos/alpenglow-mirror.mp4` | 2560x1440 @ 59.94 fps, 10.9 Mbps | ok |
| `tier-2/images/alpenglow-mirror.jpg` | **1280x720**, 86 KB | 2560x1440 |

All **14** market images were 1280x720, while their object metadata advertised `4K` or `1440p`
and the catalogue entry inherited the video's resolution tag. The catalogue said 4K; the file was 720p.

## 2. Where the 720p came from - the chain, step by step

**1. The download step chose 720p on purpose.**
`Documents\collider aggregated projects eval\mavis-flow-cdp\loopbatch.mjs` and `loopbatch2.mjs`
drive Google Flow through the browser. After clicking **Download** they click this:

    const CLICK720 = '(() => { for (const e of document.querySelectorAll("button, [role=menuitem], li, div")) {
      const t=(e.innerText||"").replace(/\s+/g," ").trim();
      if (/^720p/.test(t) && /Original size/i.test(t)) { ... e.click(); ... } } })()';

The menu offers **"720p"** and **"Original size"**. The script picks the 720p one, every time.
`expr-pick720.js` and `pick720.mjs` are the same rule on its own.
The 720p frames it produced are still on disk in `mavis-flow-library\work\posters\*.jpg` -
12 posters, every one of them **1280x720**.

**2. The published posters are frames of the published videos, forced to 1280x720.**
For each theme the poster matches **one** frame of its own video, at **t = 1.0 s**, measured by PSNR
against the published JPEG: **39.6 - 46.7 dB**, while every other frame tested sat at 32-39 dB.
A random frame does not do that.

| Poster vs. frame of its own video | PSNR |
|---|---|
| frame at t = 1.0 s | **43.6 dB** (alpenglow); 46.7 / 46.7 / 46.1 / 41.9 / 40.6 / 40.4 / 46.6 / 44.6 / 44.1 / 45.9 / 42.1 / 39.6 / 44.9 dB for the rest |
| sweep over t = 0 / 0.05 / 0.17 / 0.25 / 0.5 / 0.75 / 1.0 / 2.0 s | 36.8 / 37.0 / 37.3 / 38.0 / 38.1 / 37.0 / **43.6** / 37.9 dB |

The poster is the right picture - it is just a **720p copy** of a 2K or 4K frame.

**3. Nothing downstream transcoded it.** The bytes in R2 are byte-identical to what the edge serves
(`collider-media.ebridavid.workers.dev` returns the stored object, `Content-Length 87887`,
`Cache-Control: immutable`), and fetching straight from the R2 public base gives the same
1280x720 file. The damage is **in storage**, not on the way out.

**4. The metadata hid it.** Each object carries `tags`, and the image inherited its **video's**
resolution tag. So the catalogue advertised "4K" for a 720p JPEG.

**5. The bucket proves the timeline.** The 12-05 snapshot (`dev/bucket_listing_now.json`) holds
**17 objects and no posters at all** - three images (the originals, 1.24 / 1.40 / 0.64 MB) and
fourteen videos. The fourteen 1280x720 posters were added afterwards, with the tags.

## 3. The repair

Each poster was rebuilt from **the same frame of the same video**, at **the video's own resolution**,
with no downscale at all:

    ffmpeg -ss 1.0 -i <video> -frames:v 1 -vf scale=W:H:flags=lanczos -pix_fmt yuvj444p -q:v 2

| Theme | Published poster | Restored poster | Bytes | Pixels | Frame match |
|---|---|---|---|---|---|
| alpenglow-mirror | 1280x720 | 86 KB | **2560x1440** | 466 KB | 921600x -> 3686400x | 43.6 dB |
| cat-on-the-windowsill | 1280x720 | 86 KB | **3840x2160** | 663 KB | 921600x -> 8294400x | 46.7 dB |
| drifting-through-the-pine-valley | 1280x720 | 58 KB | **3840x2160** | 439 KB | 921600x -> 8294400x | 46.7 dB |
| flaring-in-blue-flame | 1280x720 | 64 KB | **3840x2160** | 432 KB | 921600x -> 8294400x | 46.1 dB |
| gokus-ultra-instinct | 1280x720 | 131 KB | **3840x2160** | 901 KB | 921600x -> 8294400x | 41.9 dB |
| moonrise-over-the-milky-way | 1280x720 | 141 KB | **3840x2160** | 1046 KB | 921600x -> 8294400x | 40.6 dB |
| neon-megalopolis-dusk | 1280x720 | 136 KB | **3840x2160** | 1135 KB | 921600x -> 8294400x | 40.4 dB |
| nightfall-in-the-gorge | 1280x720 | 54 KB | **3840x2160** | 436 KB | 921600x -> 8294400x | 46.6 dB |
| one-lit-window | 1280x720 | 56 KB | **3840x2160** | 384 KB | 921600x -> 8294400x | 45.9 dB |
| striding-down-the-red-alley | 1280x720 | 75 KB | **2560x1440** | 383 KB | 921600x -> 3686400x | 44.6 dB |
| sunbeams-through-the-pines | 1280x720 | 83 KB | **3840x2160** | 615 KB | 921600x -> 8294400x | 44.1 dB |
| waiting-for-the-comet | 1280x720 | 109 KB | **2560x1440** | 554 KB | 921600x -> 3686400x | 42.1 dB |
| walking-through-the-bamboo | 1280x720 | 197 KB | **3840x2160** | 1510 KB | 921600x -> 8294400x | 39.6 dB |
| windows-on-a-winter-night | 1280x720 | 69 KB | **3840x2160** | 559 KB | 921600x -> 8294400x | 44.9 dB |

**Totals:** the market's 14 posters go from **1.31 MB** to **9.30 MB**, and every one of them now has
a short side of 1440 or more (the 2 October rule: 2K minimum, short side >= 1440, never 720p or
1080p). No video was touched - the videos were never damaged. Every restored file's pixel size is
byte-for-byte the pixel size of the video it belongs to (verified: 14/14).

## 4. The originals that were never lost

The three image-only themes still hold their **original high-resolution** files in the bucket. They
are not in the live catalogue because the catalogue pairs a picture with a clip of the same name and
these three have no clip:

| Object | Size | Short side | At the floor? |
|---|---|---|---|
| tier-2/images/cathedral-of-moss.jpg | 1440x2560 | 1440 | yes |
| tier-2/images/menorca-cove.jpg | 1440x2560 | 1440 | yes |
| tier-3/images/milford-sound-in-rain.jpg | 1440x2560 | 1440 | yes |

Their catalogue entries (`catalog.json` in the bucket) still point at them and carry `"video": ""` -
they are the market's picture wallpapers, and all three are already 1440x2560.

## 5. The durable fix, and why it cannot happen again by accident

`dev/mavis_publish_market_posters.ps1` is the corrected publisher.

- It refuses to publish any poster whose short side is below **1440** (`BLOCKED_BELOW_FLOOR`).
- It writes the **poster's own** measured resolution into the object metadata. The tag is never
  copied from the video again, so the catalogue can no longer advertise 4K for a 720p file.
- It **dry-runs by default**. `-Publish` is the only thing that uploads.

    # the plan, nothing is uploaded
    .\dev\mavis_publish_market_posters.ps1
    # the upload, once he says yes
    .\dev\mavis_publish_market_posters.ps1 -Publish

`dev/mavis_restore_market_posters.py` is the builder: it finds the frame each published poster came
from, rebuilds it at the video's own resolution, and writes `restore-report.json` with every
measurement (published pixels, restored pixels, bytes, matched frame, PSNR).

## 6. One thing found on the way, reported not fixed

The four **bundled** app wallpapers in `assets\themes\premium\` are 540x960 at 24 fps, 127-139 KB
each, with matching 540x960 posters. They are the app's built-in placeholder gradients, not market
assets, and they have no high-resolution source on disk - so nothing was changed there. The market's
free wallpapers are 1284x2778 and 1024x1024, phone-sized by design.

The market's own **video** path already had the floor (`prep_videos.py`, `FLOOR = 1440`, upscale to
2560 with lanczos, CRF 18). **The image path had no floor at all** - that is the gap this repair closes.
