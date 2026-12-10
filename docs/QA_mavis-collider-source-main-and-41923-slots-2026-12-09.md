# QA - collider-source main + every 41923 tree in the device tester

Date: 2026-12-09 (23:42 - 00:20 ET)
Tester: http://127.0.0.1:8123/  (phone view only, Pixel 8 405x874, deviceScaleFactor 2)
Tester worktree: C:\Users\D\Documents\collider_flutter_ARGON_8474\.worktrees\feat-device-tester  (branch feat/device-tester)

## 1. Decision: what "the latest collider-source main" is

**The tree being run is commit `969c975e8009a82e5921f036f3d5665b4c6d6f90`, checked out at
`C:\Users\D\Documents\.mavis-review\source-main`.**

Evidence:

| Fact | How it was established |
| --- | --- |
| Remote main tip is 969c975 | `git ls-remote origin refs/heads/main` against https://github.com/Davidebri1/collider-source.git, live this session -> `969c975e8009a82e5921f036f3d5665b4c6d6f90` |
| 969c975 is "Merge pull request #14 from Davidebri1/feat/ticker-isolation-and-truncation", 2026-12-01 22:13 -0500 | `git log -1` in the source-main worktree |
| source-main is a real worktree of that repo, detached at 969c975 | listed in `git worktree list` of collider-source-Mimo; `git rev-parse HEAD` = 969c975 |
| The build in that tree belongs to that tree | `build\web\account_config.js` MD5 identical to `web\account_config.js` in the same tree; build written 2026-12-03 12:41; only dirty file is the generated `.flutter-plugins-dependencies` |
| Every other local clone is an ancestor of 969c975, so none of them hold anything newer | `git merge-base --is-ancestor` exit 0 for a9b13a2 (v9_2_0), 9b76d0c (origin/main recorded in sol/DS), 9df22fd (DS integration branch), bdd0d4e (sol HEAD) |
| The stale folder is not main | `C:\Users\D\Documents\collider-source-main` has a .git file pointing at a missing nix-store worktree ("fatal: not a git repository"), no `build\web`, last touched 2026-10-07. Excluded. |

Assumptions, named:

1. "Main" means the default branch `main` of `Davidebri1/collider-source.git`. The 41923 trees are a
   different repository (`Davidebri1/collider_flutter_ARGON_8474.git`), so they are slots, not main.
2. `C:\Users\D\Documents\.mavis-review\source-main` is the intended checkout of that repo on this disk.
   It is a linked worktree of collider-source-Mimo, which is why it has no own .git dir.
3. The `build\web` already present in that worktree is the build of 969c975 (hash + timestamp check above).
   It was not rebuilt, so C: was not consumed.
4. "Latest" = latest committed main. Uncommitted work in other clones was assessed, not merged, because it is
   older than main (see below), not newer.

### What running main alone leaves out (and why that is the right call)

| Local uncommitted work | Date | Relation to 969c975 |
| --- | --- | --- |
| collider-source-Mimo: 8 untracked paths (browser_bus.dart, browser_commands.dart, module_rail.dart, smartgen/services/genie_ai_client.dart, assets/figma_ref, assets/fonts, docs, tools) | files dated 2026-10-09 to 2026-10-11 | Older than main. Main replaced this area with different names (lib/features/browser/browser_store.dart, nav/permanent_nav_bar.dart, nav/side_nav_rail.dart). Main's 2026-11-07 -> 2026-12-01 merges supersede it. |
| collider-source_v9_2_0: 4 modified screens (in_app_browser_sheet, files_screen, market_screen, smartgen_screen), .flutter-plugins-dependencies | files dated 2026-10-31 | Older than main. Main rewrote the same files on 2026-11-07 and 2026-12-01 (2066 insertions / 752 deletions between that tree and main). |
| collider-source_v9_2_0: 10 deleted files under artifacts/v918/screens/*.png | deletion | Not lost: main still carries artifacts/v918/screens/*.png (31 artifacts/v918 files in main). |
| collider-source-sol (bdd0d4e), collider-source-DS (integration/best-of-branches 9df22fd) | 2026-10-11 / 2026-10-15 | Strict ancestors of 969c975; nothing unique. |

Nothing on disk is newer than 969c975, so main alone leaves out no newer work.

## 2. What is running

Device tester restarted on the source-main tree (PID from `F:\mavis-device-tester\tester-8123.pid`,
launcher `tools\mavis_device_tester.mjs`). 11 apps, all answering HTTP 200:

| id | label | serves |
| --- | --- | --- |
| main | source-main | C:\Users\D\Documents\.mavis-review\source-main\build\web (commit 969c975) |
| s1 | mavis cloud | F:\mavis-flutter-temp\build-src\mavis\build\web |
| s2 | mavis 6420 | C:\Users\D\Documents\mavis-collider-6420\build\web |
| s3 | 6420 mangled | C:\Users\D\Documents\collider_flutter_ARGON_6420\build\web |
| s4 | glm533 | C:\Users\D\Documents\glm533flash-collider\build\web |
| s5 | 41923 HIGHLIGHT dirty (branch session-41924-argon-high + 47 uncommitted, build 11-22) | C:\Users\D\Documents\collider_flutter_OCT25_HIGHLIGHT_41923\build\web |
| s6 | 41923 HIGHLIGHT clean snapshot 2026-12-03 (commit b091be6) | C:\Users\D\Documents\.mavis-review\oct25-41923\build\web |
| s7 | claude 20261020 | C:\Users\D\Documents\collider_flutter_CLAUDE_20261020\build\web |
| s8 | crouton alpha | C:\Users\D\Documents\collider_crouton_alpha\build\web |
| s9 | unified 7423 | C:\Users\D\Documents\collider_unified_7423\build\web |
| s10 | 41923 flash41923 dirty (branch session-41924-argon-high + 37 uncommitted, fresh web build 12-09 on F:) | F:\mavis-device-tester\build-src\flash41923\build\web |

The nine pre-existing static builds were left untouched on 8001-8009 (8008 = collider-source main, 8005 = 41923 HIGHLIGHT).
A second tester on 8124 still serves source-main on its own.

## 3. The 41923 family - what actually exists on disk

There is **no folder whose name contains "original"** anywhere under C:\Users\D\Documents
(`Get-ChildItem -Recurse -Depth 3 -Filter *original*` and a `**\*[Oo]riginal*/` glob both return nothing
for a 41923 tree). The only hit in the whole tree is
`C:\Users\D\Documents\collider_flutter__COS_release_20260929\_media_originals`, which is a media-originals
folder inside an unrelated COS release project - not a 41923 tree and not a Collider checkout.

41923-family trees that do exist:

1. `C:\Users\D\Documents\collider_flutter_OCT25_HIGHLIGHT_41923` - branch session-41924-argon-high @ 191a2e0,
   47 uncommitted changes, had build\web (2026-11-22).
2. `C:\Users\D\Documents\.mavis-review\oct25-41923` - commit b091be6 (2026-12-03), the same working tree
   committed clean, had build\web.
3. `C:\Users\D\Documents\collider_source_builds\flash41923` - same branch @ 191a2e0, 37 uncommitted changes,
   **no build at all** before this session.

Trees 1 and 3 have identical source content (tree 3 = tree 1 minus the 10 untracked docs/ items), which the
builds confirm: their main.dart.js MD5 is identical (9FFFBA7E6D7842E08BA1F3478A1E1570). Tree 2's build is the
same bytes as tree 1's build. So the three slots are three snapshots of one working tree, not three apps.

## 4. Failures hit, and what was done

**flash41923 first web build produced a corrupt bundle.** The dart2js output was written with a few bytes
flipped: `main.dart.js:21360` read `Hz(a,b,(A.teturn new A.yq(c,a,b,null)}` instead of
`Hz(a,b,c){return new A.yq(c,a,b,null)}`. The browser refused to parse it:
`Uncaught SyntaxError: Unexpected token '(' @ main.dart.js:21360` and the slot rendered a blank page
(7.7 KB screenshot). `node --check` confirmed the syntax error (exit 1); the other three builds all exit 0.

Fixed by a clean rebuild on F: (`flutter build web --release`, build dir deleted first). The rebuilt file
parses (node --check exit 0) and its MD5 is byte-identical to the other 41923 build, which is the proof that the
first copy was corrupted in transit and the source is fine. Re-captured afterwards: no syntax error, the same
console profile as the other 41923 slots.

**Not a failure, but reported because it looks like one:** every build logs
`ThemeCloud: FormatException: SyntaxError: Unexpected token '<', "<!DOCTYPE "... is not valid JSON` and a
404 for `collider-media.ebridavid.workers.dev/060 Seaside Suite in in Lightning.mp4/.jpg`. Both are the app
talking to the deployed workers from a 127.0.0.1 origin, not local build breakage.
collider-source main additionally logs a CORS block on `https://collider.ebridavid.workers.dev/health` from
origin http://127.0.0.1:8123, and one runtime "Uncaught" inside Flutter's error wrapper
(main.dart.js:7356). Its main.dart.js parses cleanly, so this is a runtime condition of the deployed backend
from a local origin, not a build fault.

## 5. Constraints honoured

- Nothing pushed, nothing deployed, no tunnel, no credential file read or written.
- No image or video quality reduced; the one build was a plain `flutter build web --release`.
- Builds went to F: (24.07 GB free at the end). C: went from 2.58 GB free to 2.28 GB free; that delta is
  Flutter's pub cache under %LOCALAPPDATA%, not build output. No build output was written to C:.
- Phone view only (405x874 @2x, mobile+touch) for every capture.
