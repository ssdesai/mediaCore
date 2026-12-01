# hook-simple-reader — cost and waste report

Generated 2026-11-24T02:55:27.614447+00:00.

Profile: cloud — where the feature was started (env-profile.sh).
Gate: green — the base gate at the start (green, or skipped: --no-gate or no gate script).

## Cost

| bucket | usd | % of total |
|---|---|---|
| planning | $0.0000 | 0.0% |
| build | $0.0000 | 0.0% |
| verify | $0.0000 | 0.0% |
| review | $2.5348 | 100.0% |
| **total** | **$2.5348** (partial) | 100.0% |

Built direct (`AGENT_DIRECT.md`): build is the implementer's transcript(s), $0.0000, read from `planning.json`; there are no build plans, and the coordinator's minutes on the brief are not separated from it.

**This total is a lower bound** — at least one input is unavailable, so the real cost is higher and the percentages are skewed toward whatever survived.

**Excluded, though they ran:** 01-audit-opus, 01-conformance-opus. Each has a `usage.json` under this feature but no entry in the manifest's `plans` array, so its cost is missing from every figure above. Add the stems and regenerate.

cost per plan: $0.6337  
cost per file touched: $0.4225

## Time

| bucket | minutes | usd | usd per minute |
|---|---|---|---|
| build: implementer | 0.0 | $0.0000 |  |
| ↳ implementation | 1.9 |  |  |
| ↳ gate | 29.4 |  |  |
| verify | 0.0 | $0.0000 |  |
| review | 5.0 | $2.5348 | $0.5085 |
| **total** | **5.0** | **$2.5348** | $0.5085 |

The implementer's minutes are its transcript span — its working time, since a delegate runs start to finish. Verify and review minutes are summed over plans; the wall clock below is the review runner's own record. The indented rows split that span at the implementer's own checkpoint milestones (`stamp-timing.sh <slug> checkpoint status=…`), so they carry minutes and no separate dollars.

Wall clock, as the runner saw it: **86.0 min** from 2026-11-24T01:29:25+00:00 to 2026-11-24T02:55:26+00:00, PR opened 2026-11-24T02:55:26+00:00.
Passes: review 21.6. Gates: 0.0 min over 0 run(s). Plans as timed by the runner: 38.1 min over 6 run(s).

## Rounds

| round | build usd | build min | verify usd | verify min | review usd | review min | review plan | verdict | escalation brief |
|---|---|---|---|---|---|---|---|---|---|
| 1 | $0.0000 | 0.0 | $0.0000 | 0.0 | $1.2967 | 3.2 | 01-review-opus | escalated | escalations/01-review-opus.md |
| 2 | $0.0000 | 0.0 | $0.0000 | 0.0 | $1.2381 | 1.8 | 02-review-sonnet | clean | — |

A round is build → gate → verify → review, ending in that review's verdict (`agentTooling/LIFECYCLE.md`). Dollars and minutes are the same figures the Cost and Time tables carry, partitioned by the `round` each stamp in `timing.jsonl` records; a stamp written before rounds existed is round 1. The verdict is the review plan's own `plan_end` stamp, and an escalated round links the brief the rework was written from.

## Cold-start tax

192708 cache-creation tokens across build/verify/review plans.

## Model fit

| model | plan count | total turns | total cost usd | minutes | flags |
|---|---|---|---|---|---|
| opus | 2 | 40 | $1.9864 | 4.8 |  |
| sonnet | 2 | 2 | $0.5484 | 0.2 | plan 02-review-sonnet finished in 1 turns on sonnet (< 3, haiku may have sufficed); plan 02-conformance-sonnet finished in 1 turns on sonnet (< 3, haiku may have sufficed) |

## Churn

| plan | edit count | files edited | churn ratio |
|---|---|---|---|
| 01-review-opus | 2 | 2 | 1.00 |
| 02-review-sonnet | 1 | 1 | 1.00 |
| 02-audit-opus | 5 | 4 | 1.25 |

## Plan length vs LoC changed

| plan | plan.md lines | LoC changed |
|---|---|---|
| 01-review-opus | 73 | 76 |
| 02-review-sonnet | 48 | 48 |
| 02-audit-opus | 164 | 159 |
| 02-conformance-sonnet | 3 | 0 |

## Re-hunting

| target | tool | plans |
|---|---|---|
| `/home/user/agenttooling/hooks/simple_line.py` | Read | 01-review-opus, 02-audit-opus |

## Plan drift

| plan | edited not listed | listed not edited |
|---|---|---|
| 01-review-opus | /tmp/plan-capture.ImOKnf/scratch/probe.sh, self/review-report.md | — |
| 02-review-sonnet | self/review-report.md | — |
| 02-audit-opus | /tmp/plan-capture.sUsDYe/scratch/one.py, /tmp/plan-capture.sUsDYe/scratch/probe.py, /tmp/plan-capture.sUsDYe/scratch/setup.sh, self/features/hook-simple-reader/audit-report.md | — |

## Cross-plan edit overlap

| file | earlier plan | later plan | overlap chars |
|---|---|---|---|
| /tmp/plan-capture.sUsDYe/scratch/probe.py | 02-audit-opus | 02-audit-opus | 44 |

## Warnings

- usage.json for 01-audit-opus exists but the manifest does not list it in `plans` — its cost is EXCLUDED from this roll-up; add the stem and re-run
- usage.json for 01-conformance-opus exists but the manifest does not list it in `plans` — its cost is EXCLUDED from this roll-up; add the stem and re-run
- plan 02-conformance-sonnet has 0 files_edited; excluded from churn ratio

---

Rates from `analysis/rates_history.json`, last checked 2026-11-18 (fresh as of report generation). This footnote is display-only and does not affect any figure above.
