# owner-handoff-links — cost and waste report

Generated 2026-12-01T11:01:54.075864+00:00.

Profile: cloud — where the feature was started (env-profile.sh).
Gate: green — the base gate at the start (green, or skipped: --no-gate or no gate script).

## Cost

| bucket | usd | % of total |
|---|---|---|
| planning | $0.0000 | 0.0% |
| build | $2.0787 | 55.3% |
| verify | $0.0000 | 0.0% |
| review | $1.6795 | 44.7% |
| **total** | **$3.7581** | 100.0% |

Built direct (`AGENT_DIRECT.md`): build is the implementer's transcript(s), $2.0787, read from `planning.json`; there are no build plans, and the coordinator's minutes on the brief are not separated from it.

cost per plan: $0.6264  
cost per file touched: $3.7581

## Time

| bucket | minutes | usd | usd per minute |
|---|---|---|---|
| build: implementer | 157.8 | $2.0787 | $0.0132 |
| verify | 0.0 | $0.0000 |  |
| review | 2.6 | $1.6795 | $0.6438 |
| **total** | **160.4** | **$3.7581** | $0.0234 |

The implementer's minutes are its transcript span — its working time, since a delegate runs start to finish. Verify and review minutes are summed over plans; the wall clock below is the review runner's own record.

Wall clock, as the runner saw it: **111.5 min** from 2026-12-01T09:10:23+00:00 to 2026-12-01T11:01:53+00:00, PR opened 2026-12-01T11:01:53+00:00.
Passes: review 2.8. Gates: 0.0 min over 0 run(s). Plans as timed by the runner: 5.2 min over 6 run(s).

## Rounds

| round | build usd | build min | verify usd | verify min | review usd | review min | review plan | verdict | escalation brief |
|---|---|---|---|---|---|---|---|---|---|
| 1 | $2.0787 † | 157.8 † | $0.0000 | 0.0 | $0.6059 | 1.0 | 01-review-opus | clean | — |
| 2 | $0.0000 † | 0.0 † | $0.0000 | 0.0 | $0.4671 | 0.8 | 02-review-opus | clean | — |
| 3 | $0.0000 † | 0.0 † | $0.0000 | 0.0 | $0.6065 | 0.8 | 03-review-opus | clean | — |

† build: the build is the implementer's transcript, priced as one figure, and this feature stamped no `checkpoint` event — nothing divides it by round, so all of it sits in round 1

A round is build → gate → verify → review, ending in that review's verdict (`agentTooling/LIFECYCLE.md`). Dollars and minutes are the same figures the Cost and Time tables carry, partitioned by the `round` each stamp in `timing.jsonl` records; a stamp written before rounds existed is round 1. The verdict is the review plan's own `plan_end` stamp, and an escalated round links the brief the rework was written from.

## Cold-start tax

137832 cache-creation tokens across build/verify/review plans.

## Model fit

| model | plan count | total turns | total cost usd | minutes | flags |
|---|---|---|---|---|---|
| opus | 6 | 46 | $1.6795 | 2.6 |  |

## Churn

| plan | edit count | files edited | churn ratio |
|---|---|---|---|
| 01-review-opus | 1 | 1 | 1.00 |
| 02-review-opus | 1 | 1 | 1.00 |
| 03-review-opus | 1 | 1 | 1.00 |

## Plan length vs LoC changed

| plan | plan.md lines | LoC changed |
|---|---|---|
| 01-review-opus | 55 | 52 |
| 01-conformance-opus | 3 | 0 |
| 02-conformance-opus | 3 | 0 |
| 02-review-opus | 34 | 55 |
| 03-conformance-opus | 3 | 0 |
| 03-review-opus | 37 | 43 |

## Re-hunting

none found.

## Plan drift

| plan | edited not listed | listed not edited |
|---|---|---|
| 01-review-opus | self/review-report.md | — |
| 02-review-opus | self/review-report.md | — |
| 03-review-opus | self/review-report.md | — |

## Cross-plan edit overlap

none found.

## Warnings

- plan 01-conformance-opus has 0 files_edited; excluded from churn ratio
- plan 02-conformance-opus has 0 files_edited; excluded from churn ratio
- plan 03-conformance-opus has 0 files_edited; excluded from churn ratio

---

Rates from `analysis/rates_history.json`, last checked 2026-11-18 (fresh as of report generation). This footnote is display-only and does not affect any figure above.
