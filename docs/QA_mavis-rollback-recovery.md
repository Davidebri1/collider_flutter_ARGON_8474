# QA — Mavis: rollback recovery, analyzer backlog, split control room

Date: 2026-11-30. Repo: `C:\Users\D\Documents\collider_flutter_ARGON_8474`.

## What happened

At 03:47 today the session restored the tracked files of this repo to the `session-8492-hydrogen-high`
baseline. Every edit made to a tracked file before that moment was discarded; files that were new
(untracked) survived. That took out the Quorum to CONVENE rename in `lib/`, `test/`, `pubspec.yaml`,
`web/` and the tools, the split-view wiring in `lib/main.dart`, the geometry fixes in
`lib/features/drawers/history_pane.dart` and `wallpaper_drawer.dart`, the surface and timer patches, and
the `artifacts/**` exclude in `analysis_options.yaml`.

## Restored in this round

| Symptom | Cause | Change | Evidence |
|---|---|---|---|
| `pubspec.yaml` still named the package `quorum_flutter`; 19 test files imported `package:quorum_flutter/...` and could not resolve | the rename was rolled back | re-ran `artifacts/mavis-collider-dropins/_work/mavis_rename_convene_8474.py` (43 files, 0 lowercase leftovers) | `dart analyze` resolved every import |
| `lib/main.dart` imported `package:multi_split_view` and rendered the old paired-pane `MultiSplitView` | the split wiring was rolled back | `artifacts/mavis-collider-dropins/_work/mavis_restore_split_8474.py` swapped the import, added `_exitingSplit`, `_closeSplitView()` and `_openSplitFullSurface()`, and replaced the pane block with `SyncedSplitControlRoom` inside `OverlayReveal` | `docs/shots/mavis-convene-split.png` shows the control room with both panes and their tab strips |
| `pubspec.yaml` had none of the drop-in packages, so `media_kit`, `gpt_markdown`, `pdfrx`, `wolt_modal_sheet`, `just_audio`, `just_audio_background` and `appflowy_editor` were reported as not-a-dependency | the dependency block was rolled back | added all nine from the versions in the local pub cache, removed `multi_split_view` | `flutter pub get --offline` resolved 66 dependencies, exit 0 |
| `lib/core/vision/vision_tokens.dart` had no `VType.geist`, so the ticker and the model ribbon failed to compile | the token file was rolled back | restored `VType.geist` against the bundled Geist family and registered the four Geist faces in `pubspec.yaml` | `dart analyze lib` clean |
| `ThemeCloud.parseCatalog` did not exist; the theme catalog test failed to compile and the market could not pair the bucket's own listing | the parser was rolled back | restored `parseCatalog` on top of `lib/core/media/theme_catalog.dart` and pointed the app's reader at it | analyzer clean; the catalog test now compiles |
| the whole-repo analyzer reported 561 issues, 504 of them inside `artifacts/` scratch clones and 57 in `test/` | scratch reference copies were inside the package and two test files still pointed at the removed `multi_split_view` package | excluded `artifacts/**` in `analysis_options.yaml`, retargeted both test files onto `SyncedSplitControlRoom`, then `dart fix --apply` for the rest | `dart analyze` over the repo root now reports **0** |

## Measured

- `dart analyze` over the repo root: **0 issues** (was 561).
- `flutter analyze` target: `lib/` clean, `test/` clean.
- `flutter build web --release`: succeeded.
- Playwright over the release build at `http://127.0.0.1:5317`: home, Apps overlay, Settings overlay and
  the split control room captured; **0 page errors**.
- Screenshots: `docs/shots/mavis-convene-home.png`, `mavis-convene-apps.png`, `mavis-convene-settings.png`,
  `mavis-convene-split.png`.

## Still open

**Typing into the Smart Gen notebook page does not yet reach the document.**

Measured facts:

1. The editor renders (`rich_text_editor_panel.dart` owns an `EditorScrollController` in `shrinkWrap: true`
   mode, so the package's visible range is valid and a tap resolves to a node).
2. The notebook page is **not** currently mounted through that panel: `lib/features/smartgen/widgets/counterpart_boards.dart`
   does not reference `RichTextEditorPanel` after the rollback, so the panel's semantics bridge
   (`Semantics.onSetText`) is not in the widget tree. The editor's semantics node comes back with an empty
   value, where the pre-rollback build exposed the page text.
3. With the editor's DOM field focused by hand, typed characters do land in the browser's field
   (`Integrate AppFlowyBoard, ...HELLO847`), which proves the browser side works; what is missing is the
   path that carries the browser's keystrokes back into the AppFlowy document.

Next step: put the notebook page back on `RichTextEditorPanel`, rebuild the profile bundle and re-run
`artifacts/mavis-appflowy-typing/qa_type_final6.py` against `http://127.0.0.1:9054`.

## Cannot be run here

`flutter test` does not run on this machine: `pdfium_dart` needs a Visual Studio C++ toolchain that is not
installed. Every test-file change above is analyzer-verified only.
