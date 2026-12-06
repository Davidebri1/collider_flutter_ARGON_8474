# QA — ticker home, and the 6420 / 8474 base question

Date: 24 Nov 2026
Repo: C:\Users\D\Documents\collider_flutter_ARGON_8474
Clone of the front-runner: C:\Users\D\Documents\mavis-collider-6420
Second copy (inside this workspace, ignored by git): artifacts/mavis-collider-6420

---

## 1. What was checked

The new home was driven in a real browser against a real build of this repo, with a
local stand-in for the Collider API serving nine models and a three-group consensus
answer. The app was driven exactly as a person drives it: click the model pills, type
in the composer, press the send orb.

Harness (kept, reproducible):
- artifacts/mavis-collider-dropins/_work/mock_server.py — serves the build and answers
  /api/models, /api/ask, /api/job/<id>, /api/history, /api/files, /api/imagine.
  /api/stream/<id> deliberately returns 404 so the app takes its polling fallback.
- artifacts/mavis-collider-dropins/_work/qa_capture2.py — opens the build, turns on the
  Flutter semantics tree, selects models, types, clicks the send orb, screenshots, and
  records every /api call it sees.

Ports used for QA:
- 8771 — this repo, current build (new ticker home)
- 8772 — this repo, build of HEAD before the ticker home (the "before")
- 8773 — the 6420 clone, current build (the front-runner)

---

## 2. Before / after, as measured

| | Before (HEAD build) | After (current build) |
|---|---|---|
| Consensus presentation | one summary line, label written CONSENSUS | three viewpoint columns side by side |
| Group ratios | none | 3/6, 2/6, 1/6 |
| Consensus badge | none | badge on the winning column |
| Model attribution | full model names under one line | short badges per column: Light/Super/Ultra, GLM/Gm4, Muse |
| Idle home | model list + single composer | category pills, model picker, ribbon, composer, dock |

Evidence images (same viewport 1600x1000, same mock API on both sides):
- docs/shots/ticker-home-before-idle.png
- docs/shots/ticker-home-before-consensus.png
- docs/shots/ticker-home-8474-idle.png
- docs/shots/ticker-home-8474-selected.png
- docs/shots/ticker-home-8474-consensus.png

The live semantics tree of the current build reads, after one ask:
"Consensus | 3/6 | 2/6 | 1/6 | Put the answers side by side and let the disagreement
stay on the board | Light | Super | Ultra | One answer is enough for most asks; keep
the rest quiet until they are asked | GLM | Gm4 | The board should change itself before
anyone reads it | Muse".

Call chain actually observed in the network log of the browser:
GET /api/themes 200, GET /api/models 200, GET /api/imagine 200, GET /api/files 200,
GET /api/smartgen 200, GET /api/history 200, POST /api/ask 200,
GET /api/stream/job-qa 404 (fallback), GET /api/job/job-qa 200, GET /api/history 200.

Pixel measurement of the captures (Pillow, dominant-colour distance test):

| File | Size | Unique colours | Dominant colour | Ink coverage |
|---|---|---|---|---|
| ticker-home-before-idle.png | 1600x1000 | 71,412 | (157,105,58) 0.3% | 88.95% |
| ticker-home-before-consensus.png | 1600x1000 | 69,136 | (157,105,58) 0.3% | 89.03% |
| ticker-home-8474-idle.png | 1600x1000 | 60,504 | (157,105,58) 0.3% | 89.22% |
| ticker-home-8474-consensus.png | 1600x1000 | 61,687 | (157,105,58) 0.3% | 89.35% |
| ticker-home-6420-idle.png | 1600x1000 | 39,081 | (35,35,39) 75.2% | 19.10% |
| ticker-home-6420-consensus.png | 1600x1000 | 37,253 | (35,35,39) 75.2% | 19.45% |

Read that as: this repo's home sits on a photographic backdrop (no single flat colour
covers more than 0.3% of the frame, so the whole frame is image and gradient), while
the 6420 home is a flat dark grey panel (35,35,39 covers 75.2% of the frame).

---

## 3. 6420 against 8474, on facts

| | 6420 (front-runner) | 8474 (this repo) |
|---|---|---|
| Last commit | 493cde1 "New Ticker Concept + Conversations Model Chips" | 1d63180 "Session 8492: wallpaper plays on home/gallery/premium... ticker groups by consensus clusters" |
| Branch | hydrogen-6426 (also argon-orchestrator-6421, hydrogen-6422, hydrogen-xhigh-6425) | single line |
| Uncommitted work in the working tree | yes — 23 modified files + 5 untracked fonts | 29 changed paths from this session's work |
| Dart files | 102 | 99 |
| Dependencies | 23 | 35 |
| Drop-ins landed | none | media_kit, pdfrx, just_audio, gpt_markdown, wolt_modal_sheet, appflowy_editor (+ upstream pin) |
| Home structure (measured) | conversation-first: title "What Should the Home Look Like", More, Consensus, ratios 2/6 2/6 1/6 1/6, Close, a live "Continuing: ..." card with timestamps, composer with a model chip row, bottom nav Chat/Apps/Settings | model-picker first: category pills, nine model rows with Select/Open thread, ribbon, composer, dock |
| Grouping of the same consensus payload | four ratio labels (2/6 2/6 1/6 1/6) | three ratio labels (3/6 2/6 1/6) |
| Model names shown | full names plus its own roster names (GPT, DS-V3) | short badges |
| API surface it calls | no /api/themes, no /api/smartgen | /api/themes, /api/smartgen included |
| Composer | 28,588 B, ribbon built in with hiddenByGroupIds / mutedInRibbonIds | 12,970 B after this session's rewrite, ribbon split into its own file |

---

## 4. The clone

6420 was not altered. It was copied twice, both times by file copy after a git clone:

- C:\Users\D\Documents\mavis-collider-6420  (sibling project, own name)
- artifacts/mavis-collider-6420                (inside this workspace, git-ignored)

Proof of fidelity: all 28 paths that differ in 6420's working tree (23 modified files
plus 5 untracked font files) were compared by SHA-256 between 6420 and the sibling
clone — 28 checked, 0 mismatches. The clone's own git status matches 6420's exactly,
file for file.

Proof that the source was untouched: the SHA-256 of 6420's git status listing was
21B988A0F61C60A5DCE09322C919CDED097A2E16D0C97A697B139B970DF50903 before the copy and
is the same value after it, with the same 28 entries.

The 6420 clone was then built for web (flutter build web --release, 117.3 s, exit 0)
and served on port 8773.

---

## 5. What is NOT verified

- The captures were verified by reading the live semantics tree and by measuring the
  PNG pixels. They were not looked at by eye — this session cannot view images.
- The stand-in API is not the real Collider server. Real model output, real streaming
  and real history were not exercised.
- flutter test cannot run on this machine: pdfium_dart needs a Visual Studio C++
  toolchain that is not installed.
- The AppFlowy editor surface was wired and analysed clean, but its runtime rendering
  has not been captured yet.
- The chain-threshold verification for the 20-sample Smart Gen evaluation is still
  running in the background; its numbers are not published yet.
