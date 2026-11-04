# Deviations

Made by Claude. Rewritten on 2026-10-20 after David: "you cant deviate from the spec by citing the spec. or deviate
from me by citing me ... I think you got the intent of deviations wrong", and: "touch target sizes wont be a deviation.
my spec says to make sure everything is at the minimum required size."

A deviation is a place where the app departs from a reference, the spec or David's instruction, with a real cause:
a fact (the thing does not exist), or a risk or an unknown, stated as such. New requests are not deviations; meeting a
requirement (minimum touch and text sizes, room on a phone screen) is not a deviation; swappable assets (icons, glyphs,
pictures) are not deviations. Those are in CHANGES.md, with the old list word for word. Each line is signed.

| # | Reference | The app | Cause |
|---|---|---|---|
| D19 | Ticker frame (WeChat on visionOS): the sender's own bubbles in WeChat's green | White 30% | The green is WeChat's own brand colour, not part of the layout or the glass styling (Signed: Claude) |
| D35 | Smart Gen frame: the board's panel in a light blue acrylic | The app's glass; the cards keep the frame's colours | Every other window in the app is the same glass; a second window material would read as another app (Signed: Claude) |
| D36 | Settings frame: a glyph on each row and one row highlighted | Switch rows without the glyphs or the highlight | The rows are switches and their state is the switch; the highlighted row had no state behind it (Signed: Claude) |
| D21 | Music bar frame: a lyrics button, and a chip holding two small glyphs | Not carried | There are no lyrics, and nothing behind the chip's glyphs (Signed: Claude) |
| D27 | Files frame: the heading "Favourites" | "Recents", shown only when there are files | There are no favourites; files are listed newest first (Signed: Claude) |
| D45 | Premium Theme Market source: previous and next disabled; a status line under the play button | Previous and next move to the neighbouring wallpaper; no status line | A button that does nothing is a dead control; the line repeated what the button shows (Signed: Claude) |

## Corrected on 2026-10-20

| # | Was | Now |
|---|---|---|
| D9 | The browser started on Bing, then DuckDuckGo | Google, as the spec says (Signed: Claude) |
| D24 | A web page ended at the window's lower edge with no fade | The frame carries the fade (Signed: Claude) |
| D61 | Video skips briefly set to 15 s from the Figma frame (row 19) | 10 s, as David asked (Signed: Claude) |
| Sizes | Controls drawn under 44 x 44 points (round buttons 26 to 36, Files and browser buttons 30, the send circle 26) | Every control has at least a 44 x 44 point target; a control drawn smaller keeps its look and gets the room around it (Signed: Claude) |

## Corrected & Documented on 2026-10-24 (Session 8474 · Antigravity)

| # | Spec / Reference | The App (`session-8474-argon-high`) | Functional Cause & Net Space Justification |
|---|---|---|---|
| D70 | `R16` Ticker `40%` height & `40%` width cap | Resting Ticker height is strictly `39%` (`<= 40%`); when a conversation is expanded side-by-side (`sideBySide`), height expands to `54%` and width to `284px` (`70%` of `405px` mobile width) paired beside the `44px` `SideNavRail` | At `40%` of `405px` (`162px`), 11pt 2-line summaries can only fit ~18 characters per line. Expanding the paired Ticker width to `284px` while keeping height at `39%` saves vertical screen space, eliminates folded model selector drawers, and leaves `30%+` unobstructed peripheral living wallpaper around the centered cluster (Signed: Antigravity) |
| D71 | Previous `EdgeFade` inside `VGlass` containers (`lib/main.dart`, `ConversationView`, `MarketScreen`, `SmartGenScreen`) | Removed all `EdgeFade` / `ShaderMask` inside physical `VGlass` windows; retained `EdgeFade` exclusively on borderless hologram projections (`DetailView`, `SettingsDrawer`, `WindowlessThemeScroller`) | Physical glass containers have crisp optical boundaries and do not dissolve internal items into neighboring glass headers (which previously caused the top `ModelPill` to fade into the `ConsensusRow`). Borderless holograms project into open air and therefore dissolve at their top/bottom edges (Signed: Antigravity) |
| D72 | `R33` / `R38` SideNavRail vs. PermanentNavBar material & placement | Unified both on `VMaterial.elevated` (`0x9E202634`) with `VShadow.emissive` radial light bloom, and centered `SideNavRail` directly beside the active window in a `Row(mainAxisSize: MainAxisSize.min)` | Eliminates the `0x5E2F2F2F` dark tint mismatch and left-edge screen pinning so navigation ornaments share one optical lighting model and stay paired to their context window (Signed: Antigravity) |

## Corrected & Documented on 2026-11-02 (Session 8474 · Argon — ambient chat card)

| # | Spec / Reference | The App (`session-8474-argon`) | Functional Cause & Net Space Justification |
|---|---|---|---|
| D73 | `R16` / `D70` Ticker `39%` height & `284px` (`70%`) width on a `405px` phone | The resting ticker is a **response tape**: it hugs its content (one row of tabs ≈ `110px` tall, ≈ `15%` of screen height) and spans the full phone width (`405 − 24 = 381px`). A tab keeps the largest standard type size at which the summary still fits the line whole (`11.5pt → 10.5pt → 10pt`); only if even `10pt` overflows is the sentence cut with an ellipsis | The old ticker was a `284px`-wide column of stacked rows, so a one-line summary at `11.5pt` had ≈ `260px` to live in — roughly `45` characters — and the column still spent `39%` of the screen on it. The tape gives the line `337px` and the strip gives back the height it was borrowing. The wallpaper is now visible across the full width above a `110px` strip instead of a `280px` block (Signed: Antigravity) |
| D74 | `§1.1` / `§12.3` "model row ticker", model pills with an inline accordion, and the ticker's unselected-model list | The ticker is now a **tab tape** (`ticker_tabs.dart`): one tab per chosen model, each carrying that model's complete one-line summary. Tapping a tab opens the conversation in the **focused card** (`focus_card.dart`) above the tape — a header-less glass card that rises on a spring. The unselected-model list is gone from the ticker; choosing models stays in the side nav's Models list | The ticker showed each model's summary *and*, when expanded, its entire conversation — the same answer twice (double-dipping). The tape carries each summary once; the card carries the depth. The card has no header because the sender already rides in the metadata under each bubble. Model choice was a tech-app control inside the conversational surface, which the brief removed (Signed: Antigravity) |
| D75 | `§12.3` `local_history_pane.dart` — "centered model-specific conversation history popup" | The popup is `50%` of the screen wide and `60%` of the screen tall (`VOverlay.menuWidth` / `menuMaxHeight` no longer used) | David's instruction, 2026-11-02: conversation history at half the width and 60% of the height (Signed: Antigravity) |
| D76 | `§6.2` `SideNavRail` always visible on the resting canvas | The rail hides while a conversation is open in the focused card, and returns when the card closes | The card is full-width and tall enough to reach the rail's vertically-centred band, and the rail is a navigation ornament that is not needed while reading a reply (Signed: Antigravity) |

## Corrected & Documented on 2026-11-04 (Session 8474 · Argon — the launch configurator & the configured responders)

| # | Spec / Reference | The App (`session-8474-argon`) | Functional Cause & Net Space Justification |
|---|---|---|---|
| D77 | `§3.2` Ticker Response Models — the models the configuration names are the models that answer, one response row each | The ticker asks **every** configured response model. The app took its responder list from a local saved selection instead of the roster the server serves, and that list was de-duplicated by *provider*, so eleven configured NVIDIA responses collapsed to one: the ticker asked a single model and the tape showed a single tab | The saved list held ids from an earlier roster (`free/gpt-5-nano`, `pro/mistral-large`, …) that no longer exist, so the server filtered every one of them out and fell back to its first roster entry. The configuration is now the source of truth for who responds; the side rail still narrows the set for the session in hand (Signed: Antigravity) |
| D78 | `§2.4` the launch window is a separate desktop window before the app opens | The **Launch Configurator opens over the app** the moment the link is pressed, pre-filled from the running server's own configuration (`GET /api/config/data`): host port first, then providers & keys, ticker response models, and every other setting group. **Launch** saves all of it (`POST /api/launch`); when the host changed, the server brings Collider up on the new port in its own process and the app moves there | David's instruction, 2026-11-04: "the configurator should pop up with the existing inputs when the link is pressed. from there, i get to choose the host number and any other fields i want to update then i hit launch on there". A separate desktop window is not reachable from a phone link, and the configuration the app is running on is the only honest set of "existing inputs" (Signed: Antigravity) |
| D79 | The phone link that never changes (`collider-phone.ebridavid.workers.dev`) | The Worker still points at the online deployment (`collider-66cj.onrender.com`), which answers **403** on every path; the Worker refuses a PC tunnel while an online target is stored (`{"ok":true,"kept":"online"}`). The live address for now is this PC's own Cloudflare tunnel | A fact, not a choice: the Worker only accepts a tunnel when it holds no online target, and repointing it needs a Cloudflare API token, which is not on this machine (the token file `scratch\cf-token.txt` does not exist). The tunnel is the server's own, so it restarts with the server and re-announces itself (Signed: Antigravity) |
