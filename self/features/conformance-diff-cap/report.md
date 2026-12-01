# conformance-diff-cap — cost and waste report

Generated 2026-11-28T09:24:45.334267+00:00.

Profile: cloud — where the feature was started (env-profile.sh).
Gate: green — the base gate at the start (green, or skipped: --no-gate or no gate script).

## Cost

| bucket | usd | % of total |
|---|---|---|
| planning | $0.0000 | 0.0% |
| build | $4.4174 | 61.9% |
| verify | $0.0000 | 0.0% |
| review | $2.7240 | 38.1% |
| **total** | **$7.1415** | 100.0% |

Built direct (`AGENT_DIRECT.md`): build is the implementer's transcript(s), $4.4174, read from `planning.json`; there are no build plans, and the coordinator's minutes on the brief are not separated from it.

cost per plan: $1.1902  
cost per file touched: $0.7935

## Time

| bucket | minutes | usd | usd per minute |
|---|---|---|---|
| build: implementer | 70.5 | $4.4174 | $0.0627 |
| verify | 0.0 | $0.0000 |  |
| review | 4.4 | $2.7240 | $0.6225 |
| **total** | **74.8** | **$7.1415** | $0.0954 |

The implementer's minutes are its transcript span — its working time, since a delegate runs start to finish. Verify and review minutes are summed over plans; the wall clock below is the review runner's own record.

Wall clock, as the runner saw it: **5.9 min** from 2026-11-28T09:18:48+00:00 to 2026-11-28T09:24:44+00:00, PR opened 2026-11-28T09:24:44+00:00.
Passes: review 4.6. Gates: 0.0 min over 0 run(s). Plans as timed by the runner: 6.4 min over 6 run(s).

## Rounds

| round | build usd | build min | verify usd | verify min | review usd | review min | review plan | verdict | escalation brief |
|---|---|---|---|---|---|---|---|---|---|
| 1 | $4.4174 † | 70.5 † | $0.0000 | 0.0 | $1.5592 | 3.0 | 01-review-opus | clean | — |
| 2 | $0.0000 † | 0.0 † | $0.0000 | 0.0 | $1.1648 | 1.4 | 02-review-opus | clean | — |

† build: the build is the implementer's transcript, priced as one figure, and this feature stamped no `checkpoint` event — nothing divides it by round, so all of it sits in round 1

A round is build → gate → verify → review, ending in that review's verdict (`agentTooling/LIFECYCLE.md`). Dollars and minutes are the same figures the Cost and Time tables carry, partitioned by the `round` each stamp in `timing.jsonl` records; a stamp written before rounds existed is round 1. The verdict is the review plan's own `plan_end` stamp, and an escalated round links the brief the rework was written from.

## Cold-start tax

208172 cache-creation tokens across build/verify/review plans.

## Model fit

| model | plan count | total turns | total cost usd | minutes | flags |
|---|---|---|---|---|---|
| opus | 6 | 64 | $2.7240 | 4.4 |  |

## Churn

| plan | edit count | files edited | churn ratio |
|---|---|---|---|
| 01-review-opus | 2 | 2 | 1.00 |
| 01-audit-opus | 6 | 5 | 1.20 |
| 02-review-opus | 2 | 2 | 1.00 |
| 02-audit-opus | 2 | 2 | 1.00 |

## Plan length vs LoC changed

| plan | plan.md lines | LoC changed |
|---|---|---|
| 01-review-opus | 52 | 74 |
| 01-audit-opus | 166 | 189 |
| 01-conformance-opus | 3 | 0 |
| 02-review-opus | 57 | 68 |
| 02-audit-opus | 166 | 71 |
| 02-conformance-opus | 3 | 0 |

## Re-hunting

| target | tool | plans |
|---|---|---|
| `/home/user/agentTooling/run-review.sh` | Read | 01-audit-opus, 01-review-opus |
| `/home/user/agentTooling/self/gate-report.txt` | Read | 01-review-opus, 02-review-opus |

## Plan drift

| plan | edited not listed | listed not edited |
|---|---|---|
| 01-review-opus | LIFECYCLE.md, self/review-report.md | — |
| 01-audit-opus | /tmp/plan-capture.gr2YHi/scratch/all.sh, /tmp/plan-capture.gr2YHi/scratch/drive.sh, /tmp/plan-capture.gr2YHi/scratch/edge.sh, /tmp/plan-capture.gr2YHi/scratch/mk.sh, self/features/conformance-diff-cap/audit-report.md | — |
| 02-review-opus | self/features/conformance-diff-cap/README.md, self/review-report.md | — |
| 02-audit-opus | /tmp/plan-capture.bqQktn/scratch/cmp.sh, self/features/conformance-diff-cap/audit-report.md | — |

## Cross-plan edit overlap

| file | earlier plan | later plan | overlap chars |
|---|---|---|---|
| /tmp/plan-capture.gr2YHi/scratch/drive.sh | 01-audit-opus | 01-audit-opus | 51 |

## Warnings

- plan 01-conformance-opus has 0 files_edited; excluded from churn ratio
- plan 02-conformance-opus has 0 files_edited; excluded from churn ratio

---

Rates from `analysis/rates_history.json`, last checked 2026-11-18 (fresh as of report generation). This footnote is display-only and does not affect any figure above.
