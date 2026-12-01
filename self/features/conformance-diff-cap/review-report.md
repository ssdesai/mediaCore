Verdict: clean

# Review: conformance-diff-cap (round 2)

## What the batch was supposed to do

Raise `run-review.sh`'s `CONFORMANCE_DIFF_MAX_BYTES` — the most diff bytes the conformance
prompt carries — from 400000 to a value derived in its comment from the executor's context
window, so a diff of at least ~1.2 MB reaches the check whole, keep the cut unchanged past the
new cap, and add a `self/tests/` check that exercises the cut from both sides. Round 2's only
new commit fills the feature README.

## Whether it does it

Yes.

- `run-review.sh:168` sets `CONFORMANCE_DIFF_MAX_BYTES=1500000`. The comment above it gives the
  arithmetic: a 1,000,000-token window, minus 400,000 tokens kept for the fixed text, owner
  brief, rulings, item list, `--stat` and reply, leaves 600,000 tokens. At 2.5 bytes a token
  that is 1,500,000 bytes, and the multiplication is correct. 2.5 bytes a token is a cautious
  figure for code, below the 3–4 bytes a token the comment says real diffs have run at.
- `build_conformance_prompt` is unchanged apart from the constant's value. The comparison is
  at `run-review.sh:360`, the truncation message at `:361` and the `head -c` cut at `:400`.
  `feature-close.sh` and `conformance.py` are not in the diff.
- `self/tests/brief-conformance.sh` Z1a–Z1d read the cap from the real `run-review.sh` with
  `sed` rather than restating it:
  - A 1,223,681-byte diff reaches the prompt whole: it ends with the tail marker and has no
    cut line.
  - A 1,631,524-byte diff is cut: the prompt has the exact truncation line and no tail
    marker, at most the cap's bytes follow the line, and the `--stat` still names the file.
  - All four checks are green in `self/gate-report.txt`, and the gate passes.
- `LIFECYCLE.md` describes the cap as a circuit breaker sized from the window, without
  restating the number. Outside the feature folders, no README or doc still quotes 400000.
  The only other hits are the new comment's "400,000 tokens" and "400 KB".
- The header of `brief-conformance.sh` and `self/tests/README.md` both list Z1.
- The feature README has no template text left. Its goal paragraph and excluded list are true
  of the diff.

## Fixed in this pass

- `self/features/conformance-diff-cap/README.md`: the plan table listed only round 1. The
  harness had already added round 2's three plans to the manifest's `plans`, so I added
  matching rows for `02-audit-opus`, `02-conformance-opus` and `02-review-opus`. This file is
  not under an audit path.

## Escalated to the next round

None.

## Acceptance

| Item | Evidence | Result |
|---|---|---|
| 1 — Raise the conformance cap | run-review.sh:158-168 (1500000, arithmetic in comment); brief-conformance.sh Z1a–Z1d green in self/gate-report.txt | done |
| Contract: cap ≥ 1200000 with correct, non-optimistic arithmetic in its comment | run-review.sh:160-168 | done |
| Contract: comparison, truncation text and `head -c` cut unchanged | run-review.sh:360-361, :400; diff touches only the constant and its comment | done |
| Contract: test of the cut both sides, cap read from real run-review.sh, listed in header and tests README | self/tests/brief-conformance.sh Z1a–Z1d; self/tests/README.md Z1 entry | done |
| Contract: feature README has no template text and is true of the diff | self/features/conformance-diff-cap/README.md | done |
| Contract: no other behaviour change (feature-close.sh, conformance.py, prompt text) | `git diff origin/main...HEAD --stat` | done |
| Contract: ./self/gate.sh passes | self/gate-report.txt | done |

## Deviations from the brief

None
