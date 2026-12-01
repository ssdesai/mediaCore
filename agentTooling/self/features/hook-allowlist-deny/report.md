# hook-allowlist-deny — cost and waste report

Generated 2026-11-25T13:47:44.034298+00:00.

Profile: cloud — where the feature was started (env-profile.sh).
Gate: green — the base gate at the start (green, or skipped: --no-gate or no gate script).

## Cost

| bucket | usd | % of total |
|---|---|---|
| planning | $0.0000 | 0.0% |
| build | $50.4922 | 81.1% |
| verify | $0.0000 | 0.0% |
| review | $11.7977 | 18.9% |
| **total** | **$62.2899** | 100.0% |

Built direct (`AGENT_DIRECT.md`): build is the implementer's transcript(s), $50.4922, read from `planning.json`; there are no build plans, and the coordinator's minutes on the brief are not separated from it.

cost per plan: $6.9211  
cost per file touched: $2.1479

## Time

| bucket | minutes | usd | usd per minute |
|---|---|---|---|
| build: implementer | 133.2 | $50.4922 | $0.3791 |
| ↳ acceptance tests | 25.1 |  |  |
| ↳ implementation | 70.3 |  |  |
| ↳ gate | 0.0 |  |  |
| verify | 0.0 | $0.0000 |  |
| review | 20.4 | $11.7977 | $0.5787 |
| **total** | **153.6** | **$62.2899** | $0.4056 |

The implementer's minutes are its transcript span — its working time, since a delegate runs start to finish. Verify and review minutes are summed over plans; the wall clock below is the review runner's own record. The indented rows split that span at the implementer's own checkpoint milestones (`stamp-timing.sh <slug> checkpoint status=…`), so they carry minutes and no separate dollars.

Wall clock, as the runner saw it: **311.4 min** from 2026-11-25T08:36:20+00:00 to 2026-11-25T13:47:43+00:00, PR opened 2026-11-25T13:47:43+00:00.
Passes: review 20.8. Gates: 0.0 min over 0 run(s). Plans as timed by the runner: 27.9 min over 9 run(s).

## Rounds

| round | build usd | build min | verify usd | verify min | review usd | review min | review plan | verdict | escalation brief |
|---|---|---|---|---|---|---|---|---|---|
| 1 | $50.4922 † | 133.2 † | $0.0000 | 0.0 | $7.8444 | 15.6 | 01-review-opus | clean | — |
| 2 | $0.0000 † | 0.0 † | $0.0000 | 0.0 | $2.0597 | 2.8 | 02-review-sonnet | clean | — |
| 3 | $0.0000 † | 0.0 † | $0.0000 | 0.0 | $1.8936 | 2.0 | 03-review-sonnet | clean | — |

† build: the build is the implementer's transcript, priced as one figure, and its `checkpoint` stamps span rounds 1, 3 — one figure cannot be divided between them, so all of it sits in round 1

A round is build → gate → verify → review, ending in that review's verdict (`agentTooling/LIFECYCLE.md`). Dollars and minutes are the same figures the Cost and Time tables carry, partitioned by the `round` each stamp in `timing.jsonl` records; a stamp written before rounds existed is round 1. The verdict is the review plan's own `plan_end` stamp, and an escalated round links the brief the rework was written from.

## Cold-start tax

1038369 cache-creation tokens across build/verify/review plans.

## Model fit

| model | plan count | total turns | total cost usd | minutes | flags |
|---|---|---|---|---|---|
| opus | 5 | 173 | $9.5864 | 18.7 |  |
| sonnet | 4 | 23 | $2.2113 | 1.7 | plan 02-conformance-sonnet finished in 1 turns on sonnet (< 3, haiku may have sufficed); plan 03-conformance-sonnet finished in 1 turns on sonnet (< 3, haiku may have sufficed) |

## Churn

| plan | edit count | files edited | churn ratio |
|---|---|---|---|
| 01-review-opus | 9 | 8 | 1.12 |
| 01-audit-opus | 23 | 16 | 1.44 |
| 02-review-sonnet | 1 | 1 | 1.00 |
| 02-audit-opus | 4 | 4 | 1.00 |
| 03-review-sonnet | 1 | 1 | 1.00 |
| 03-audit-opus | 3 | 3 | 1.00 |

## Plan length vs LoC changed

| plan | plan.md lines | LoC changed |
|---|---|---|
| 01-review-opus | 107 | 229 |
| 01-audit-opus | 170 | 1012 |
| 01-conformance-opus | 3 | 0 |
| 02-review-sonnet | 56 | 67 |
| 02-audit-opus | 170 | 254 |
| 02-conformance-sonnet | 3 | 0 |
| 03-review-sonnet | 48 | 62 |
| 03-audit-opus | 170 | 155 |
| 03-conformance-sonnet | 3 | 0 |

## Re-hunting

| target | tool | plans |
|---|---|---|
| `/home/user/agenttooling/hooks/allow-repo-commands.sh` | Read | 01-audit-opus, 01-review-opus |
| `/home/user/agenttooling/self/features/hook-allowlist-deny/NOTES.md` | Read | 01-audit-opus, 01-review-opus |
| `/home/user/agenttooling/self/features/hook-allowlist-deny/escalations/01-audit-opus.md` | Read | 02-audit-opus, 03-audit-opus |
| `/home/user/agenttooling/self/tests/hook-orchestrator-role.sh` | Read | 01-audit-opus, 02-audit-opus, 03-audit-opus |

## Plan drift

| plan | edited not listed | listed not edited |
|---|---|---|
| 01-review-opus | /tmp/plan-capture.ZVHicc/scratch/cmp.py, /tmp/plan-capture.ZVHicc/scratch/lines1.txt, /tmp/plan-capture.ZVHicc/scratch/lines2.txt, CONVENTIONS.md, hooks/README.md, self/review-report.md, self/tests/README.md, self/tests/hook-cloud-profile.sh | — |
| 01-audit-opus | /tmp/plan-capture.7BeoBI/scratch/base/self/orchestrations/wave/README.md, /tmp/plan-capture.7BeoBI/scratch/cases1.jsonl, /tmp/plan-capture.7BeoBI/scratch/cases2.jsonl, /tmp/plan-capture.7BeoBI/scratch/decay.py, /tmp/plan-capture.7BeoBI/scratch/drive.py, /tmp/plan-capture.7BeoBI/scratch/gen.py, /tmp/plan-capture.7BeoBI/scratch/head/self/orchestrations/wave/README.md, /tmp/plan-capture.7BeoBI/scratch/ledger.jsonl, /tmp/plan-capture.7BeoBI/scratch/moveparse.py, /tmp/plan-capture.7BeoBI/scratch/orch.jsonl, /tmp/plan-capture.7BeoBI/scratch/orch2.jsonl, /tmp/plan-capture.7BeoBI/scratch/orch3.jsonl, /tmp/plan-capture.7BeoBI/scratch/ulbase/.git, /tmp/plan-capture.7BeoBI/scratch/ulhead/.git, /tmp/plan-capture.7BeoBI/scratch/ulrun.py, self/features/hook-allowlist-deny/audit-report.md | — |
| 02-review-sonnet | self/review-report.md | — |
| 02-audit-opus | /tmp/plan-capture.E5Voqe/scratch/audit.py, /tmp/plan-capture.E5Voqe/scratch/cases.txt, /tmp/plan-capture.E5Voqe/scratch/general.txt, self/features/hook-allowlist-deny/audit-report.md | — |
| 03-review-sonnet | self/review-report.md | — |
| 03-audit-opus | /tmp/plan-capture.u7iOil/scratch/drive.py, /tmp/plan-capture.u7iOil/scratch/setup.sh, self/features/hook-allowlist-deny/audit-report.md | — |

## Cross-plan edit overlap

| file | earlier plan | later plan | overlap chars |
|---|---|---|---|
| /tmp/plan-capture.7BeoBI/scratch/drive.py | 01-audit-opus | 01-audit-opus | 48 |
| /tmp/plan-capture.7BeoBI/scratch/drive.py | 01-audit-opus | 01-audit-opus | 51 |
| /tmp/plan-capture.7BeoBI/scratch/drive.py | 01-audit-opus | 01-audit-opus | 41 |
| /tmp/plan-capture.7BeoBI/scratch/drive.py | 01-audit-opus | 01-audit-opus | 63 |
| /tmp/plan-capture.7BeoBI/scratch/drive.py | 01-audit-opus | 01-audit-opus | 51 |
| self/features/hook-allowlist-deny/audit-report.md | 01-audit-opus | 01-audit-opus | 936 |

## Warnings

- plan 01-conformance-opus has 0 files_edited; excluded from churn ratio
- plan 02-conformance-sonnet has 0 files_edited; excluded from churn ratio
- plan 03-conformance-sonnet has 0 files_edited; excluded from churn ratio

---

Rates from `analysis/rates_history.json`, last checked 2026-11-18 (fresh as of report generation). This footnote is display-only and does not affect any figure above.
