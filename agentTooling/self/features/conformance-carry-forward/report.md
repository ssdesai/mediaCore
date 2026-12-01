# conformance-carry-forward — cost and waste report

Generated 2026-11-23T20:31:48.073729+00:00.

Profile: cloud — where the feature was started (env-profile.sh).
Gate: green — the base gate at the start (green, or skipped: --no-gate or no gate script).

## Cost

| bucket | usd | % of total |
|---|---|---|
| planning | $0.0000 | 0.0% |
| build | $0.0000 | 0.0% |
| verify | $0.0000 | 0.0% |
| review | $8.9614 | 100.0% |
| **total** | **$8.9614** | 100.0% |

Built direct (`AGENT_DIRECT.md`): build is the implementer's transcript(s), $0.0000, read from `planning.json`; there are no build plans, and the coordinator's minutes on the brief are not separated from it.

cost per plan: $0.9957  
cost per file touched: $0.6401

## Time

| bucket | minutes | usd | usd per minute |
|---|---|---|---|
| build: implementer | 0.0 | $0.0000 |  |
| ↳ acceptance tests | 6.2 |  |  |
| ↳ implementation | 13.7 |  |  |
| ↳ gate | 50.2 |  |  |
| verify | 0.0 | $0.0000 |  |
| review | 20.0 | $8.9614 | $0.4482 |
| **total** | **20.0** | **$8.9614** | $0.4482 |

The implementer's minutes are its transcript span — its working time, since a delegate runs start to finish. Verify and review minutes are summed over plans; the wall clock below is the review runner's own record. The indented rows split that span at the implementer's own checkpoint milestones (`stamp-timing.sh <slug> checkpoint status=…`), so they carry minutes and no separate dollars.

Wall clock, as the runner saw it: **248.8 min** from 2026-11-23T16:22:59+00:00 to 2026-11-23T20:31:47+00:00, PR opened 2026-11-23T20:31:47+00:00.
Passes: review 20.4. Gates: 0.0 min over 0 run(s). Plans as timed by the runner: 24.3 min over 9 run(s).

## Rounds

| round | build usd | build min | verify usd | verify min | review usd | review min | review plan | verdict | escalation brief |
|---|---|---|---|---|---|---|---|---|---|
| 1 | $0.0000 | 0.0 | $0.0000 | 0.0 | $4.5458 | 10.2 | 01-review-opus | clean | — |
| 2 | $0.0000 | 0.0 | $0.0000 | 0.0 | $2.0939 | 4.3 | 02-review-sonnet | clean | — |
| 3 | $0.0000 | 0.0 | $0.0000 | 0.0 | $2.3216 | 5.5 | 03-review-sonnet | clean | — |

A round is build → gate → verify → review, ending in that review's verdict (`agentTooling/LIFECYCLE.md`). Dollars and minutes are the same figures the Cost and Time tables carry, partitioned by the `round` each stamp in `timing.jsonl` records; a stamp written before rounds existed is round 1. The verdict is the review plan's own `plan_end` stamp, and an escalated round links the brief the rework was written from.

## Cold-start tax

740510 cache-creation tokens across build/verify/review plans.

## Model fit

| model | plan count | total turns | total cost usd | minutes | flags |
|---|---|---|---|---|---|
| opus | 5 | 113 | $7.6865 | 18.6 |  |
| sonnet | 4 | 13 | $1.2749 | 1.4 | plan 02-conformance-sonnet finished in 1 turns on sonnet (< 3, haiku may have sufficed); plan 03-conformance-sonnet finished in 1 turns on sonnet (< 3, haiku may have sufficed) |

## Churn

| plan | edit count | files edited | churn ratio |
|---|---|---|---|
| 01-review-opus | 2 | 2 | 1.00 |
| 01-audit-opus | 8 | 6 | 1.33 |
| 02-review-sonnet | 1 | 1 | 1.00 |
| 02-audit-opus | 6 | 4 | 1.50 |
| 03-review-sonnet | 1 | 1 | 1.00 |
| 03-audit-opus | 4 | 4 | 1.00 |

## Plan length vs LoC changed

| plan | plan.md lines | LoC changed |
|---|---|---|
| 01-review-opus | 70 | 73 |
| 01-audit-opus | 95 | 629 |
| 01-conformance-opus | 3 | 0 |
| 02-review-sonnet | 66 | 55 |
| 02-audit-opus | 95 | 361 |
| 02-conformance-sonnet | 3 | 0 |
| 03-review-sonnet | 68 | 59 |
| 03-audit-opus | 95 | 471 |
| 03-conformance-sonnet | 3 | 0 |

## Re-hunting

| target | tool | plans |
|---|---|---|
| `/home/user/agenttooling/conformance.py` | Read | 02-audit-opus, 03-audit-opus |
| `/home/user/agenttooling/self/features/conformance-carry-forward/NOTES.md` | Read | 01-audit-opus, 01-review-opus |
| `/home/user/agenttooling/self/tests/brief-conformance.sh` | Read | 02-audit-opus, 03-audit-opus |

## Plan drift

| plan | edited not listed | listed not edited |
|---|---|---|
| 01-review-opus | self/BACKLOG.md, self/review-report.md | — |
| 01-audit-opus | /tmp/plan-capture.W8JyNt/scratch/arith.sh, /tmp/plan-capture.W8JyNt/scratch/budget_attack.sh, /tmp/plan-capture.W8JyNt/scratch/carry_attack.py, /tmp/plan-capture.W8JyNt/scratch/forge.sh, /tmp/plan-capture.W8JyNt/scratch/scope_attack.py, self/features/conformance-carry-forward/audit-report.md | — |
| 02-review-sonnet | self/review-report.md | — |
| 02-audit-opus | /tmp/plan-capture.MtvGFd/scratch/budget_parse.py, /tmp/plan-capture.MtvGFd/scratch/carry_attack.py, /tmp/plan-capture.MtvGFd/scratch/setup.sh, self/features/conformance-carry-forward/audit-report.md | — |
| 03-review-sonnet | self/review-report.md | — |
| 03-audit-opus | /tmp/plan-capture.cv06SV/scratch/carry_attack.py, /tmp/plan-capture.cv06SV/scratch/report_attack.py, /tmp/plan-capture.cv06SV/scratch/setup.sh, self/features/conformance-carry-forward/audit-report.md | — |

## Cross-plan edit overlap

| file | earlier plan | later plan | overlap chars |
|---|---|---|---|
| /tmp/plan-capture.W8JyNt/scratch/carry_attack.py | 01-audit-opus | 01-audit-opus | 187 |
| /tmp/plan-capture.W8JyNt/scratch/budget_attack.sh | 01-audit-opus | 01-audit-opus | 47 |
| /tmp/plan-capture.MtvGFd/scratch/carry_attack.py | 02-audit-opus | 02-audit-opus | 71 |
| /tmp/plan-capture.MtvGFd/scratch/carry_attack.py | 02-audit-opus | 02-audit-opus | 144 |

## Warnings

- plan 01-conformance-opus has 0 files_edited; excluded from churn ratio
- plan 02-conformance-sonnet has 0 files_edited; excluded from churn ratio
- plan 03-conformance-sonnet has 0 files_edited; excluded from churn ratio

---

Rates from `analysis/rates_history.json`, last checked 2026-11-18 (fresh as of report generation). This footnote is display-only and does not affect any figure above.
