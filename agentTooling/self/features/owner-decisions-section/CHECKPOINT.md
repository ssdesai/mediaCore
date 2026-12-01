# Checkpoint: owner-decisions-section

status: committed
updated: 2026-11-22T02:33:06Z
gate: === gate: done — all checks passed ===

Round 2: the rework of the security audit's findings F1 and F2
(`escalations/01-audit-opus.md`), reviewed by `review/incomplete/02-review-opus.md`.

## Slices
- [x] round 1 — built, gated, reviewed clean, audited escalated (see `git log`)
- [x] acceptance tests — `self/tests/owner-decisions-section.sh` U10 (7 red, expected: C11,
      C12 twice, C20, C50 twice, a fence info string; C8, C9, C42, C44, C48 were green since
      round 1's review fix), committed alone as `owner-decisions-section: round 2
      acceptance tests`
- [x] 1. `conformance.py`: every non-blank line of every deviations section classed on
      its own (`deviation_lines`, `find_sections`, `reads_none`); `deviation_entries` and
      `opens_with_class_tag` are gone
- [x] 2. `run-review.sh` prompt, both variants: one deviation per line, unwrapped; a
      further line without its own `[note]` holds
- [x] 3. docs: NOTES.md R4 rewritten and R18–R23 added, `self/tests/README.md` row (U10),
      LIFECYCLE.md rule 4, the root README's `conformance.py` entry
- [x] the audit's C1–C50 and eighteen more probes re-run from the scratchpad: all as
      expected (NOTES.md → "Checked by hand")
- [x] gate — `./self/gate.sh` on the round-2 tree, exit 0, no check failed; `shellcheck`
      is not installed here and was the one `skip`
- [x] committed as `owner-decisions-section: round 2 — every deviations line classed on
      its own`; not pushed

## Learned
- `self/tests/owner-decisions-section.sh` U1f expected a wrapped `[note]` (`rev-wrapped-note.md`)
  to be unheld; the round-2 rule holds it (audit input C12), so that expectation moved.
- Stateless classing needs no fence tracking: `split_sections` already keeps a fenced
  heading inside its section, and an unclosed fence pulls later sections in, where their
  lines are classed too.
- ORCHESTRATION.md, AGENT_PLANS.md and the templates' READMEs speak of "lines", never of
  entries: they needed no edit.

## Resume
- `git status --short`; `git log --oneline decbb30..HEAD`
- green when last run: `bash self/tests/owner-decisions-section.sh`, `brief-conformance.sh`,
  `owner-brief-scope.sh`, `held-pr-no-merge-request.sh`, `security-audit.sh`;
  `python3 -m py_compile conformance.py`; `bash -n run-review.sh`
- the gate: `GATE_RESUME=1 ./self/gate.sh` (about 25 minutes, in the background); its
  verdict line goes in `gate:` above, then commit at status `committed`
