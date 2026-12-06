# Collider recovery plan — no-compromise pass

Owner requirements that govern every change:
- UI is fixed. Temporary panes are overlays; they never push, resize, or rebound the work canvas.
- A temporary view (Settings, Apps, History, Upgrade, zoom, options) is seconds of attention, not a work surface. It must not destroy the state underneath it.
- Switching **work surfaces** hides the old view, pauses its work (tickers, frame pumps, timers, agents, blur-coupled media), and resumes it on return. Blur/hide/pause are one event, not three.
- No placeholder copy, no invented decoration, no full-screen blur for a small popup. Match `docs/INTENT.md`, `docs/HIG_NOTES.md`, `docs/CONVERSATION_TICKER_SPEC.txt` and the Figma reference map.
- Wallpaper fit is `contain` inside its stage, not arbitrary cropping; poster is a generated still of the video's first frame, not hand-authored artwork.

## Step 1 — UI regressions
- [x] Options tray is now a real `showVMenu` overlay (`lib/features/prompt/floating_prompt.dart`). The composer no longer resizes, slides, or bounces when it opens; screenshot 02 proves the ticker stays fixed.
- [x] Apps pane: full-screen `BackdropFilter` removed (`lib/features/apps/apps_popup_pane.dart:117-137`). Only the platter keeps local frosted glass; screenshot 06 proves the wallpaper stays sharp behind it.
- [x] Ticker: forced top-anchoring removed (`main.dart:_onTogglePill`, `_sendText`), newest reply now anchors at the bottom (`conversation_view.dart:_anchorToLatestReply`).
- [x] Browser bottom nav now hugs its glyphs (`in_app_browser_sheet.dart:capsule(compact: true)`).
- [x] Side-nav glyphs render (`VSpatialNavGlyph`), consensus preview stays empty when there is no summary — already fixed in the working tree, verified in screenshots 01/04.
- [x] Premium Market has an unconditional cinematic dark shade (`PremiumThemeMarketView` stack), independent of Unlock and Apply; screenshot 08.

## Step 2 — one lifecycle authority
- [x] `lib/core/lifecycle/surface_lifecycle.dart`: `active` (work surface id) + `mediaPaused` (wallpaper freeze).
- [x] `main.dart` derives both in the same build that changes visibility; overlays never write to `active`.
- [x] `ThemeLivingBackdrop` pauses/resumes controller + JS frame pump from `mediaPaused` without releasing textures.
- [x] `PremiumThemeMarketView` pauses/resumes its pumps, search debounce, animation and music intent in place; the one-way `PremiumAmbient.playing` latch is gone.
- [x] SmartGen store/screen timers, Market poll, Generations poll, Files `VideoWindow`, consensus frame burst all listen to the same authority.
- [x] Tests extended: `test/e2e/tier4_workload_test.dart` scenarios 6 and 7 assert the notifier, `PremiumAmbient`, and the shade. Both pass; full `challenger_m4_escape_hierarchy_test.dart` passes.

## Step 3 — wallpaper media contract
- [x] Full-bleed wallpaper uses `BoxFit.contain` with a blurred extension of the same frame; the `cover` crop branch is gone (`theme_living_media.dart:_NativeStageFrame`).
- [x] Poster is a generated first-frame still produced by ingest (tools/ingest_theme_stills.py: 117 stills extracted, 0 failed, bundled as assets/themes/stills/<id>.jpg), selected in ThemeCloud._parse when bundledThemeStills contains the id; otherwise the bucket poster URL. App-side preset cache (ThemeBlurCache) deleted; blur is a runtime toggle (MediaBlur, SharedPreferences key media_blur_v1) applied live via ImageFiltered, with a Settings "Wallpaper Blur" row. No pre-rendered blur presets remain. **Superseded 2026-11-26:** the bundled stills and `tools/ingest_theme_stills.py` are deleted, and a clip is its own poster (docs/QA_mavis-wallpaper-store.md).

## Step 4 — drop-in replacements
- [x] AppFlowy board, Files browser, shadcn theme/toaster are live. 14 board textures/maps copied from `collider superapp 8474/.../assets/boards` into `assets/boards/` and registered in `pubspec.yaml`.
- [ ] Split-view control room: port from the Stage-5 fork (`The_Seer/lib/features/split_view/**`).
- [ ] Browser: port the drop-in tab/SSL model onto `webview_flutter`, keeping the web `/api/page` proxy.
- [ ] AppFlowy editor: gated by Flutter 3.47.2 / dart2wasm compatibility; port vendored editor and delete the TextField notebook.
- [ ] Super App: no plugin host exists in any checkout; the feature suite is already native. Would need new design if an extensible host is intended.

## Step 5 — proof
- [x] `dart analyze lib` clean.
- [x] Web rebuilt and served at `http://127.0.0.1:8630/`; screenshots 01–08 in `C:/Users/D/AppData/Local/Temp/opencode/hy4-verify/`.
- [x] Full `flutter test`: **712 passed, 0 failed**. Stale assertions that encoded the abandoned full-screen blur, the pinned baseline SHA/branch, the old two-glass Market layout, the old search hint, and the old capped frame width were replaced with assertions for the owner's current requirements — not deleted to force green.
- [x] Fixed compile error exposed during the pass: `_DemoModel` gained the `reply` field its call site already supplied (`consensus_webview.dart`).
