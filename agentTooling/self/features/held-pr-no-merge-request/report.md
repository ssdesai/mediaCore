# held-pr-no-merge-request — cost and waste report

Generated 2026-11-21T18:53:51.254474+00:00.

Profile: cloud — where the feature was started (env-profile.sh).
Gate: green — the base gate at the start (green, or skipped: --no-gate or no gate script).

## Cost

| bucket | usd | % of total |
|---|---|---|
| planning | $0.0000 | 0.0% |
| build | $14.5312 | 83.2% |
| verify | $0.0000 | 0.0% |
| review | $2.9238 | 16.8% |
| **total** | **$17.4551** (partial) | 100.0% |

Built direct (`AGENT_DIRECT.md`): build is the implementer's transcript(s), $14.5312, read from `planning.json`; there are no build plans, and the coordinator's minutes on the brief are not separated from it.

**This total is a lower bound** — at least one input is unavailable, so the real cost is higher and the percentages are skewed toward whatever survived.

**Excluded, though they ran:** 01-audit-opus, 01-conformance-opus. Each has a `usage.json` under this feature but no entry in the manifest's `plans` array, so its cost is missing from every figure above. Add the stems and regenerate.

cost per plan: $4.3638  
cost per file touched: $2.9092

## Time

| bucket | minutes | usd | usd per minute |
|---|---|---|---|
| build: implementer | 220.0 | $14.5312 | $0.0661 |
| ↳ acceptance tests | 4.6 |  |  |
| ↳ implementation | 47.7 |  |  |
| ↳ gate | 5.2 |  |  |
| verify | 0.0 | $0.0000 |  |
| review | 7.2 | $2.9238 | $0.4084 |
| **total** | **227.2** | **$17.4551** | $0.0768 |

The implementer's minutes are its transcript span — its working time, since a delegate runs start to finish. Verify and review minutes are summed over plans; the wall clock below is the review runner's own record. The indented rows split that span at the implementer's own checkpoint milestones (`stamp-timing.sh <slug> checkpoint status=…`), so they carry minutes and no separate dollars.

Wall clock, as the runner saw it: **129.7 min** from 2026-11-21T16:44:11+00:00 to 2026-11-21T18:53:50+00:00, PR opened 2026-11-21T18:53:50+00:00.
Passes: review 11.8. Gates: 0.0 min over 0 run(s). Plans as timed by the runner: 14.6 min over 6 run(s).

## Rounds

| round | build usd | build min | verify usd | verify min | review usd | review min | review plan | verdict | escalation brief |
|---|---|---|---|---|---|---|---|---|---|
| 1 | $14.5312 | 220.0 | $0.0000 | 0.0 | $0.8841 | 1.5 | 01-review-opus | clean | — |
| 2 | $0.0000 | 0.0 | $0.0000 | 0.0 | $2.0398 | 5.7 | 02-review-opus | clean | — |

A round is build → gate → verify → review, ending in that review's verdict (`agentTooling/LIFECYCLE.md`). Dollars and minutes are the same figures the Cost and Time tables carry, partitioned by the `round` each stamp in `timing.jsonl` records; a stamp written before rounds existed is round 1. The verdict is the review plan's own `plan_end` stamp, and an escalated round links the brief the rework was written from.

## Cold-start tax

218727 cache-creation tokens across build/verify/review plans.

## Model fit

| model | plan count | total turns | total cost usd | minutes | flags |
|---|---|---|---|---|---|
| opus | 4 | 62 | $2.9238 | 7.2 |  |

## Churn

| plan | edit count | files edited | churn ratio |
|---|---|---|---|
| 01-review-opus | 1 | 1 | 1.00 |
| 02-review-opus | 2 | 2 | 1.00 |
| 02-audit-opus | 4 | 4 | 1.00 |

## Plan length vs LoC changed

| plan | plan.md lines | LoC changed |
|---|---|---|
| 01-review-opus | 62 | 79 |
| 02-review-opus | 37 | 71 |
| 02-audit-opus | 94 | 218 |
| 02-conformance-opus | 3 | 0 |

## Re-hunting

| target | tool | plans |
|---|---|---|
| `/home/user/agentTooling/feature-close.sh` | Read | 01-review-opus, 02-review-opus |

## Plan drift

| plan | edited not listed | listed not edited |
|---|---|---|
| 01-review-opus | self/review-report.md | — |
| 02-review-opus | self/review-report.md, templates/README.md | — |
| 02-audit-opus | /tmp/plan-capture.EXPzTO/scratch/inject.sh, /tmp/plan-capture.EXPzTO/scratch/matrix.py, /tmp/plan-capture.EXPzTO/scratch/setup.sh, self/features/held-pr-no-merge-request/audit-report.md | — |

## Cross-plan edit overlap

none found.

## Warnings

- usage.json for 01-audit-opus exists but the manifest does not list it in `plans` — its cost is EXCLUDED from this roll-up; add the stem and re-run
- usage.json for 01-conformance-opus exists but the manifest does not list it in `plans` — its cost is EXCLUDED from this roll-up; add the stem and re-run
- plan 02-conformance-opus has 0 files_edited; excluded from churn ratio

---

Rates from `analysis/rates_history.json`, last checked 2026-11-18 (fresh as of report generation). This footnote is display-only and does not affect any figure above.
