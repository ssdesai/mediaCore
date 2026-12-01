# gate-speed — cost and waste report

Generated 2026-11-30T04:46:57.562901+00:00.

Profile: cloud — where the feature was started (env-profile.sh).
Gate: green — the base gate at the start (green, or skipped: --no-gate or no gate script).

## Cost

| bucket | usd | % of total |
|---|---|---|
| planning | $0.0000 | 0.0% |
| build | $11.3905 | 67.4% |
| verify | $0.0000 | 0.0% |
| review | $5.5139 | 32.6% |
| **total** | **$16.9044** | 100.0% |

Built direct (`AGENT_DIRECT.md`): build is the implementer's transcript(s), $11.3905, read from `planning.json`; there are no build plans, and the coordinator's minutes on the brief are not separated from it.

cost per plan: $2.8174  
cost per file touched: $1.3003

## Time

| bucket | minutes | usd | usd per minute |
|---|---|---|---|
| build: implementer | 104.0 | $11.3905 | $0.1095 |
| verify | 0.0 | $0.0000 |  |
| review | 9.4 | $5.5139 | $0.5886 |
| **total** | **113.4** | **$16.9044** | $0.1491 |

The implementer's minutes are its transcript span — its working time, since a delegate runs start to finish. Verify and review minutes are summed over plans; the wall clock below is the review runner's own record.

Wall clock, as the runner saw it: **11.2 min** from 2026-11-30T04:35:45+00:00 to 2026-11-30T04:46:56+00:00, PR opened 2026-11-30T04:46:56+00:00.
Passes: review 9.6. Gates: 0.0 min over 0 run(s). Plans as timed by the runner: 14.3 min over 6 run(s).

## Rounds

| round | build usd | build min | verify usd | verify min | review usd | review min | review plan | verdict | escalation brief |
|---|---|---|---|---|---|---|---|---|---|
| 1 | $11.3905 † | 104.0 † | $0.0000 | 0.0 | $3.5583 | 7.3 | 01-review-opus | clean | — |
| 2 | $0.0000 † | 0.0 † | $0.0000 | 0.0 | $1.9555 | 2.1 | 02-review-opus | clean | — |

† build: the build is the implementer's transcript, priced as one figure, and this feature stamped no `checkpoint` event — nothing divides it by round, so all of it sits in round 1

A round is build → gate → verify → review, ending in that review's verdict (`agentTooling/LIFECYCLE.md`). Dollars and minutes are the same figures the Cost and Time tables carry, partitioned by the `round` each stamp in `timing.jsonl` records; a stamp written before rounds existed is round 1. The verdict is the review plan's own `plan_end` stamp, and an escalated round links the brief the rework was written from.

## Cold-start tax

428156 cache-creation tokens across build/verify/review plans.

## Model fit

| model | plan count | total turns | total cost usd | minutes | flags |
|---|---|---|---|---|---|
| opus | 6 | 109 | $5.5139 | 9.4 |  |

## Churn

| plan | edit count | files edited | churn ratio |
|---|---|---|---|
| 01-review-opus | 4 | 3 | 1.33 |
| 01-audit-opus | 8 | 8 | 1.00 |
| 02-audit-opus | 5 | 3 | 1.67 |
| 02-review-opus | 1 | 1 | 1.00 |

## Plan length vs LoC changed

| plan | plan.md lines | LoC changed |
|---|---|---|
| 01-review-opus | 92 | 115 |
| 01-audit-opus | 168 | 415 |
| 01-conformance-opus | 3 | 0 |
| 02-audit-opus | 168 | 123 |
| 02-conformance-opus | 3 | 0 |
| 02-review-opus | 45 | 51 |

## Re-hunting

| target | tool | plans |
|---|---|---|
| `/home/user/agentTooling/self/features/gate-speed/NOTES.md` | Read | 01-review-opus, 02-review-opus |

## Plan drift

| plan | edited not listed | listed not edited |
|---|---|---|
| 01-review-opus | /tmp/plan-capture.sCRNu7/scratch/sigpipe.py, self/review-report.md, self/tests/hook_driver.py | — |
| 01-audit-opus | /tmp/plan-capture.BSZFkB/scratch/claim.py, /tmp/plan-capture.BSZFkB/scratch/claim2.py, /tmp/plan-capture.BSZFkB/scratch/family.tsv, /tmp/plan-capture.BSZFkB/scratch/gatecheck.sh, /tmp/plan-capture.BSZFkB/scratch/hook.py, /tmp/plan-capture.BSZFkB/scratch/setup.sh, /tmp/plan-capture.BSZFkB/scratch/setup2.sh, self/features/gate-speed/audit-report.md | — |
| 02-audit-opus | /tmp/plan-capture.yYXiMH/scratch/copies.sh, /tmp/plan-capture.yYXiMH/scratch/hook.py, self/features/gate-speed/audit-report.md | — |
| 02-review-opus | self/review-report.md | — |

## Cross-plan edit overlap

| file | earlier plan | later plan | overlap chars |
|---|---|---|---|
| /tmp/plan-capture.yYXiMH/scratch/hook.py | 02-audit-opus | 02-audit-opus | 42 |
| /tmp/plan-capture.yYXiMH/scratch/hook.py | 02-audit-opus | 02-audit-opus | 45 |

## Warnings

- plan 01-conformance-opus has 0 files_edited; excluded from churn ratio
- plan 02-conformance-opus has 0 files_edited; excluded from churn ratio

---

Rates from `analysis/rates_history.json`, last checked 2026-11-18 (fresh as of report generation). This footnote is display-only and does not affect any figure above.
