# QA: the wallpaper media, the market and the catalog

Made by mavis, 2026-11-26. Every line is a defect that was found, the cause, the change, and what it looks like now.

> **Partly superseded, 2026-11-26.** The store is now a container (folders), not a pairing rule.
> Sections 1, 2, 4, 11 and 12 describe a design that was removed and are kept only as history;
> the current record is `docs/QA_mavis-wallpaper-store.md`. Sections 3, 8 and 9 record work that
> was done and is still true of the files in the bucket, but the store no longer requires it.
> Sections 5, 6, 7 and 10 still stand.

## 1. The premium market was empty on a Cloudflare deployment

| | |
|---|---|
| **Symptom** | The market showed "The wallpapers could not be loaded." and a "Try again" button. No theme, no song, no picture. |
| **Cause** | `/api/themes` on the edge returned the bucket\'s raw listing (703 entries, one per file: `{name, kind, url, size, tags}`). The app reads `j[\'video\']`, which a raw entry does not have, so it parsed to zero themes. The paired list the edge was supposed to fall back to (`assets/assets/data/themes_cache.json`) was not in the app at all. |
| **Change** | The edge pairs the listing itself (`tools/cloudflare_worker.js`): one entry per theme with its video, its poster, its five songs, its price and its product id, on the media edge\'s addresses. The app pairs the same listing in the same way when the edge gives it nothing (`lib/core/media/theme_cloud.dart`), so the market cannot be empty. The paired list the edge falls back to is now in the app (`assets/data/themes_cache.json`, 116 KB). |
| **Now** | 117 themes, every one with a poster and five songs. Checked by `dev/check_edge_worker.mjs` against the live bucket: all have video, all have poster, all have 5 tracks, ids numeric, on the media edge. |

## 2. The pairing lived on the PC, not on Cloudflare

| | |
|---|---|---|
| **Symptom** | The desktop server (`tools/collider_server.py`) and the edge disagreed about what a theme is, so the same bucket read differently in the two places. |
| **Cause** | The pairing lived in the Python server. The edge only forwarded the raw listing. |
| **Change** | The pairing moved to the edge. The Python server keeps its own copy of the same rule (both are version-aware), and the app has a third copy for when the edge is not there. All three were checked against the same live listing: 117 themes, the same ids, the same names, the same videos, the same five songs in the same order (117 of 117). |
| **Now** | `dev/diff_pairing.py` compares the edge\'s list with the server\'s own output: name diffs 0, video diffs 0, track-count diffs 0, themes with identical track titles 117 of 117. |

## 3. The live wallpapers were landscape clips in a portrait app

| | |
|---|---|---|
| **Symptom** | The wallpapers looked low-res and upscaled, and sat letterboxed in the middle of the screen. |
| **Cause** | 69 of the 117 clips were landscape (36 of them 1280x720) in an app whose screen is 804x1748. A 1280x720 frame cropped to 9:16 leaves a 405x720 slice, stretched about 2x. The clips also carried a second picture stream (mjpeg) and a sound track the app never plays, at up to 25 Mbps. |
| **Change** | Every clip is published to the device spec: 1080x2340, H.264 High, yuv420p, one picture stream, no sound, 6 s, under 4.5 Mbps on the wire, faststart. A wide clip keeps its own picture sharp in the middle and fills the rest with a blurred copy of itself; a tall clip is cropped to fill. `tools/mavis_theme_pipeline.py` does it and uploads under a new version name, because the media edge keeps a file for a year and the same name would keep serving the old bytes. |
| **Now** | See the table in section 8, and `python tools/mavis_check_theme_assets.py`. |

## 4. The posters could not be loaded

| | |
|---|---|---|
| **Symptom** | The wallpaper drawer\'s cards and the theme strip were blank. |
| **Cause** | Both drew with `Image.asset(...)` on a path that is a web address. A bundled asset cannot be a URL: the picture never loaded. The drawer\'s cards also held the picture with `BoxFit.contain`, so a landscape poster floated in an empty card. |
| **Change** | Both draw through `ThemePosterImage`, the one image that knows a picture can be a bundled asset or a file on the edge. The cards fill their frame. |
| **Now** | The gallery strip shows the wallpapers it could not show before (docs/shots/mavis-gallery-strip-phone.png). The wallpaper drawer has the same fix, but nothing opens that drawer yet (section 11). |

## 5. The poster in the app was never the video\'s picture

| | |
|---|---|---|
| **Symptom** | The first picture of a wallpaper did not match the video that played. |
| **Cause** | 14.4 MB of stills were bundled in the app, taken from the first frames of clips that had since been replaced, and on a Cloudflare deployment they were never used at all (the ids did not match the manifest). |
| **Change** | The poster is a file beside its video in the bucket: frame 0 of that very video, 810x1755 JPEG, written by the same pipeline that writes the video. Nothing is bundled; the app is 14.4 MB smaller and the poster can never be a different picture from the video. |
| **Now** | `pubspec.yaml` no longer ships `assets/themes/stills/`; the 117 files and the manifest are gone. |

## 6. Words where a picture should have been

| | |
|---|---|---|
| **Symptom** | "The wallpapers could not be loaded." with a "Try again" button; "No themes available"; "No matching themes found"; a sentence about the cosmos; a drawer titled "Premium Theme Market" above a list of only the free wallpapers. |
| **Cause** | Empty states written as sentences. |
| **Change** | A broken feed shows a broken picture and a retry arrow. An empty search shows a magnifier with a line through it. An empty catalogue shows the empty grid itself. The drawer\'s title is "Wallpapers" and it holds the free wallpapers and the live ones together. |
| **Now** | The market's failure state says nothing in words: a broken cloud and a retry arrow, with the words kept for anyone who needs them (screen readers). The drawer's sentences are gone too, though nothing opens that drawer yet (section 11). |

## 7. The build shipped without its edge

| | |
|---|---|---|
| **Symptom** | A fresh build produced a site with no `/api` at all. |
| **Cause** | `tools/cloudflare_worker.js` and `build/web/_headers` lived only in the last build folder; `flutter build web` empties it. |
| **Change** | `dev/build.py` copies the edge runtime and the headers with every build, and the headers are now a source file (`web/_headers`). |
| **Now** | `BUILD_EXIT 0` is followed by the worker and the headers being copied, on every build. |
## 8. Every live wallpaper, before and after

| | before | after |
|---|---|---|
| themes published | 117 | 117 (every one republished, none left out) |
| frame | 46 landscape, 71 portrait or square | 1080 x 2340, all of them |
| video streams | 3 carried a second picture stream | one, all of them |
| sound track | 18 carried one the app never plays | none |
| average rate | 8,023 kbps | 2,921 kbps |
| highest rate | 29,235 kbps | 4,395 kbps |
| length | up to 40 s | 6.0 s or less |
| total size | 1,360 MB | 235 MB (83% smaller) |
| poster | a separate still per theme, bundled in the app (14.4 MB) | frame 0 of its own video, beside it in the bucket (6.5 MB for all 117, 55 kB each) |

Checked on the live edge, every theme downloaded and read: **117 themes, 0 problems, 117 checked in full**
(`python tools/mavis_check_theme_assets.py --sample 200`).

Five themes were shot square and small (093, 114, 115, 116, 118: 512x512), and nineteen were shot at
720 wide: they meet the spec but they are still soft, because their source was. They need re-shooting at
1080x1920, not re-encoding. The other 93 are sharp.

## 9. Eleven of the thirty-six songs were silence with a name on it

| | |
|---|---|---|
| **Symptom** | A pack could list a track that plays nothing. |
| **Cause** | 11 of the 36 recordings in the bucket are silent: 4 to 5 kbps, 4 to 15 kB (a real recording in the same bucket is 165 to 1282 kB). They carried the names of songs ("Gold Dust", "Sunset Surf", "Steam and Shadow"), so the pack looked complete and the music bar played nothing. |
| **Change** | A recording under 20 kB is left out of the packs, in the edge, in the server and in the app\'s own pairing. A pack still gets five songs; it just never lists one that plays nothing. |
| **Now** | 25 of the 36 recordings carry sound. The 11 silent ones are still in the bucket, unused: they need real recordings, which is content, not code. |

## 10. Checked in the running app

The build was served the way Pages serves it (the same edge worker in front of the same files) and read with
a headless browser. No console errors.

| what | shot |
|---|---|
| the premium market, phone | docs/shots/mavis-premium-market-phone.png |
| the premium market, desktop | docs/shots/mavis-premium-market-desktop.png |
| the wallpaper gallery, phone (the strip: its posters load) | docs/shots/mavis-gallery-strip-phone.png |
| the wallpaper gallery, desktop | docs/shots/mavis-gallery-strip-desktop.png |

The market shows the 117 themes with their posters, their names, their songs and the price. The gallery strip
shows the wallpapers it could not show before: their pictures were loaded with `Image.asset` on a web address.

## 11. Every wallpaper was offered twice, and the background loops were offered at all

| | |
|---|---|
| **Symptom** | The live market showed 234 wallpapers: every theme twice, the second time with "(v2)" in its name. Behind them sat 135 of the app's own background loops, offered to the customer as wallpapers to unlock for $4.99. |
| **Cause** | The bucket holds two generations of every wallpaper (the original, and the one written to the device spec), and the list the app reads was the bucket as it was. The app pairs a video with its poster by name, so "(v2)" in a file name read as a second theme. It makes a theme of every video it is given, so the background loops became wallpapers. |
| **Change** | The list is now built by the theme store's own worker (`dev/cf_themes/src/index.js`): one entry per theme, the newest generation of its files only, the version out of the name (a name is a title, not a file name), the description of the theme carried over to the file that replaced it, and nothing but the themes and their songs. The bucket as it is stays at `/raw`, for the tooling that counts and replaces files. |
| **Now** | The live market is 117 themes with clean names (`002 Corner Store at Night`, not `Corner Store at Night (v2)`), one video and one poster each, and no background loop among them. The deployed Pages worker holds the list in memory for ten minutes, so a customer's first load can still be a few minutes old. |

## 12. What changed on the live site

| | before | after |
|---|---|---|
| entries in the list the app reads | 952 (every file in the bucket) | 248 (117 videos, 117 posters, 14 songs) |
| themes in the market | 252 (117 twice over, plus 135 background loops) | 117 |
| names | `Corner Store at Night (v2)` | `Corner Store at Night` |
| the wallpapers served | the original files (landscape, soft, with a sound track) | the spec files (1080x2340, one picture stream, no sound) |
| the description of a theme | on the original file only, lost when the file was replaced | carried to the file that replaced it |

## 13. Still open

| | |
|---|---|---|
| **The wallpaper drawer is never opened** | `lib/features/drawers/wallpaper_drawer.dart` is not imported anywhere in the app: the wallpapers are picked from the gallery strip and from the market. Its picture, its title and its empty states were fixed anyway, so it is right the day it is wired |
| **The WebAssembly build does not compile** | `appflowy_editor` (pinned to a git commit in the working tree) uses `dart:html`, which the Wasm target does not have. The JavaScript build compiles and is what was checked here (`python dev/build.py --js`). The Wasm build is the other session's dependency to settle |
| **Eleven recordings are silence** | They need real recordings (content, not code). They are left out of the packs meanwhile |
| **Five themes were shot square and small** | 093, 114, 115, 116, 118 came from 512x512 sources. They meet the spec but they are soft: they need re-shooting at 1080x1920 |
| **The live site still runs the previous build** | The catalogue fix reaches it because the app reads the list at runtime. The poster fix, the 14.4 MB of bundled stills that are gone and the wordless empty states need the new build, which also carries the other session's in-flight work (the editor and the split view) and drops the WebAssembly variant that does not compile |
| **The old files stay in the bucket** | The media edge keeps a file for a year, so a replaced file must have a new name. The first version of every wallpaper is still there, serving the devices that already fetched it |

