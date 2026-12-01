# gate-readable-failures — cost and waste report

Generated 2026-11-27T06:19:11.714171+00:00.

Profile: cloud — where the feature was started (env-profile.sh).
Gate: skipped — the base gate at the start (green, or skipped: --no-gate or no gate script).

## Cost

| bucket | usd | % of total |
|---|---|---|
| planning | $0.0000 | 0.0% |
| build | $7.6537 | 71.4% |
| verify | $0.0000 | 0.0% |
| review | $3.0691 | 28.6% |
| **total** | **$10.7228** | 100.0% |

Built direct (`AGENT_DIRECT.md`): build is the implementer's transcript(s), $7.6537, read from `planning.json`; there are no build plans, and the coordinator's minutes on the brief are not separated from it.

cost per plan: $3.5743  
cost per file touched: $1.5318

## Time

| bucket | minutes | usd | usd per minute |
|---|---|---|---|
| build: implementer | 22.1 | $7.6537 | $0.3461 |
| ↳ acceptance tests | 4.6 |  |  |
| ↳ implementation | 13.1 |  |  |
| ↳ gate | 0.0 |  |  |
| verify | 0.0 | $0.0000 |  |
| review | 8.2 | $3.0691 | $0.3736 |
| **total** | **30.3** | **$10.7228** | $0.3535 |

The implementer's minutes are its transcript span — its working time, since a delegate runs start to finish. Verify and review minutes are summed over plans; the wall clock below is the review runner's own record. The indented rows split that span at the implementer's own checkpoint milestones (`stamp-timing.sh <slug> checkpoint status=…`), so they carry minutes and no separate dollars.

Wall clock, as the runner saw it: **63.8 min** from 2026-11-27T05:15:24+00:00 to 2026-11-27T06:19:11+00:00, PR opened 2026-11-27T06:19:11+00:00.
Passes: review 8.3. Gates: 0.0 min over 0 run(s). Plans as timed by the runner: 11.4 min over 3 run(s).

## Rounds

| round | build usd | build min | verify usd | verify min | review usd | review min | review plan | verdict | escalation brief |
|---|---|---|---|---|---|---|---|---|---|
| 1 | $7.6537 | 22.1 | $0.0000 | 0.0 | $3.0691 | 8.2 | 01-review-opus | clean | — |

A round is build → gate → verify → review, ending in that review's verdict (`agentTooling/LIFECYCLE.md`). Dollars and minutes are the same figures the Cost and Time tables carry, partitioned by the `round` each stamp in `timing.jsonl` records; a stamp written before rounds existed is round 1. The verdict is the review plan's own `plan_end` stamp, and an escalated round links the brief the rework was written from.

## Cold-start tax

214471 cache-creation tokens across build/verify/review plans.

## Model fit

| model | plan count | total turns | total cost usd | minutes | flags |
|---|---|---|---|---|---|
| opus | 3 | 41 | $3.0691 | 8.2 |  |

## Churn

| plan | edit count | files edited | churn ratio |
|---|---|---|---|
| 01-review-opus | 3 | 3 | 1.00 |
| 01-audit-opus | 5 | 4 | 1.25 |

## Plan length vs LoC changed

| plan | plan.md lines | LoC changed |
|---|---|---|
| 01-review-opus | 78 | 118 |
| 01-audit-opus | 166 | 321 |
| 01-conformance-opus | 3 | 0 |

## Re-hunting

none found.

## Plan drift

| plan | edited not listed | listed not edited |
|---|---|---|
| 01-review-opus | /tmp/plan-capture.P5vIR2/scratch/cmp.sh, self/features/gate-readable-failures/CHECKPOINT.md, self/review-report.md | — |
| 01-audit-opus | /tmp/plan-capture.LSlXIv/scratch/attack.sh, /tmp/plan-capture.LSlXIv/scratch/build.sh, /tmp/plan-capture.LSlXIv/scratch/markers.sh, self/features/gate-readable-failures/audit-report.md | — |

## Cross-plan edit overlap

| file | earlier plan | later plan | overlap chars |
|---|---|---|---|
| self/features/gate-readable-failures/audit-report.md | 01-audit-opus | 01-audit-opus | 203 |

## Warnings

- plan 01-conformance-opus has 0 files_edited; excluded from churn ratio

---

Rates from `analysis/rates_history.json`, last checked 2026-11-18 (fresh as of report generation). This footnote is display-only and does not affect any figure above.
