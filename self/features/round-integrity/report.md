# round-integrity — cost and waste report

Generated 2026-11-30T10:33:51.822042+00:00.

Profile: cloud — where the feature was started (env-profile.sh).
Gate: green — the base gate at the start (green, or skipped: --no-gate or no gate script).

## Cost

| bucket | usd | % of total |
|---|---|---|
| planning | $0.0000 | 0.0% |
| build | $7.9647 | 74.9% |
| verify | $0.0000 | 0.0% |
| review | $2.6707 | 25.1% |
| **total** | **$10.6354** | 100.0% |

Built direct (`AGENT_DIRECT.md`): build is the implementer's transcript(s), $7.9647, read from `planning.json`; there are no build plans, and the coordinator's minutes on the brief are not separated from it.

cost per plan: $3.5451  
cost per file touched: $1.5193

## Time

| bucket | minutes | usd | usd per minute |
|---|---|---|---|
| build: implementer | 82.2 | $7.9647 | $0.0969 |
| verify | 0.0 | $0.0000 |  |
| review | 6.2 | $2.6707 | $0.4279 |
| **total** | **88.5** | **$10.6354** | $0.1202 |

The implementer's minutes are its transcript span — its working time, since a delegate runs start to finish. Verify and review minutes are summed over plans; the wall clock below is the review runner's own record.

Wall clock, as the runner saw it: **8.3 min** from 2026-11-30T10:25:35+00:00 to 2026-11-30T10:33:51+00:00, PR opened 2026-11-30T10:33:51+00:00.
Passes: review 6.4. Gates: 0.0 min over 0 run(s). Plans as timed by the runner: 9.2 min over 3 run(s).

## Rounds

| round | build usd | build min | verify usd | verify min | review usd | review min | review plan | verdict | escalation brief |
|---|---|---|---|---|---|---|---|---|---|
| 1 | $7.9647 | 82.2 | $0.0000 | 0.0 | $2.6707 | 6.2 | 01-review-opus | clean | — |

A round is build → gate → verify → review, ending in that review's verdict (`agentTooling/LIFECYCLE.md`). Dollars and minutes are the same figures the Cost and Time tables carry, partitioned by the `round` each stamp in `timing.jsonl` records; a stamp written before rounds existed is round 1. The verdict is the review plan's own `plan_end` stamp, and an escalated round links the brief the rework was written from.

## Cold-start tax

172731 cache-creation tokens across build/verify/review plans.

## Model fit

| model | plan count | total turns | total cost usd | minutes | flags |
|---|---|---|---|---|---|
| opus | 3 | 48 | $2.6707 | 6.2 |  |

## Churn

| plan | edit count | files edited | churn ratio |
|---|---|---|---|
| 01-review-opus | 4 | 3 | 1.33 |
| 01-audit-opus | 4 | 4 | 1.00 |

## Plan length vs LoC changed

| plan | plan.md lines | LoC changed |
|---|---|---|
| 01-review-opus | 66 | 71 |
| 01-audit-opus | 168 | 232 |
| 01-conformance-opus | 3 | 0 |

## Re-hunting

none found.

## Plan drift

| plan | edited not listed | listed not edited |
|---|---|---|
| 01-review-opus | self/review-report.md, self/tests/README.md, self/tests/brief-conformance.sh | — |
| 01-audit-opus | /tmp/plan-capture.Bs1o2d/scratch/docs.sh, /tmp/plan-capture.Bs1o2d/scratch/extract.sh, /tmp/plan-capture.Bs1o2d/scratch/fx.sh, self/features/round-integrity/audit-report.md | — |

## Cross-plan edit overlap

none found.

## Warnings

- plan 01-conformance-opus has 0 files_edited; excluded from churn ratio

---

Rates from `analysis/rates_history.json`, last checked 2026-11-18 (fresh as of report generation). This footnote is display-only and does not affect any figure above.
