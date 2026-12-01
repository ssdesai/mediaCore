# owner-decisions-section — cost and waste report

Generated 2026-11-22T02:40:45.841033+00:00.

Profile: cloud — where the feature was started (env-profile.sh).
Gate: green — the base gate at the start (green, or skipped: --no-gate or no gate script).

## Cost

| bucket | usd | % of total |
|---|---|---|
| planning | $0.0000 | 0.0% |
| build | $33.9819 | 86.4% |
| verify | $0.0000 | 0.0% |
| review | $5.3676 | 13.6% |
| **total** | **$39.3495** (partial) | 100.0% |

Built direct (`AGENT_DIRECT.md`): build is the implementer's transcript(s), $33.9819, read from `planning.json`; there are no build plans, and the coordinator's minutes on the brief are not separated from it.

**This total is a lower bound** — at least one input is unavailable, so the real cost is higher and the percentages are skewed toward whatever survived.

**Excluded, though they ran:** 01-audit-opus, 01-conformance-opus. Each has a `usage.json` under this feature but no entry in the manifest's `plans` array, so its cost is missing from every figure above. Add the stems and regenerate.

cost per plan: $9.8374  
cost per file touched: $4.3722

## Time

| bucket | minutes | usd | usd per minute |
|---|---|---|---|
| build: implementer | 346.4 | $33.9819 | $0.0981 |
| ↳ acceptance tests | 4.2 |  |  |
| ↳ implementation | 65.5 |  |  |
| ↳ gate | 27.1 |  |  |
| verify | 0.0 | $0.0000 |  |
| review | 11.6 | $5.3676 | $0.4610 |
| **total** | **358.1** | **$39.3495** | $0.1099 |

The implementer's minutes are its transcript span — its working time, since a delegate runs start to finish. Verify and review minutes are summed over plans; the wall clock below is the review runner's own record. The indented rows split that span at the implementer's own checkpoint milestones (`stamp-timing.sh <slug> checkpoint status=…`), so they carry minutes and no separate dollars.

Wall clock, as the runner saw it: **177.6 min** from 2026-11-21T23:43:08+00:00 to 2026-11-22T02:40:44+00:00, PR opened 2026-11-22T02:40:44+00:00.
Passes: review 15.8. Gates: 0.0 min over 0 run(s). Plans as timed by the runner: 23.8 min over 6 run(s).

## Rounds

| round | build usd | build min | verify usd | verify min | review usd | review min | review plan | verdict | escalation brief |
|---|---|---|---|---|---|---|---|---|---|
| 1 | $33.9819 † | 346.4 † | $0.0000 | 0.0 | $1.7953 | 5.1 | 01-review-opus | clean | — |
| 2 | $0.0000 † | 0.0 † | $0.0000 | 0.0 | $3.5722 | 6.6 | 02-review-opus | clean | — |

† build: the build is the implementer's transcript, priced as one figure, and its `checkpoint` stamps span rounds 1, 2 — one figure cannot be divided between them, so all of it sits in round 1

A round is build → gate → verify → review, ending in that review's verdict (`agentTooling/LIFECYCLE.md`). Dollars and minutes are the same figures the Cost and Time tables carry, partitioned by the `round` each stamp in `timing.jsonl` records; a stamp written before rounds existed is round 1. The verdict is the review plan's own `plan_end` stamp, and an escalated round links the brief the rework was written from.

## Cold-start tax

368850 cache-creation tokens across build/verify/review plans.

## Model fit

| model | plan count | total turns | total cost usd | minutes | flags |
|---|---|---|---|---|---|
| opus | 4 | 92 | $5.3676 | 11.6 |  |

## Churn

| plan | edit count | files edited | churn ratio |
|---|---|---|---|
| 01-review-opus | 10 | 6 | 1.67 |
| 02-review-opus | 1 | 1 | 1.00 |
| 02-audit-opus | 6 | 3 | 2.00 |

## Plan length vs LoC changed

| plan | plan.md lines | LoC changed |
|---|---|---|
| 01-review-opus | 86 | 164 |
| 02-review-opus | 62 | 109 |
| 02-audit-opus | 97 | 335 |
| 02-conformance-opus | 3 | 0 |

## Re-hunting

| target | tool | plans |
|---|---|---|
| `/home/user/agentTooling/conformance.py` | Read | 01-review-opus, 02-audit-opus, 02-review-opus |

## Plan drift

| plan | edited not listed | listed not edited |
|---|---|---|
| 01-review-opus | /tmp/plan-capture.ejehYX/scratch/rev.md, /tmp/plan-capture.ejehYX/scratch/rev2.md, conformance.py, self/review-report.md, self/tests/README.md, self/tests/owner-decisions-section.sh | — |
| 02-review-opus | self/review-report.md | — |
| 02-audit-opus | /tmp/plan-capture.MGwTC3/scratch/drive.py, /tmp/plan-capture.MGwTC3/scratch/setup.sh, self/features/owner-decisions-section/audit-report.md | — |

## Cross-plan edit overlap

| file | earlier plan | later plan | overlap chars |
|---|---|---|---|
| self/review-report.md | 01-review-opus | 01-review-opus | 318 |

## Warnings

- usage.json for 01-audit-opus exists but the manifest does not list it in `plans` — its cost is EXCLUDED from this roll-up; add the stem and re-run
- usage.json for 01-conformance-opus exists but the manifest does not list it in `plans` — its cost is EXCLUDED from this roll-up; add the stem and re-run
- plan 02-conformance-opus has 0 files_edited; excluded from churn ratio

---

Rates from `analysis/rates_history.json`, last checked 2026-11-18 (fresh as of report generation). This footnote is display-only and does not affect any figure above.
