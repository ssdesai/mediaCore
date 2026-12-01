# conformance-feature-deliverables — cost and waste report

Generated 2026-11-30T07:58:05.926440+00:00.

Profile: cloud — where the feature was started (env-profile.sh).
Gate: green — the base gate at the start (green, or skipped: --no-gate or no gate script).

## Cost

| bucket | usd | % of total |
|---|---|---|
| planning | $0.0000 | 0.0% |
| build | $4.5808 | 67.8% |
| verify | $0.0000 | 0.0% |
| review | $2.1801 | 32.2% |
| **total** | **$6.7609** | 100.0% |

Built direct (`AGENT_DIRECT.md`): build is the implementer's transcript(s), $4.5808, read from `planning.json`; there are no build plans, and the coordinator's minutes on the brief are not separated from it.

cost per plan: $2.2536  
cost per file touched: $0.9658

## Time

| bucket | minutes | usd | usd per minute |
|---|---|---|---|
| build: implementer | 47.9 | $4.5808 | $0.0956 |
| verify | 0.0 | $0.0000 |  |
| review | 5.5 | $2.1801 | $0.3965 |
| **total** | **53.4** | **$6.7609** | $0.1265 |

The implementer's minutes are its transcript span — its working time, since a delegate runs start to finish. Verify and review minutes are summed over plans; the wall clock below is the review runner's own record.

Wall clock, as the runner saw it: **5.9 min** from 2026-11-30T07:52:12+00:00 to 2026-11-30T07:58:05+00:00, PR opened 2026-11-30T07:58:05+00:00.
Passes: review 5.6. Gates: 0.0 min over 0 run(s). Plans as timed by the runner: 7.4 min over 3 run(s).

## Rounds

| round | build usd | build min | verify usd | verify min | review usd | review min | review plan | verdict | escalation brief |
|---|---|---|---|---|---|---|---|---|---|
| 1 | $4.5808 | 47.9 | $0.0000 | 0.0 | $2.1801 | 5.5 | 01-review-opus | clean | — |

A round is build → gate → verify → review, ending in that review's verdict (`agentTooling/LIFECYCLE.md`). Dollars and minutes are the same figures the Cost and Time tables carry, partitioned by the `round` each stamp in `timing.jsonl` records; a stamp written before rounds existed is round 1. The verdict is the review plan's own `plan_end` stamp, and an escalated round links the brief the rework was written from.

## Cold-start tax

143415 cache-creation tokens across build/verify/review plans.

## Model fit

| model | plan count | total turns | total cost usd | minutes | flags |
|---|---|---|---|---|---|
| opus | 3 | 44 | $2.1801 | 5.5 |  |

## Churn

| plan | edit count | files edited | churn ratio |
|---|---|---|---|
| 01-review-opus | 2 | 2 | 1.00 |
| 01-audit-opus | 5 | 5 | 1.00 |

## Plan length vs LoC changed

| plan | plan.md lines | LoC changed |
|---|---|---|
| 01-review-opus | 68 | 85 |
| 01-audit-opus | 168 | 164 |
| 01-conformance-opus | 3 | 0 |

## Re-hunting

none found.

## Plan drift

| plan | edited not listed | listed not edited |
|---|---|---|
| 01-review-opus | self/BACKLOG.md, self/review-report.md | — |
| 01-audit-opus | /tmp/plan-capture.EJm1ZP/scratch/carry.sh, /tmp/plan-capture.EJm1ZP/scratch/pathspec.sh, /tmp/plan-capture.EJm1ZP/scratch/runtest.sh, /tmp/plan-capture.EJm1ZP/scratch/setup.sh, self/features/conformance-feature-deliverables/audit-report.md | — |

## Cross-plan edit overlap

none found.

## Warnings

- plan 01-conformance-opus has 0 files_edited; excluded from churn ratio

---

Rates from `analysis/rates_history.json`, last checked 2026-11-18 (fresh as of report generation). This footnote is display-only and does not affect any figure above.
