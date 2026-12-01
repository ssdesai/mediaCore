# pull-agenttooling-pr205 — cost and waste report

Generated 2026-12-01T15:13:19.756423+00:00.

Profile: cloud — where the feature was started (env-profile.sh).
Gate: green — the base gate at the start (green, or skipped: --no-gate or no gate script).

## Cost

| bucket | usd | % of total |
|---|---|---|
| planning | $0.0000 | 0.0% |
| build | $4.0856 | 41.2% |
| verify | $0.0000 | 0.0% |
| review | $5.8213 | 58.8% |
| **total** | **$9.9069** | 100.0% |

Built by hand (`LIFECYCLE.md`): build is the building session's transcript(s), $4.0856, read from `planning.json`; there are no build plans, and the coordinator's minutes on the brief are not separated from it.

cost per plan: $4.9534  
cost per file touched: $0.4718

## Time

| bucket | minutes | usd | usd per minute |
|---|---|---|---|
| build: by hand | 36.6 | $4.0856 | $0.1117 |
| verify | 0.0 | $0.0000 |  |
| review | 3.0 | $5.8213 | $1.9713 |
| **total** | **39.5** | **$9.9069** | $0.2506 |

The build's minutes are its transcript span — its working time, since a delegate runs start to finish. Verify and review minutes are summed over plans; the wall clock below is the review runner's own record.

Wall clock, as the runner saw it: **22.8 min** from 2026-12-01T14:50:32+00:00 to 2026-12-01T15:13:18+00:00, PR opened 2026-12-01T15:13:18+00:00.
Passes: review 22.5. Gates: 0.0 min over 0 run(s). Plans as timed by the runner: 23.3 min over 2 run(s).

## Rounds

| round | build usd | build min | verify usd | verify min | review usd | review min | review plan | verdict | escalation brief |
|---|---|---|---|---|---|---|---|---|---|
| 1 | $4.0856 | 36.6 | $0.0000 | 0.0 | $5.8213 | 3.0 | 01-review-opus | clean | — |

A round is build → gate → verify → review, ending in that review's verdict (`agentTooling/LIFECYCLE.md`). Dollars and minutes are the same figures the Cost and Time tables carry, partitioned by the `round` each stamp in `timing.jsonl` records; a stamp written before rounds existed is round 1. The verdict is the review plan's own `plan_end` stamp, and an escalated round links the brief the rework was written from.

## Cold-start tax

95734 cache-creation tokens across build/verify/review plans.

## Model fit

| model | plan count | total turns | total cost usd | minutes | flags |
|---|---|---|---|---|---|
| opus | 2 | 22 | $5.8213 | 3.0 |  |

## Churn

| plan | edit count | files edited | churn ratio |
|---|---|---|---|
| 01-review-opus | 1 | 1 | 1.00 |
| 01-audit-opus | 23 | 20 | 1.15 |

## Plan length vs LoC changed

| plan | plan.md lines | LoC changed |
|---|---|---|
| 01-review-opus | 95 | 64 |
| 01-audit-opus | 188 | 1567 |

## Re-hunting

none found.

## Plan drift

| plan | edited not listed | listed not edited |
|---|---|---|
| 01-review-opus | plans/review-report.md | — |
| 01-audit-opus | /tmp/plan-capture.Lzj7q9/scratch/cases1.txt, /tmp/plan-capture.Lzj7q9/scratch/cases2.txt, /tmp/plan-capture.Lzj7q9/scratch/cases_orch.txt, /tmp/plan-capture.Lzj7q9/scratch/cfg.sh, /tmp/plan-capture.Lzj7q9/scratch/conf.sh, /tmp/plan-capture.Lzj7q9/scratch/consts.py, /tmp/plan-capture.Lzj7q9/scratch/diff_hook.py, /tmp/plan-capture.Lzj7q9/scratch/fixurl.sh, /tmp/plan-capture.Lzj7q9/scratch/move.py, /tmp/plan-capture.Lzj7q9/scratch/move1.py, /tmp/plan-capture.Lzj7q9/scratch/move2.py, /tmp/plan-capture.Lzj7q9/scratch/odd.py, /tmp/plan-capture.Lzj7q9/scratch/odd_cases.py, /tmp/plan-capture.Lzj7q9/scratch/orch.py, /tmp/plan-capture.Lzj7q9/scratch/reports.sh, /tmp/plan-capture.Lzj7q9/scratch/ro.sh, /tmp/plan-capture.Lzj7q9/scratch/setup.sh, /tmp/plan-capture.Lzj7q9/scratch/setup2.sh, /tmp/plan-capture.Lzj7q9/scratch/tables.py, plans/features/pull-agenttooling-pr205/audit-report.md | — |

## Cross-plan edit overlap

| file | earlier plan | later plan | overlap chars |
|---|---|---|---|
| /tmp/plan-capture.Lzj7q9/scratch/move2.py | 01-audit-opus | 01-audit-opus | 81 |
| /tmp/plan-capture.Lzj7q9/scratch/cfg.sh | 01-audit-opus | 01-audit-opus | 71 |
| /tmp/plan-capture.Lzj7q9/scratch/conf.sh | 01-audit-opus | 01-audit-opus | 973 |

---

Rates from `analysis/rates_history.json`, last checked 2026-11-18 (fresh as of report generation). This footnote is display-only and does not affect any figure above.
