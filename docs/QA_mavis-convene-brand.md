# CONVENE — the brand, delivered

**Verdict: the product is CONVENE.** It replaces Convene (the working name that was in the
code before you chose one) and ANTIPHON (the name you rejected). The brand sheet is
running at **http://127.0.0.1:7396/mavis-convene-brand.html**, and the package is at
`artifacts/mavis-convene-brand/brand-package/`.

![Convene brand sheet](shots/convene-brand-page-top.png)

## Why the name is the app's own mechanic

CONVENE is a plain English verb: to bring people together for a meeting. The app does
exactly that. You call a room; up to nine models answer the same question inside it,
each on its own; where they agree the consensus score fills; where they do not, the
dissent stays on the board instead of being averaged away. The room is convened, the
answers are taken, and a single record is left.

The name is not borrowed from another product's category the way "Collider" was — it is
the act itself, and it survives a browser tab, a pitch, and a user explaining to a
colleague what they are looking at.

**Considered and set aside:** ANTIPHON (rejected by you — it describes one voice
answering another, not the room), POLYPHONY (describes the models, not the product),
CHORUS (already a music product), MESH (generic infrastructure language), PLENUM
(unreadable, and a restaurant brand), CONCOURSE (a crowd at a station, and already a CI
product), COLLABORATE (the category word).

**Not done, deliberately: no trademark or registry screening was run.** That is a
commercial decision and it is yours to make. This sheet is the design position, not
legal advice.

## The mark

A ring is a convened room: closed, level, every seat the same size. Three strokes
arrive from the left — the voices. The outer two drop to 43% so the centre voice reads
strongest. One stroke leaves to the right at full strength — the single record that
comes out of the room.

![The mark with construction guides](shots/convene-brand-mark.png)

| value | meaning |
|---|---|
| ring radius | `r = 0.62 × (side × 0.30)` — 95.232 on a 512 side |
| stroke | `side × 0.02` — one weight for every stroke in the mark |
| entry reach | `2.05r` — how far a voice travels before the ring |
| voice spread | `0.62r` — vertical offset of the outer voices |
| convergence | `0.22` — the angle the outer voices take into the room |
| side alpha | `110 / 255` — the outer voices fade; the centre and the exit do not |

Nothing in it is decorative: the ring is the meeting, the three strokes are the models,
the one stroke out is what you take away.

## The wordmark, the palette, the type

CONVENE, uppercase, Instrument Sans 600, tracked to 0.18em, the mark in cyan to its
left. The wordmark uses the face you read data in on purpose — the display serif stays
editorial inside the app, the name stays technical.

Cyan `#38BDF8` is the only accent: entry, focus, active. Green `#30D158` and red
`#FF453A` belong to the consensus score and to nothing else. Glass carries no hue.
One deep band per view. The full palette and type scale, with every value bound to the
token that ships in the app, is in `brand-package/app-tokens/palette.json` and
`brand-package/app-tokens/typography.json`.

![The wordmark](shots/convene-brand-wordmark.png)

## Fix record

One line per defect, symptom → cause → change → the pair of images.

| # | Symptom | Cause | Change | Before / after |
|---|---|---|---|---|
| 1 | The 16px favicon rendered as a solid cyan bar across the middle of the tile | The full construction at 16px puts a 2px stroke on a 6px ring; the stroke is wider than the shape | A dedicated small-size reduction: ring plus the record leaving it, drawn supersampled and downscaled. The app now ships `favicon-16.png` and `favicon-32.png` and `web/index.html` links them by size | [before](shots/convene-favicon16-before.png) / [after](shots/convene-favicon16-after.png) — measured: before 1 fully solid row and 48 ink pixels in a blob; after 0 solid rows, 50 ink pixels around a circle |
| 2 | The wordmark's letters sat roughly 50px above the centre of the mark | The text was positioned from the font box rather than from the cap-height centre | Both lockups are now centred on the mark's optical centre | [before](shots/convene-brand-wordmark.png) / [after](shots/convene-brand-wordmark.png) — measured: white cap-height centre 213, mark centre 213 (within 6px) |
| 3 | The reverse lockup carried cyan pixels on a white ground | The mark colour defaulted to cyan regardless of ground | The reverse lockup prints the mark in ink | [before](shots/convene-brand-wordmark.png) / [after](shots/convene-brand-wordmark.png) — measured: 0 cyan pixels in the reverse render, cyan present and correct in the primary |
| 4 | The brand page on port 7396 still served the rejected ANTIPHON sheet | The server was started with `--directory` pointing at the old package | Server repointed to `artifacts/mavis-convene-brand`; the ANTIPHON package, its QA record and its shots were removed | [before](shots/antiphon-brand-page-top.png) / [after](shots/convene-brand-page-top.png) |
| 5 | The app still shipped a Convene-era title and package name | The rename had never been built | 43 files renamed (`convene_flutter` → `convene_flutter`, `Convene` → `Convene`), zero lowercase leftovers, `flutter pub get` clean | in-repo, see `lib/main.dart` and `pubspec.yaml` |

## What shipped where

- The sheet: `artifacts/mavis-convene-brand/mavis-convene-brand.html`, live at
  http://127.0.0.1:7396/mavis-convene-brand.html
- The package: `artifacts/mavis-convene-brand/brand-package/` — `logos/` (six SVGs and
  the PNG renders), `app-tokens/palette.json`, `app-tokens/typography.json`, `fonts/`,
  `README.md`
- In the app: `web/index.html`, `web/manifest.json`, `web/mobile.html`,
  `web/icons/Icon-*.png`, `web/favicon.png`, `web/favicon-16.png`, `web/favicon-32.png`,
  `lib/main.dart` (`ConveneApp`, `title: 'Convene'`), `lib/core/vision/vision_tokens.dart`
  (`accentCyan`, `accentGreen`, `accentRed`)

The favicon measurement, the lockup measurements and the page check are reproducible:
`artifacts/mavis-convene-brand/_work/qa_brand_sheet.py`,
`artifacts/mavis-convene-brand/_work/mavis_convene_favicon_beforeafter.py` and
`artifacts/mavis-convene-brand/_work/mavis_convene_brand_assets.py`.

## Honest limits

- No trademark clearance was performed.
- At 16px the mark is a reduction, not the full construction. Three voices cannot be
  told apart in sixteen pixels, so they are dropped rather than smeared.
- The Android and iOS icon sets are the same PNG geometry, but neither native project
  exists in this repository, so the platform packaging could not be checked here.
