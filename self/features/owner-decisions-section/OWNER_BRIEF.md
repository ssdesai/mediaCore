# Owner brief — owner-decisions-section

The owner's request (2026-11-21): fix the design causes of the `self/BACKLOG.md` items one at a
time, cleanly. This is the second half of the `[deviations]` redesign (the first,
`held-pr-no-merge-request`, #180, made the close never request a merge for a PR that waits for
the owner). Research in the coordinator's session found that one `[deviations]` mark now means
three things — a reviewer's note, an item cleared by an owner ruling, and security-audit
findings left open at the round cap — and that most marked lines were already decided or were
bookkeeping, so the mark has become noise the owner answers with one word per batch.

## 1. A "Needs your decision" section, written by the harness, is the only thing that holds a PR

The PR body opens (after the acceptance table) with a `## Needs your decision` section composed
by the harness, never copied whole from a report. Each line is tagged by kind: `audit finding`
(open at the cap), `ruling` (each `rulings.md` row, with the ruling, its reason, the
conformance check's and the review's own answer, and the commit's provenance labelled
self-reported), `reviewer: decide` (item 2). It reads `None` when empty. Only this section
being non-empty marks the title `[deviations]` and holds the PR (#180's hold).
`## Deviations from the brief` stays below it as notes. Assertion: a close whose only non-empty
input is a reviewer `[note]` line opens an unmarked PR and, under `PR_AUTO_MERGE=1`, requests
the merge; each of the three kinds alone marks and holds.

## 2. Owner ruling: a reviewer's deviation holds only when the reviewer classes it `[decide]`

Owner's words, 2026-11-21: "I say when reviewer marks decide." This reverses the 2026-11-19 rule
that any non-empty deviations section waits for the owner. The review prompt asks each
deviation line to open `[decide]` or `[note]`; `[decide]` means the work does something
observably different from the brief's words, or adds behaviour the brief did not ask for, and
no recorded ruling covers it. A line with neither tag reads as `[decide]`; a missing section
on a feature with an owner brief still holds. `[decide]` lines are copied into the section of
item 1; `[note]` lines and conformance's out-of-scope files are notes only. This loosening is
the owner's decision and is not a regression.

## 3. The deviations notes drop what the harness itself requires

Conformance's out-of-scope listing omits the repo's BACKLOG file, and the review prompt says
what the section is not for: items `rulings.md` records (the harness lists them), BACKLOG
entries, test ids and fixtures, cosmetic edits.

## 4. The docs and the orchestrator rule follow

`LIFECYCLE.md`, `ORCHESTRATION.md` → "Rules" (an orchestrator never merges a PR whose
"Needs your decision" is not `None` without the owner's typed word in its own session, and puts
that section to the owner verbatim; a PR with notes only merges under the standing rule and
the notes are quoted in the orchestration record), `README.md`, every README of a folder
touched, and `self/BACKLOG.md`.

## 5. A ruling's text cannot hide the section

Every ruling cell the PR body renders is escaped (or code-spanned) so that HTML in a cell —
`<!--` above all — cannot hide the conformance answer, the provenance or any later section;
the check's answer and provenance come before the free-text cells. Closes the `self/BACKLOG.md`
entry "A ruling's free text can hide the PR listing that makes it visible". Assertion: a
ruling whose Reason is `docs are enough <!--` yields a PR body in which every later line and
section still renders.

## Scope

- **Owned:** 1, 2, 3, 4, 5.
- **Not owed:** a count in the title or a renamed prefix, a `pr.sh` template-version bump,
  labels or draft PRs, proving a ruling's provenance, dropping rulings on items both checks
  call done from the hold, the audit's per-PR / periodic split — later features.
- **Process:** starting the feature, the gate, the review, the close.
