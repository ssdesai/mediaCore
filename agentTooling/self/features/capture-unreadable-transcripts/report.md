# capture-unreadable-transcripts — cost and waste report

Generated 2026-12-01T04:17:28.689845+00:00.

Profile: cloud — where the feature was started (env-profile.sh).
Gate: green — the base gate at the start (green, or skipped: --no-gate or no gate script).

## Cost

| bucket | usd | % of total |
|---|---|---|
| planning | $0.0000 | 0.0% |
| build | $11.7461 | 55.5% |
| verify | $0.0000 | 0.0% |
| review | $9.4196 | 44.5% |
| **total** | **$21.1657** | 100.0% |

Built direct (`AGENT_DIRECT.md`): build is the implementer's transcript(s), $11.7461, read from `planning.json`; there are no build plans, and the coordinator's minutes on the brief are not separated from it.

cost per plan: $2.3517  
cost per file touched: $0.7299

## Time

| bucket | minutes | usd | usd per minute |
|---|---|---|---|
| build: implementer | 683.0 | $11.7461 | $0.0172 |
| verify | 0.0 | $0.0000 |  |
| review | 16.2 | $9.4196 | $0.5832 |
| **total** | **699.2** | **$21.1657** | $0.0303 |

The implementer's minutes are its transcript span — its working time, since a delegate runs start to finish. Verify and review minutes are summed over plans; the wall clock below is the review runner's own record.

Wall clock, as the runner saw it: **642.1 min** from 2026-11-30T17:35:23+00:00 to 2026-12-01T04:17:27+00:00, PR opened 2026-12-01T04:17:27+00:00.
Passes: review 22.2. Gates: 0.0 min over 0 run(s). Plans as timed by the runner: 27.4 min over 9 run(s).

## Rounds

| round | build usd | build min | verify usd | verify min | review usd | review min | review plan | verdict | escalation brief |
|---|---|---|---|---|---|---|---|---|---|
| 1 | $11.7461 † | 683.0 † | $0.0000 | 0.0 | $3.2159 | 1.8 | 01-review-opus | clean | — |
| 2 | $0.0000 † | 0.0 † | $0.0000 | 0.0 | $3.1175 | 6.9 | 02-review-opus | escalated | escalations/02-review-opus.md |
| 3 | $0.0000 † | 0.0 † | $0.0000 | 0.0 | $3.0862 | 7.5 | 03-review-opus | clean | — |

† build: the build is the implementer's transcript, priced as one figure, and this feature stamped no `checkpoint` event — nothing divides it by round, so all of it sits in round 1

A round is build → gate → verify → review, ending in that review's verdict (`agentTooling/LIFECYCLE.md`). Dollars and minutes are the same figures the Cost and Time tables carry, partitioned by the `round` each stamp in `timing.jsonl` records; a stamp written before rounds existed is round 1. The verdict is the review plan's own `plan_end` stamp, and an escalated round links the brief the rework was written from.

## Cold-start tax

475772 cache-creation tokens across build/verify/review plans.

## Model fit

| model | plan count | total turns | total cost usd | minutes | flags |
|---|---|---|---|---|---|
| opus | 9 | 180 | $9.4196 | 16.2 |  |

## Churn

| plan | edit count | files edited | churn ratio |
|---|---|---|---|
| 01-review-opus | 1 | 1 | 1.00 |
| 01-audit-opus | 13 | 8 | 1.62 |
| 02-audit-opus | 10 | 10 | 1.00 |
| 02-review-opus | 1 | 1 | 1.00 |
| 03-audit-opus | 14 | 9 | 1.56 |
| 03-review-opus | 5 | 4 | 1.25 |

## Plan length vs LoC changed

| plan | plan.md lines | LoC changed |
|---|---|---|
| 01-review-opus | 58 | 63 |
| 01-audit-opus | 168 | 309 |
| 01-conformance-opus | 3 | 0 |
| 02-audit-opus | 168 | 382 |
| 02-conformance-opus | 3 | 0 |
| 02-review-opus | 81 | 117 |
| 03-audit-opus | 168 | 410 |
| 03-conformance-opus | 3 | 0 |
| 03-review-opus | 70 | 101 |

## Re-hunting

| target | tool | plans |
|---|---|---|
| `/home/user/agentTooling/analysis/capture_planning.py` | Read | 02-audit-opus, 02-review-opus, 03-audit-opus, 03-review-opus |
| `/home/user/agentTooling/self/features/capture-unreadable-transcripts/audit-report.md` | Read | 02-audit-opus, 03-audit-opus |

## Plan drift

| plan | edited not listed | listed not edited |
|---|---|---|
| 01-review-opus | self/review-report.md | — |
| 01-audit-opus | /tmp/plan-capture.levRP9/scratch/attack-block.sh, /tmp/plan-capture.levRP9/scratch/attack-block2.sh, /tmp/plan-capture.levRP9/scratch/hookprobe.py, /tmp/plan-capture.levRP9/scratch/insert.py, /tmp/plan-capture.levRP9/scratch/run-lifecycle.sh, /tmp/plan-capture.levRP9/scratch/setup.sh, /tmp/plan-capture.levRP9/scratch/setup2.sh, self/features/capture-unreadable-transcripts/audit-report.md | — |
| 02-audit-opus | /tmp/plan-capture.u8UvNc/scratch/attack-block.sh, /tmp/plan-capture.u8UvNc/scratch/attack-block2.sh, /tmp/plan-capture.u8UvNc/scratch/head/family.tsv, /tmp/plan-capture.u8UvNc/scratch/hookprobe.sh, /tmp/plan-capture.u8UvNc/scratch/runall.sh, /tmp/plan-capture.u8UvNc/scratch/runall2.sh, /tmp/plan-capture.u8UvNc/scratch/setup.sh, /tmp/plan-capture.u8UvNc/scratch/splice.py, /tmp/plan-capture.u8UvNc/scratch/splice2.py, self/features/capture-unreadable-transcripts/audit-report.md | — |
| 02-review-opus | self/review-report.md | — |
| 03-audit-opus | /tmp/plan-capture.4uwTht/scratch/attack-block.sh, /tmp/plan-capture.4uwTht/scratch/build-attack.sh, /tmp/plan-capture.4uwTht/scratch/deep.py, /tmp/plan-capture.4uwTht/scratch/head/family.tsv, /tmp/plan-capture.4uwTht/scratch/hookprobe.sh, /tmp/plan-capture.4uwTht/scratch/hookraw.sh, /tmp/plan-capture.4uwTht/scratch/mkpayload.py, /tmp/plan-capture.4uwTht/scratch/setup.sh, self/features/capture-unreadable-transcripts/audit-report.md | — |
| 03-review-opus | LIFECYCLE.md, self/review-report.md, self/tests/README.md, self/tests/capture-guard.sh | — |

## Cross-plan edit overlap

| file | earlier plan | later plan | overlap chars |
|---|---|---|---|
| /tmp/plan-capture.levRP9/scratch/hookprobe.py | 01-audit-opus | 01-audit-opus | 75 |
| self/features/capture-unreadable-transcripts/audit-report.md | 01-audit-opus | 01-audit-opus | 609 |
| self/features/capture-unreadable-transcripts/audit-report.md | 01-audit-opus | 01-audit-opus | 247 |
| self/features/capture-unreadable-transcripts/audit-report.md | 01-audit-opus | 01-audit-opus | 55 |
| /tmp/plan-capture.4uwTht/scratch/attack-block.sh | 03-audit-opus | 03-audit-opus | 58 |
| /tmp/plan-capture.4uwTht/scratch/attack-block.sh | 03-audit-opus | 03-audit-opus | 41 |
| /tmp/plan-capture.4uwTht/scratch/attack-block.sh | 03-audit-opus | 03-audit-opus | 49 |
| /tmp/plan-capture.4uwTht/scratch/hookprobe.sh | 03-audit-opus | 03-audit-opus | 80 |

## Warnings

- plan 01-conformance-opus has 0 files_edited; excluded from churn ratio
- plan 02-conformance-opus has 0 files_edited; excluded from churn ratio
- plan 03-conformance-opus has 0 files_edited; excluded from churn ratio

---

Rates from `analysis/rates_history.json`, last checked 2026-11-18 (fresh as of report generation). This footnote is display-only and does not affect any figure above.
