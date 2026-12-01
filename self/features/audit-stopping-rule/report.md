# audit-stopping-rule — cost and waste report

Generated 2026-11-21T04:02:30.023718+00:00.

Profile: cloud — where the feature was started (env-profile.sh).
Gate: green — the base gate at the start (green, or skipped: --no-gate or no gate script).

## Cost

| bucket | usd | % of total |
|---|---|---|
| planning | $0.0000 | 0.0% |
| build | $13.4946 | 84.9% |
| verify | $0.0000 | 0.0% |
| review | $2.4092 | 15.1% |
| **total** | **$15.9038** | 100.0% |

Built direct (`AGENT_DIRECT.md`): build is the implementer's transcript(s), $13.4946, read from `planning.json`; there are no build plans, and the coordinator's minutes on the brief are not separated from it.

cost per plan: $7.9519  
cost per file touched: $2.6506

## Time

| bucket | minutes | usd | usd per minute |
|---|---|---|---|
| build: implementer | 132.5 | $13.4946 | $0.1018 |
| verify | 0.0 | $0.0000 |  |
| review | 5.7 | $2.4092 | $0.4223 |
| **total** | **138.2** | **$15.9038** | $0.1150 |

The implementer's minutes are its transcript span — its working time, since a delegate runs start to finish. Verify and review minutes are summed over plans; the wall clock below is the review runner's own record.

Wall clock, as the runner saw it: **6.4 min** from 2026-11-21T03:56:06+00:00 to 2026-11-21T04:02:29+00:00, PR opened 2026-11-21T04:02:29+00:00.
Passes: review 5.8. Gates: 0.0 min over 0 run(s). Plans as timed by the runner: 7.2 min over 2 run(s).

## Rounds

| round | build usd | build min | verify usd | verify min | review usd | review min | review plan | verdict | escalation brief |
|---|---|---|---|---|---|---|---|---|---|
| 1 | $13.4946 | 132.5 | $0.0000 | 0.0 | $2.4092 | 5.7 | 01-review-opus | clean | — |

A round is build → gate → verify → review, ending in that review's verdict (`agentTooling/LIFECYCLE.md`). Dollars and minutes are the same figures the Cost and Time tables carry, partitioned by the `round` each stamp in `timing.jsonl` records; a stamp written before rounds existed is round 1. The verdict is the review plan's own `plan_end` stamp, and an escalated round links the brief the rework was written from.

## Cold-start tax

164342 cache-creation tokens across build/verify/review plans.

## Model fit

| model | plan count | total turns | total cost usd | minutes | flags |
|---|---|---|---|---|---|
| opus | 2 | 43 | $2.4092 | 5.7 |  |

## Churn

| plan | edit count | files edited | churn ratio |
|---|---|---|---|
| 01-review-opus | 1 | 1 | 1.00 |
| 01-audit-opus | 6 | 5 | 1.20 |

## Plan length vs LoC changed

| plan | plan.md lines | LoC changed |
|---|---|---|
| 01-review-opus | 89 | 47 |
| 01-audit-opus | 97 | 277 |

## Re-hunting

none found.

## Plan drift

| plan | edited not listed | listed not edited |
|---|---|---|
| 01-review-opus | self/review-report.md | — |
| 01-audit-opus | /tmp/plan-capture.fqCuof/scratch/all.sh, /tmp/plan-capture.fqCuof/scratch/attack.sh, /tmp/plan-capture.fqCuof/scratch/conf.sh, /tmp/plan-capture.fqCuof/scratch/mk.sh, self/features/audit-stopping-rule/audit-report.md | — |

## Cross-plan edit overlap

| file | earlier plan | later plan | overlap chars |
|---|---|---|---|
| /tmp/plan-capture.fqCuof/scratch/attack.sh | 01-audit-opus | 01-audit-opus | 53 |

---

Rates from `analysis/rates_history.json`, last checked 2026-11-18 (fresh as of report generation). This footnote is display-only and does not affect any figure above.
