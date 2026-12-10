# Collider closeout - ARGON 8474

Branch `feat/auto-20261207-ced20dda` (worktree `.worktrees/feat-auto-20261207-ced20dda`), base commit `1324a0a`. Every change below is uncommitted in the worktree. Nothing was pushed, deployed, rotated or deleted.

## Suite numbers

Measured the same way in both trees: each test file run on its own, one at a time, with a 600 second watchdog. Before = a pristine extract of `1324a0a`; after = this worktree. The repo's own parallel `flutter test` deadlocks on the baseline too, which is why the runs are serial.

| | Files | Passed | Failed | Hung (watchdog) |
|---|---|---|---|---|
| Before (1324a0a) | 19 | 597 | 18 | 3 |
| After (this closeout) | 19 | 721 | 0 | 0 |

Every file that passed before still passes. No test was removed or skipped.

| Test file | Before | After | Result |
|---|---|---|---|
| `test/audit_m3_forensics_test.dart` | 15 passed | 15 passed | held |
| `test/challenge_m1_baseline_test.dart` | 4 passed, 1 failed | 5 passed | fixed |
| `test/challenger_m2_empirical_test.dart` | 16 passed | 16 passed | held |
| `test/challenger_m3_browser_files_test.dart` | 41 passed | 41 passed | held |
| `test/challenger_m3_motion_split_test.dart` | 11 passed, 3 failed | 14 passed | fixed |
| `test/challenger_m3_stress_harness_test.dart` | 13 passed | 13 passed | held |
| `test/challenger_m4_escape_hierarchy_test.dart` | 13 passed, 1 failed | 14 passed | fixed |
| `test/challenger_m4_optical_windowing_test.dart` | 56 passed | 56 passed | held |
| `test/challenger_m5_deployment_server_test.dart` | 5 passed, 10 failed | 15 passed | fixed |
| `test/challenger_m5_media_playback_test.dart` | 23 passed | 23 passed | held |
| `test/challenger_m6_interleaved_runner_test.dart` | 361 passed | 361 passed | held |
| `test/challenger_m6_state_isolation_test.dart` | 0 passed, 1 failed, HUNG | 8 passed | hang cleared |
| `test/e2e/tier1_feature_test.dart` | 0 passed, 1 failed, HUNG | 80 passed | hang cleared |
| `test/e2e/tier2_boundary_test.dart` | 0 passed, 1 failed, HUNG | 21 passed | hang cleared |
| `test/e2e/tier3_pairwise_test.dart` | 8 passed | 8 passed | held |
| `test/e2e/tier4_workload_test.dart` | 10 passed | 10 passed | held |
| `test/premium_theme_market_test.dart` | 9 passed | 9 passed | held |
| `test/smartgen_integration_test.dart` | 8 passed | 8 passed | held |
| `test/widget_test.dart` | 4 passed | 4 passed | held |

## What was fixed

### Thinking is a real mode, defaulting to high for every model

- **Symptom** - There was no reasoning control at all, so a model could not be told to think harder.
- **Cause** - The composer had no thinking affordance and the request carried no reasoning field.
- **Change** - New ThinkingSettings store (off/low/medium/high, per model, default high), a composer chip with a four-level menu, the reasoning field on every ask/reply/replyStream call, and server-side THINK_LEVELS with a budget that scales the token ceiling.
- **Files** - `lib/core/thinking/thinking_settings.dart`, `lib/features/prompt/floating_prompt.dart`, `lib/core/api/collider_api.dart`, `tools/collider_server.py`
- **Evidence** - [Composer](shots/mavis-thinking-composer.png), [Levels](shots/mavis-thinking-levels.png), [Shipped bundle](shots/mavis-closeout-web-home-405.png)

### Internet, Research and Deep Research each get their own modal

- **Symptom** - The three research modes returned the same undifferentiated answer surface.
- **Cause** - One widget rendered every mode, so the output told the user nothing about which mode produced it.
- **Change** - Three distinct outputs behind one dispatcher: Internet (teal, sources first), Research brief (blue, question / findings / sources) and Deep Research dossier (purple, metrics header, sections split at headings, sources as an appendix).
- **Files** - `lib/features/ticker/widgets/research_outputs.dart`, `lib/main.dart`
- **Evidence** - [Internet](shots/mavis-research-internet.png), [Brief](shots/mavis-research-brief.png), [Dossier](shots/mavis-research-dossier.png)

### The Upgrade path is real

- **Symptom** - The upgrade screen was a stub and the settings drawer flipped a tier flag by hand.
- **Cause** - Nothing purchased anything; the tier was a local boolean the drawer could set.
- **Change** - An entitlement store that performs a real in-app purchase, restores purchases, reads the server entitlement, and grants a tier only from a confirmed purchase. The drawer now opens the purchase surface.
- **Files** - `lib/features/upgrade/entitlement_store.dart`, `lib/features/upgrade/screens/upgrade_screen.dart`, `lib/features/drawers/settings_drawer.dart`
- **Evidence** - [Plans](shots/mavis-upgrade-plans.png)

### The three failing Smart Gen deadline tests

- **Symptom** - challenger_m3_motion_split_test.dart ran +11 -3 and the deadline alerts never arrived.
- **Cause** - The toast was scheduled on a post-frame callback that never ran, and there was no toaster in the tree to receive it.
- **Change** - The post-frame check is always scheduled, the toast is delivered before it is marked, a ShadToaster is used when one is present, and an in-surface failure notice with Retry is shown when it is not.
- **Files** - `lib/features/smartgen/screens/smartgen_screen.dart`
- **Evidence** - [Deadline alert](shots/mavis-deadline-alert.png)

### The split-view escape failure

- **Symptom** - challenger_m4_escape_hierarchy_test.dart ran +13 -1.
- **Cause** - The split view had no label for its workspace, so the hierarchy could not be asserted.
- **Change** - A derived workspace label, so the split view names the pair of surfaces it holds.
- **Files** - `lib/features/split_view/screens/synced_split_control_room.dart`

### Empty catch blocks now surface as recoverable failures

- **Symptom** - 22 catches swallowed the error and the surface looked fine while nothing worked.
- **Cause** - Each catch discarded its error, so a failure was invisible to the user.
- **Change** - A failure bus and a failure notice: every catch reports an error or warning, repeatable work carries a Retry, and a strip shows the failures on the resting canvas.
- **Files** - `lib/core/ui/failure_bus.dart`, `lib/core/ui/failure_notice.dart`, `lib/main.dart`

### Shared-element motion on surface hand-offs

- **Symptom** - A hand-off between surfaces had no motion, and a closed surface left a timer pending.
- **Cause** - The flight was a plain animation that never completed, so the test run hung for 63 cases.
- **Change** - A real spring flight between surfaces, a landing scale, and a dispose that completes the flight so a closed surface leaves nothing pending.
- **Files** - `lib/core/animation/shared_element.dart`, `lib/features/apps/apps_popup_pane.dart`
- **Evidence** - [In flight](shots/mavis-shared-element-flight.png)

### Also closed

- **Typography works offline** - Instrument Sans and Cormorant Garamond are bundled as static weights and every `GoogleFonts.*` call site was replaced, so the app no longer throws when the font CDN is unreachable.
- **Release packaging** - `python dev/build.py` now produces `build/web` with `_worker.js` and `_headers`, and `localhost_port` in `data/collider_config.json` was set to 8488. challenger_m5_deployment_server_test.dart went from +5 -10 to +15, all passing.
- **Phone layout** - the window header gives the title its full name and moves the search field to its own line; the four Smart Gen modes and the six behaviour toggles wrap instead of running off the edge, so every one of them is reachable at 405 px.
- **Skills stays absent** - `grep -i skills` over `lib/` returns nothing.

## Judged against the reference build

Scored with the reference build's own `scripts/hig_audit.py`, one pass over both trees, 34 rules. Result JSON: [hig_audit_mavis.json](hig_audit_mavis.json).

| Tree | Rubric score |
|---|---|
| OCT25_HIGHLIGHT_41923 (reference) | 53.3 |
| ARGON 8474 at 1324a0a (before) | 58.7 |
| ARGON 8474 this closeout (after) | 59.9 |

| Rule | w | Reference | Before | After | Change |
|---|---|---|---|---|---|
| HIG-02 Materials & Translucent Glass | 10 | 58 | 80 | 80 | 0 |
| HIG-03 Layout & Adaptive Boundaries | 10 | 10 | 20 | 20 | 0 |
| HIG-04 Spatial Layout & Depth Hierarchy | 10 | 52 | 100 | 100 | 0 |
| HIG-05 Typography & Dynamic Type | 8 | 100 | 100 | 100 | 0 |
| HIG-06 Color & Contrast Compliance | 10 | 100 | 100 | 100 | 0 |
| HIG-07 Navigation & Capsule Hierarchy | 10 | 100 | 100 | 100 | 0 |
| HIG-08 Modality & Dual Escape Laws | 10 | 90 | 90 | 90 | 0 |
| HIG-09 Search, Filters & Instant Feedback | 8 | 90 | 60 | 60 | 0 |
| HIG-10 Windows, Ornaments & Overlays | 10 | 63 | 63 | 63 | 0 |
| HIG-11 Menus, Drawers & Expanding Sheets | 10 | 43 | 65 | 65 | 0 |
| HIG-12 Cards & Collection Grids | 8 | 90 | 90 | 90 | 0 |
| HIG-13 Media Controls & Audio Capsules | 8 | 75 | 90 | 90 | 0 |
| HIG-14 Gestures, Physics & Spring Curves | 10 | 45 | 20 | 32 | +12 |
| HIG-15 Dictation, Voice Nodes & Keyboards | 8 | 85 | 85 | 85 | 0 |
| HIG-16 visionOS Spatial Computing | 10 | 25 | 35 | 35 | 0 |
| HIG-17 Live Activities & Audio Backgrounding | 8 | 15 | 20 | 20 | 0 |
| HIG-18 Flutter 3.47 Release Portal | 5 | 30 | 30 | 30 | 0 |
| HIG-19 Flutter Engineering Docs / Reactive State | 8 | 33 | 40 | 40 | 0 |
| HIG-20 Impeller Rendering Engine | 8 | 40 | 70 | 70 | 0 |
| HIG-21 Modular UI & Standalone Packages | 8 | 76 | 47 | 47 | 0 |
| HIG-22 iOS Platform Lifecycle & Native Plugins | 8 | 0 | 20 | 20 | 0 |
| HIG-23 Streaming Concurrency & Isolate Mgmt | 10 | 45 | 64 | 81 | +17 |
| HIG-24 Custom Shaders & Media Canvas | 8 | 85 | 85 | 85 | 0 |
| HIG-25 visionOS Liquid Glass Layer Separation | 10 | 30 | 40 | 40 | 0 |
| HIG-26 Baker Blur Tiers | 10 | 0 | 20 | 20 | 0 |
| HIG-27 Adaptive Dimming & Clear Glass | 8 | 31 | 31 | 31 | 0 |
| HIG-28 Progressive Immersion Boundaries | 8 | 0 | 0 | 0 | 0 |
| HIG-29 Environment Crafting & Audio Coexistence | 8 | 16 | 41 | 44 | +3 |
| HIG-30 Scroll Edge Effects (single fade) | 8 | 100 | 100 | 100 | 0 |
| HIG-31 Button States & Look-Glow Bloom | 8 | 40 | 40 | 40 | 0 |
| HIG-32 Pause-Menu Modality | 8 | 85 | 65 | 65 | 0 |
| HIG-33 Window Sizing & Edge-to-Edge | 10 | 45 | 42 | 45 | +3 |
| HIG-34 Spatial Target Spacing | 8 | 65 | 68 | 68 | 0 |

## Run the closeout build

The shipping web bundle of this worktree, served locally so it can be put next to the other builds in the browser:

```
cd C:\Users\D\Documents\collider_flutter_ARGON_8474\.worktrees\feat-auto-20261207-ced20dda
python dev/build.py            # analyzer gate, then build/web with _worker.js and _headers
node tool/mavis_serve_closeout.cjs 8011
```

Then open http://127.0.0.1:8011/ at a 405 px wide viewport. The server is local only and stops with the machine.

## Not fixed

- **Four rules still sit below the reference build**: HIG-21 Modular UI & Standalone Packages (47 against 76), HIG-32 Pause-Menu Modality (65 against 85), HIG-09 Search, Filters & Instant Feedback (60 against 90) and HIG-14 Gestures, Physics & Spring Curves (32 against 45). The rubric scans the source for patterns, so closing these means changing how the app is built. Out of scope.
- **HIG-28 (Progressive Immersion Boundaries) scores zero** in every tree, the reference included. The pattern the rule looks for does not exist yet in this app.
- **The glass and blur rules are above the reference, not below it**: HIG-25 scores 40 against the reference's 30 and HIG-26 scores 20 against 0, because the app now uses a translucent layer with a tiered blur rather than one flat sheet.
- **The package typeface is not bundled under a new name.** The shad package ships its own Geist variable font and resolves it as `packages/shadcn_ui/Geist` at runtime; the app's own surfaces were moved to the app typeface instead. The capture harness registers both by hand because a widget test does not resolve fonts from the asset manifest.
- **No new tests were written for the new surfaces.** The closeout was verified by capture and by the existing suite; the research modals, the entitlement store and the thinking store have no dedicated test file of their own.
