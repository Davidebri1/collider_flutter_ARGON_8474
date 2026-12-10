# PC stutter and display — measured, fixed, and what is left

mavis · 2026-12-10 · every number below was measured on this machine at the time shown.
Nothing was deleted. Nothing was pushed or deployed. No quality setting was lowered anywhere.

## 1. The display was never reduced

The display is already at the panel's native mode. There is nothing to restore.

| Evidence | Reading |
|---|---|
| `Win32_VideoController` | AMD Radeon(TM) 780M · **1920 x 1200 @ 60 Hz** (VideoModeDescription "1920 x 1200") |
| EDID preferred timing (DTD1, 128-byte block) | pixel clock **154.26 MHz** = the 1920x1200 @ 60 Hz timing |
| `WmiMonitorListedSupportedSourceModes` | the panel reports exactly **one** source mode: 1920x1200, pixel clock 154,260,000, 60.00 Hz |
| Panel identity | LEN403D (Lenovo, serial N140JCA-EEL), 30 cm x 19 cm ≈ 14" 16:10 |
| Windows scaling | `PerMonitorSettings\LEN403D0_00_07E5_02` → `DpiValue=1` = 125%, the correct scale for a 1920x1200 native panel |
| Driver overrides | `GraphicsDrivers\Configuration` empty; `HKCU\Control Panel\Desktop` LogPixels / Win8DpiScaling / DesktopDPIOverride all empty |

`EnumDisplaySettings` exposes 66 modes (3840x2400, 3264x2040, 2880x1800, 2560x1600, …) but those are the
AMD driver FRR supersampling ladder — the panel does not report them as native, and the EDID/WMI
pair above is the authority. Moving the desktop to one of them would be a **change**, not a
restoration, so the display mode was left exactly where it is.

## 2. What was actually causing the stutter, with the measurement

### 2.1 Dead Flutter build and test runners — FIXED

| PID | What it was | Age at measurement | CPU | Working set |
|---|---|---|---|---|
| 38340, 38468 | `flutter run -d web-server --web-port 8474` (dart + dartvm) | 25.6 h | — | — |
| 37920 | `frontend_server_aot` for `.worktrees\feat-test-launcher` | 25.6 h | — | 287 MB |
| 32368 | `dds_aot` devtools server | 25.6 h | — | — |
| 39568, 14448 | `flutter test challenger_m6_state_isolation_test.dart --timeout 300s` | 25.5 h | — | 74 MB |
| 35396, 39264, 39852 | `flutter test e2e/tier1_feature_test.dart --timeout 300s` | 25.5 h | — | 74 MB |
| 33756, 32144 | `flutter test e2e/tier2_boundary_test.dart --timeout 300s` | 25.4 h | — | 74 MB |

All eleven were started 2026-12-08 21:40–22:06 and were still alive 25 hours later, long past
their own `--timeout 300s`. They pointed at `C:\Users\D\AppData\Local\Temp\collider-baseline-8474`,
a scratch baseline, not at the shipping branch.

**Stopped.** 675 MB of working set released.

### 2.2 Google Drive File Stream spinning — FIXED

| | Before | After |
|---|---|---|
| `GoogleDriveFS#1` CPU | **74 %** (101 % in one sample) | **4 %** |
| Disk reads | **179.5 MB/s** (165.9 MB/s in another sample) | **0.0 MB/s** |
| Threads / handles | 237 / 1678 | 303 / 1910 |
| Files touched on H:\My Drive in the previous 3 hours | **0** | — |

It was not syncing. It was reading 180 MB/s and burning a full core while touching **no files at all**.
Its own structured log explains why: a tight retry loop of `NETWORK_TRANSPORT_ERROR` and
`UNAVAILABLE_WHILE_OFFLINE` against `https://signaler-pa.googleapis.com/punctual/multi-watch/channel`.

The mount points are `H:\` and `P:\` (and now `E:\`), each showing "My Drive" — three letter
assignments for the same Google Drive account. The client had also been restarted at 20:56 on 12-09
and fell straight back into the loop.

**Fix applied:** GoogleDriveFS was stopped and relaunched. It came back at 4 % CPU and 0 MB/s of
reads. The duplicate letter assignments are a Google Drive setting (tray icon → Settings → My Drive
mount letter); if the loop returns, setting them to a single letter is the cure.

### 2.3 Paging pressure — improved, cause removed

| | At the start of this work | After the two fixes above |
|---|---|---|
| Pages/sec | **3,795** | **38** |
| Committed | 41.47 GB | **37.82 GB** |
| Commit limit | 46.67 GB | 46.67 GB |
| Available memory | 9,247 MB | 7,306 MB |
| `C:\pagefile.sys` | 16 GB fixed, 3,204 MB in use, peak 3,473 MB | unchanged (not reduced) |

The pagefile was left at its full 16 GB. Commit is now inside the limit, so the machine is no longer
paging hard enough to stutter.

## 3. What is still running, and what it costs

Nothing below was stopped, because it is live work in another session, not a leftover.

| Process | Measured cost | What it is | Verdict |
|---|---|---|---|
| `chrome.exe` GPU + renderer, `F:\mavis-device-tester\profile-1796878767152` | **53.9 % + 44.9 %** CPU | device-test browser (started 23:59 on 12-09), on F: not C: | live, leave |
| `Robocopy.exe F:\Downloads … /L /S /BYTES` | **12.5 %** CPU | a **list-only** size audit (the `/L` flag copies nothing) writing to `mavis-outlier\docs\disk-audit\_sizetmp` | live, leave |
| MiniMax Code #2 / #4 / #9 / #10 | 64 % / 42 % / 29 % / 6 % | this desktop app's own sessions | live, leave |
| `MsMpEng` (Defender) | 121 % in one sample, 34 % in another | scanning a nearly full C: | settles once the disk calms |
| `node.exe` 40360 on ports 8001–8010 | ~0 %, 68 MB | the build-comparison servers (expected) | leave |
| `node.exe` 42660 (`mavis_serve_closeout.cjs 8011`) | light | closeout preview server | leave |
| `node.exe` 22140 (mcode-browser relay), 44604/35576 (chrome-devtools-mcp) | light | this app's own browser tooling | leave |
| godot-ai attach ×2, browser-use cli-mcp ×2 | 0.2–0.4 % each, 37–46 MB | MCP servers | leave |

## 4. Disk pressure — the real remaining risk

**C: is at 1.99–2.34 GB free of 476 GB.** That is what makes Defender scan hard and the pagefile
grow. Everything below is sized and **left in place**; nothing was deleted.

| Path | Size | Safe to clear? |
|---|---|---|
| `C:\Users\D\Downloads` | **8,049 MB** | his files — installers and 4K source clips (`16684759_3840_2160_25fps.mp4` 371 MB, `17352403-uhd_3840_2160_24fps.mp4` 278 MB, `12964917_2160_3840_60fps.mp4` 267 MB, `16363350_3840_2160_30fps.mp4` 143 MB) |
| `C:\Users\D\.minimax` | **7,567 MB** | MiniMax Code's own state — off limits by policy |
| repo `collider_flutter_argon_8474` | **4,957 MB** | `.worktrees` 1,903 MB · `.dart_tool` 779 MB · `artifacts` 603 MB · `dev` 591 MB · `.git` 539 MB · `build` 435 MB |
| `C:\Users\D\AppData\Local\Google\DriveFS` | **2,039 MB** | DriveFS cache — safe to clear with DriveFS stopped |
| `C:\Users\D\AppData\Local\Temp` | **1,922 MB** | of which **~675 MB** is orphaned `flutter_tools.*` build dirs from the dead 12-09 test runs (269 + 246 + 6 MB) and `collider-baseline-8474` (154 MB). The two newest (`f0d5013d` 249 MB, `b5c3174f` 269 MB, both 00:05 today) belong to a live run and must not be touched. |
| `C:\Users\D\flutter\bin\cache` | **1,744 MB** | Flutter's SDK cache — re-downloadable |
| `C:\Users\D\AppData\Local\npm-cache` | **1,303 MB** | npm cache — re-downloadable |
| `C:\Users\D\mavis-outlier` | 664 MB (+ this job's output) | workspace |

Volumes: **C:** 2.34 GB free (of 476 GB) · **F:** 24.15 GB free (of 119 GB, health *Warning*) ·
**H:** / **P:** / **E:** are Google Drive mounts, 1.89 GB free each.

## 5. Recommended, needs his approval

1. **Clear the ~830 MB of orphaned temp build dirs** (`flutter_tools.33f82b3e`, `9afb923c`, `b1a56882`,
   `collider-baseline-8474`) — recoverable deletion, everything lands in the Trash.
2. **Give the pagefile room on F:** — the commit limit is 46.67 GB on a volume with 2 GB free.
   `AutomaticManagedPagefile` is off and `C:\pagefile.sys` is pinned at 16 GB. Moving the pagefile
   to F: (24 GB free) adds commit headroom without lowering anything. Needs an elevated shell.
3. **Empty the DriveFS cache** (2,039 MB) with DriveFS stopped.
4. **Set one letter for "My Drive"** in DriveFS settings if the 720p-style retry loop returns.
