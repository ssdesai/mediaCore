# orchestration-classifier-gaps — cost and waste report

Generated 2026-11-30T16:49:35.529795+00:00.

Profile: cloud — where the feature was started (env-profile.sh).
Gate: green — the base gate at the start (green, or skipped: --no-gate or no gate script).

## Cost

| bucket | usd | % of total |
|---|---|---|
| planning | $0.0000 | 0.0% |
| build | $11.8394 | 64.1% |
| verify | $0.0000 | 0.0% |
| review | $6.6253 | 35.9% |
| **total** | **$18.4647** | 100.0% |

Built direct (`AGENT_DIRECT.md`): build is the implementer's transcript(s), $11.8394, read from `planning.json`; there are no build plans, and the coordinator's minutes on the brief are not separated from it.

cost per plan: $2.0516  
cost per file touched: $1.4204

## Time

| bucket | minutes | usd | usd per minute |
|---|---|---|---|
| build: implementer | 458.1 | $11.8394 | $0.0258 |
| verify | 0.0 | $0.0000 |  |
| review | 12.4 | $6.6253 | $0.5328 |
| **total** | **470.6** | **$18.4647** | $0.0392 |

The implementer's minutes are its transcript span — its working time, since a delegate runs start to finish. Verify and review minutes are summed over plans; the wall clock below is the review runner's own record.

Wall clock, as the runner saw it: **324.0 min** from 2026-11-30T11:25:36+00:00 to 2026-11-30T16:49:34+00:00, PR opened 2026-11-30T16:49:34+00:00.
Passes: review 12.8. Gates: 0.0 min over 0 run(s). Plans as timed by the runner: 18.0 min over 9 run(s).

## Rounds

| round | build usd | build min | verify usd | verify min | review usd | review min | review plan | verdict | escalation brief |
|---|---|---|---|---|---|---|---|---|---|
| 1 | $11.8394 † | 458.1 † | $0.0000 | 0.0 | $3.7385 | 8.6 | 01-review-opus | clean | — |
| 2 | $0.0000 † | 0.0 † | $0.0000 | 0.0 | $1.3868 | 1.7 | 02-review-opus | clean | — |
| 3 | $0.0000 † | 0.0 † | $0.0000 | 0.0 | $1.5001 | 2.1 | 03-review-opus | clean | — |

† build: the build is the implementer's transcript, priced as one figure, and this feature stamped no `checkpoint` event — nothing divides it by round, so all of it sits in round 1

A round is build → gate → verify → review, ending in that review's verdict (`agentTooling/LIFECYCLE.md`). Dollars and minutes are the same figures the Cost and Time tables carry, partitioned by the `round` each stamp in `timing.jsonl` records; a stamp written before rounds existed is round 1. The verdict is the review plan's own `plan_end` stamp, and an escalated round links the brief the rework was written from.

## Cold-start tax

478088 cache-creation tokens across build/verify/review plans.

## Model fit

| model | plan count | total turns | total cost usd | minutes | flags |
|---|---|---|---|---|---|
| opus | 9 | 157 | $6.6253 | 12.4 |  |

## Churn

| plan | edit count | files edited | churn ratio |
|---|---|---|---|
| 01-review-opus | 9 | 5 | 1.80 |
| 01-audit-opus | 9 | 6 | 1.50 |
| 02-audit-opus | 1 | 1 | 1.00 |
| 02-review-opus | 4 | 2 | 2.00 |
| 03-audit-opus | 2 | 2 | 1.00 |
| 03-review-opus | 1 | 1 | 1.00 |

## Plan length vs LoC changed

| plan | plan.md lines | LoC changed |
|---|---|---|
| 01-review-opus | 76 | 116 |
| 01-audit-opus | 174 | 434 |
| 01-conformance-opus | 3 | 0 |
| 02-audit-opus | 174 | 60 |
| 02-conformance-opus | 3 | 0 |
| 02-review-opus | 31 | 66 |
| 03-audit-opus | 174 | 86 |
| 03-conformance-opus | 3 | 0 |
| 03-review-opus | 37 | 68 |

## Re-hunting

| target | tool | plans |
|---|---|---|
| `/home/user/agentTooling/self/features/orchestration-classifier-gaps/NOTES.md` | Read | 01-review-opus, 02-review-opus |
| `/home/user/agentTooling/self/features/orchestration-classifier-gaps/audit-report.md` | Read | 02-audit-opus, 03-audit-opus |

## Plan drift

| plan | edited not listed | listed not edited |
|---|---|---|
| 01-review-opus | self/orchestrations/README.md, self/review-report.md, self/tests/README.md, self/tests/orchestration-records-in-repo.sh, templates/plans/README.md | — |
| 01-audit-opus | /tmp/plan-capture.u0fXyz/scratch/attack.py, /tmp/plan-capture.u0fXyz/scratch/attack2.py, /tmp/plan-capture.u0fXyz/scratch/dbg.py, /tmp/plan-capture.u0fXyz/scratch/fs.sh, /tmp/plan-capture.u0fXyz/scratch/setup.sh, self/features/orchestration-classifier-gaps/audit-report.md | — |
| 02-audit-opus | self/features/orchestration-classifier-gaps/audit-report.md | — |
| 02-review-opus | self/features/orchestration-classifier-gaps/README.md, self/review-report.md | — |
| 03-audit-opus | /tmp/plan-capture.VZyG7F/scratch/cmp.sh, self/features/orchestration-classifier-gaps/audit-report.md | — |
| 03-review-opus | self/review-report.md | — |

## Cross-plan edit overlap

| file | earlier plan | later plan | overlap chars |
|---|---|---|---|
| /tmp/plan-capture.u0fXyz/scratch/attack.py | 01-audit-opus | 01-audit-opus | 42 |
| /tmp/plan-capture.u0fXyz/scratch/attack.py | 01-audit-opus | 01-audit-opus | 47 |
| self/features/orchestration-classifier-gaps/README.md | 02-review-opus | 02-review-opus | 41 |

## Warnings

- plan 01-conformance-opus has 0 files_edited; excluded from churn ratio
- plan 02-conformance-opus has 0 files_edited; excluded from churn ratio
- plan 03-conformance-opus has 0 files_edited; excluded from churn ratio

---

Rates from `analysis/rates_history.json`, last checked 2026-11-18 (fresh as of report generation). This footnote is display-only and does not affect any figure above.
