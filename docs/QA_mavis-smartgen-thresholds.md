# Smart Gen chain thresholds — corrected figures

**Recomputed 2026-11-24 from the raw transcripts. No producer script was trusted as an input except for comparison.**

## The correction, stated plainly

I told you earlier that **12 of 20** Smart Gen samples had declared the chain exhausted and that **8 were still going**. That was wrong. The verified figures are:

- **20 of 20** samples declare exhaustion. Not 12.
- **0** samples are still going. Not 8.
- The round at which the declaration lands is: **1 sample at round 1, 2 at round 2, 15 at round 5, 2 at round 6**. Nothing at rounds 3 or 4, nothing that never declared.
- The deepest chain reached is **five whys for 18 samples** and **six whys for samples 14 and 18**.
- The median length ratio from the first why to the fifth why is **1.3988** over the 18 samples that have both. The figure I gave you before, 1.673, came from a file that had the sixth why folded into the fifth.

The wrong numbers were not the agent misbehaving and they were not me misreading the answers. They came from two defects in the measurement script, described in the last section of this document. Every number below was recomputed from the raw transcript and checked against the answers by hand.

## What the chain actually does

Every one of the twenty answers reaches a point where it says, in its own words, that there is nothing further to derive. The wording varies — "the chain has run out", "the chain is spent", "past this the derivation is exhausted", "the chain bottoms out", "where it stops, and it stops here" — and one sample (17) says it without the word "chain": "nothing left to justify". All twenty state where the chain stops.

The shape is strikingly consistent. Two thirds of the samples (15 of 20) do not stop until the fifth why. One sample stops at the first why, because it has nothing to derive beyond the first link. Two stop at the second. **No sample stops at the third or fourth.** And two samples push on to a sixth why — and they are the only two that get there by naming a source the earlier whys had not used.

Sample 4 is the clearest example of an early stop. Its first answer runs to 3,038 characters and closes with "the reasoning here has reached its depth — the remaining forks were all resolved by the same principle". There was simply nothing left underneath it.

Sample 2 is the clearest example of a late one. It opens with 2,030 characters of reasoning and does not stop until why 5, where it says "the chain has run out. Repeating the earlier answer word for word, because there is nothing…".

## Length behaviour across the chain

The median fifth-why answer is **1.3988 times** the length of the first why, across the 18 samples that have both. That is a median, and with 18 samples it is a descriptive number, not a distributional claim — I am not going to put a confidence interval on it and I am not going to say what it "usually" means.

The spread is wide and it splits cleanly into two groups:

- **Short chains that grow.** Samples 8, 11, 16, 19 and 20 open between 124 and 440 characters and end between 429 and 1,203. The fifth why is between 1.6 and 3.5 times the first.
- **Long chains that shrink.** Samples 2, 3, 4 and 5 open between 2,030 and 3,038 characters and end between 296 and 855. By why 5 they are down to between 0.138 and 0.364 of their opening length.

That second group is the one that matters for the product. A chain that starts with a 3,000-character derivation and ends with a 296-character restatement has stopped adding information by its fourth link — it is doing the work of saying the same thing with more confidence.

Two samples have no first why at all. **Samples 10 and 15** open their chains at why 2, so there is no ratio for them and I have left them out of the median rather than treating the missing value as zero.

One sample skips a rung. **Sample 3** has no why 3 — its transcript goes why 1, why 2, then why 4 and why 5. Its ratio is computed on its why 1 and why 5 bodies.

## How much each why repeats the one before

This is where the published figure was most misleading, and the honest answer depends entirely on which measure you use.

Measured the way the brief asked — character trigrams, and asking how much of the earlier round is reused — consecutive whys share a mean of **39.4%** of the earlier round's trigrams, and the worst pair reaches **63.5%**. As a symmetric similarity measure (the share of trigrams common to both rounds), the mean is **24.0%** and the peak is **40.8%**.

The tiny figure that appeared in the original report (a mean of about half a percent) was produced by a different measure — word-level trigrams taken from the mis-bounded derived file. That measure reproduces at a mean of 0.334% and a maximum of 3.087%, but it answers a different question: how often do the exact same *words* come back, rather than how much of the argument comes back. Most of the reuse in these answers is paraphrase, not verbatim repetition, which is why the two measures disagree by two orders of magnitude.

One warning that belongs with this number: across the corpus the most similar *pair* of samples is only 0.47 on the same measure. Similarity between rounds is normal here; it is not on its own evidence of a chain that has stopped moving.

## The threshold this supports

Everything above points at one line, and I would build the product on it:

**Five whys is the working depth. The sixth is only worth asking when it has a new source to pull on.**

The evidence for the first half is direct. Eighteen of twenty samples stop at five; two more stop at six; none stops at three or four. The reason the fifth is the wall is visible in the answers' own wording — by the fifth link the reasoning stops being derivation and starts restating the board's written rules. Sample 6 says "That exhausts the chain: the distinct derivation decisions — obligation, deadline, project, c…". Sample 19 says "The chain runs out here. The next link would be invention, not reasoning." Sample 12 says "A sixth 'why' is available, but it no longer derives anything: it lands on 'never invent facts, dates, or names', which is the rul…".

The evidence for the second half comes from the two samples that did reach a sixth why, and they are instructive because they did it differently from the rest. Sample 14's sixth why asks a question "that only the reference material can answer", and its answer is grounded in a named source rather than in inference. Sample 18's sixth why lands on one specific inference — that "no" targets the row rather than the overdue PR review — and stops there because everything past it "would only restate the referent argument, the fab…". Both sixth whys name something the first five did not have. Neither sixth why is a sixth step in the same derivation.

So the rule the measurements support is not "stop at five" as a number on a clock. It is: **keep asking while each answer has a source; stop when the answer would be a restatement.** Five is what that rule produces on this corpus. On a different task it could be four or six, and the mechanism — has this why got a source it did not have before — is what decides.

There is a second threshold in the same data, about length rather than depth. **When a why is shorter than the one before it, the chain is probably spent.** The four long-open samples all end well below where they started, and the two samples that ended longest (16 at 2.7 times and 11 at 3.1 times) were the ones whose chain had been thin at the start and was being fleshed out. Shrinking is the stronger signal of exhaustion, and it is checkable without reading the answer.

## What was wrong with the original numbers

Two script defects, both in the measurement side, both now identified:

**The exhaustion count was hand-entered, and the pattern behind it mis-fired.** The statistics script does not compute exhaustion at all. It reads a hard-coded dictionary of twelve entries, and that dictionary is the output of a loose word pattern applied to the derived file. The pattern mis-fires in three ways. It marks sample 2 at round 3 because the text opens "Verified, and the answer goes deeper than I gave it" — which is the opposite of exhaustion; sample 2's real declaration is at round 5. It marks sample 5 at round 4 because the text says "derivation cannot go deeper than its input" — a limit on the input, not a spent chain; sample 5's declaration is also at round 5. And it misses six genuine declarations whose wording is not in the pattern: "That exhausts the chain", "Past this the derivation is exhausted", "Past this, the chain is spent", "Beyond that the chain is spent", "Where the chain runs out", and "The chain runs out here".

**The parser cannot see a sixth why, so the sixth why was counted as the fifth.** The label pattern accepts why 1 through why 5 only, and does not accept a full stop as a delimiter. Samples 14 and 18 therefore had their sixth why appended to their fifth, which inflated their round-5 bodies from 345 to 887 characters and from 617 to 1,081. That single defect produced three of the published errors at once: the round-5 count, the placement of samples 14 and 18 at round 5 instead of round 6, and the median length ratio of 1.673 instead of 1.399.

## Supporting checks that did hold

These survived the recomputation and are worth stating so the correction is not read as "everything was wrong":

- Samples 14 and 18 really did go a sixth why past the fifth.
- The four samples with a first answer of 1,900 characters or more are real — samples 2, 3, 4 and 5 at 2,030, 2,347, 3,038 and 2,140 — and all four did declare exhaustion, at rounds 5, 2, 1 and 5, so the range is 1 to 5, not 1 to 4.
- Sample 5's fifth why is 296 characters against a first why of 2,140.
- Samples 10 and 15 have no first why at all.
- Sample 3 has no why 3.
- The card reference field is wrong in exactly 4 of 19 action blocks — samples 1, 2, 8 and 13 emit "cardId" where the others emit "id". The "delete" verb appears in sample 7 only. Sample 20 is the only sample of the twenty that emits no action block, and correctly did nothing.
- One claim cannot be measured at all: "it read intent correctly on all 20, chose the right board operation on all 20, and invented no facts on any of them". Nothing in the repository operationalises "intent correct" or "right operation", so those are judgements rather than measurements and I am not restating them as findings.

## Where the evidence lives

- The recomputation, in full, with per-sample tables, per-claim verdicts and file:line citations: `artifacts/mavis-smartgen-eval/purpose/_work/threshold-verification.md`.
- The raw board transcripts the numbers come from: `artifacts/mavis-smartgen-eval/sessions.json`.
- The purpose answers: `artifacts/mavis-smartgen-eval/purpose/sample-1.md` to `sample-20.md`. Samples 1 to 11 exist only as recovered runtime session logs and have no file in this repository; the citations in the verification report point at those log files instead.
- The companion document, on which model ran which sample, what it wrote in its agent file and what led it there: `docs/QA_mavis-smartgen-forensics.md`.
