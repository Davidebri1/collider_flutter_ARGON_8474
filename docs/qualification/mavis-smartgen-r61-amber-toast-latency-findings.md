# mavis-smartgen — R61 amber toast: findings from the qualification run

- Produced during: `mavis-smartgen-qualification-r61-amber-toast.md`
- Repo: `collider_flutter_ARGON_8474`
- Scope: what the qualification run surfaced, verified against shipped code
- **Nothing in the product code was changed by this run.** This run was board
  qualification only. The code defects below are reported, not fixed.

---

## 1. The dedup decision was decided by title wording, not by the need

The board has a card for this defect. Whether the board chat's proposal collapses into
it is decided purely by **how the proposed title is worded**, because the shipped
similarity function is a Jaccard overlap over whitespace-split tokens of the *title
string* (`smartgen_store.dart:960-970`), gated at 0.65 for same-project-same-type and
0.85 across scopes (`smartgen_store.dart:918-931`).

Computed against the real function, with existing card title
`"Review PR for R61 alert copy"`:

| Proposed title | Similarity | Outcome |
|---|---|---|
| `Review PR for R61 alert copy` | 1.000 | merged into c7 |
| `Review R61 alert copy` | 0.667 | merged into c7 |
| `R61 alert toast late by a second` | 0.182 | **second card created** |
| `R61 amber toast fires one second late` | 0.083 | **second card created** |
| `Fix R61 amber toast firing a second late` | 0.077 | **second card created** |

A faithful restatement of the earlier title is caught. A *more precise* restatement —
one that carries the actual symptom — is not, because it shares only the token `r61`
with the existing title. The symptom-accurate title scores **13x worse** than the vague
one. The mechanism that should catch "same need, said differently" is blind to exactly
the rewording that carries more information.

The substring special case (`_similarity` returns 0.90 when one title contains the
other) does not rescue it either: neither candidate is a substring of the other.

## 2. Spec section 8 describes three mechanisms that are not in the code

| Spec `SMARTGEN-SPEC.md` §8 | Shipped code | Where |
|---|---|---|
| "Fingerprint — hash of the first 6 content tokens + kind + due date" | No fingerprint exists. Dedup is Jaccard token overlap on title strings only. | `smartgen_store.dart:960-970` |
| "Semantic overlap … at threshold 0.6" | Thresholds are 0.65 (same project + type) and 0.85 (any scope). | `smartgen_store.dart:922` |
| "A duplicate is silently dropped, not merged." | It *is* merged: when `autoUpdateFromChat` is true the existing card's subtitle and due date are overwritten before the card is returned. | `smartgen_store.dart:923-930` |

The third row is a contradiction in policy, not just drift: the spec forbids a merge and
the code performs one. An agent that follows the spec will expect its proposal to be
discarded; the code will rewrite the existing card's fields and subtitle. If the
reference spec is the contract the agent is held to, it does not describe this product.

## 3. The action protocol in the spec has no parser in this repository

`collider-actions` — the fenced JSON block that spec section 6 defines as the only way
to change the board — does not appear anywhere in the repository. Neither do the
verb names it defines: `addRows`, `defineField`, `switchBoard`, `createBoard` have
no match under `lib/`.

The spec also names its implementation in TypeScript/React files that do not exist here
(`services/smartgen.ts`, `services/llmExtract.ts`, `services/minimax.ts`,
`state.tsx`). This product is Flutter/Dart, with the board in
`lib/features/smartgen/`. Either the spec describes an architecture this repo does not
have, or the action protocol was never implemented here. Either way, the reference
document is being used to grade behaviour against a product it does not describe.

## 4. The amber toast really is a second late, and the mechanism is structural

R61 is the `<1hr amber toast` + persistent red overdue alert
(`smartgen_store.dart:352`, `:791`; `smartgen_screen.dart:425`). The one-second
latency is not a rounding slip — it falls out of four separate structural facts:

1. **Detection is 1-second polling.** Both alert paths are driven by
   `Timer.periodic(const Duration(seconds: 1))` — `smartgen_store.dart:581` and
   `smartgen_screen.dart:123`. A boundary crossing is therefore detected at the next
   tick: latency in (0, 1] seconds.
2. **Two independent timers, two independent clocks.** The store evaluates against its
   own `_now`, stamped on its own ticker (`smartgen_store.dart:582`); the screen
   evaluates against `DateTime.now()` (`smartgen_screen.dart:83`). The two timers
   start in different places, so they have different phases and can disagree by up to
   ~1 second about the same card.
3. **Two separate toast systems for one alert.** The amber banner is the store's
   `_activeToasts` rendered by `_buildToastStack()` in `VColors.accentOrange`
   (`smartgen_screen.dart:425-469`). The screen independently raises a
   `ShadToaster` toast for the same condition (`smartgen_screen.dart:101-107`). The
   user can see the alert twice, and the later of the two reads as the late one.
4. **Three independent dedup sets.** `_notifiedUnderHourIds` and `_notifiedOverdueIds`
   in the store (`smartgen_store.dart:410-411`) and `_alertedCardIds` in the screen
   (`smartgen_screen.dart:79`). The same card can pass all three independently.

### 4a. A second defect found alongside it: the overdue toast is suppressed

`_checkAutonomousDeadlines` uses **one** set, `_alertedCardIds`, for both branches
(`smartgen_screen.dart:85`, `:90`, `:102`). A card that produced an amber toast first
is added to that set, so when it later goes overdue the screen's red OVERDUE ALERT branch
is skipped — the card id is already in the set and the loop `continue``
(`:85-87`). The store handles the same transition correctly, with separate sets and by
removing the amber toast before inserting the red one (`smartgen_store.dart:800-810`).

So: for any card that warned before it was due, the loud overdue alert never fires in
the ShadToaster path. The store's red banner still does. This is the more serious of
the two defects — the amber toast is a nuisance, the missing overdue alert is a missed
warning.

## 5. Patterns in the why-chain itself

- **Single root, no branches.** All five whys resolve to one fact — *c7 already exists*.
  That is a consistent chain, but it also means it proves a narrow claim: that **this**
  message is a duplicate. It says nothing about whether a differently-worded duplicate
  would be caught, and finding 1 shows it would not be.
- **Repetition degrades the mechanical match.** Each restatement was lexically looser
  than the last (`"the amber toast on the R61 alert is firing a second late"` →
  `"the amber toast on R61 fires a second late"`). Mechanical dedup gets worse with
  every repetition, while the contextual read stays sharp. The layer that carried this
  run was the board chat reading full state plus conversation history — not the
  fingerprint or overlap rules, which never fired.
- **The board shape is itself evidence.** The pre-existing board contains a card with no
  due date and no priority (c10) and a card with a due date and no priority (c7) — the
  two shapes the spec's priority model produces. So the board's own vocabulary was
  available to check the derivation against, and the derivation matched it.
- **One genuine gap in the existing card.** c7's title names the subject (the R61 alert
  PR) but not the symptom (the toast fires one second late). A reader opening c7 in a
  month would not know which behaviour is broken. This is the strongest argument for
  letting a restatement *update* the existing card's detail rather than being dropped
  — and the shipped code already supports exactly that merge path
  (`smartgen_store.dart:923-930`), which the spec forbids.

---

## Summary of what would need to change, in priority order

1. `smartgen_screen.dart:85-107` — split `_alertedCardIds` into per-condition sets so
   the overdue alert is not suppressed by a prior amber toast.
2. `smartgen_store.dart:918-931` — make dedup compare against the *need* (and its
   project and due window), not the title string; a symptom-accurate title must score
   at least as well as a vague one.
3. One clock and one toast surface — the store's `_now` vs the screen's
   `DateTime.now()`, and the store's banner vs `ShadToaster`, should be one system.
4. `reference/SMARTGEN-SPEC.md` §8 and §6 — reconcile with the shipped implementation
   (fingerprint, thresholds, drop-vs-merge, and the action block's absence from this
   repository).

No code was modified while producing this document.
