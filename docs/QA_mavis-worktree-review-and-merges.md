# QA - the worktree review and the merges into closeout/base-8474

Made by mavis (2026-12-09). Base checkout `C:\Users\D\Documents\collider_flutter_ARGON_8474`,
branch `closeout/base-8474`. Nothing was pushed, deployed or deleted.

The suite is run one test file at a time, with a 600 second watchdog per file.
The repo's own parallel `flutter test` deadlocks on the baseline too, which is
why the runs are serial. Every number below was measured in this session, not
copied from another run.

---

## 1. What each worktree is

| Worktree | Branch | Head at review start | State |
|---|---|---|---|
| `.worktrees/feat-auto-20261207-ced20dda` | `feat/auto-20261207-ced20dda` | `f32e8f5` | committed, clean |
| `.worktrees/feat-test-launcher` | `feat/test-launcher` | `1324a0a` | **uncommitted work in the working tree** |
| `.worktrees/wp4-wp5` | `closeout/wp4-wp5` | `1324a0a` | clean, and identical to base |
| `.worktrees/feat-device-tester` | `feat/device-tester` | `1827436` | committed, clean - reviewed, **not merged** |

### wp4-wp5 is already in the base

`closeout/wp4-wp5` and `closeout/base-8474` point at the same commit
(`1324a0a`) and their trees are the same object:

    git rev-parse closeout/base-8474^{tree}  ->  ca5c02f124ed25ef0a0a722ebfe45eaf0d2f7f64
    git rev-parse closeout/wp4-wp5^{tree}    ->  ca5c02f124ed25ef0a0a722ebfe45eaf0d2f7f64

Its work (WP4 the black wallpaper, WP5 the dead Theme Gallery and Premium Theme
Market) was committed into the base history on 2026-12-06. `git diff
closeout/base-8474 closeout/wp4-wp5` is empty, so there was nothing left to
merge. Its suite run is therefore the "before" suite and it agrees with it on
every file.

---

## 2. What each branch changes for a user

### feat/auto-20261207-ced20dda - the surfaces that were dead

| For the user | Before | After |
|---|---|---|
| Reasoning | no control at all | a Thinking chip in the composer, four levels (off/low/medium/high), **high by default for every model**, and the level rides every ask |
| Research | Internet, Research and Deep Research returned the same flat answer | three different modals: Internet (teal, sources first), Research brief (blue: question, findings, sources) and Deep Research dossier (purple: metrics header, sections at headings, sources as an appendix) |
| Upgrade | a stub screen and a tier flag the drawer flipped by hand | a real purchase, a real restore, and the tier granted only from a confirmed purchase |
| Failures | 22 catches swallowed the error and the screen looked fine | a failure bus and a notice strip on the resting canvas, with Retry on repeatable work |
| Smart Gen deadlines | the deadline alert never arrived | the alert arrives |
| Split view | the workspace had no label | the split view names the pair of surfaces it holds |
| Surface hand-off | no motion, and a closed surface left a timer pending (63 cases hung) | a real spring flight with a landing scale, and a dispose that completes the flight |
| Typeface | `GoogleFonts.*` threw when the font CDN was unreachable | Instrument Sans and Cormorant Garamond bundled as static weights, every CDN call site replaced |
| Packaging | the release had no edge runtime or headers | `dev/build.py` produces `build/web` with `_worker.js` and `_headers` |
| Phone layout | the header cramped the title and the search field; four Smart Gen modes and six toggles ran off the edge | the title gets its full name, the search field its own line, and every control is reachable at 405 px |

Its own record: `docs/QA_mavis-collider-closeout-2026-12-09.md` in that worktree.

### feat/test-launcher - one command to open the app on a screen

Committed here as `60d47f8` (the work was sitting uncommitted in the working
tree when the review started, so it was committed on its own branch first).

| For the user | Before | After |
|---|---|---|
| Running the app | `flutter run` by hand, then walking to the screen by hand | `tools\mavis_test_launcher.cmd run chrome --screen market` |
| Targets | no list, so a dead target looked like a broken app | `list` prints every target the machine can really run, marks the blocked ones and says why (no VS C++ toolchain, no Android SDK, no iOS on Windows) |
| Screens | 16 screens, all by hand | every screen opens directly, by name |
| Result | no proof of what rendered | the URL, the port, the screen, a screenshot and the console errors |
| Native builds | a native build cannot see a URL, so it needed a different path | `--dart-define=COLLIDER_SCREEN=<name>`, and `lib/main.dart` reads the same name through one helper (`_openSurfaceByName`) both paths share |

Its own record: `docs/mavis-test-launcher.md` in that worktree.

---

## 3. The merges

Both merges went into `closeout/base-8474` in the main checkout.

| Branch | Merge commit | Merge kind |
|---|---|---|
| `feat/auto-20261207-ced20dda` | `cf6492f` | `--no-ff` merge commit |
| `feat/test-launcher` | `70cb4c3` | `--no-ff` merge commit |
| `closeout/wp4-wp5` | none | already contained in the base |

**Conflicts: none.** `lib/main.dart` and `lib/features/theme/theme_living_media.dart`
are touched by both the auto branch and the launcher, and git merged both sides
of each cleanly. The merged result was checked to hold both changes:
`_openSurfaceByName` and `COLLIDER_SCREEN` from the launcher, and
`ThinkingSettings`, `ResearchOutputModal`, `FailureStrip`, `AppFonts` and
`_currentJobMode` from the auto branch, plus `FailureBus` and
`SchedulerPhase` in the living media file. No conflict marker exists anywhere
in `lib/` or `tools/`.

---

## 4. The suite, before and after

| | Files | Passed | Failed | Hung |
|---|---|---|---|---|
| Before (`1324a0a`) | 19 | 715 | 6 | 0 |
| After (the merges, `70cb4c3`) | 19 | 719 | 2 | 0 |

**No regression.** Every file that passed before still passes. Two files that
failed before now pass. Nothing that passed before fails now.

| Test file | Before | After | Verdict |
|---|---|---|---|
| `test/audit_m3_forensics_test.dart` | +15 -0 | +15 -0 | unchanged |
| `test/challenge_m1_baseline_test.dart` | +5 -0 | +5 -0 | unchanged |
| `test/challenger_m2_empirical_test.dart` | +16 -0 | +16 -0 | unchanged |
| `test/challenger_m3_browser_files_test.dart` | +41 -0 | +41 -0 | unchanged |
| `test/challenger_m3_motion_split_test.dart` | +11 **-3** | +14 -0 | **fixed, 3 more passing** |
| `test/challenger_m3_stress_harness_test.dart` | +13 -0 | +13 -0 | unchanged |
| `test/challenger_m4_escape_hierarchy_test.dart` | +13 **-1** | +14 -0 | **fixed, 1 more passing** |
| `test/challenger_m4_optical_windowing_test.dart` | +56 -0 | +56 -0 | unchanged |
| `test/challenger_m5_deployment_server_test.dart` | +13 **-2** | +13 **-2** | unchanged (see below) |
| `test/challenger_m5_media_playback_test.dart` | +23 -0 | +23 -0 | unchanged |
| `test/challenger_m6_interleaved_runner_test.dart` | +361 -0 | +361 -0 | unchanged |
| `test/challenger_m6_state_isolation_test.dart` | +8 -0 | +8 -0 | unchanged |
| `test/e2e/tier1_feature_test.dart` | +80 -0 | +80 -0 | unchanged |
| `test/e2e/tier2_boundary_test.dart` | +21 -0 | +21 -0 | unchanged |
| `test/e2e/tier3_pairwise_test.dart` | +8 -0 | +8 -0 | unchanged |
| `test/e2e/tier4_workload_test.dart` | +10 -0 | +10 -0 | unchanged |
| `test/premium_theme_market_test.dart` | +9 -0 | +9 -0 | unchanged |
| `test/smartgen_integration_test.dart` | +8 -0 | +8 -0 | unchanged |
| `test/widget_test.dart` | +4 -0 | +4 -0 | unchanged |

### The two failures that remain are a stale local build, not the code

Both are in `challenger_m5_deployment_server_test.dart`, in the group
"Web Release Build Output Invariants". That group reads the checkout's
**untracked** `build/web` folder and `data/collider_config.json`. It does not
read any merged source.

The main checkout's `build/web` is a **6 December** build, made by an older
Flutter, so its `flutter_bootstrap.js` is the old inline style rather than the
3.47 loader style the test expects. The auto branch's own worktree carries a
fresh **9 December** build in the same loader style, and the same test passes
there (+15 -0).

So: the merged source builds correctly - the branch's own run proves it - and
the main checkout's two failures are the same two, unchanged, that were there
before the merges. Re-running `python dev/build.py` in the main checkout would
clear them; that was not done here because this round was not authorised to
build or deploy.

### The suite on each worktree on its own

| Worktree | Files | Passed | Failed | Hung | Note |
|---|---|---|---|---|---|
| base `1324a0a` | 19 | 715 | 6 | 0 | the "before" run |
| `feat/auto-20261207-ced20dda` | 19 | **721** | **0** | **0** | every failure fixed |
| `feat/test-launcher` | 19 | 707 | 14 | 0 | see below |
| `wp4-wp5` | 19 | 717 | 4 | 0 | same tree as base; differs only in its local build |
| after the merges | 19 | **719** | **2** | **0** | the shipped result |

**The launcher branch on its own shows 14 failures**, because that branch is
base plus the launcher, without the auto branch's fixes: it still carries
base's 4 real failures (motion_split -3, escape_hierarchy -1) and its worktree
has no `build/web` at all, so the deployment group adds 10 more
"build output missing" failures. Once it is merged on top of the auto branch -
which is what `70cb4c3` does - those are gone. The merged tree is the
authoritative number: **719 passed, 2 failed, 0 hung**.

---

## 5. feat/device-tester - reviewed, not merged

`feat/device-tester` (`1827436`) was left unmerged because another task was
editing its slot list while this review ran, and the brief said to leave it
alone this round.

**What merging it would bring:**

| File | What it is |
|---|---|
| `tools/mavis_device_tester.mjs` (485 lines) | a Node server that serves any Flutter web build inside a phone-sized frame (405x874 by default, plus 360x800, 375x667, 390x844, 414x896, 430x932 and rotation), with a live console and runtime error rail fed over the DevTools protocol, a bar that jumps straight to any screen, and a Save-shot button |
| `tools/mavis_device_harness.html` (247 lines) | the phone frame that holds the app |
| `tools/mavis_device_slots.json` | the list of builds it offers as targets |
| `tools/mavis_device_tester.cmd` | the one-line entry point |
| `docs/mavis-device-tester.md` | the manual |

It adds **no product code** - nothing under `lib/` changes - so it cannot
break the app or move the suite numbers. It overlaps the launcher's purpose
(both are phone-sized test views) but is the more capable of the two: it tests
**any** Flutter build, not only this app, and it needs Node rather than only
Flutter. It writes its screenshots to F:, never C:, and it refuses to build
when F: has under 3 GB free. It binds to 127.0.0.1 only, opens no tunnel, and
reads or writes no credential file.

---

## 6. What was not done

- Nothing was pushed, deployed or deleted. No worktree and no branch was removed.
- No image or video was re-encoded, resized or reduced in quality.
- `python dev/build.py` was not run in the main checkout, so the two
  "build output" test failures stay until the next build (see section 4).
- The launcher was committed on `feat/test-launcher` first, because its work
  was sitting uncommitted in the working tree and could not be merged as it stood.
