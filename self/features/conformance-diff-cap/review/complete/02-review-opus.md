# 02 — review: conformance-diff-cap

Round 2. Round 1 came back clean; since then the only commit is
`conformance-diff-cap: fill the feature README`, which replaces the template text of
`self/features/conformance-diff-cap/README.md` (the close refused it unfilled). Judge the
whole diff again against the owner's request (`OWNER_BRIEF.md`, item 1) and the contracts
below, and check that the README's prose is true of the diff. "No findings" is a legitimate
verdict: say so plainly when the diff holds every contract.

## What the feature was supposed to do

Raise `CONFORMANCE_DIFF_MAX_BYTES` in `run-review.sh` — the most diff bytes the conformance
check's prompt carries — from 400000 to a value sized from the conformance executor's real
context window, so that a diff of at least ~1.2 MB reaches the executor whole. The
constant's comment must derive the number: the window in tokens, the bytes per token
assumed, and the headroom left for the prompt's fixed text, the owner brief, the review
tables, the `--stat` and the reply.

It stays a circuit breaker. A diff past the new cap is cut exactly as today: the prompt
carries the same truncation line (`THE DIFF BELOW WAS CUT AT <cap> BYTES (it is <n> bytes
whole). …`), the diff is cut with `head -c` at the cap, and `--stat` still lists every
changed file.

A test under `self/tests/` must exercise the cut, since none did: a diff past the cap is
cut and its prompt carries the truncation line; a diff under it (of at least 1.2 MB) is not.
Any README, `LIFECYCLE.md` text or feature record outside other features' folders that
quotes 400000 is updated.

Excluded: no override flag on the close (`feature-close.sh` is unchanged), no change to how
`partial` is judged (`conformance.py` and the prompt's judging rules are unchanged), and no
edit under another feature's folder or under `.claude/`.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff.

## Contracts to hold it to

- `run-review.sh`: `CONFORMANCE_DIFF_MAX_BYTES` is at least 1200000, and its comment states
  the arithmetic (window tokens × bytes per token, headroom) that gives the number; the
  arithmetic is right and the bytes-per-token figure is not optimistic for code.
- `build_conformance_prompt`: the comparison, the truncation message's text and the
  `head -c` cut are byte for byte as before, but for the constant's value.
- `self/tests/brief-conformance.sh` (or a new `self/tests/` file run by `self/gate.sh`):
  checks that a diff past the cap is cut, the prompt carrying the truncation line and not the
  diff's tail, and that a diff of at least 1.2 MB under the cap reaches the prompt whole with
  no truncation line; the cap is read from the real `run-review.sh`, not restated. The
  test's header and `self/tests/README.md` list the new checks.
- `self/features/conformance-diff-cap/README.md`: no template text left; its goal paragraph,
  plan table and excluded list are true of the diff.
- No other behaviour changes: `feature-close.sh`, `conformance.py`, the prompt's other text.
- `./self/gate.sh` passes.

## Verdict
