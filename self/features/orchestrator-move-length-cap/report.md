# orchestrator-move-length-cap — cost and waste report

Generated 2026-11-21T02:24:20.265999+00:00.

Profile: cloud — where the feature was started (env-profile.sh).
Gate: green — the base gate at the start (green, or skipped: --no-gate or no gate script).

## Cost

| bucket | usd | % of total |
|---|---|---|
| planning | $0.0000 | 0.0% |
| build | $16.4921 | 66.0% |
| verify | $0.0000 | 0.0% |
| review | $8.4993 | 34.0% |
| **total** | **$24.9914** | 100.0% |

Built direct (`AGENT_DIRECT.md`): build is the implementer's transcript(s), $16.4921, read from `planning.json`; there are no build plans, and the coordinator's minutes on the brief are not separated from it.

cost per plan: $2.7768  
cost per file touched: $1.2496

## Time

| bucket | minutes | usd | usd per minute |
|---|---|---|---|
| build: implementer | 501.7 | $16.4921 | $0.0329 |
| verify | 0.0 | $0.0000 |  |
| review | 17.4 | $8.4993 | $0.4887 |
| **total** | **519.1** | **$24.9914** | $0.0481 |

The implementer's minutes are its transcript span — its working time, since a delegate runs start to finish. Verify and review minutes are summed over plans; the wall clock below is the review runner's own record.

Wall clock, as the runner saw it: **154.8 min** from 2026-11-20T23:02:28+00:00 to 2026-11-21T01:37:16+00:00.
Passes: review 31.5. Gates: 0.0 min over 0 run(s). Plans as timed by the runner: 38.8 min over 9 run(s).

## Rounds

| round | build usd | build min | verify usd | verify min | review usd | review min | review plan | verdict | escalation brief |
|---|---|---|---|---|---|---|---|---|---|
| 1 | $16.4921 † | 501.7 † | $0.0000 | 0.0 | $3.1686 | 3.2 | 01-review-opus | escalated | escalations/01-review-opus.md |
| 2 | $0.0000 † | 0.0 † | $0.0000 | 0.0 | $2.3816 | 11.8 | 02-review-opus | clean | — |
| 3 | $0.0000 † | 0.0 † | $0.0000 | 0.0 | $2.9491 | 2.4 | 03-review-opus | clean | — |

† build: the build is the implementer's transcript, priced as one figure, and this feature stamped no `checkpoint` event — nothing divides it by round, so all of it sits in round 1

A round is build → gate → verify → review, ending in that review's verdict (`agentTooling/LIFECYCLE.md`). Dollars and minutes are the same figures the Cost and Time tables carry, partitioned by the `round` each stamp in `timing.jsonl` records; a stamp written before rounds existed is round 1. The verdict is the review plan's own `plan_end` stamp, and an escalated round links the brief the rework was written from.

## Cold-start tax

403125 cache-creation tokens across build/verify/review plans.

## Model fit

| model | plan count | total turns | total cost usd | minutes | flags |
|---|---|---|---|---|---|
| opus | 9 | 77 | $8.4993 | 17.4 |  |

## Churn

| plan | edit count | files edited | churn ratio |
|---|---|---|---|
| 01-review-opus | 1 | 1 | 1.00 |
| 01-audit-opus | 9 | 7 | 1.29 |
| 02-review-opus | 5 | 3 | 1.67 |
| 02-audit-opus | 4 | 4 | 1.00 |
| 03-review-opus | 3 | 2 | 1.50 |
| 03-audit-opus | 9 | 7 | 1.29 |

## Plan length vs LoC changed

| plan | plan.md lines | LoC changed |
|---|---|---|
| 01-review-opus | 76 | 66 |
| 01-audit-opus | 85 | 338 |
| 01-conformance-opus | 3 | 0 |
| 02-review-opus | 69 | 108 |
| 02-audit-opus | 85 | 320 |
| 02-conformance-opus | 3 | 0 |
| 03-review-opus | 67 | 105 |
| 03-audit-opus | 83 | 353 |
| 03-conformance-opus | 3 | 0 |

## Re-hunting

| target | tool | plans |
|---|---|---|
| `/home/user/agentTooling/hooks/allow-repo-commands.sh` | Read | 01-audit-opus, 03-audit-opus |
| `/home/user/agentTooling/self/features/orchestrator-move-length-cap/audit-report.md` | Read | 02-audit-opus, 03-audit-opus |

## Plan drift

| plan | edited not listed | listed not edited |
|---|---|---|
| 01-review-opus | self/review-report.md | — |
| 01-audit-opus | /tmp/plan-capture.BpXieR/scratch/carry_attack.py, /tmp/plan-capture.BpXieR/scratch/head/self/tests/consumer-record-guard.sh, /tmp/plan-capture.BpXieR/scratch/head/self/tests/hook-orchestrator-role.sh, /tmp/plan-capture.BpXieR/scratch/head/self/tests/orchestration-records-in-repo.sh, /tmp/plan-capture.BpXieR/scratch/rename.sh, /tmp/plan-capture.BpXieR/scratch/stubs.sh, self/features/orchestrator-move-length-cap/audit-report.md | — |
| 02-review-opus | conformance.py, feature-close.sh, self/review-report.md | — |
| 02-audit-opus | /tmp/plan-capture.l4Z9GG/scratch/carry_attack.py, /tmp/plan-capture.l4Z9GG/scratch/setup.sh, /tmp/plan-capture.l4Z9GG/scratch/wiring.sh, self/features/orchestrator-move-length-cap/audit-report.md | — |
| 03-review-opus | self/features/orchestrator-move-length-cap/NOTES.md, self/review-report.md | — |
| 03-audit-opus | /tmp/plan-capture.Nim8gW/scratch/build.sh, /tmp/plan-capture.Nim8gW/scratch/compare.py, /tmp/plan-capture.Nim8gW/scratch/goahead.sh, /tmp/plan-capture.Nim8gW/scratch/inject.py, /tmp/plan-capture.Nim8gW/scratch/inject_stubs.py, /tmp/plan-capture.Nim8gW/scratch/sr.sh, self/features/orchestrator-move-length-cap/audit-report.md | — |

## Cross-plan edit overlap

| file | earlier plan | later plan | overlap chars |
|---|---|---|---|
| /tmp/plan-capture.BpXieR/scratch/carry_attack.py | 01-audit-opus | 01-audit-opus | 68 |
| /tmp/plan-capture.BpXieR/scratch/carry_attack.py | 01-audit-opus | 01-audit-opus | 64 |
| feature-close.sh | 02-review-opus | 02-review-opus | 209 |
| /tmp/plan-capture.Nim8gW/scratch/inject_stubs.py | 03-audit-opus | 03-audit-opus | 85 |

## Warnings

- plan 01-conformance-opus has 0 files_edited; excluded from churn ratio
- plan 02-conformance-opus has 0 files_edited; excluded from churn ratio
- plan 03-conformance-opus has 0 files_edited; excluded from churn ratio

---

Rates from `analysis/rates_history.json`, last checked 2026-11-18 (fresh as of report generation). This footnote is display-only and does not affect any figure above.
