# audit-bar — cost and waste report

Generated 2026-11-23T23:21:20.886280+00:00.

Profile: cloud — where the feature was started (env-profile.sh).
Gate: green — the base gate at the start (green, or skipped: --no-gate or no gate script).

## Cost

| bucket | usd | % of total |
|---|---|---|
| planning | $0.0000 | 0.0% |
| build | $0.0000 | 0.0% |
| verify | $0.0000 | 0.0% |
| review | $4.1251 | 100.0% |
| **total** | **$4.1251** | 100.0% |

Built direct (`AGENT_DIRECT.md`): build is the implementer's transcript(s), $0.0000, read from `planning.json`; there are no build plans, and the coordinator's minutes on the brief are not separated from it.

cost per plan: $0.6875  
cost per file touched: $0.2750

## Time

| bucket | minutes | usd | usd per minute |
|---|---|---|---|
| build: implementer | 0.0 | $0.0000 |  |
| ↳ implementation | 3.7 |  |  |
| ↳ gate | 33.5 |  |  |
| verify | 0.0 | $0.0000 |  |
| review | 9.4 | $4.1251 | $0.4383 |
| **total** | **9.4** | **$4.1251** | $0.4383 |

The implementer's minutes are its transcript span — its working time, since a delegate runs start to finish. Verify and review minutes are summed over plans; the wall clock below is the review runner's own record. The indented rows split that span at the implementer's own checkpoint milestones (`stamp-timing.sh <slug> checkpoint status=…`), so they carry minutes and no separate dollars.

Wall clock, as the runner saw it: **83.3 min** from 2026-11-23T21:58:04+00:00 to 2026-11-23T23:21:20+00:00, PR opened 2026-11-23T23:21:20+00:00.
Passes: review 9.8. Gates: 0.0 min over 0 run(s). Plans as timed by the runner: 12.1 min over 6 run(s).

## Rounds

| round | build usd | build min | verify usd | verify min | review usd | review min | review plan | verdict | escalation brief |
|---|---|---|---|---|---|---|---|---|---|
| 1 | $0.0000 † | 0.0 † | $0.0000 | 0.0 | $2.0913 | 4.2 | 01-review-opus | escalated | escalations/01-review-opus.md |
| 2 | $0.0000 † | 0.0 † | $0.0000 | 0.0 | $2.0339 | 5.2 | 02-review-sonnet | clean | — |

† build: the build is the implementer's transcript, priced as one figure, and its `checkpoint` stamps span rounds 1, 2 — one figure cannot be divided between them, so all of it sits in round 1

A round is build → gate → verify → review, ending in that review's verdict (`agentTooling/LIFECYCLE.md`). Dollars and minutes are the same figures the Cost and Time tables carry, partitioned by the `round` each stamp in `timing.jsonl` records; a stamp written before rounds existed is round 1. The verdict is the review plan's own `plan_end` stamp, and an escalated round links the brief the rework was written from.

## Cold-start tax

318063 cache-creation tokens across build/verify/review plans.

## Model fit

| model | plan count | total turns | total cost usd | minutes | flags |
|---|---|---|---|---|---|
| opus | 4 | 82 | $3.6765 | 8.8 |  |
| sonnet | 2 | 6 | $0.4486 | 0.6 | plan 02-conformance-sonnet finished in 1 turns on sonnet (< 3, haiku may have sufficed) |

## Churn

| plan | edit count | files edited | churn ratio |
|---|---|---|---|
| 01-review-opus | 1 | 1 | 1.00 |
| 01-audit-opus | 6 | 5 | 1.20 |
| 02-review-sonnet | 1 | 1 | 1.00 |
| 02-audit-opus | 14 | 10 | 1.40 |

## Plan length vs LoC changed

| plan | plan.md lines | LoC changed |
|---|---|---|
| 01-review-opus | 56 | 57 |
| 01-audit-opus | 153 | 373 |
| 01-conformance-opus | 3 | 0 |
| 02-review-sonnet | 41 | 43 |
| 02-audit-opus | 164 | 311 |
| 02-conformance-sonnet | 3 | 0 |

## Re-hunting

| target | tool | plans |
|---|---|---|
| `/home/user/agenttooling/plan-runner-roots.sh` | Read | 01-audit-opus, 02-audit-opus |

## Plan drift

| plan | edited not listed | listed not edited |
|---|---|---|
| 01-review-opus | self/review-report.md | — |
| 01-audit-opus | /tmp/plan-capture.9gRwER/scratch/battery.py, /tmp/plan-capture.9gRwER/scratch/build.sh, /tmp/plan-capture.9gRwER/scratch/lifecycle.py, /tmp/plan-capture.9gRwER/scratch/one.sh, self/features/audit-bar/audit-report.md | — |
| 02-review-sonnet | self/review-report.md | — |
| 02-audit-opus | /tmp/plan-capture.2vXnHZ/scratch/base_render.sh, /tmp/plan-capture.2vXnHZ/scratch/decision.py, /tmp/plan-capture.2vXnHZ/scratch/hook.sh, /tmp/plan-capture.2vXnHZ/scratch/mk_tsv.py, /tmp/plan-capture.2vXnHZ/scratch/payload.py, /tmp/plan-capture.2vXnHZ/scratch/plant.sh, /tmp/plan-capture.2vXnHZ/scratch/run_tsv.sh, /tmp/plan-capture.2vXnHZ/scratch/setup.sh, /tmp/plan-capture.2vXnHZ/scratch/tamper/audit_superset.py, self/features/audit-bar/audit-report.md | — |

## Cross-plan edit overlap

| file | earlier plan | later plan | overlap chars |
|---|---|---|---|
| /tmp/plan-capture.9gRwER/scratch/battery.py | 01-audit-opus | 01-audit-opus | 48 |
| /tmp/plan-capture.2vXnHZ/scratch/hook.sh | 02-audit-opus | 02-audit-opus | 66 |
| self/features/audit-bar/audit-report.md | 02-audit-opus | 02-audit-opus | 1522 |

## Warnings

- plan 01-conformance-opus has 0 files_edited; excluded from churn ratio
- plan 02-conformance-sonnet has 0 files_edited; excluded from churn ratio

---

Rates from `analysis/rates_history.json`, last checked 2026-11-18 (fresh as of report generation). This footnote is display-only and does not affect any figure above.
