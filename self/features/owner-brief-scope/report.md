# owner-brief-scope — cost and waste report

Generated 2026-11-21T15:49:04.990073+00:00.

Profile: cloud — where the feature was started (env-profile.sh).
Gate: green — the base gate at the start (green, or skipped: --no-gate or no gate script).

## Cost

| bucket | usd | % of total |
|---|---|---|
| planning | $0.0000 | 0.0% |
| build | $46.2681 | 82.9% |
| verify | $0.0000 | 0.0% |
| review | $9.5367 | 17.1% |
| **total** | **$55.8048** | 100.0% |

Built direct (`AGENT_DIRECT.md`): build is the implementer's transcript(s), $46.2681, read from `planning.json`; there are no build plans, and the coordinator's minutes on the brief are not separated from it.

cost per plan: $9.3008  
cost per file touched: $2.6574

## Time

| bucket | minutes | usd | usd per minute |
|---|---|---|---|
| build: implementer | 280.5 | $46.2681 | $0.1650 |
| ↳ acceptance tests | 8.6 |  |  |
| ↳ implementation | 12.8 |  |  |
| ↳ gate | 1.8 |  |  |
| verify | 0.0 | $0.0000 |  |
| review | 20.0 | $9.5367 | $0.4774 |
| **total** | **300.4** | **$55.8048** | $0.1857 |

The implementer's minutes are its transcript span — its working time, since a delegate runs start to finish. Verify and review minutes are summed over plans; the wall clock below is the review runner's own record. The indented rows split that span at the implementer's own checkpoint milestones (`stamp-timing.sh <slug> checkpoint status=…`), so they carry minutes and no separate dollars.

Wall clock, as the runner saw it: **159.8 min** from 2026-11-21T13:09:18+00:00 to 2026-11-21T15:49:04+00:00, PR opened 2026-11-21T15:49:04+00:00.
Passes: review 20.2. Gates: 0.0 min over 0 run(s). Plans as timed by the runner: 24.4 min over 6 run(s).

## Rounds

| round | build usd | build min | verify usd | verify min | review usd | review min | review plan | verdict | escalation brief |
|---|---|---|---|---|---|---|---|---|---|
| 1 | $46.2681 † | 280.5 † | $0.0000 | 0.0 | $4.5557 | 9.9 | 01-review-opus | clean | — |
| 2 | $0.0000 † | 0.0 † | $0.0000 | 0.0 | $4.9810 | 10.0 | 02-review-opus | clean | — |

† build: the build is the implementer's transcript, priced as one figure, and its `checkpoint` stamps span rounds 1, 2 — one figure cannot be divided between them, so all of it sits in round 1

A round is build → gate → verify → review, ending in that review's verdict (`agentTooling/LIFECYCLE.md`). Dollars and minutes are the same figures the Cost and Time tables carry, partitioned by the `round` each stamp in `timing.jsonl` records; a stamp written before rounds existed is round 1. The verdict is the review plan's own `plan_end` stamp, and an escalated round links the brief the rework was written from.

## Cold-start tax

661292 cache-creation tokens across build/verify/review plans.

## Model fit

| model | plan count | total turns | total cost usd | minutes | flags |
|---|---|---|---|---|---|
| opus | 6 | 129 | $9.5367 | 20.0 |  |

## Churn

| plan | edit count | files edited | churn ratio |
|---|---|---|---|
| 01-review-opus | 1 | 1 | 1.00 |
| 01-audit-opus | 9 | 9 | 1.00 |
| 02-review-opus | 1 | 1 | 1.00 |
| 02-audit-opus | 14 | 12 | 1.17 |

## Plan length vs LoC changed

| plan | plan.md lines | LoC changed |
|---|---|---|
| 01-review-opus | 61 | 102 |
| 01-audit-opus | 97 | 438 |
| 01-conformance-opus | 3 | 0 |
| 02-review-opus | 46 | 80 |
| 02-audit-opus | 100 | 466 |
| 02-conformance-opus | 3 | 0 |

## Re-hunting

none found.

## Plan drift

| plan | edited not listed | listed not edited |
|---|---|---|
| 01-review-opus | self/review-report.md | — |
| 01-audit-opus | /tmp/plan-capture.lHAS4R/scratch/attack.sh, /tmp/plan-capture.lHAS4R/scratch/brief-disown2.md, /tmp/plan-capture.lHAS4R/scratch/brief-drop2.md, /tmp/plan-capture.lHAS4R/scratch/decoy.sh, /tmp/plan-capture.lHAS4R/scratch/mk.sh, /tmp/plan-capture.lHAS4R/scratch/stub-claude, /tmp/plan-capture.lHAS4R/scratch/stub-gh, /tmp/plan-capture.lHAS4R/scratch/unit.sh, self/features/owner-brief-scope/audit-report.md | — |
| 02-review-opus | self/review-report.md | — |
| 02-audit-opus | /tmp/plan-capture.qQ3Dte/scratch/all.sh, /tmp/plan-capture.qQ3Dte/scratch/attack.sh, /tmp/plan-capture.qQ3Dte/scratch/decoy.sh, /tmp/plan-capture.qQ3Dte/scratch/hook.sh, /tmp/plan-capture.qQ3Dte/scratch/mk.sh, /tmp/plan-capture.qQ3Dte/scratch/scope.sh, /tmp/plan-capture.qQ3Dte/scratch/shadow-re.py, /tmp/plan-capture.qQ3Dte/scratch/stub-claude, /tmp/plan-capture.qQ3Dte/scratch/stub-gh, /tmp/plan-capture.qQ3Dte/scratch/unit.sh, /tmp/plan-capture.qQ3Dte/scratch/wire.sh, self/features/owner-brief-scope/audit-report.md | — |

## Cross-plan edit overlap

| file | earlier plan | later plan | overlap chars |
|---|---|---|---|
| /tmp/plan-capture.qQ3Dte/scratch/hook.sh | 02-audit-opus | 02-audit-opus | 73 |
| /tmp/plan-capture.qQ3Dte/scratch/attack.sh | 02-audit-opus | 02-audit-opus | 60 |

## Warnings

- plan 01-conformance-opus has 0 files_edited; excluded from churn ratio
- plan 02-conformance-opus has 0 files_edited; excluded from churn ratio

---

Rates from `analysis/rates_history.json`, last checked 2026-11-18 (fresh as of report generation). This footnote is display-only and does not affect any figure above.
