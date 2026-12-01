# parallel-gate — cost and waste report

Generated 2026-12-01T09:51:42.367035+00:00.

Profile: cloud — where the feature was started (env-profile.sh).
Gate: green — the base gate at the start (green, or skipped: --no-gate or no gate script).

## Cost

| bucket | usd | % of total |
|---|---|---|
| planning | $0.0000 | 0.0% |
| build | $15.9919 | 80.0% |
| verify | $0.0000 | 0.0% |
| review | $3.9977 | 20.0% |
| **total** | **$19.9897** | 100.0% |

Built direct (`AGENT_DIRECT.md`): build is the implementer's transcript(s), $15.9919, read from `planning.json`; there are no build plans, and the coordinator's minutes on the brief are not separated from it.

cost per plan: $6.6632  
cost per file touched: $1.8172

## Time

| bucket | minutes | usd | usd per minute |
|---|---|---|---|
| build: implementer | 87.6 | $15.9919 | $0.1826 |
| verify | 0.0 | $0.0000 |  |
| review | 9.6 | $3.9977 | $0.4168 |
| **total** | **97.2** | **$19.9897** | $0.2057 |

The implementer's minutes are its transcript span — its working time, since a delegate runs start to finish. Verify and review minutes are summed over plans; the wall clock below is the review runner's own record.

Wall clock, as the runner saw it: **10.0 min** from 2026-12-01T09:41:42+00:00 to 2026-12-01T09:51:41+00:00, PR opened 2026-12-01T09:51:41+00:00.
Passes: review 9.7. Gates: 0.0 min over 0 run(s). Plans as timed by the runner: 12.5 min over 3 run(s).

## Rounds

| round | build usd | build min | verify usd | verify min | review usd | review min | review plan | verdict | escalation brief |
|---|---|---|---|---|---|---|---|---|---|
| 1 | $15.9919 | 87.6 | $0.0000 | 0.0 | $3.9977 | 9.6 | 01-review-opus | clean | — |

A round is build → gate → verify → review, ending in that review's verdict (`agentTooling/LIFECYCLE.md`). Dollars and minutes are the same figures the Cost and Time tables carry, partitioned by the `round` each stamp in `timing.jsonl` records; a stamp written before rounds existed is round 1. The verdict is the review plan's own `plan_end` stamp, and an escalated round links the brief the rework was written from.

## Cold-start tax

295493 cache-creation tokens across build/verify/review plans.

## Model fit

| model | plan count | total turns | total cost usd | minutes | flags |
|---|---|---|---|---|---|
| opus | 3 | 59 | $3.9977 | 9.6 |  |

## Churn

| plan | edit count | files edited | churn ratio |
|---|---|---|---|
| 01-review-opus | 1 | 1 | 1.00 |
| 01-audit-opus | 12 | 10 | 1.20 |

## Plan length vs LoC changed

| plan | plan.md lines | LoC changed |
|---|---|---|
| 01-review-opus | 75 | 61 |
| 01-audit-opus | 166 | 365 |
| 01-conformance-opus | 3 | 0 |

## Re-hunting

| target | tool | plans |
|---|---|---|
| `/home/user/agentTooling/self/tests/gate-parallel.sh` | Read | 01-audit-opus, 01-review-opus |

## Plan drift

| plan | edited not listed | listed not edited |
|---|---|---|
| 01-review-opus | self/review-report.md | — |
| 01-audit-opus | /tmp/plan-capture.PlctVt/scratch/cases.sh, /tmp/plan-capture.PlctVt/scratch/cases2.sh, /tmp/plan-capture.PlctVt/scratch/cases3.sh, /tmp/plan-capture.PlctVt/scratch/hook.sh, /tmp/plan-capture.PlctVt/scratch/hookruns.sh, /tmp/plan-capture.PlctVt/scratch/mkchecks.sh, /tmp/plan-capture.PlctVt/scratch/raw.sh, /tmp/plan-capture.PlctVt/scratch/setup.sh, /tmp/plan-capture.PlctVt/scratch/stub.sh, self/features/parallel-gate/audit-report.md | — |

## Cross-plan edit overlap

| file | earlier plan | later plan | overlap chars |
|---|---|---|---|
| /tmp/plan-capture.PlctVt/scratch/hook.sh | 01-audit-opus | 01-audit-opus | 75 |
| self/features/parallel-gate/audit-report.md | 01-audit-opus | 01-audit-opus | 50 |

## Warnings

- plan 01-conformance-opus has 0 files_edited; excluded from churn ratio

---

Rates from `analysis/rates_history.json`, last checked 2026-11-18 (fresh as of report generation). This footnote is display-only and does not affect any figure above.
