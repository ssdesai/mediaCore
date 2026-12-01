# hook-editable-inputs — cost and waste report

Generated 2026-11-25T18:27:31.544114+00:00.

Profile: cloud — where the feature was started (env-profile.sh).
Gate: green — the base gate at the start (green, or skipped: --no-gate or no gate script).

## Cost

| bucket | usd | % of total |
|---|---|---|
| planning | $0.0000 | 0.0% |
| build | $45.2038 | 85.9% |
| verify | $0.0000 | 0.0% |
| review | $7.4178 | 14.1% |
| **total** | **$52.6215** | 100.0% |

Built direct (`AGENT_DIRECT.md`): build is the implementer's transcript(s), $45.2038, read from `planning.json`; there are no build plans, and the coordinator's minutes on the brief are not separated from it.

cost per plan: $8.7703  
cost per file touched: $2.2879

## Time

| bucket | minutes | usd | usd per minute |
|---|---|---|---|
| build: implementer | 382.7 | $45.2038 | $0.1181 |
| ↳ acceptance tests | 10.7 |  |  |
| ↳ implementation | 34.1 |  |  |
| ↳ gate | 66.9 |  |  |
| verify | 0.0 | $0.0000 |  |
| review | 16.3 | $7.4178 | $0.4563 |
| **total** | **399.0** | **$52.6215** | $0.1319 |

The implementer's minutes are its transcript span — its working time, since a delegate runs start to finish. Verify and review minutes are summed over plans; the wall clock below is the review runner's own record. The indented rows split that span at the implementer's own checkpoint milestones (`stamp-timing.sh <slug> checkpoint status=…`), so they carry minutes and no separate dollars.

Wall clock, as the runner saw it: **225.4 min** from 2026-11-25T14:42:04+00:00 to 2026-11-25T18:27:30+00:00, PR opened 2026-11-25T18:27:30+00:00.
Passes: review 16.5. Gates: 0.0 min over 0 run(s). Plans as timed by the runner: 23.9 min over 6 run(s).

## Rounds

| round | build usd | build min | verify usd | verify min | review usd | review min | review plan | verdict | escalation brief |
|---|---|---|---|---|---|---|---|---|---|
| 1 | $45.2038 † | 382.7 † | $0.0000 | 0.0 | $5.3754 | 11.0 | 01-review-opus | escalated | escalations/01-review-opus.md |
| 2 | $0.0000 † | 0.0 † | $0.0000 | 0.0 | $2.0424 | 5.2 | 02-review-sonnet | clean | — |

† build: the build is the implementer's transcript, priced as one figure, and its `checkpoint` stamps span rounds 1, 2 — one figure cannot be divided between them, so all of it sits in round 1

A round is build → gate → verify → review, ending in that review's verdict (`agentTooling/LIFECYCLE.md`). Dollars and minutes are the same figures the Cost and Time tables carry, partitioned by the `round` each stamp in `timing.jsonl` records; a stamp written before rounds existed is round 1. The verdict is the review plan's own `plan_end` stamp, and an escalated round links the brief the rework was written from.

## Cold-start tax

534597 cache-creation tokens across build/verify/review plans.

## Model fit

| model | plan count | total turns | total cost usd | minutes | flags |
|---|---|---|---|---|---|
| opus | 4 | 119 | $6.7662 | 15.5 |  |
| sonnet | 2 | 11 | $0.6516 | 0.8 | plan 02-conformance-sonnet finished in 1 turns on sonnet (< 3, haiku may have sufficed) |

## Churn

| plan | edit count | files edited | churn ratio |
|---|---|---|---|
| 01-review-opus | 11 | 5 | 2.20 |
| 01-audit-opus | 10 | 9 | 1.11 |
| 02-review-sonnet | 2 | 2 | 1.00 |
| 02-audit-opus | 9 | 9 | 1.00 |

## Plan length vs LoC changed

| plan | plan.md lines | LoC changed |
|---|---|---|
| 01-review-opus | 85 | 130 |
| 01-audit-opus | 171 | 459 |
| 01-conformance-opus | 3 | 0 |
| 02-review-sonnet | 56 | 82 |
| 02-audit-opus | 171 | 426 |
| 02-conformance-sonnet | 3 | 0 |

## Re-hunting

| target | tool | plans |
|---|---|---|
| `/home/user/agenttooling/hooks/allow-repo-commands.sh` | Read | 01-audit-opus, 01-review-opus |
| `/home/user/agenttooling/self/tests/hook-editable-inputs.sh` | Read | 01-audit-opus, 01-review-opus |

## Plan drift

| plan | edited not listed | listed not edited |
|---|---|---|
| 01-review-opus | /tmp/plan-capture.ohwsFF/scratch/hookprobe.sh, /tmp/plan-capture.ohwsFF/scratch/sigprobe.sh, hooks/allow-repo-commands.sh, self/review-report.md, self/tests/hook-editable-inputs.sh | — |
| 01-audit-opus | /tmp/plan-capture.aIMNMk/scratch/batch.py, /tmp/plan-capture.aIMNMk/scratch/c1.txt, /tmp/plan-capture.aIMNMk/scratch/c2.txt, /tmp/plan-capture.aIMNMk/scratch/c3.txt, /tmp/plan-capture.aIMNMk/scratch/grammar.py, /tmp/plan-capture.aIMNMk/scratch/move.py, /tmp/plan-capture.aIMNMk/scratch/run.py, /tmp/plan-capture.aIMNMk/scratch/setup.sh, self/features/hook-editable-inputs/audit-report.md | — |
| 02-review-sonnet | /tmp/plan-capture.K7S4IM/scratch/drive.py, self/review-report.md | — |
| 02-audit-opus | /tmp/plan-capture.SCsO98/scratch/cases1.json, /tmp/plan-capture.SCsO98/scratch/cases2.json, /tmp/plan-capture.SCsO98/scratch/cases3.json, /tmp/plan-capture.SCsO98/scratch/cases4.json, /tmp/plan-capture.SCsO98/scratch/ctest.sh, /tmp/plan-capture.SCsO98/scratch/run.py, /tmp/plan-capture.SCsO98/scratch/setup.sh, /tmp/plan-capture.SCsO98/scratch/sigtest.sh, self/features/hook-editable-inputs/audit-report.md | — |

## Cross-plan edit overlap

| file | earlier plan | later plan | overlap chars |
|---|---|---|---|
| /tmp/plan-capture.ohwsFF/scratch/hookprobe.sh | 01-review-opus | 01-review-opus | 120 |
| self/tests/hook-editable-inputs.sh | 01-review-opus | 01-review-opus | 248 |
| self/tests/hook-editable-inputs.sh | 01-review-opus | 01-review-opus | 187 |

## Warnings

- plan 01-conformance-opus has 0 files_edited; excluded from churn ratio
- plan 02-conformance-sonnet has 0 files_edited; excluded from churn ratio

---

Rates from `analysis/rates_history.json`, last checked 2026-11-18 (fresh as of report generation). This footnote is display-only and does not affect any figure above.
