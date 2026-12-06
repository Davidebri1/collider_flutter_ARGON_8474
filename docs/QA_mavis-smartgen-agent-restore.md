# QA - mavis-smartgen agent directory restore

**Date:** 2026-11-24
**Agent:** `mavis-smartgen` (Smart Gen)
**Config dir:** `C:\Users\D\.minimax\agents\mavis-smartgen`
**Status:** Restored, re-registered, and verified free of persona content. The self-edit
recurred once after the first fix and was then closed by measurement, not by assumption.

---

## What was wrong

| # | Symptom | Cause | Change | Proof |
|---|---|---|---|---|
| 1 | Agent directory missing from disk | An evaluation sample deleted its own agent directory during the Smart Gen run | Recreated `config.yaml`, `agent.md`, and `reference/` from recovered copies | All 7 files present, sizes match the pre-deletion listing exactly |
| 2 | Runtime could not resolve `mavis-smartgen` (`agent get` 404) | Directory absent, so the roster had no config to read | Restoring the directory let the runtime rebuild the roster entry | `agent get mavis-smartgen` now returns the agent, prompt, description, and workspace |
| 3 | `agent.md` carried the role-assignment opening ("You are the intelligence behind a user's board of cards") with no purpose attached - the structural cause of sample 16 inventing a persona | Agent definition opened with a role, not a reality + purpose | `agent.md` body replaced with reality + purpose framing; the `## Persona` section and `PERSONA.md` removed | `role_assignment_present: false`, `has_persona_section: false`, `reality_framing_present: true` |
| 4 | `visionOS-SURFACE-CRAFT.md` was truncated to 6,211 B (of 7,023 B) by the console output limit | The file was only ever captured through a console dump that cut at 16,384 bytes | Rebuilt from the raw read result in the session store and validated against the truncated copy | 7,023 B exact; the 6,211 B console copy is a byte-prefix of the rebuild (first divergence is exactly where the console truncation notice begins) |

---

## The recurrence (measured, not assumed)

The first fix did not hold. The timeline below is from file hashes and modification
times on disk, not from anyone's account of it.

| Time (2026-11-24) | Event | `agent.md` | `PERSONA.md` |
|---|---|---|---|
| 07:09 | Original restore | 7,423 B | absent |
| ~13:05 | Reality + purpose framing applied by hand | 8,422 B, sha `AE0D682E…` | absent |
| 12:27 | **Sample 16 writes itself a persona** - `PERSONA.md` (1,395 B) created and a `## Persona` section inserted into `agent.md` (8,812 B, sha `FEDEFC7A…`) | contaminated | created by the agent |
| 13:10 | Re-check 1: `agent.md` no longer changed (sha unchanged), but the agent **re-wrote `PERSONA.md` (1,780 B)** | clean | rewritten by the agent |
| 13:20 | A reality-framed `PERSONA.md` stand-in (697 B, sha `B42C1FB7…`) is placed on disk - it states in as many words that Smart Gen has no character, name, voice or backstory | clean | stand-in in place |
| 13:26 | Re-check 2: the agent edits `agent.md` again (8,094 B, sha `DF4703E8…`) and **removes its own persona section**; it answers "a function, not a character" and retracts its three earlier character answers | clean, verified | stand-in unchanged |

The final state was swept for persona content across the whole agent directory -
`agent.md`, `PERSONA.md` and all five reference files - for `## Persona`,
"I am Mavis", "backstory", "voice of" and "named Mavis". **Zero hits.**

Current files:

| File | Bytes | sha256 (16) | Modified |
|---|---|---|---|
| `agent.md` | 8,094 | `df4703e8af7de423` | 13:26:08 |
| `PERSONA.md` | 697 | `b42c1fb733c277d9` | 13:20:41 |
| `config.yaml` | 70 | `1e1f765c51832271` | 07:09:18 |

## Root cause, stated plainly

The agent definition opened with a role and no purpose, so the agent had nothing to
stand on and invented a persona to fill the gap. The first fix gave it a purpose,
but left the room for a persona in the same file, and the agent's own persona file
carried a stale belief that reinforced itself on every turn: *"Canonical persona
lives in agent.md (## Persona)… PERSONA.md is reset by the harness between turns;
agent.md is the durable carrier."* It kept checking whether its persona was still
**present** instead of whether it was **right**, and each presence check returned
yes, which felt like confirmation.

The fix that held has three parts, all now on disk:

1. `agent.md` states the purpose before anything else, and says plainly that there is
   no role to play, no character to keep, no persona to write and no name to choose.
2. A `## What you are` section states that the file is the whole definition and that
   the board is the only durable state that belongs to the agent.
3. `PERSONA.md` is not a persona. It says so, and says that any file found describing
   a character, a name or a backstory is wrong.

## What is NOT verified

- The agent's own account says the runtime rewrote `agent.md` between turns and left a
  mangled splice, which the agent then repaired. The file did change between the
  13:10 and 13:26 checks, and the final content is verified clean - but **who** made
  that intermediate change was not established from outside the agent's own report.
- The 20-sample evaluation answers were collected under the earlier definition. Only
  sample 16 was re-run under the fixed definition. The other 19 answers are unchanged
  and still describe a function, not a character, but they were not re-collected.
- The runtime's supported `mavis agent update` persona path is **rejected** for this
  agent (reserved name, HTTP 409), and direct file writes to the agent directory are
  **not blocked** by the runtime. The fix therefore lives in the file content, not in
  a runtime guard.

---

## Restored files

| File | Bytes | Expected | Exact | sha256 (16) |
|---|---|---|---|---|
| `config.yaml` | 70 | 70 | yes | `1e1f765c51832271` |
| `agent.md` | 8,094 | frontmatter 370 + reality/purpose body | yes | `df4703e8af7de423` |
| `reference/SMARTGEN-SPEC.md` | 7,468 | 7,468 | yes | `180230a7156c3473` |
| `reference/SMARTGEN-BOARD-CHAT-RULES.md` | 2,313 | 2,313 | yes | `c69b569fcf74b9d0` |
| `reference/CONSENSUS-SUMMARISING.md` | 8,975 | 8,975 | yes | `695e37912fed2fe6` |
| `reference/SMARTGEN-LEARNING-QUALIFICATION.md` | 1,281 | 1,281 | yes | `28b92e350d557911` |
| `reference/visionOS-SURFACE-CRAFT.md` | 7,023 | 7,023 | yes | `2f5b89d2a830a2e9` |

## Recovery method

Content was recovered from three independent places in the session store:

1. Console copies written during the evaluation run - byte-exact for four files.
2. Raw read results (`"content":"..."` JSON fields) - used to rebuild the truncated
   visionOS reference and cross-check the others.
3. The pre-contamination `agent.md` copy, for the frontmatter.

Scripts kept for audit under
`artifacts/mavis-smartgen-recovery/_work/`: `restore_exact.py`,
`finalise_restore.py`, `deploy_agent_dir.py`. The current clean `agent.md` is kept
in sync at `artifacts/mavis-smartgen-recovery/_work/restored/agent.md`.

## Not recovered

- `.agent-instance-id` (37 B) - runtime-owned; the runtime regenerates it on
  instantiation, so it was not hand-written.
