# QA — the black wallpaper and the theme market

Made by mavis (2026-12-06). Branch `closeout/wp4-wp5`, worktree
`C:\Users\D\Documents\collider_flutter_ARGON_8474\.worktrees\wp4-wp5`.

Two defects, one cause and one missing fallback:

- **WP4** — every screenshot showed a black wallpaper.
- **WP5** — the Theme Gallery and the Premium Theme Market were dead: no themes, no
  prices, no packs, no categories.

---

## 1. The black wallpaper: what actually caused it

The media worker was **not** the cause, and the plan that pointed at it was a red herring.

| Probe | Result |
|---|---|
| `GET https://collider-media.ebridavid.workers.dev/tier-2%2Fimages%2Fcathedral-of-moss.jpg` | **200 image/jpeg** — the media edge is alive |
| `GET https://collider-media.ebridavid.workers.dev/tier-2%2Fvideos%2Falpenglow-mirror.mp4` | **200 video/mp4** |
| `GET https://collider-themes.ebridavid.workers.dev/` (the catalogue the app reads) | **200 `[]`** — an empty list |
| `GET https://collider-themes.ebridavid.workers.dev/raw` (the same bucket, unfiltered) | **200**, 17 files — 3 pictures, 14 clips |
| `GET http://127.0.0.1:8488/api/themes` (the local server) | **200 `[]`** |
| `GET https://036609b3.collider-convene-8474.pages.dev/api/themes` (the deployed app) | **200 `[]`** |

The chain, end to end:

1. `PremiumThemeMarket.parseMarket('[]')` → **0 themes**.
2. `WallpaperCatalog.themes` was *only* the market's list → empty.
3. `WallpaperCatalog.defaultTheme` → `WallpaperTheme.none` → `assetPath: ''`.
4. `ThemePicture._provider` returns `null` for an empty path → the widget paints
   `ColoredBox(0xFF0B0D13)` → **the black screen**.

Two things had to be true for that to happen, and both were true:

- **The catalogue answered empty.** The deployed `collider-themes` worker is older than the
  repo's `dev/cf_themes/src/index.js`, which serves every file in the bucket. The repo source
  was never deployed.
- **The app had no wallpaper of its own.** `assets/themes/free/` held 21 real wallpapers and
  `assets/themes/premium/` held 4 live packs with 5 songs each — but `pubspec.yaml` never
  registered them and **no line of `lib/` referenced them**. So with the market empty there
  was nothing at all to draw, and the app's answer to "no market" was a black rectangle.

A black screen is never an acceptable fallback. That is the real defect, and it is fixed in
the app, not only in the worker.

---

## 2. Every change, one line each

| # | Symptom | Cause | Change | Before → After |
|---|---|---|---|---|
| 1 | Black wallpaper whenever the market is empty | The app had no wallpaper of its own | `lib/models/theme_def.dart`: the app ships 9 still wallpapers and 4 live packs, in the build, before the market answers | `mavis-wallpaper-BEFORE-1440.png` → `mavis-wallpaper-home-1440.png` |
| 2 | The wallpapers in the build were never shipped | `pubspec.yaml` did not register `assets/themes/` | `pubspec.yaml`: `assets/themes/free/`, `assets/themes/premium/`, `assets/themes/premium/tracks/` | the 21 pictures and 5 songs are now in the build |
| 3 | The catalogue could answer `[]` with files in the bucket | `buildListing()` could filter everything away | `dev/cf_themes/src/index.js`: if the filters empty the market while the bucket holds files, the bucket wins | catalogue serves the 17 files |
| 4 | The local server handed the app an empty market | it read only the filtered endpoint | `tools/collider_server.py`: fall back to the raw listing when the filtered one is empty | `/api/themes` → 17 entries |
| 5 | A bundled clip could never play on the web | the web build serves the assets under `assets/assets/…`; the code asked for `assets/…` | `lib/core/media/asset_urls.dart` + `themeMediaUrl` + `music_player`: one resolver for both, web and native | `assets/assets/themes/premium/low_tide.mp4` → **200**, playing |
| 6 | A clip that cannot be played painted a black tile | `ThemeClip` fell back to `ColoredBox(0xFF0B0D13)` | `lib/features/theme/theme_living_media.dart`: the clip falls back to its own picture, or to its own name on the field — never black | no black tiles |
| 7 | A failed clip threw out of the widget | `c.dispose()` inside `catchError` | same file: the player is let go of quietly; a failed clip is not a reason to fail the screen | no unhandled errors |
| 8 | The Premium Market had no prices, no packs and no songs | the market's files carry no price, and the app had no packs of its own | `lib/models/theme_def.dart`: 4 bundled packs, $3.99–$6.99, each with 5 of the bundled songs | 4 packs, priced, 5 tracks each |
| 9 | The market could not price a pack | `parseMarket` filled no `collection`, so a market theme had no category and no group | `lib/core/media/premium_theme_market.dart`: every file gets a collection and a tier | R44 passes |
| 10 | The market's songs were played from the wrong address | the music player always prefixed `assets/` | `lib/core/audio/music_player.dart`: one resolver, same as the clips | bundled songs play |
| 11 | The Premium Market filed its wallpapers under no categories | the editable categories were dropped in the 5 Dec rewrite | `lib/features/theme/premium_theme_market_view.dart`: the categories are back, editable, and remembered under `collider_premium_categories_v1` | `mavis-premium-categories-1440.png` |
| 12 | The market showed the free wallpapers as well as the packs | the carousel took the whole catalogue | same file: the market shows what is for sale | 4 packs on the shelf |
| 13 | The market could not say that it had failed | the empty state covered the built-in packs too | same file: the market says what happened, and still shows the wallpapers that ship with the app | honest failure |
| 14 | The cover card was a hole while the clip loaded | the clip played over nothing | same file: the clip plays over its own picture | never a hole |
| 15 | The app had no music to queue | the queue looked only at the market's files | `lib/main.dart`: the queue looks at the whole catalogue | the music widget has songs |
| 16 | A fresh build shipped a site with **no `/api` at all** | `flutter build web` empties `build/web`; the edge runtime was never copied back | `dev/build.py`: copies `tools/cloudflare_worker.js` → `build/web/_worker.js` and `web/_headers` → `build/web/_headers` on every build | "edge runtime copied into build/web: _worker.js, _headers" |
| 17 | The build left a caching service worker behind | the PWA flag was lost from the build flags | `dev/build.py`: `--pwa-strategy=none` | the service worker unregisters itself |
| 18 | The baseline test read a hardcoded path to another checkout | `const projectRoot = r'C:\Users\D\Documents\collider_flutter_ARGON_8474'` | `test/challenge_m1_baseline_test.dart`: the test reads the checkout it runs in | the CoverFlow invariant is now actually checked |
| 19 | The store mock spoke a shape the app stopped reading | the mock still answered with the old paired shape | `test/e2e/test_helpers.dart`: the mock answers with one file per wallpaper, as the store does | the market path is exercised for real |

Nothing here changes a behaviour that a currently-passing test asserts. The one assertion
that changed is #18, and it got *stronger*: it used to check a different checkout than the
one under test, so it could pass while the code it ran was missing the thing it checked.

---

## 3. Assertions that moved from fail to pass

| Assertion | Where | Now |
|---|---|---|
| R30 — Theme Gallery: browsing previews without altering the committed wallpaper | `test/e2e/tier1_feature_test.dart:409` | pass |
| R31 — Premium Theme Market: $2.99–$7.99, 5 bundled tracks, live preview | `test/e2e/tier1_feature_test.dart:421` | pass |
| R44 — dynamic metadata tag filtering in Theme Gallery & Market | `test/e2e/tier1_feature_test.dart:568` | pass |
| R63 — fully lit thumbnail previews with active live loops | `test/e2e/tier1_feature_test.dart:762` | pass |
| Boundary 6.2 — wallpaper track bundles exactly 5 ambient tracks per theme | `test/e2e/tier2_boundary_test.dart:417` | pass |
| Pair 6 — theme previewing maintains committed background unblurred | `test/e2e/tier3_pairwise_test.dart:170` | pass |
| 3D CoverFlow perspective, floor reflection and **editable categories** | `test/challenge_m1_baseline_test.dart:248` | pass |
| Convene Premium Theme Market & Theme Gallery Views (widget test) | `test/widget_test.dart:100` | pass |
| M5-2 Suite 1 — web release build output invariants 1.1 – 1.7 | `test/challenger_m5_deployment_server_test.dart` | pass |
| M5-2 Suite 2 — HTTP Range 206 streaming on `main.dart.js` | `test/challenger_m5_deployment_server_test.dart` | pass |
| every mirror of R30 / R44 / R63 / Boundary 6.2 / Pair 6 in the interleaved runner | `test/challenger_m6_interleaved_runner_test.dart` | pass |

Running those five files on this branch:

```text
flutter test test/e2e/tier1_feature_test.dart test/e2e/tier2_boundary_test.dart test/e2e/tier3_pairwise_test.dart test/widget_test.dart test/challenge_m1_baseline_test.dart
-> 00:17 +118: All tests passed!
```

---

## 4. Suite numbers

| | pass | fail |
|---|---|---|
| baseline (`closeout/base-8474`, main tree, 694/27 as recorded) | 694 | 27 |
| this branch, same environment | **717** | **4** |

The 4 that remain are **not** in this work's scope and were failing at the baseline:
3 x `challenger_m3_motion_split_test.dart` (deadline toasts, WP6) and
1 x `challenger_m4_escape_hierarchy_test.dart` (paired split view escape, WP7).

The same branch measured in a worktree with no `build/web` reads 687/34: the difference is
exactly the 8 deployment-server tests, which need the build output that was missing there.

---

## 5. Captures

All captured from the running app at `http://127.0.0.1:8488/`, Chrome, Flutter web release
build, no console errors or warnings (Chrome's two notices are its own DOM audits of
Flutter's hidden text input, not the app).

| File | What it shows |
|---|---|
| `docs/shots/mavis-wallpaper-BEFORE-1440.png` | **before** — the pre-fix build: a black wallpaper at 1440 |
| `docs/shots/mavis-wallpaper-home-1440.png` | **after** — the home at 1440 CSS px, the wallpaper drawn |
| `docs/shots/mavis-wallpaper-home-405.png` | the home at 405 CSS px, the wallpaper drawn |
| `docs/shots/mavis-theme-gallery-1440.png` | Theme Gallery at 1440: "Sanctuary Still", **Active** |
| `docs/shots/mavis-theme-gallery-405.png` | Theme Gallery at 405: "Sanctuary Still", **Active** |
| `docs/shots/mavis-theme-gallery-browsing-1440.png` | the gallery previewed on **Hyper Transit** — the button reads "Set Wallpaper", so the committed wallpaper is not the previewed one |
| `docs/shots/mavis-home-after-browsing-1440.png` | home after browsing |
| `docs/shots/mavis-premium-market-405.png` | Premium Market at 405: search, categories, 4 packs, $3.99, the track wheel |
| `docs/shots/mavis-premium-market-1440.png` | Premium Market at 1440 |
| `docs/shots/mavis-premium-categories-1440.png` | the category editor: add, remove, done |
| `docs/shots/mavis-premium-market-purchased-405.png` | "You're all set. Your purchase was successful." |
| `docs/shots/mavis-live-wallpaper-applied-405.png` | the purchased pack applied and playing |
| `docs/shots/mavis-surface-switch-pause-blur-1440.png` | a work surface takes over: the wallpaper is paused and blurred |
| `docs/shots/mavis-final-verified-1440.png` | the committed build, reloaded from scratch on the branch's own server: Sanctuary Still drawn, **no console errors or warnings** |
| `docs/shots/mavis-final-verified-405.png` | the same build at 405 CSS px on the detached branch server: wallpaper drawn, **no console errors or warnings** |

### Browsing the gallery does not change the committed wallpaper

The wallpaper region of the home screen was hashed before and after browsing the gallery:

```text
before browsing : 726ca909c221e4c336d6cf27cd007a04
after  browsing : 726ca909c221e4c336d6cf27cd007a04   (identical)
```

### The clip really plays, and it really pauses

Read out of the live page:

```text
home surface : <video src="assets/assets/themes/premium/low_tide.mp4" paused=false t=5.85 readyState=4 540x960 loop muted>
work surface : <video src="assets/assets/themes/premium/low_tide.mp4" paused=true  ...>
back on home : <video src="assets/assets/themes/premium/low_tide.mp4" paused=false t=1.77 ...>
```

The market's own clips were served from the media edge at their real sizes
(`alpenglow-mirror.mp4` 2560 wide, `drifting-through-the-pine-valley.mp4` 3840 wide) and are
held paused on every card but the focused one.

### One honest note about the artwork

`assets/themes/premium/low_tide.jpg` is a near-black picture (a night sea with a teal glow).
When **Low Tide** is the committed wallpaper the screen is dark **because that is the
artwork**, not because nothing is drawn. The default wallpaper, *Sanctuary Still*, is the
cathedral in every capture above. If a brighter default is wanted, that is a content
decision, not a bug.

---

## 6. Needs deployment or authorisation — nothing was deployed, pushed or rotated

1. **Deploy the `collider-themes` worker.** The repo's `dev/cf_themes/src/index.js` serves
   every file in the bucket; the deployed worker still answers `[]`.
   `node C:\Users\D\AppData\Roaming\npm\node_modules\wrangler\bin\wrangler.js deploy --config dev/cf_themes/wrangler.toml`
2. **Rebuild and redeploy the web app.** The built-in catalogue only reaches the deployed
   site with a new `build/web`. `python dev/build.py` then the Pages deploy.
3. **The live catalogue carries no price, product id or tags.** The market's own 17 files
   therefore read as free wallpapers. The packs that ship with the app are priced; if the
   market's own files are to be sold, `price`/`productId`/`tags` must be set on them in R2
   (the worker already reads them from the object's metadata).
4. **`tools/cloudflare_worker.js` is one of three credential-carrying files that are
   deliberately left uncommitted** (with `tools/collider_config.py` and
   `web/configurator.html`). It was not touched. It does *not* rewrite the bucket's
   `r2.dev` addresses onto the media edge the way `tools/collider_server.py` does — the app
   rewrites them itself in `marketEdge()`, so nothing breaks, but the edge serves the files
   from the slower origin. Changing it means editing a file that carries credentials.
5. **The purchase proof used the development bypass** (`bypass_purchase_paywall_for_testing`
   in the local, untracked `data/collider_config.json`). There is no store in local
   development; on a device the real store takes over.
