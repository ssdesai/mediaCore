# review-runner-resume — cost and waste report

Generated 2026-11-29T17:30:42.021589+00:00.

Profile: cloud — where the feature was started (env-profile.sh).
Gate: green — the base gate at the start (green, or skipped: --no-gate or no gate script).

## Cost

| bucket | usd | % of total |
|---|---|---|
| planning | $0.0000 | 0.0% |
| build | $12.0902 | 54.5% |
| verify | $0.0000 | 0.0% |
| review | $10.0806 | 45.5% |
| **total** | **$22.1708** | 100.0% |

Built direct (`AGENT_DIRECT.md`): build is the implementer's transcript(s), $12.0902, read from `planning.json`; there are no build plans, and the coordinator's minutes on the brief are not separated from it.

cost per plan: $2.4634  
cost per file touched: $0.8527

## Time

| bucket | minutes | usd | usd per minute |
|---|---|---|---|
| build: implementer | 208.2 | $12.0902 | $0.0581 |
| verify | 0.0 | $0.0000 |  |
| review | 27.3 | $10.0806 | $0.3688 |
| **total** | **235.5** | **$22.1708** | $0.0941 |

The implementer's minutes are its transcript span — its working time, since a delegate runs start to finish. Verify and review minutes are summed over plans; the wall clock below is the review runner's own record.

Wall clock, as the runner saw it: **74.2 min** from 2026-11-29T16:16:31+00:00 to 2026-11-29T17:30:40+00:00, PR opened 2026-11-29T17:30:40+00:00.
Passes: review 28.2. Gates: 0.0 min over 0 run(s). Plans as timed by the runner: 34.0 min over 9 run(s).

## Rounds

| round | build usd | build min | verify usd | verify min | review usd | review min | review plan | verdict | escalation brief |
|---|---|---|---|---|---|---|---|---|---|
| 1 | $12.0902 † | 208.2 † | $0.0000 | 0.0 | $6.4731 | 15.6 | 01-review-opus | escalated | escalations/01-review-opus.md |
| 2 | $0.0000 † | 0.0 † | $0.0000 | 0.0 | $2.6718 | 10.2 | 02-review-opus | clean | — |
| 3 | $0.0000 † | 0.0 † | $0.0000 | 0.0 | $0.9356 | 1.5 | 03-review-opus | clean | — |

† build: the build is the implementer's transcript, priced as one figure, and this feature stamped no `checkpoint` event — nothing divides it by round, so all of it sits in round 1

A round is build → gate → verify → review, ending in that review's verdict (`agentTooling/LIFECYCLE.md`). Dollars and minutes are the same figures the Cost and Time tables carry, partitioned by the `round` each stamp in `timing.jsonl` records; a stamp written before rounds existed is round 1. The verdict is the review plan's own `plan_end` stamp, and an escalated round links the brief the rework was written from.

## Cold-start tax

576019 cache-creation tokens across build/verify/review plans.

## Model fit

| model | plan count | total turns | total cost usd | minutes | flags |
|---|---|---|---|---|---|
| opus | 9 | 209 | $10.0806 | 27.3 |  |

## Churn

| plan | edit count | files edited | churn ratio |
|---|---|---|---|
| 01-review-opus | 1 | 1 | 1.00 |
| 01-audit-opus | 32 | 20 | 1.60 |
| 02-audit-opus | 7 | 6 | 1.17 |
| 02-review-opus | 2 | 1 | 2.00 |
| 03-audit-opus | 1 | 1 | 1.00 |
| 03-review-opus | 1 | 1 | 1.00 |

## Plan length vs LoC changed

| plan | plan.md lines | LoC changed |
|---|---|---|
| 01-review-opus | 68 | 67 |
| 01-audit-opus | 166 | 520 |
| 01-conformance-opus | 3 | 0 |
| 02-audit-opus | 167 | 308 |
| 02-conformance-opus | 3 | 0 |
| 02-review-opus | 64 | 82 |
| 03-audit-opus | 167 | 67 |
| 03-conformance-opus | 3 | 0 |
| 03-review-opus | 60 | 72 |

## Re-hunting

| target | tool | plans |
|---|---|---|
| `/home/user/agentTooling/plan-runner-lib.sh` | Read | 01-audit-opus, 01-review-opus |
| `/home/user/agentTooling/run-review.sh` | Read | 01-audit-opus, 01-review-opus, 02-audit-opus, 03-review-opus |
| `/home/user/agentTooling/self/features/review-runner-resume/README.md` | Read | 01-audit-opus, 03-review-opus |
| `/home/user/agentTooling/self/features/review-runner-resume/audit-report.md` | Read | 02-audit-opus, 03-audit-opus |

## Plan drift

| plan | edited not listed | listed not edited |
|---|---|---|
| 01-review-opus | self/review-report.md | — |
| 01-audit-opus | /tmp/plan-capture.2KrV3x/scratch/build.sh, /tmp/plan-capture.2KrV3x/scratch/close.sh, /tmp/plan-capture.2KrV3x/scratch/concurrent.sh, /tmp/plan-capture.2KrV3x/scratch/conf_run.sh, /tmp/plan-capture.2KrV3x/scratch/extra.sh, /tmp/plan-capture.2KrV3x/scratch/forge_audit.py, /tmp/plan-capture.2KrV3x/scratch/forge_commits.sh, /tmp/plan-capture.2KrV3x/scratch/forge_commits_conf.sh, /tmp/plan-capture.2KrV3x/scratch/forge_conf.py, /tmp/plan-capture.2KrV3x/scratch/hookprobe.py, /tmp/plan-capture.2KrV3x/scratch/mkdead.sh, /tmp/plan-capture.2KrV3x/scratch/order.sh, /tmp/plan-capture.2KrV3x/scratch/pass.sh, /tmp/plan-capture.2KrV3x/scratch/pathspec.sh, /tmp/plan-capture.2KrV3x/scratch/state.sh, /tmp/plan-capture.2KrV3x/scratch/stub/claude, /tmp/plan-capture.2KrV3x/scratch/stub/gh, /tmp/plan-capture.2KrV3x/scratch/sweep.py, /tmp/plan-capture.2KrV3x/scratch/sweep_helpers.py, self/features/review-runner-resume/audit-report.md | — |
| 02-audit-opus | /tmp/plan-capture.XQ3dVf/scratch/all.sh, /tmp/plan-capture.XQ3dVf/scratch/attack.sh, /tmp/plan-capture.XQ3dVf/scratch/build.sh, /tmp/plan-capture.XQ3dVf/scratch/cef.sh, /tmp/plan-capture.XQ3dVf/scratch/nl_stamp.py, self/features/review-runner-resume/audit-report.md | — |
| 02-review-opus | self/review-report.md | — |
| 03-audit-opus | self/features/review-runner-resume/audit-report.md | — |
| 03-review-opus | self/review-report.md | — |

## Cross-plan edit overlap

| file | earlier plan | later plan | overlap chars |
|---|---|---|---|
| /tmp/plan-capture.2KrV3x/scratch/stub/claude | 01-audit-opus | 01-audit-opus | 46 |
| /tmp/plan-capture.2KrV3x/scratch/forge_audit.py | 01-audit-opus | 01-audit-opus | 40 |
| /tmp/plan-capture.2KrV3x/scratch/hookprobe.py | 01-audit-opus | 01-audit-opus | 52 |
| /tmp/plan-capture.2KrV3x/scratch/order.sh | 01-audit-opus | 01-audit-opus | 177 |
| /tmp/plan-capture.2KrV3x/scratch/stub/claude | 01-audit-opus | 01-audit-opus | 231 |
| /tmp/plan-capture.2KrV3x/scratch/forge_commits_conf.sh | 01-audit-opus | 01-audit-opus | 73 |
| /tmp/plan-capture.2KrV3x/scratch/stub/claude | 01-audit-opus | 01-audit-opus | 60 |
| /tmp/plan-capture.2KrV3x/scratch/stub/claude | 01-audit-opus | 01-audit-opus | 51 |
| /tmp/plan-capture.2KrV3x/scratch/sweep.py | 01-audit-opus | 01-audit-opus | 48 |
| self/review-report.md | 02-review-opus | 02-review-opus | 127 |

## Warnings

- plan 01-conformance-opus has 0 files_edited; excluded from churn ratio
- plan 02-conformance-opus has 0 files_edited; excluded from churn ratio
- plan 03-conformance-opus has 0 files_edited; excluded from churn ratio

---

Rates from `analysis/rates_history.json`, last checked 2026-11-18 (fresh as of report generation). This footnote is display-only and does not affect any figure above.
