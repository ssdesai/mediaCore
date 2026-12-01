# capture-split-transcripts — cost and waste report

Generated 2026-11-29T15:37:40.663306+00:00.

Profile: cloud — where the feature was started (env-profile.sh).
Gate: green — the base gate at the start (green, or skipped: --no-gate or no gate script).

## Cost

| bucket | usd | % of total |
|---|---|---|
| planning | $0.0000 | 0.0% |
| build | $3.6125 | 54.0% |
| verify | $0.0000 | 0.0% |
| review | $3.0771 | 46.0% |
| **total** | **$6.6896** | 100.0% |

Built direct (`AGENT_DIRECT.md`): build is the implementer's transcript(s), $3.6125, read from `planning.json`; there are no build plans, and the coordinator's minutes on the brief are not separated from it.

cost per plan: $2.2299  
cost per file touched: $0.8362

## Time

| bucket | minutes | usd | usd per minute |
|---|---|---|---|
| build: implementer | 95.1 | $3.6125 | $0.0380 |
| verify | 0.0 | $0.0000 |  |
| review | 7.0 | $3.0771 | $0.4409 |
| **total** | **102.1** | **$6.6896** | $0.0655 |

The implementer's minutes are its transcript span — its working time, since a delegate runs start to finish. Verify and review minutes are summed over plans; the wall clock below is the review runner's own record.

Wall clock, as the runner saw it: **7.5 min** from 2026-11-29T15:30:09+00:00 to 2026-11-29T15:37:39+00:00, PR opened 2026-11-29T15:37:39+00:00.
Passes: review 7.1. Gates: 0.0 min over 0 run(s). Plans as timed by the runner: 9.1 min over 3 run(s).

## Rounds

| round | build usd | build min | verify usd | verify min | review usd | review min | review plan | verdict | escalation brief |
|---|---|---|---|---|---|---|---|---|---|
| 1 | $3.6125 | 95.1 | $0.0000 | 0.0 | $3.0771 | 7.0 | 01-review-opus | clean | — |

A round is build → gate → verify → review, ending in that review's verdict (`agentTooling/LIFECYCLE.md`). Dollars and minutes are the same figures the Cost and Time tables carry, partitioned by the `round` each stamp in `timing.jsonl` records; a stamp written before rounds existed is round 1. The verdict is the review plan's own `plan_end` stamp, and an escalated round links the brief the rework was written from.

## Cold-start tax

182046 cache-creation tokens across build/verify/review plans.

## Model fit

| model | plan count | total turns | total cost usd | minutes | flags |
|---|---|---|---|---|---|
| opus | 3 | 76 | $3.0771 | 7.0 |  |

## Churn

| plan | edit count | files edited | churn ratio |
|---|---|---|---|
| 01-review-opus | 1 | 1 | 1.00 |
| 01-audit-opus | 14 | 7 | 2.00 |

## Plan length vs LoC changed

| plan | plan.md lines | LoC changed |
|---|---|---|
| 01-review-opus | 74 | 68 |
| 01-audit-opus | 168 | 461 |
| 01-conformance-opus | 3 | 0 |

## Re-hunting

none found.

## Plan drift

| plan | edited not listed | listed not edited |
|---|---|---|
| 01-review-opus | self/review-report.md | — |
| 01-audit-opus | /tmp/plan-capture.t0GLMC/scratch/build.sh, /tmp/plan-capture.t0GLMC/scratch/drive.py, /tmp/plan-capture.t0GLMC/scratch/listing.py, /tmp/plan-capture.t0GLMC/scratch/one.py, /tmp/plan-capture.t0GLMC/scratch/orch.py, /tmp/plan-capture.t0GLMC/scratch/traverse.py, self/features/capture-split-transcripts/audit-report.md | — |

## Cross-plan edit overlap

| file | earlier plan | later plan | overlap chars |
|---|---|---|---|
| /tmp/plan-capture.t0GLMC/scratch/drive.py | 01-audit-opus | 01-audit-opus | 62 |
| /tmp/plan-capture.t0GLMC/scratch/drive.py | 01-audit-opus | 01-audit-opus | 41 |
| /tmp/plan-capture.t0GLMC/scratch/listing.py | 01-audit-opus | 01-audit-opus | 85 |
| /tmp/plan-capture.t0GLMC/scratch/orch.py | 01-audit-opus | 01-audit-opus | 44 |

## Warnings

- plan 01-conformance-opus has 0 files_edited; excluded from churn ratio

---

Rates from `analysis/rates_history.json`, last checked 2026-11-18 (fresh as of report generation). This footnote is display-only and does not affect any figure above.
