# Live wallpapers: the file spec and the swap

Made by mavis (2026-11-26). The rule one screen, the commands to run it.

> **Not part of the store, 2026-11-26.** The store is a container: any picture or clip dropped in
> `wallpapers/`, `premium/` or `free/` is a wallpaper as it is, and nothing here is needed to add
> one. This runbook stays for the files already published under these names.

## The screen the file has to fill

```
  device          804 x 1748 device px   (402 x 874 points, 19.5:9)
  video           1080 x 2340           one frame, no scaling up on the phone
  poster          810 x 1755            the same picture, half the weight
```

## The files, in the bucket

| file | what it is | name |
|---|---|---|
| video | the wallpaper itself | `NNN Title (vN).mp4` |
| poster | frame 0 of that video | `NNN Title (vN).jpg` |
| song | one of the five in the pack | `NNN Song.m4a` |

`NNN` is the theme's number and never changes. `Title` is the theme's name.
`vN` is the version, and **it changes every time the file is replaced**.

```
  062 Blue Cove.mp4          first version        (still served to devices that fetched it)
  062 Blue Cove (v2).mp4     second version       (what new devices get)
```

The media edge keeps every file for a year (`immutable`). A file replaced under the
same name would keep serving the old bytes to every phone that already had it.
A new name is the only way a device ever sees the new picture.

## What the file has to be

| rule | value |
|---|---|
| frame | 1080 x 2340 |
| picture | portrait; a wide clip keeps its own picture sharp in the middle, the rest is a blurred copy of itself |
| video codec | H.264 High, yuv420p |
| video streams | one (a second picture stream is dead weight) |
| audio | none |
| length | 6 s or less |
| rate | 3.8 Mbps cap on the video; the file reads under 4.5 Mbps on the wire |
| size | 3.2 MB or less for 6 s |
| poster | 810 x 1755 JPEG, frame 0 of that video, never a different picture |
| name | `NNN Title (vN).ext`, a new `vN` every time |

## Publishing one theme

```
  python tools/mavis_theme_pipeline.py --all
```

It reads the bucket, pairs the files, re-encodes each video to the spec above,
writes the poster from the new video's first frame, and uploads both under the
next version number. It never deletes anything and it never overwrites a file.

One theme at a time:

```
  python tools/mavis_theme_pipeline.py --only 062
  python tools/mavis_theme_pipeline.py --only 062 --dry-run
```

What it did is written to `dev/theme_pipeline_report.json`.

## Checking it

```
  python tools/mavis_check_theme_assets.py
```

It reads the live bucket and prints, per theme: the frame, the streams, the rate,
the length and the version the app will be given.

## The catalog the app reads

The bucket holds one file per object. The app needs one entry per theme:

```
  {
    "id":        "062",              // the number; the same in every file name
    "name":      "Blue Cove",
    "video":     "https://collider-media.ebridavid.workers.dev/062%20Blue%20Cove%20(v2).mp4",
    "poster":    "https://collider-media.ebridavid.workers.dev/062%20Blue%20Cove%20(v2).jpg",
    "tags":      ["nature"],
    "price":     "$4.99",
    "productId": "collider.theme.062",
    "tracks":    [{"number": 1, "title": "...", "url": "..."}]
  }
```

Two lists come out of the theme store:

```
  https://collider-themes.ebridavid.workers.dev/        the catalogue: the themes, one entry per theme
  https://collider-themes.ebridavid.workers.dev/raw    the bucket as it is: every file, every generation
```

The catalogue is built by the theme store's worker (`dev/cf_themes/src/index.js`):

- one entry per theme: the video, its poster, and the song with its number
- the newest generation of a theme's files only, so a replaced wallpaper is never offered twice
- the version out of the name: a name is a title, not a file name
- the description of a theme carried over to the file that replaced it, minus the resolution it used to have
- nothing but the themes: the background loops, their posters and the free wallpapers are assets, not things to unlock

The bucket as it is stays at `/raw` for the tooling that counts, compares and replaces files.

To publish a change to the worker:

```
  node C:\Users\D\AppData\Roaming\npm\node_modules\wrangler\bin\wrangler.js deploy --config dev/cf_themes/wrangler.toml
```

The pairing happens on the edge (`tools/cloudflare_worker.js`, `/api/themes`), so
every deployment reads the same list in the same shape. The app's own fallback
(`lib/core/media/theme_cloud.dart`) pairs the catalogue the same way, so the
market is never empty even if the edge is not there.

The files are served from the media edge, never from `r2.dev`: the bucket's own
address is slow and kept by no cache.

## A free wallpaper

A free wallpaper is a picture, not a clip: it has no version and no songs.

```
  file     free/<slug>.jpg      portrait, at least 1284 x 2778
  entry    lib/models/theme_def.dart, WallpaperCatalog.freeThemes

          WallpaperTheme(
            id: 'harbourlights',
            name: 'Harbour Lights',
            assetPath: 'https://collider-media.ebridavid.workers.dev/free/harbourlights.jpg',
          ),
```

The file name and the entry's id are the same word, so the two cannot drift apart.
The bucket holds twenty-one pictures in `free/`; nine of them are in the app's list.

## The songs

Five songs per theme. The pack is filled in this order:

```
  1. the song whose number is the theme's number
  2. the songs of the theme's own category
  3. the songs whose numbers are nearest
```

The category is the bucket's own tag when it has one (`nature`, `city`, `space`,
`cozy`, `abstract`, `fantasy`), and is read from the title when it does not.
