# cloud-claim-moved-cwd — cost and waste report

Generated 2026-11-30T05:32:23.753593+00:00.

Profile: cloud — where the feature was started (env-profile.sh).
Gate: green — the base gate at the start (green, or skipped: --no-gate or no gate script).

## Cost

| bucket | usd | % of total |
|---|---|---|
| planning | $0.0000 | 0.0% |
| build | $10.3215 | 68.2% |
| verify | $0.0000 | 0.0% |
| review | $4.8040 | 31.8% |
| **total** | **$15.1255** | 100.0% |

Built direct (`AGENT_DIRECT.md`): build is the implementer's transcript(s), $10.3215, read from `planning.json`; there are no build plans, and the coordinator's minutes on the brief are not separated from it.

cost per plan: $2.5209  
cost per file touched: $1.8907

## Time

| bucket | minutes | usd | usd per minute |
|---|---|---|---|
| build: implementer | 149.4 | $10.3215 | $0.0691 |
| verify | 0.0 | $0.0000 |  |
| review | 9.8 | $4.8040 | $0.4892 |
| **total** | **159.2** | **$15.1255** | $0.0950 |

The implementer's minutes are its transcript span — its working time, since a delegate runs start to finish. Verify and review minutes are summed over plans; the wall clock below is the review runner's own record.

Wall clock, as the runner saw it: **43.1 min** from 2026-11-30T04:49:15+00:00 to 2026-11-30T05:32:22+00:00, PR opened 2026-11-30T05:32:22+00:00.
Passes: review 10.1. Gates: 0.0 min over 0 run(s). Plans as timed by the runner: 12.8 min over 6 run(s).

## Rounds

| round | build usd | build min | verify usd | verify min | review usd | review min | review plan | verdict | escalation brief |
|---|---|---|---|---|---|---|---|---|---|
| 1 | $10.3215 † | 149.4 † | $0.0000 | 0.0 | $2.2527 | 4.6 | 01-review-opus | clean | — |
| 2 | $0.0000 † | 0.0 † | $0.0000 | 0.0 | $2.5512 | 5.2 | 02-review-opus | clean | — |

† build: the build is the implementer's transcript, priced as one figure, and this feature stamped no `checkpoint` event — nothing divides it by round, so all of it sits in round 1

A round is build → gate → verify → review, ending in that review's verdict (`agentTooling/LIFECYCLE.md`). Dollars and minutes are the same figures the Cost and Time tables carry, partitioned by the `round` each stamp in `timing.jsonl` records; a stamp written before rounds existed is round 1. The verdict is the review plan's own `plan_end` stamp, and an escalated round links the brief the rework was written from.

## Cold-start tax

347373 cache-creation tokens across build/verify/review plans.

## Model fit

| model | plan count | total turns | total cost usd | minutes | flags |
|---|---|---|---|---|---|
| opus | 6 | 91 | $4.8040 | 9.8 |  |

## Churn

| plan | edit count | files edited | churn ratio |
|---|---|---|---|
| 01-review-opus | 1 | 1 | 1.00 |
| 01-audit-opus | 6 | 4 | 1.50 |
| 02-audit-opus | 4 | 4 | 1.00 |
| 02-review-opus | 1 | 1 | 1.00 |

## Plan length vs LoC changed

| plan | plan.md lines | LoC changed |
|---|---|---|
| 01-review-opus | 73 | 69 |
| 01-audit-opus | 171 | 341 |
| 01-conformance-opus | 3 | 0 |
| 02-audit-opus | 171 | 311 |
| 02-conformance-opus | 3 | 0 |
| 02-review-opus | 56 | 58 |

## Re-hunting

none found.

## Plan drift

| plan | edited not listed | listed not edited |
|---|---|---|
| 01-review-opus | self/review-report.md | — |
| 01-audit-opus | /tmp/plan-capture.JPclFw/scratch/attack.py, /tmp/plan-capture.JPclFw/scratch/claim.py, /tmp/plan-capture.JPclFw/scratch/setup.sh, self/features/cloud-claim-moved-cwd/audit-report.md | — |
| 02-audit-opus | /tmp/plan-capture.yimorw/scratch/attack.py, /tmp/plan-capture.yimorw/scratch/attack2.py, /tmp/plan-capture.yimorw/scratch/setup.sh, self/features/cloud-claim-moved-cwd/audit-report.md | — |
| 02-review-opus | self/review-report.md | — |

## Cross-plan edit overlap

| file | earlier plan | later plan | overlap chars |
|---|---|---|---|
| /tmp/plan-capture.JPclFw/scratch/claim.py | 01-audit-opus | 01-audit-opus | 56 |

## Warnings

- plan 01-conformance-opus has 0 files_edited; excluded from churn ratio
- plan 02-conformance-opus has 0 files_edited; excluded from churn ratio

---

Rates from `analysis/rates_history.json`, last checked 2026-11-18 (fresh as of report generation). This footnote is display-only and does not affect any figure above.
