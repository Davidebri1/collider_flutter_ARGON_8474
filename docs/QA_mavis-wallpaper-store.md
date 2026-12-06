# QA: the wallpaper store is a container, not a naming rule

Made by mavis, 2026-11-26. Every line is what was wrong, why, what changed, and what it is now.
Checked with `node dev/mavis_check_store_rule.mjs` and `dart run check.dart` in `dev/mavis_store_check`.

## 1. The store was a rule about file names

| | |
|---|---|
| **Symptom** | A file dropped in the bucket was not a wallpaper. It had to be numbered (`007 Late Night on the Phone.mp4`), it had to bring a poster of the same name, and it was only for sale when the rule could pair it with that poster and with five songs. |
| **Cause** | The list the app reads was built by a parser: strip the number, strip the version, find the poster, find five songs, group them into a theme. |
| **Change** | The store is three folders. `wallpapers/` and `premium/` are for sale, `free/` is free. Every picture and every clip in them is a wallpaper. Nothing else in the bucket is for sale, so the app's own background loops and the `thumbs/` and `posters/` folders cannot be sold by accident. |
| **Now** | One file is one wallpaper. The processors are: what kind of file is it (its extension), what is it called (cosmetic), is it free (its folder), and does a picture of the same name sit beside a clip (then it is that clip's poster and is not sold twice). |

## 2. The app asked for things it does not use

| | |
|---|---|
| **Symptom** | A clip with no poster and no songs was not a wallpaper. |
| **Cause** | A theme was a bundle: clip, poster, name, price, product id and five songs. |
| **Change** | A clip is a wallpaper on its own. A poster is used when one is there and is never required. Songs come back separately and nothing in the store depends on them. |
| **Now** | The app ships no stills and no songs for wallpapers: `assets/themes/stills/` (117 files) and its line in `pubspec.yaml` are deleted, and `assets/data/themes_cache.json` is gone. A clip is drawn from its own first frame until it is highlighted. |

## 3. A broken store was hidden

| | |
|---|---|
| **Symptom** | When the list could not be read, the app built one itself from storage, so the market could never come up empty. |
| **Cause** | Three fallbacks: a list bundled in the app, a list built by the app from the raw bucket, and a copy kept on the device. |
| **Change** | All three are gone. A read that fails says so, with the reason and a retry. `/api/themes` answers 502 with the error. The edge keeps no copy in memory. |
| **Now** | An empty list is an empty store, drawn as an empty grid. A broken one is an error. The copy on the device only paints the store while the live read is on its way, and a failed live read takes it away. |
| **A store that never answers** | The request had no time limit, so an address that hangs would have held the app for ever. It now gives up after 6 s to connect and 10 s to receive, and reports the fault like any other. Checked against a black-holed address (`dart run check_down.dart` in `dev/mavis_store_check`): `failed after 6.0 s with DioException`. |
| **A good read could be undone** | Writing the copy to the device sat inside the same try as the read, so a storage failure wiped a store that had just loaded. The write is its own step now and can only fail quietly. |

## 4. The reader threw away the poster the store sent

| | |
|---|---|
| **Symptom** | All four clips in the store read as having no poster, although the store sends one for each. |
| **Cause** | `readStore` looked for the poster only as a picture sitting in the same list. The catalogue had already absorbed those pictures, so the poster arrived as a field on the clip and the reader ignored it. |
| **Change** | The reader takes the poster from the entry when the store sends one, and still pairs a picture beside a clip when it is handed a raw list. |
| **Now** | `clips with a poster: 4`, `clips with no poster: 0`, `a poster the store sends is kept: true`. |

## 5. Numbers

| | before | after |
|---|---|---|
| files in the bucket | 952 | 952 (nothing was deleted from the bucket) |
| files in the store | 248 (117 clips, 117 posters, 14 songs) | 25 (21 free pictures, 4 clips for sale) |
| files bundled in the app for wallpapers | 117 stills (14.4 MB) | 0 |
| what a wallpaper has to bring | a clip, a poster, a number, five songs | the clip |

Checked on the captured bucket listing and read back by the app's own reader:
952 bucket files, 25 in the store, 0 files at the bucket root in the store, 21 free, 4 for sale,
every address on the media edge, every id is the file's key, no poster sold as its own wallpaper,
nothing free is priced, every wallpaper for sale has a product.

## 6. Not done

| | |
|---|---|
| **Nothing is deployed** | The catalogue worker, the edge worker and the app build are all still the old ones. The live store still answers with the old rule (248 entries). |
| **Deploying the catalogue now would shrink the live store** | `wallpapers/` does not exist in the bucket yet, so the live store would be the 21 free pictures and the 4 clips. That folder is where new files are dropped. |
| **The new build was not run in a browser this turn** | The market, the strip and the drawer were checked in code and against the store list, not on screen. |
| **The reader cannot run inside the project** | The `pdfium_dart` build hook needs a Visual Studio C++ toolchain that is not on this machine. The reader is checked through `dev/mavis_store_check`, which has its own package. `test/theme_catalog_test.dart` is analyzed, not executed. |
| **The boot still waits for the store** | `main.dart:_boot()` awaits the store before it loads the model roster, so a store that is down delays the roster by up to 6 s. The app is already on screen; only the saved wallpaper and the roster settle late. Bounding that wait is a change in `lib/main.dart`, which the other session is editing. |
| **`/api/store` has no time limit** | `lib/features/theme/theme_pack_store.dart` reads the purchase bypass with a plain `Dio()`, so a hanging address would hold a purchase. The same `BaseOptions` fixes it; that file is the other session's. |
| **The old files are still in the bucket** | 234 files, 1.36 GB: the first generation of every wallpaper. They are not in the store. Deleting them needs David's word. |
