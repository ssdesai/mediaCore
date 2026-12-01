# conformance-parser-hardening — cost and waste report

Generated 2026-11-30T18:03:33.941468+00:00.

Profile: cloud — where the feature was started (env-profile.sh).
Gate: green — the base gate at the start (green, or skipped: --no-gate or no gate script).

## Cost

| bucket | usd | % of total |
|---|---|---|
| planning | $0.0000 | 0.0% |
| build | $9.9956 | 66.4% |
| verify | $0.0000 | 0.0% |
| review | $5.0583 | 33.6% |
| **total** | **$15.0539** | 100.0% |

Built direct (`AGENT_DIRECT.md`): build is the implementer's transcript(s), $9.9956, read from `planning.json`; there are no build plans, and the coordinator's minutes on the brief are not separated from it.

cost per plan: $2.5090  
cost per file touched: $1.6727

## Time

| bucket | minutes | usd | usd per minute |
|---|---|---|---|
| build: implementer | 69.0 | $9.9956 | $0.1448 |
| verify | 0.0 | $0.0000 |  |
| review | 15.0 | $5.0583 | $0.3370 |
| **total** | **84.0** | **$15.0539** | $0.1791 |

The implementer's minutes are its transcript span — its working time, since a delegate runs start to finish. Verify and review minutes are summed over plans; the wall clock below is the review runner's own record.

Wall clock, as the runner saw it: **17.4 min** from 2026-11-30T17:46:09+00:00 to 2026-11-30T18:03:33+00:00, PR opened 2026-11-30T18:03:33+00:00.
Passes: review 15.3. Gates: 0.0 min over 0 run(s). Plans as timed by the runner: 18.6 min over 6 run(s).

## Rounds

| round | build usd | build min | verify usd | verify min | review usd | review min | review plan | verdict | escalation brief |
|---|---|---|---|---|---|---|---|---|---|
| 1 | $9.9956 † | 69.0 † | $0.0000 | 0.0 | $3.6410 | 8.4 | 01-review-opus | clean | — |
| 2 | $0.0000 † | 0.0 † | $0.0000 | 0.0 | $1.4174 | 6.6 | 02-review-opus | clean | — |

† build: the build is the implementer's transcript, priced as one figure, and this feature stamped no `checkpoint` event — nothing divides it by round, so all of it sits in round 1

A round is build → gate → verify → review, ending in that review's verdict (`agentTooling/LIFECYCLE.md`). Dollars and minutes are the same figures the Cost and Time tables carry, partitioned by the `round` each stamp in `timing.jsonl` records; a stamp written before rounds existed is round 1. The verdict is the review plan's own `plan_end` stamp, and an escalated round links the brief the rework was written from.

## Cold-start tax

363391 cache-creation tokens across build/verify/review plans.

## Model fit

| model | plan count | total turns | total cost usd | minutes | flags |
|---|---|---|---|---|---|
| opus | 6 | 86 | $5.0583 | 15.0 |  |

## Churn

| plan | edit count | files edited | churn ratio |
|---|---|---|---|
| 01-review-opus | 4 | 2 | 2.00 |
| 01-audit-opus | 7 | 5 | 1.40 |
| 02-audit-opus | 3 | 2 | 1.50 |
| 02-review-opus | 2 | 2 | 1.00 |

## Plan length vs LoC changed

| plan | plan.md lines | LoC changed |
|---|---|---|
| 01-review-opus | 91 | 66 |
| 01-audit-opus | 168 | 373 |
| 01-conformance-opus | 3 | 0 |
| 02-audit-opus | 168 | 77 |
| 02-conformance-opus | 3 | 0 |
| 02-review-opus | 71 | 70 |

## Re-hunting

none found.

## Plan drift

| plan | edited not listed | listed not edited |
|---|---|---|
| 01-review-opus | /tmp/plan-capture.jURSAM/scratch/briefs.sh, self/review-report.md | — |
| 01-audit-opus | /tmp/plan-capture.gdfsYu/scratch/body_attack.py, /tmp/plan-capture.gdfsYu/scratch/close_attack.py, /tmp/plan-capture.gdfsYu/scratch/decoy_fuzz.py, /tmp/plan-capture.gdfsYu/scratch/scope_attack.py, self/features/conformance-parser-hardening/audit-report.md | — |
| 02-audit-opus | /tmp/plan-capture.hOKwb1/scratch/build.sh, self/features/conformance-parser-hardening/audit-report.md | — |
| 02-review-opus | self/features/conformance-parser-hardening/README.md, self/review-report.md | — |

## Cross-plan edit overlap

| file | earlier plan | later plan | overlap chars |
|---|---|---|---|
| /tmp/plan-capture.gdfsYu/scratch/decoy_fuzz.py | 01-audit-opus | 01-audit-opus | 183 |
| self/features/conformance-parser-hardening/audit-report.md | 01-audit-opus | 01-audit-opus | 230 |
| self/features/conformance-parser-hardening/audit-report.md | 02-audit-opus | 02-audit-opus | 312 |

## Warnings

- plan 01-conformance-opus has 0 files_edited; excluded from churn ratio
- plan 02-conformance-opus has 0 files_edited; excluded from churn ratio

---

Rates from `analysis/rates_history.json`, last checked 2026-11-18 (fresh as of report generation). This footnote is display-only and does not affect any figure above.
