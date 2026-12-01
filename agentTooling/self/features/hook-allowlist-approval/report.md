# hook-allowlist-approval — cost and waste report

Generated 2026-11-24T11:40:22.374881+00:00.

Profile: cloud — where the feature was started (env-profile.sh).
Gate: green — the base gate at the start (green, or skipped: --no-gate or no gate script).

## Cost

| bucket | usd | % of total |
|---|---|---|
| planning | $0.0000 | 0.0% |
| build | $24.9350 | 81.0% |
| verify | $0.0000 | 0.0% |
| review | $5.8648 | 19.0% |
| **total** | **$30.7998** | 100.0% |

Built direct (`AGENT_DIRECT.md`): build is the implementer's transcript(s), $24.9350, read from `planning.json`; there are no build plans, and the coordinator's minutes on the brief are not separated from it.

cost per plan: $5.1333  
cost per file touched: $1.8118

## Time

| bucket | minutes | usd | usd per minute |
|---|---|---|---|
| build: implementer | 105.9 | $24.9350 | $0.2354 |
| ↳ acceptance tests | 11.9 |  |  |
| ↳ implementation | 59.3 |  |  |
| ↳ gate | 28.8 |  |  |
| verify | 0.0 | $0.0000 |  |
| review | 14.8 | $5.8648 | $0.3954 |
| **total** | **120.7** | **$30.7998** | $0.2551 |

The implementer's minutes are its transcript span — its working time, since a delegate runs start to finish. Verify and review minutes are summed over plans; the wall clock below is the review runner's own record. The indented rows split that span at the implementer's own checkpoint milestones (`stamp-timing.sh <slug> checkpoint status=…`), so they carry minutes and no separate dollars.

Wall clock, as the runner saw it: **461.6 min** from 2026-11-24T03:58:42+00:00 to 2026-11-24T11:40:21+00:00, PR opened 2026-11-24T11:40:21+00:00.
Passes: review 15.2. Gates: 0.0 min over 0 run(s). Plans as timed by the runner: 19.4 min over 6 run(s).

## Rounds

| round | build usd | build min | verify usd | verify min | review usd | review min | review plan | verdict | escalation brief |
|---|---|---|---|---|---|---|---|---|---|
| 1 | $24.9350 | 105.9 | $0.0000 | 0.0 | $4.7608 | 12.9 | 01-review-opus | escalated | escalations/01-review-opus.md |
| 2 | $0.0000 | 0.0 | $0.0000 | 0.0 | $1.1040 | 2.0 | 02-review-sonnet | clean | — |

A round is build → gate → verify → review, ending in that review's verdict (`agentTooling/LIFECYCLE.md`). Dollars and minutes are the same figures the Cost and Time tables carry, partitioned by the `round` each stamp in `timing.jsonl` records; a stamp written before rounds existed is round 1. The verdict is the review plan's own `plan_end` stamp, and an escalated round links the brief the rework was written from.

## Cold-start tax

443719 cache-creation tokens across build/verify/review plans.

## Model fit

| model | plan count | total turns | total cost usd | minutes | flags |
|---|---|---|---|---|---|
| opus | 4 | 89 | $5.3495 | 14.2 |  |
| sonnet | 2 | 9 | $0.5153 | 0.7 | plan 02-conformance-sonnet finished in 1 turns on sonnet (< 3, haiku may have sufficed) |

## Churn

| plan | edit count | files edited | churn ratio |
|---|---|---|---|
| 01-review-opus | 4 | 3 | 1.33 |
| 01-audit-opus | 14 | 12 | 1.17 |
| 02-review-sonnet | 1 | 1 | 1.00 |
| 02-audit-opus | 3 | 3 | 1.00 |

## Plan length vs LoC changed

| plan | plan.md lines | LoC changed |
|---|---|---|
| 01-review-opus | 93 | 98 |
| 01-audit-opus | 165 | 646 |
| 01-conformance-opus | 3 | 0 |
| 02-review-sonnet | 54 | 46 |
| 02-audit-opus | 165 | 193 |
| 02-conformance-sonnet | 3 | 0 |

## Re-hunting

| target | tool | plans |
|---|---|---|
| `/home/user/agenttooling/hooks/allow-repo-commands.sh` | Read | 01-audit-opus, 01-review-opus |

## Plan drift

| plan | edited not listed | listed not edited |
|---|---|---|
| 01-review-opus | hooks/README.md, hooks/allow-repo-commands.sh, self/review-report.md | — |
| 01-audit-opus | /tmp/plan-capture.3yJIs3/scratch/cases1.json, /tmp/plan-capture.3yJIs3/scratch/cases2.json, /tmp/plan-capture.3yJIs3/scratch/cases3.json, /tmp/plan-capture.3yJIs3/scratch/cases4.json, /tmp/plan-capture.3yJIs3/scratch/dots.sh, /tmp/plan-capture.3yJIs3/scratch/run.py, /tmp/plan-capture.3yJIs3/scratch/seq.py, /tmp/plan-capture.3yJIs3/scratch/setup.sh, /tmp/plan-capture.3yJIs3/scratch/setup2.sh, /tmp/plan-capture.3yJIs3/scratch/stub.sh, /tmp/plan-capture.3yJIs3/scratch/zshcheck.py, self/features/hook-allowlist-approval/audit-report.md | — |
| 02-review-sonnet | self/review-report.md | — |
| 02-audit-opus | /tmp/plan-capture.CjCCq7/scratch/run.py, /tmp/plan-capture.CjCCq7/scratch/setup.sh, self/features/hook-allowlist-approval/audit-report.md | — |

## Cross-plan edit overlap

| file | earlier plan | later plan | overlap chars |
|---|---|---|---|
| /tmp/plan-capture.3yJIs3/scratch/run.py | 01-audit-opus | 01-audit-opus | 45 |
| /tmp/plan-capture.3yJIs3/scratch/run.py | 01-audit-opus | 01-audit-opus | 77 |

## Warnings

- plan 01-conformance-opus has 0 files_edited; excluded from churn ratio
- plan 02-conformance-sonnet has 0 files_edited; excluded from churn ratio

---

Rates from `analysis/rates_history.json`, last checked 2026-11-18 (fresh as of report generation). This footnote is display-only and does not affect any figure above.
