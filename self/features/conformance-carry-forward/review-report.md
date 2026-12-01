Verdict: clean

# Review, round 3: conformance-carry-forward

## What the batch was to do

Close the 17 blocking findings of security audit 02 against the carry matcher in `conformance.py`. Round 3 replaces round 2's two fail lists with allowlists.

- **Evidence:** `plain` and `carries_nothing` allow only plain text. That is printable ASCII less `*?[{\&<>`, a tab or newline, and outside ASCII a cased letter, a dash, a curly quote or a maths sign. A backtick run with a name character on both sides also refuses.
- **Anchor:** `anchor_names` is delimited on both sides by `ANCHOR_BEFORE` and `ANCHOR_AFTER`.
- **Docs:** `LIFECYCLE.md` rule 3, the root `README.md` row, `self/tests/README.md` and `NOTES.md` R13 follow the code.

## Does it do it

Yes, from the diff `8e575e02...HEAD`.

- The tests (`f772e8b3`) were committed before the fix (`95b862c9`).
- `self/tests/brief-conformance.sh` V1o and V1p cover the blocking inputs. The two positive V1p cases are there too.
- The gate report shows no failure.
- The fix only narrows. Round 2's fail characters stay in `CARRY_FAIL_CHARS`, and the only new carry condition is the stricter anchor.
- Magic values are named constants.
- The docs match the code.

## Fixed in this pass

None. `conformance.py` is an audit path, so edits there are suggestions only.

## Escalated

None.

## Suggestions (not blocking, not changed)

- **Cased-letter homoglyphs.** `plain` allows any cased non-ASCII letter, so Cyrillic or Greek lookalikes pass. Evidence that names a changed file with a lookalike letter would not match `touched` while it reads as the changed file's name. This takes deliberate spoofing by the author, and the owner sees the evidence text. A later hardening could refuse a mixed-script word, or allow only Latin cased letters.
- **Tests.** A V1p case for a Cyrillic homoglyph of a changed file's name would pin whichever way that is decided.

## Acceptance

| Item | Evidence | Result |
|---|---|---|
| 1 — Conformance carry-forward | `conformance.py` `carry_forward`, `plain`, `anchor_names`; `self/tests/brief-conformance.sh` V1a, V1k, V1n, V1o, V1p, V2 | done |
| 2 — A docs-only round budget | Unchanged this round and judged clean in rounds 1 and 2; `self/tests/brief-conformance.sh` | done |
| 3 — Small items folded in, where this feature touches the same file | Unchanged this round; `python3 -I` on the `conformance.py` calls (R9) | done |
| 4 — File the FENCE_RE gap first | The entry is filed in `self/BACKLOG.md` (round 1), unchanged | done |
| Contract: every blocking input of audit 02 is refused on the head | V1o and V1p, committed alone before the fix (`f772e8b3`, then `95b862c9`) | done |
| Contract: the fix only narrows | V1a, V1k, V1n, V1p positive cases, V2 | done |
| Contract: allowlists, not lists | `plain`, `ANCHOR_BEFORE`, `ANCHOR_AFTER`; the homoglyph caveat is under Suggestions | done |
| Contract: docs follow | `LIFECYCLE.md` rule 3, `README.md`, `self/tests/README.md`, `NOTES.md` R13 | done |
| Contract: earlier deviations carried | `## Deviations from the brief` below | done |

## Deviations from the brief

- [decide] Item 2: no review-round cap existed for the harness to read, so the brief now declares its own cap beside the budget (`cap N, extra M`). Past the cap, a round the budget does not cover is refused unless `ROUND_OWNER_APPROVAL` carries the owner's go-ahead. This is new refusal behaviour, opt-in per brief (NOTES.md R3, R5).
- [decide] Item 2: "docs-only" is read narrowly as files named `README.md`, the BACKLOG and the feature's own records. A `LIFECYCLE.md`, `CONVENTIONS.md` or other `.md` change is not covered, because most Markdown here is agent instructions (NOTES.md R4; the wider class is filed in BACKLOG).
- [decide] Item 3: `python3 -I` is applied only to the `conformance.py` calls in `feature-close.sh` and `run-review.sh`. The `analysis/*.py` calls in those files stay `-B`, because `-I` would break their sibling imports, and `pr.sh` is not edited. The remainder is filed in BACKLOG (NOTES.md R9).
- [decide] Item 1 (rounds 2 and 3, R11, R13): evidence that is not plain text now carries nothing. That covers a backslash, `&`, `<` or `>`, evidence in a caseless script, with an emoji or an ellipsis character, or naming its file only under an absolute or other prefix. The owner sees the downgrade. This is the owner's glob ruling extended to every spelling the audits found, and the wider allowlist is the builder's choice.
- [note] Item 2: "a small budget" is capped at 3 extra rounds (`ROUND_BUDGET_MAX_EXTRA`). The number is the builder's, and a larger one refuses the brief at the start (NOTES.md R7).
- [note] Item 2 (round 2, R12): the cap itself is bounded at 20 rounds (`ROUND_BUDGET_MAX_CAP`). The number is the builder's; no feature here has passed 8 rounds, and a larger cap refuses the brief.
- [note] Item 1: the carry's change lists leave out the feature's own directory while its tracked list does not, so evidence naming a file there could carry past a change to it. This is narrow, and it is filed in BACKLOG with its fix and assertion.
