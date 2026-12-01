# start-light-path — cost and waste report

Generated 2026-11-30T01:13:32.416627+00:00.

Profile: cloud — where the feature was started (env-profile.sh).
Gate: green — the base gate at the start (green, or skipped: --no-gate or no gate script).

## Cost

| bucket | usd | % of total |
|---|---|---|
| planning | $0.0000 | 0.0% |
| build | $16.0044 | 60.1% |
| verify | $0.0000 | 0.0% |
| review | $10.6323 | 39.9% |
| **total** | **$26.6368** | 100.0% |

Built direct (`AGENT_DIRECT.md`): build is the implementer's transcript(s), $16.0044, read from `planning.json`; there are no build plans, and the coordinator's minutes on the brief are not separated from it.

cost per plan: $2.9596  
cost per file touched: $1.4798

## Time

| bucket | minutes | usd | usd per minute |
|---|---|---|---|
| build: implementer | 669.7 | $16.0044 | $0.0239 |
| verify | 0.0 | $0.0000 |  |
| review | 26.8 | $10.6323 | $0.3968 |
| **total** | **696.5** | **$26.6368** | $0.0382 |

The implementer's minutes are its transcript span — its working time, since a delegate runs start to finish. Verify and review minutes are summed over plans; the wall clock below is the review runner's own record.

Wall clock, as the runner saw it: **561.4 min** from 2026-11-29T15:52:08+00:00 to 2026-11-30T01:13:31+00:00, PR opened 2026-11-30T01:13:31+00:00.
Passes: review 27.3. Gates: 0.0 min over 0 run(s). Plans as timed by the runner: 33.5 min over 9 run(s).

## Rounds

| round | build usd | build min | verify usd | verify min | review usd | review min | review plan | verdict | escalation brief |
|---|---|---|---|---|---|---|---|---|---|
| 1 | $16.0044 † | 669.7 † | $0.0000 | 0.0 | $5.0345 | 17.8 | 01-review-opus | escalated | escalations/01-review-opus.md |
| 2 | $0.0000 † | 0.0 † | $0.0000 | 0.0 | $3.3446 | 6.1 | 02-review-opus | clean | — |
| 3 | $0.0000 † | 0.0 † | $0.0000 | 0.0 | $2.2533 | 2.9 | 03-review-opus | clean | — |

† build: the build is the implementer's transcript, priced as one figure, and this feature stamped no `checkpoint` event — nothing divides it by round, so all of it sits in round 1

A round is build → gate → verify → review, ending in that review's verdict (`agentTooling/LIFECYCLE.md`). Dollars and minutes are the same figures the Cost and Time tables carry, partitioned by the `round` each stamp in `timing.jsonl` records; a stamp written before rounds existed is round 1. The verdict is the review plan's own `plan_end` stamp, and an escalated round links the brief the rework was written from.

## Cold-start tax

716595 cache-creation tokens across build/verify/review plans.

## Model fit

| model | plan count | total turns | total cost usd | minutes | flags |
|---|---|---|---|---|---|
| opus | 9 | 198 | $10.6323 | 26.8 |  |

## Churn

| plan | edit count | files edited | churn ratio |
|---|---|---|---|
| 01-review-opus | 3 | 1 | 3.00 |
| 01-audit-opus | 12 | 9 | 1.33 |
| 02-review-opus | 1 | 1 | 1.00 |
| 02-audit-opus | 10 | 7 | 1.43 |
| 03-audit-opus | 4 | 3 | 1.33 |
| 03-review-opus | 1 | 1 | 1.00 |

## Plan length vs LoC changed

| plan | plan.md lines | LoC changed |
|---|---|---|
| 01-review-opus | 85 | 85 |
| 01-audit-opus | 171 | 538 |
| 01-conformance-opus | 3 | 0 |
| 02-review-opus | 137 | 90 |
| 02-audit-opus | 171 | 353 |
| 02-conformance-opus | 3 | 0 |
| 03-audit-opus | 171 | 175 |
| 03-conformance-opus | 3 | 0 |
| 03-review-opus | 78 | 56 |

## Re-hunting

| target | tool | plans |
|---|---|---|
| `/home/user/agentTooling/feature-close.sh` | Read | 01-audit-opus, 02-audit-opus, 03-audit-opus |
| `/home/user/agentTooling/self/features/start-light-path/NOTES.md` | Read | 01-review-opus, 03-review-opus |
| `/home/user/agentTooling/self/features/start-light-path/escalations/01-audit-opus.md` | Read | 02-audit-opus, 03-audit-opus |
| `/home/user/agentTooling/self/tests/cloud-start.sh` | Read | 02-audit-opus, 02-review-opus |

## Plan drift

| plan | edited not listed | listed not edited |
|---|---|---|
| 01-review-opus | self/review-report.md | — |
| 01-audit-opus | /tmp/plan-capture.XDJXEd/scratch/base-route.sh, /tmp/plan-capture.XDJXEd/scratch/basepin.sh, /tmp/plan-capture.XDJXEd/scratch/cases.sh, /tmp/plan-capture.XDJXEd/scratch/gate.sh, /tmp/plan-capture.XDJXEd/scratch/hookrun.sh, /tmp/plan-capture.XDJXEd/scratch/pin.sh, /tmp/plan-capture.XDJXEd/scratch/setup.sh, /tmp/plan-capture.XDJXEd/scratch/start.sh, self/features/start-light-path/audit-report.md | — |
| 02-review-opus | self/review-report.md | — |
| 02-audit-opus | /tmp/plan-capture.Pr5UlI/scratch/basepin.sh, /tmp/plan-capture.Pr5UlI/scratch/c24.sh, /tmp/plan-capture.Pr5UlI/scratch/cases.sh, /tmp/plan-capture.Pr5UlI/scratch/f3.sh, /tmp/plan-capture.Pr5UlI/scratch/pin.sh, /tmp/plan-capture.Pr5UlI/scratch/setup.sh, self/features/start-light-path/audit-report.md | — |
| 03-audit-opus | /tmp/plan-capture.YdD0WW/scratch/cases.sh, /tmp/plan-capture.YdD0WW/scratch/setup.sh, self/features/start-light-path/audit-report.md | — |
| 03-review-opus | self/review-report.md | — |

## Cross-plan edit overlap

| file | earlier plan | later plan | overlap chars |
|---|---|---|---|
| self/review-report.md | 01-review-opus | 01-review-opus | 47 |
| self/review-report.md | 01-review-opus | 01-review-opus | 77 |
| /tmp/plan-capture.XDJXEd/scratch/gate.sh | 01-audit-opus | 01-audit-opus | 40 |
| /tmp/plan-capture.Pr5UlI/scratch/c24.sh | 02-audit-opus | 02-audit-opus | 45 |
| self/features/start-light-path/audit-report.md | 03-audit-opus | 03-audit-opus | 146 |

## Warnings

- plan 01-conformance-opus has 0 files_edited; excluded from churn ratio
- plan 02-conformance-opus has 0 files_edited; excluded from churn ratio
- plan 03-conformance-opus has 0 files_edited; excluded from churn ratio

---

Rates from `analysis/rates_history.json`, last checked 2026-11-18 (fresh as of report generation). This footnote is display-only and does not affect any figure above.
