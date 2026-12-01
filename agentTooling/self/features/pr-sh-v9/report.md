# pr-sh-v9 — cost and waste report

Generated 2026-12-01T13:57:20.559605+00:00.

Profile: cloud — where the feature was started (env-profile.sh).
Gate: green — the base gate at the start (green, or skipped: --no-gate or no gate script).

## Cost

| bucket | usd | % of total |
|---|---|---|
| planning | $0.0000 | 0.0% |
| build | $4.6767 | 67.6% |
| verify | $0.0000 | 0.0% |
| review | $2.2369 | 32.4% |
| **total** | **$6.9136** | 100.0% |

Built direct (`AGENT_DIRECT.md`): build is the implementer's transcript(s), $4.6767, read from `planning.json`; there are no build plans, and the coordinator's minutes on the brief are not separated from it.

cost per plan: $2.3045  
cost per file touched: $0.9877

## Time

| bucket | minutes | usd | usd per minute |
|---|---|---|---|
| build: implementer | 33.1 | $4.6767 | $0.1411 |
| verify | 0.0 | $0.0000 |  |
| review | 1.9 | $2.2369 | $1.1527 |
| **total** | **35.1** | **$6.9136** | $0.1971 |

The implementer's minutes are its transcript span — its working time, since a delegate runs start to finish. Verify and review minutes are summed over plans; the wall clock below is the review runner's own record.

Wall clock, as the runner saw it: **14.1 min** from 2026-12-01T13:43:12+00:00 to 2026-12-01T13:57:19+00:00, PR opened 2026-12-01T13:57:19+00:00.
Passes: review 13.9. Gates: 0.0 min over 0 run(s). Plans as timed by the runner: 15.1 min over 3 run(s).

## Rounds

| round | build usd | build min | verify usd | verify min | review usd | review min | review plan | verdict | escalation brief |
|---|---|---|---|---|---|---|---|---|---|
| 1 | $4.6767 | 33.1 | $0.0000 | 0.0 | $2.2369 | 1.9 | 01-review-opus | clean | — |

A round is build → gate → verify → review, ending in that review's verdict (`agentTooling/LIFECYCLE.md`). Dollars and minutes are the same figures the Cost and Time tables carry, partitioned by the `round` each stamp in `timing.jsonl` records; a stamp written before rounds existed is round 1. The verdict is the review plan's own `plan_end` stamp, and an escalated round links the brief the rework was written from.

## Cold-start tax

118405 cache-creation tokens across build/verify/review plans.

## Model fit

| model | plan count | total turns | total cost usd | minutes | flags |
|---|---|---|---|---|---|
| opus | 3 | 23 | $2.2369 | 1.9 |  |

## Churn

| plan | edit count | files edited | churn ratio |
|---|---|---|---|
| 01-review-opus | 1 | 1 | 1.00 |
| 01-audit-opus | 6 | 6 | 1.00 |

## Plan length vs LoC changed

| plan | plan.md lines | LoC changed |
|---|---|---|
| 01-review-opus | 83 | 65 |
| 01-audit-opus | 166 | 172 |
| 01-conformance-opus | 3 | 0 |

## Re-hunting

| target | tool | plans |
|---|---|---|
| `/home/user/agentTooling/self/tests/pr-sh-v9.sh` | Read | 01-audit-opus, 01-review-opus |

## Plan drift

| plan | edited not listed | listed not edited |
|---|---|---|
| 01-review-opus | self/review-report.md | — |
| 01-audit-opus | /tmp/plan-capture.BATgdS/scratch/gates.sh, /tmp/plan-capture.BATgdS/scratch/gitdir-base.sh, /tmp/plan-capture.BATgdS/scratch/gitdir-origin.sh, /tmp/plan-capture.BATgdS/scratch/setup.sh, /tmp/plan-capture.BATgdS/scratch/tamper.sh, self/features/pr-sh-v9/audit-report.md | — |

## Cross-plan edit overlap

none found.

## Warnings

- plan 01-conformance-opus has 0 files_edited; excluded from churn ratio

---

Rates from `analysis/rates_history.json`, last checked 2026-11-18 (fresh as of report generation). This footnote is display-only and does not affect any figure above.
