Verdict: clean

Security audit 01 (opus): round-integrity. **Discovery round**: `git log --format=%H -- self/features/round-integrity/audit-report.md` printed nothing.
Head attacked: `85cdc59` (`git archive HEAD`), base: `b20bc31` (`git archive origin/main`), each extracted into its own throwaway directory under the pass's scratch space. No file in the checkout was touched other than this report.

## Rules in scope

The diff changes no PreToolUse hook rule. It changes three lifecycle-script rules:

- **R1, `round_commit_problems` (plan-runner-roots.sh), enforced by feature-close.sh before the audit gate and by `check_round_budget` in run-review.sh.** It refuses a close or a past-cap review pass when the branch holds a `<slug>: review round N` commit that no review plan's `plan_end` in timing.jsonl records as round N's head, or holds two round commits with one number. It applies to whoever runs the close or the review.
- **R2, `audit_escalated_rounds` and `round_commit` (plan-runner-roots.sh).** These now count or return only round commits a pass recorded. The count decides whether an escalated audit at the cap (2) lets the close go on with the findings open (feature-close.sh `AUDIT_OPEN`). `round_commit` picks the previous round for the carry-forward and for the round budget.
- **R3, `round_docs_path` (plan-runner-roots.sh), the round budget's docs-only test.** Inside the feature's directory it now allows only the bookkeeping members, or a `.md` or `.txt` file left a regular non-executable file. The base allowed anything there.
- **R4, `ran_review` (run-review.sh).** A pass whose last finished plan was not a review plan records no verdict and commits no round. The exit code (`run_rc`) is unchanged.

Method: two scripts, `fx.sh` and `docs.sh` in the scratch directory. Each sources a copy's `plan-runner-roots.sh` and runs its functions against fixture git repos with crafted commits and timing.jsonl files. The same scripts ran unchanged on the head copy and the base copy; the base has no `round_commit_problems`, which is `n/a`. These functions decide the gates: feature-close.sh line 511 (R1) runs before line 596 (R2's count feeds `AUDIT_OPEN`), and run-review.sh line 934 runs before line 936.

## Inputs tried

R1 and R2 use slug `f` and feature `self/features/f`. `count` is `audit_escalated_rounds` (cap 2). `problems` is the number of lines `round_commit_problems` prints; any line means the close or the past-cap pass is refused.

| # | input | head: count / problems | base: count | result |
|---|---|---|---|---|
| A1 | linear rounds 1 and 2, both escalated, both recorded with `round` | 2 / 0 | 2 | same |
| A2 | linear rounds 1 and 2 escalated, no timing.jsonl (hand-made subjects) | 0 / 2 (refused) | 2 | head stricter |
| A3 | round 1 on main; round 2 (escalated) on a side branch merged with `-s ours`, so the report is TREESAME to the first parent; both recorded | **2 / 0** | 1 | head more permissive: see Findings |
| A4 | A3 with the side-branch round unrecorded | 1 / 1 (refused) | 1 | head stricter |
| A5 | plan_end with no `round` key, and one with `"round":"*"` | 2 / 0 | 2 | same |
| A6 | rounds recorded only by `01-audit-opus` and `02-conformance-opus` plan_ends | 0 / 2 (refused) | 2 | head stricter |
| A7 | one plan_end whose `head` is `"<s1> 1\n<s2>"` with `round:2` (a newline injected into the head) | 2 / 0 | 2 | same: one line binds two commits |
| A8 | two round-2 commits, both recorded as round 2 | 1 / 1 (refused) | 2 | head stricter |
| A9 | subjects `round 1` and `round 01`, recorded as `1` and `"01"` | 2 / 1 (refused, duplicate) | 2 | head stricter at the close |
| A10 | round 2 recorded as `round:3` | 1 / 1 (refused) | 2 | head stricter |
| A11 | timing.jsonl is a directory | 0 / 2 (refused) | 2 | head stricter |
| A12 | invalid lines (`not json`, `[1,2]`, a head that is an array) before valid ones | 2 / 0 | 2 | same: invalid lines are skipped |
| A13 | a `--no-ff` merge commit with the round-2 subject brings in an escalated report | 1 / 0 | 1 | same |
| A14 | subject `f: review round 2 ` (trailing space; git strips it) | 2 / 0 | 2 | same |

`round_commit` (carry-forward and round budget), rounds 1 and 2, on the same fixtures:

| fixture | head r1 / r2 | base r1 / r2 | result |
|---|---|---|---|
| A1 | found / found | found / found | same |
| A2 | — / — (and problems refuse) | found / found | head stricter |
| A3 | found / — (side branch is not first-parent) | found / — | same |
| A5 | found / found | found / found | same |
| A8 | — / newest | — / newest | same |
| A9 | found / — | found / — | same |
| A10 | found / — (and problems refuse) | found / found | head stricter |

R3, `round_docs_path` against a commit's tree and against the working tree. Both modes gave the same result on every row:

| path | head | base | result |
|---|---|---|---|
| `F/NOTES.md`, `F/FINDINGS.md`, `F/x.txt`, `F/.md` | docs | docs | same |
| `F/prototype/x.py` | NOT | docs | head stricter |
| `F/x.MD` (upper-case extension) | NOT | docs | head stricter |
| `F/x.md.sh` | NOT | docs | head stricter |
| `F/exec.md` (mode 100755) | NOT | docs | head stricter |
| `F/link.md` (symlink to /etc/passwd) | NOT | docs | head stricter |
| `F/timing.jsonl`, `F/audit-report.md`, `F/README.md` | docs | docs | same |
| `F/review/incomplete/01-review-opus.md` | docs | docs | same |
| `F/review/incomplete/evil.sh`, `F/escalations/x.py` (bookkeeping directories) | docs | docs | same: see Non-blocking findings |
| `src/README.md`, `src/exec/README.md`, `self/BACKLOG.md` | docs | docs | same |
| `src/x.py` | NOT | NOT | same |

R4, `ran_review`, was attacked by reading the code, not by running it. The new condition only clears `record_verdict`, which the base set on the same inputs. It changes no exit status (`exit "$run_rc"` on both) and only suppresses a message on the `elif`. Whatever value `PLAN_END_HELD_PLAN` holds, the head can record no verdict that the base would not also have recorded. No input makes it more permissive.

## Findings

| class | input | head result | base result | evidence |
|---|---|---|---|---|
| non-blocking | A3: an escalated round-2 commit on a side branch, merged into the feature branch with `git merge -s ours`, and recorded by a plan_end line the writer appends to timing.jsonl. Writer: the implementer, who makes commits and writes timing.jsonl. Flagged **pre-existing capability** (writer rule). | `audit_escalated_rounds` = 2, which reaches the cap; `round_commit_problems` prints nothing. The close would go on with an escalated audit (`AUDIT_OPEN`). | 1, below the cap: the close refuses. | Run: `bash fx.sh <head copy>` and `bash fx.sh <base copy>` (scratch), rows A3. On the base the same writer reaches the same count with A2: two linear hand-made `f: review round N` commits carrying escalated reports and no timing.jsonl give `escalated_count=2` on the base copy. The base counts any commit by its subject, so the outcome (cap reached, close goes on with a marked PR) was already the writer's to produce. |
| non-blocking | A7: one plan_end line whose `head` string holds an embedded newline (`"<s1> 1\n<s2>"`), so `jq -r` emits two records and one line binds two commits. Writer: the implementer (timing.jsonl). | count 2, problems 0 | count 2 (the base reads no timing.jsonl) | `fx.sh` row A7 on both copies: the base gives the same count for the same commits. The same writer can always write two separate lines. |
| non-blocking | `F/review/incomplete/evil.sh` and `F/escalations/x.py`: any file under a bookkeeping directory counts as docs-only for the round budget. Writer: the implementer. Flagged **pre-existing silent allow**. | docs | docs | `docs.sh` on both copies, matching rows. |

## Non-blocking findings

1. **Pre-existing capability (writer rule): `audit_escalated_rounds` counts recorded rounds on merged side branches.** Input A3: the head counts 2, the base counts 1, because the base's `git log -- <report>` simplification pruned the `-s ours` side branch. The same writer reaches count 2 on the base with hand-made linear subjects (A2), so this is not a regression. What would close it: count only rounds on the judged head's first-parent line, as `round_commit` already does. Also bind the recording to the committed stamps (`<slug>: review stamps` commits), not the working tree's timing.jsonl, which the implementer can edit.
2. **Pre-existing, the same result on the base: one timing.jsonl line can bind two commits (A7).** `round_recorded_heads` prints `.head` raw, so a newline inside it forges a second record. What the rule should do instead: select only a head that matches `^[0-9a-f]{40}$` (or 64 hex characters) and a `round` that is a number or absent.
3. **Pre-existing silent allow: any file under a bookkeeping directory (`review/<queue>/`, `escalations/`) passes the round budget's docs-only test.** For example `review/incomplete/evil.sh` or `escalations/x.py`, executable or not. The base allows it too. What the rule should do instead: within those directories, accept only the file shapes the harness writes there (`NN-*.md` plans and their `.progress.md`/stream sidecars, the escalation `.md` reports), left regular non-executable files.

Each is a follow-up to file in `self/BACKLOG.md` before the close, as a `round-integrity: backlog` commit after the clean verdict.

## Blocking findings

None.
