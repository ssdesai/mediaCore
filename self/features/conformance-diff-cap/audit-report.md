Verdict: clean

# Security audit 02 — conformance-diff-cap

**Round:** later round. `git log --format=%H -- self/features/conformance-diff-cap/audit-report.md`
printed `3ce73040be360ac85aa2067a5b9abd3b3c6ece8f` ("review round 1"). That commit holds audit
01, which was `Verdict: clean`. Its parent, `a7c710c9b3c0eb78b70ea1f417c35f1becae73f6`, is the
prior round's head.

**Earlier blocking findings to re-run:** none. Audit 01 was clean and had no blocking
findings, and the feature has no `escalations/` directory.

**The fix's own diff:** the audited file is `run-review.sh`.
`git diff a7c710c..HEAD -- run-review.sh` is empty. The three commits since the prior head
(`3ce7304`, `25cf5be`, `722668d`) change only these files:
- `LIFECYCLE.md`, prose only;
- the feature directory: README, reports, review plans, usage, timing.

They do not change `run-review.sh`, `hooks/` or `.claude/settings.json`. This round's scope
therefore holds no changed rule to attack. The rule audit 01 attacked is the conformance-prompt
diff cap, `CONFORMANCE_DIFF_MAX_BYTES` 400000 → 1500000. Its code on this head is
byte-for-byte the code audit 01 attacked.

## Inputs tried

| # | Input | Head (HEAD) | Prior round's head (a7c710c) |
|---|---|---|---|
| 1 | `git diff a7c710c..HEAD -- run-review.sh` | — | empty: no change to the audited file |
| 2 | `git archive` of both trees into the scratch directory; `sha256sum run-review.sh` | `77d518f3…d67f` | `77d518f3…d67f` (identical; `cmp` exits 0) |
| 3 | `grep '^CONFORMANCE_DIFF_MAX_BYTES='` | line 168: `1500000` | line 168: `1500000` |
| 4 | `diff -r hooks/` and `.claude/settings.json` between the copies | identical | identical |
| 5 | `bash -n run-review.sh` | syntax OK | — |

The script is `/tmp/plan-capture.bqQktn/scratch/cmp.sh`. Audit 01's 19 boundary inputs covered
the cap at 400,000, at 1,500,000, at sizes just inside and just outside each, at the excluded
feature path and at a sibling path. They do not need to be re-run, because this head's code
is identical to the code they ran against.

## Findings

None.

## Non-blocking findings

None new in this round. Audit 01's single non-blocking finding still stands. It is flagged
`pre-existing capability`, by the writer rule. The input is implementer-written text placed
after byte 400,000 of a diff between 400 KB and 1.5 MB, aimed at steering the tool-less
conformance executor. That text now reaches the executor uncut. On the base the same
implementer gets the same outcome with any diff under 400 KB. The fix that would close it is
to fence the diff as data and repeat the instruction after the diff. It is to be filed in
`self/BACKLOG.md` as a `conformance-diff-cap: backlog` commit after the clean verdict, if that
commit has not already been made.

No blocking findings.
