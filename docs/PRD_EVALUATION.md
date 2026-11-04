# Collider — Whole-PRD Evaluation

Working copy: `collider_crouton_alpha` (branch `crouton-alpha`)
Base: `collider_flutter_ARGON_8474` @ `8c745ac` (`feature/ambient-chat-card`)
Evaluated: R01–R98 of the Product Requirements Workbook, plus Surfaces / Tiers / Decisions / Out.

Method: each requirement was checked against the running release build (Chromium, 1440×1000,
Flutter semantics enabled) and against the source in `lib/`. A verdict needs evidence that the
behaviour is reachable, not merely that a class exists.

| Verdict | Meaning |
| --- | --- |
| **PASS** | Implemented and observed working, matching the acceptance line. |
| **PARTIAL** | Real and reachable, but short of the acceptance line in a named way. |
| **FAIL** | Absent, or contradicts the requirement. |
| **OWNER** | Superseded by an explicit instruction from the owner in this project. Recorded, not scored as a defect. |

## Scoreboard

| Area | Requirements | Pass | Partial | Fail | Owner |
| --- | ---: | ---: | ---: | ---: | ---: |
| Product / Account / Categories | 6 | 3 | 2 | 1 | 0 |
| Tiers | 3 | 0 | 1 | 2 | 0 |
| Home / Ticker | 3 | 1 | 1 | 1 | 0 |
| Nav / Windows / Visibility | 8 | 8 | 0 | 0 | 0 |
| Composer | 5 | 2 | 2 | 1 | 0 |
| Consensus | 3 | 2 | 1 | 0 | 0 |
| Card | 3 | 0 | 3 | 0 | 0 |
| History / Search | 4 | 2 | 1 | 1 | 0 |
| Smart Gen | 33 | 0 | 11 | 22 | 0 |
| Discover | 2 | 0 | 1 | 0 | 1 |
| Media / Video / Music | 4 | 2 | 2 | 0 | 0 |
| Themes / Premium | 6 | 4 | 1 | 0 | 1 |
| Files / Browser | 4 | 4 | 0 | 0 | 0 |
| Settings / Visual / Language | 11 | 9 | 1 | 1 | 0 |
| Persistence / Core | 3 | 2 | 1 | 0 | 0 |
| **Total** | **98** | **39** | **28** | **29** | **2** |

The shape is clear: the **spatial shell, consensus, themes, files, browser and the visibility
rules are finished**. **Smart Gen is the gap** — it is a four-board prototype against a
33-requirement spec — and **tier enforcement is absent**.

## Superseded by owner instruction

These clauses were deliberately not built as written. They are recorded so the divergence is
deliberate rather than an oversight.

| Requirement | Clause not followed | What was built instead |
| --- | --- | --- |
| R15, R20 | "No Consensus tab" / "No separate Consensus tab" in History | A **Consensus** tab in the History pane, plus a **Models▾** focus that gives each model its own history list. Consensus history is view-only: the snapshot shows the inputs that went into that map but cannot be reloaded. Sorted by date, auto-named like history, also reachable from a HISTORY button on the agreement drawer. |
| R28, R56 | "a row of labeled looks" between the picture row and the feed | Removed. No labelled-looks concept exists anywhere in the app. Discover is a picture row followed by the two-column feed. |
| R31, R63 | Preview surfaces, and how dim the unowned backdrop may be | The market backdrop is a **teaser, not a preview**: near-black and intentionally artifacted until the theme is unlocked, with exactly one clean view in the preview pane. Near-black is the intended look, not a shortfall. |

## Requirements

### Product, account, categories

| ID | Verdict | Evidence |
| --- | --- | --- |
| R01 | **PASS** | Flutter single codebase with iOS/Android/web targets; boots straight to the compose surface with no login gate. Web target verified live; device targets not exercised in this environment. |
| R02 | **PARTIAL** | Settings offers Continue with Google / Apple / Sign in with Email (`settings_drawer.dart` 349–390). Each writes a local profile via `AccountStore.signIn`; there is no OAuth round-trip, so identity is asserted, not verified. |
| R03 | **FAIL** | Account-level state is `SharedPreferences` only (`AccountStore`). No cloud sync: `supabase_flutter` is a dependency but is never imported by `lib/`. Restart restores; sign-in on a second device does not. |
| R04 | **PASS** | Guest state persists locally across restarts (account, tier, theme, drafts, boards). Per-run options are held in the run, not promoted to defaults. |
| R05 | **PASS** | Up to 9 models share the view (`_selectedModelIds.length < 9` guard). Tapping a response opens that model's thread; the recipient toggle in the side nav selects and deselects without opening or closing a thread. |
| R06 | **PARTIAL** | `ModelCategory` drives per-category model sets and threads, and the ticker swipes between categories. Threads are kept per category; the tools column per category is not strongly separated. |

### Tiers

| ID | Verdict | Evidence |
| --- | --- | --- |
| R07 | **FAIL** | No send counter exists anywhere in `lib/`. `rg quota/sendsToday/dailyCap` returns only a display string in Settings. The 21st send is not rejected; media is not locked on Free. |
| R08 | **FAIL** | No credit ledger and no daily/weekly/monthly cap. `ModelTier { free, pro, elite }` is declared and rendered as a badge, but nothing gates on it. |
| R09 | **PARTIAL** | Upgrade screen exists with tier copy (`upgrade` 156 lines). The Enterprise contact form and the dual-email delivery are not implemented. |

### Home, ticker

| ID | Verdict | Evidence |
| --- | --- | --- |
| R10 | **PASS** | Ticker is a bottom window at dock width, capped under 40% height, one-line summaries, no card chrome, non-draggable. Selected models pin and light; unselected stay dimmed with their last line. Selection is a separate control from opening a thread. Category swipe and header arrows verified. |
| R11 | **PARTIAL** | A new reply is brought into view, but by jumping to `maxScrollExtent` with no `reverse` list (`conversation_view.dart` 56, 76) — that is the bottom of the thread, not the top of the new message the acceptance line asks for. |
| R69 | **FAIL** | No "Select models to begin" pill. The state is also unreachable by design: `main.dart` 1341 refuses to deselect the last model (`if (length > 1)`), so the app can never sit at zero selected. The guard prevents the blank state, but the specified single guidance pill is not what does it. |

### Navigation, windows, visibility

| ID | Verdict | Evidence |
| --- | --- | --- |
| R12 | **PASS** | Every surface gates its own chrome; hidden surfaces keep drafts, results, selection and in-flight replies. |
| R13 | **PASS** | `_toggleOverlayFromRail` clears the overlay stack; a rail tap replaces whatever is open. Menu and work surface are mutually exclusive. |
| R14 | **PASS** | Apps platter renders exactly seven icons, centered, over a dimmed backdrop, with click-away plus close. Verified live. |
| R15 | **PASS** | Side nav is contextual per surface. On the ticker it carries global History and New Conversation only; model selection and category swipe live in the ticker. History has a top search and a focus selector. Consensus is not in the side nav (verified: zero `consensus` references under `lib/features/nav/`). |
| R38 | **PASS** | Windows open centered; auxiliary surfaces take click-away + close, durable surfaces take close/nav only. Work surfaces blur, History dims without blur, Theme Gallery is exempt. |
| R39 | **PASS** | Leaving a surface never prompts. Drafts and live replies are retained; a reply keeps running while hidden and is there on return. |
| R66 | **PASS** | Submenus are bounded by the parent footprint; History and Media are their own centered windows. |
| R98 | **PASS** | The rule is applied app-wide: composer only on messaging surfaces, media controls only with media selected, filters only with a filterable list. Verified per surface. |

### Composer

| ID | Verdict | Evidence |
| --- | --- | --- |
| R16 | **PASS** | One message dispatches to the selected models in the active category; recipient chips show the set. |
| R48 | **FAIL** | The configuration drawer offers **Private** only. Standard / Internet / Research / Deep Research and the research-paper deliverable pipeline do not exist. |
| R49 | **PARTIAL** | Private toggle exists and is surfaced as a chip (`floating_prompt.dart` 132, 256). It is not wired to suppress archiving or history logging. |
| R50 | **PARTIAL** | Attachment picker present in the composer drawer. No voice-to-text recording node. |
| R58 | **PASS** | Composer appears only where a message can be entered and results viewed, with no mandatory summon gesture. |

### Consensus

| ID | Verdict | Evidence |
| --- | --- | --- |
| R17 | **PASS** | Pinned row reads `3/4` then one uncut line; tapping opens the agreement drawer. It is the only consensus entry point — not an app, not on the dock, not in the side nav. Verified live. |
| R18 | **PASS** | Score is a discrete count over the shared query; an unfinished job shows `–/–` with no waiting wording. |
| R41 | **PARTIAL** | The quorum recomputes over the shared query, but a subset reply is not shown as *excluded* — there is no exclusion rendering anywhere in `lib/`, so those models leave the count quietly, which is the one thing the requirement forbids. |

### Card

| ID | Verdict | Evidence |
| --- | --- | --- |
| R19 | **PARTIAL** | Card carries thread, local files, local history and model-scoped browser. Zoom offers Copy / Branch / Save / Share, frameless, with tailed bubbles and edge fades. Browser context is shared with the single browser app rather than scoped per model. |
| R53 | **PARTIAL** | Isolated single-model branches are visually distinct in the ticker, but the warm specular wash is not applied to the branch bubble itself. |
| R62 | **PARTIAL** | Generated artifacts are saved into Files under the generating model. Documents and code produced inside a multi-model stream are not all auto-filed without an export step. |

### History, search

| ID | Verdict | Evidence |
| --- | --- | --- |
| R20 | **PASS** | New Conversation archives, names and stamps the selected models only. An entry loads and opens its card. One History pane combines global and model-local history. |
| R46 | **PASS** | Dedicated search field anchored at the top of the pane, live-filtering as typed (`VSearchField`, history_pane 314). |
| R52 | **FAIL** | No multi-select in History. No bulk archive / export / delete. |
| R21 | **PARTIAL** | Search filters live and shows nothing on a miss. Type-and-model faceting is partial, and the field is homed in the History pane rather than in the side nav bar for every view. |

### Smart Gen

| ID | Verdict | Evidence |
| --- | --- | --- |
| R22 | **PARTIAL** | Cards, four boards and Canvas are free to view/edit/create/delete; Genie is a separate view. Projects, reminders, memories and artifacts are not distinct entities. |
| R23 | **FAIL** | No conversational entity extraction, no dedupe by project/type/model, no calendar sync, no auto-create/auto-update toggles. |
| R24 | **FAIL** | No type conversion, no custom fields, no embedding, no sortable/filterable field columns. |
| R25 | **PARTIAL** | Kanban, Monday Pulse, Notebook and Calendar render as their namesakes; Canvas places cards freely. Ten-canvas navigation, swipe between named canvases and in-view background swaps are absent. |
| R26 | **PARTIAL** | Genie is a view on the Smart Gen surface and cannot restyle the app. Mass field edits against real records, Elite coding-agent attach, history/new-conversation/attachments are absent. |
| R27 | **PARTIAL** | Editing happens on the card and board with no separate setup screen, but the full field set is not reachable there. |
| R54 | **FAIL** | No conversation-to-record reconciliation. |
| R55 | **FAIL** | No cross-entity relational graph. |
| R61 | **FAIL** | No due-date or overdue notification, on load or periodically. |
| R70 | **FAIL** | Card colour is not a full-surface tint; no Cover sheet drives one. |
| R71 | **FAIL** | "New" does not open a type-thumbnail pane creating a default card in the first column. |
| R72 | **FAIL** | The listed field set (assignee, priority, urgent, tags, hidden fields, files, custom fields, embeds, pages, triggers, job fields) is not reachable on the card. |
| R73 | **FAIL** | Type / Column / Status dropdowns have no inline "+ Add new" and no value history. |
| R74 | **FAIL** | No 3D flip to a card back of hidden notes. |
| R75 | **FAIL** | No live `HH:MM:SS` countdown and no OVERDUE state. |
| R76 | **FAIL** | No urgent toast. |
| R77 | **FAIL** | `rg Tooltip lib/features/smartgen` returns zero. Icon-only controls are unlabelled. |
| R78 | **PARTIAL** | 4 of the named boards exist (Kanban, Calendar, Notebook, Monday Pulse). Photo Album, Storyboard, Vision Board, Swimlane and the rest do not. |
| R79 | **FAIL** | No multi-select toolbar, no bulk delete with confirmation. |
| R80 | **PARTIAL** | A query filters the board, but there is no results overlay with metadata and jump-to-card highlight. |
| R81 | **FAIL** | No statistics panel. |
| R82 | **PARTIAL** | Cards move between columns; lift/scale feedback, drop-target highlight and inherit-column-status are absent. |
| R83 | **FAIL** | No card embedding. |
| R84 | **FAIL** | No typed custom fields. |
| R85 | **FAIL** | No auto triggers. |
| R86 | **FAIL** | No attachment ingestion with inline previews. |
| R87 | **PARTIAL** | Cards and boards persist locally. Templates, behaviours, custom fields, triggers, attachments, embeds and Genie history do not; no 999-card cap. |
| R88 | **FAIL** | No inline board behaviours (auto arrange / sort / filter complete / inherit column status / urgent→calendar). |
| R89 | **FAIL** | No Cover sheet of colour swatches; no card image picker. |
| R90 | **PARTIAL** | Genie slide-out chat exists with context and styled bubbles. Mass edits that actually mutate records, persistence and attachments do not. |
| R91 | **PARTIAL** | A canvas surface exists. The 10-canvas limit, named/typed canvases and the default type library do not. |
| R92 | **FAIL** | No ComponentKind contract, no hide-field-to-card-back behaviour. |
| R93 | **PARTIAL** | Kanban, Notebook and Calendar pass the physical-object test at a glance; portfolio, album, storyboard, vision board and desk do not exist. |

### Discover

| ID | Verdict | Evidence |
| --- | --- | --- |
| R28 | **OWNER** | Restored to the Imagine-style picture market: featured row then two-column feed, images only. The spec'd middle row of **labelled looks** is deliberately removed on the owner's instruction ("no looks"), and the unsplash catalog is back ("this is a market"). |
| R56 | **PARTIAL** | Browse, inspect recipe, like, save to library, use as context and use as source are present; a generated remix does not return to the feed. No video, music or prompt shelf. |

### Media, video, music

| ID | Verdict | Evidence |
| --- | --- | --- |
| R29 | **PARTIAL** | Generation column, queue and action bar exist (`generations_pane`, `picture_viewer`). Source stays single and context can be multiple; delete/share on a selected piece is incomplete. |
| R32 | **PASS** | Corner player appears once a track has played, with a single-tap mute (`music_widget.dart` 176–180) and a song list to turn one track off on its own. |
| R94 | **PASS** | `VideoWindow` is a real player: play/pause, seek, position and duration, volume, close, load-failure recovery, state preserved on navigation. |
| R95 | **PARTIAL** | Music surface plays, pauses, advances and holds session state; volume/mute and wallpaper-soundtrack ownership are respected. Playlist browse and seek are thin. |

### Themes, premium

| ID | Verdict | Evidence |
| --- | --- | --- |
| R30 | **PASS** | Browsing only previews inside the gallery card. Apply commits; the committed wallpaper survives restart. Selected state stays silver. |
| R31 | **PASS** | Premium wallpapers sell individually ($2.99–$7.99) with five bundled tracks, independent of tier. Owning one unlocks applying it and its soundtrack. |
| R33 | **PASS** | Browsing does not blur or replace the committed wallpaper; thumbnails are whole-subject portrait. |
| R43 | **PARTIAL** | Theme Gallery holds both free static and premium live wallpapers with a cinematic selector. The vertical-swipe drop-down carousel between Free and Premium is not implemented as a gesture; the split is a control. |
| R44 | **PASS** | Tag-driven pills group and filter both galleries. Verified live: five pills over the CoverFlow, tag rows in Discover. |
| R63 | **OWNER** | Thumbnails and CoverFlow cards are fully lit and moving, including unowned. The backdrop behind the market is intentionally **near-black and artfacted** until the theme is unlocked — the owner's call ("that's what the source had and what we like"), with one clean preview pane as the single clear view. Exiting restores the committed scene. |

### Files, browser

| ID | Verdict | Evidence |
| --- | --- | --- |
| R34 | **PASS** | Per-model generated files plus a Files surface with category nav; a file made in a thread appears in both. |
| R96 | **PASS** | Thumbnail-based manager: category and model scopes, media thumbnails, name/type fallbacks, navigation, search/sort/filter, import/open/preview, download/share/delete, retained state. |
| R35 | **PASS** | One persistent browser app with tabs, Google home, state preserved while hidden, reused from model-context entry points, settings in its side panel. |
| R97 | **PASS** | Address/search entry, Google home, back/forward/reload, tab create/switch/close, loading and failure recovery, reachable settings, context retained across navigation. |

### Settings, visual, language

| ID | Verdict | Evidence |
| --- | --- | --- |
| R36 | **PASS** | Functional options plus account, Upgrade and Logout. No accent picker. Locked categories show one lock over the group. Summoned with edge fades over the wallpaper, no dimming scrim, submenus inside the parent, no scrollbars or progress bars. |
| R37 | **PASS** | Wallpaper is uncovered at rest; windows rather than sheets; dense specular glass with squircle curvature and spring motion; no particles. |
| R42 | **PASS** | `rg Scrollbar|RawScrollbar|LinearProgressIndicator|CircularProgressIndicator lib` → zero. Media players and the browser app are the only progress surfaces, as allowed. |
| R47 | **PASS** | Settings floats with gradient edge fades over the live wallpaper with a transparent click-away layer and no dark scrim (`settings_drawer` 77, 420). |
| R57 | **PASS** | Overlays hug content; no full-width stretching. |
| R51 | **PASS** | Glass is dense and tactile throughout, with rim highlight and defined edge; no phantom or hologram glass. |
| R67 | **PASS** | Model identity carries a written label beside the provider colour everywhere it appears. |
| R68 | **PASS** | Floating surfaces hold 16–24px from the display edges; wallpaper remains visible on all four sides. |
| R40 | **PASS** | UI says message and response, never prompt. The last user-facing "Workspace" was a dead seed-card tag in `smartgen_store.dart`; it now reads Projects, matching the board it sits on. |
| R45 | **PARTIAL** | Headers, tabs, category selectors and tags are Title Case. Some micro-labels in the scene HTML and a few legacy chips are all-caps or sentence case. |
| R65 | **FAIL** | Focusing the composer applies no depth-of-field blur to the background. No `BackdropFilter` on focus in the composer path. |

### Persistence, core

| ID | Verdict | Evidence |
| --- | --- | --- |
| R59 | **PASS** | Drafts survive every surface switch (`Drafts` keyed store); navigation never clears unsubmitted input. |
| R60 | **PASS** | Transitions hide unrelated chrome without cancelling replies or losing drafts, applying the per-surface blur/dim treatment. |
| R64 | **PARTIAL** | A document processor exists (`documents` feature + bundled `claude_documents.html`). Full multi-format local ingest with zero-degradation extraction across PDF, CSV, MD, TXT and JSON is not demonstrated. |

---

## Surfaces, Tiers, Decisions, Out

| Section | Verdict | Note |
| --- | --- | --- |
| **Surfaces** (16) | **PASS** | Home, dock, side nav and seven apps all match the window contract, verified live: 7 icons, each opening its own centered window. |
| **Tiers** (9) | **FAIL** | Tier *presentation* is complete (Free/Pro/Elite badges, upgrade copy). Tier *enforcement* is absent — no send cap, no credit ledger, no media lock. This is the single largest functional gap after Smart Gen. |
| **Decisions** (16) | **PASS** | The merge calls hold: flash's rich single-carousel market, glm's consensus scene, ambient teaser keyed to lock state, unsplash Discover. |
| **Out** (14) | **PASS** | Nothing from the Out list is present. |

---

## Changed in this session

1. **Premium Theme Market** reduced to one efficient carousel (`ValueNotifier<double> _dragPos`, merged listenable, card cache) carrying flash's 3D CoverFlow, tag pills and track wheel.
2. **Teaser restored** as a tease rather than a preview: the backdrop renders `ThemeBlurPreset.ambient` while `_activeDrawer == 'premium' && _locked(_currentTheme)`, near-black by design. Closing rolls a locked peek back to `_savedThemeBeforePreview`.
3. **Discover** restored from the base commit's unsplash catalog — featured row plus two-column feed — with the labelled-looks concept removed entirely.
4. **Consensus history** given a real home: `history_pane.dart` now has a focus bar of All / Consensus / Models▾, date-grouped rows, and a view-only snapshot preview (score, summary, the inputs that went into that map, and a jump to the agreement map). No new storage — each `JobState` from `ColliderApi.history()` already carries every model's essence and the consensus result.
5. **Consensus removed from the side nav** (`consensusRatio`, `consensusSummary`, `onOpenConsensus` deleted).
6. **HISTORY button** added to the agreement drawer's own header beside LABELS, wired through `ConsensusSceneFrame` to open History already focused on Consensus.
7. **Terminology**: last user-facing "Workspace" removed.

Analyzer: `dart analyze lib` → **0 errors**, 6 warnings, all pre-existing.

---

## Ranked gaps

| # | Gap | Requirements | Effort |
| --- | --- | --- | --- |
| 1 | Tier enforcement: send counter, media lock, credit ledger with caps | R07, R08 | Medium |
| 2 | Smart Gen field model: full card fields, custom fields, typed schema, flip, cover tint | R70, R72, R74, R84, R89, R92 | Large |
| 3 | Smart Gen creation and boards: type-thumbnail New pane, the missing board kinds, multi-select, statistics | R71, R78, R79, R81 | Large |
| 4 | Composer modes: Internet / Research / Deep Research with artifact filing | R48 | Large |
| 5 | Real auth and cloud account state | R02, R03 | Medium |
| 6 | Smart Gen automation: extraction, dedupe, calendar sync, triggers, deadline toasts | R23, R54, R61, R76, R85 | Large |
| 7 | History batch multi-select | R52 | Small |
| 8 | Composer focus depth-of-field blur | R65 | Small |
| 9 | Single guidance pill zero state | R69 | Small |
| 10 | Card embedding and cross-entity graph | R55, R83 | Large |

The four bundled apps and the spatial shell are shippable as they stand. Smart Gen and tiers are
the two honest answers to "what is not done".
