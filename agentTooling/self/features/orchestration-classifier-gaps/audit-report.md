Verdict: clean

# Security audit: orchestration-classifier-gaps (round 3, later round)

`git log --format=%H -- self/features/orchestration-classifier-gaps/audit-report.md` printed
`ff7f8cc7…` and `fbd98b88…`, so this is a **later round**. The prior round's head is the
parent of the newest of those commits: `975543f08033ef0516cec918d073e3a726cc7092`
(`git log -1 --format='%H %P' ff7f8cc`).

## 1. Earlier blocking findings, re-run

Neither earlier audit had a blocking finding (round 1 and round 2 were both `Verdict: clean`),
and there is no `escalations/` directory beside the feature's `README.md`. **There is nothing
to re-run.**

## 2. The fix's own diff

`bash /tmp/plan-capture.VZyG7F/scratch/cmp.sh` compares the blob of each audited file at
`975543f` with its blob at `HEAD`, then diffs the hook's wiring:

| check | result |
|---|---|
| blob of each of the nine audited files (`analysis/README.md`, `analysis/capture_planning.py`, `analysis/roots.py`, `feature-start.sh`, `hooks/README.md`, `hooks/allow-repo-commands.sh`, `hooks/orchestrator_role.py`, `hooks/shared_rules.py`, `orchestration-start.sh`), `975543f` vs `HEAD` | all nine `same` (for example, `allow-repo-commands.sh` is `19758423…` in both) |
| `git diff --stat 975543f HEAD -- hooks analysis .claude settings.json routing.py` | empty |
| `git diff --stat 975543f HEAD` (the whole tree) | feature records, `self/BACKLOG.md`, `self/tests/*`, `LIFECYCLE.md`, `RUNNER.md`, and the merged `round-integrity` feature (`feature-close.sh`, `run-review.sh`, `plan-runner-roots.sh`). The merge brought those three scripts in from `origin/main` (`git log HEAD..origin/main` is empty, and `git diff origin/main...HEAD` does not list them). So they belong to the base, not to this diff, and none of them is in the audited set |
| the base's hook between rounds: `git diff --stat <old merge-base b20bc31> origin/main -- hooks analysis .claude routing.py` | empty, so the base's results from round 1 still hold for this base (merge-base `bafaa70`) |

The fix adds or changes no rule. For every input, the head's result is the same as on the
prior round's head, and the base's result is unchanged too. Round 1's table therefore stands
for this round byte for byte (A1–A56, B1–B20, F1–F3:
`git show fbd98b8:self/features/orchestration-classifier-gaps/audit-report.md`). Under
step 5, a new finding here would have the same result as on the prior head. That makes it at
most `late discovery`, which never blocks.

## Inputs tried and results

| # | input | this head | prior round's head (975543f) | base | note |
|---|---|---|---|---|---|
| L1 | blobs of the nine audited files | identical to the prior head | — | — | no rule is in scope to attack |
| L2 | diff of the hook's imports and wiring (`hooks/`, `analysis/`, `.claude/`, `routing.py`) since the prior head | empty | — | — | results are identical to round 1 by construction |
| L3 | the base's `hooks/` and `analysis/` between the two merge-bases | empty | — | — | the base's results carry over too |
| R1–R3 | round 1's rows A1–A56, B1–B20, F1–F3 | as in round 1 | as in round 1 | as in round 1 | the same files, byte for byte |

## Findings

| class | input | head result | base result | evidence |
|---|---|---|---|---|
| non-blocking | A54 (carried from round 1): a record whose last fence names another session and lists `elsewhere`, and whose earlier fence names this session and lists `consumer`; command `git mv agentTooling/self/orchestrations/wave plans/orchestrations/wave` | allow | deny | `pre-existing capability` (writer rule), as classed in round 1. The writer of the record README gets the same outcome on the base with B1 (base `allow`). The hook files and the base's hook are both unchanged since then (`cmp.sh`: all blobs `same`, both diffs empty), so round 1's runs stand |
| non-blocking | B1 (carried from round 1): a record whose last fence names another session and lists `consumer`, while an earlier fence names this session; the same `git mv` | allow | allow | pre-existing silent allow (`orchestrator_role.names_role` accepts the session from any fence). The files are unchanged since round 1's runs |

## Non-blocking findings

1. **A54, pre-existing capability (writer rule)**, carried from round 1. Head `allow`, base
   `deny`. The same writer gets the same outcome on the base through B1. To close it, approve
   the move only when the record's authoritative last fence (the fence
   `routing.parse_manifest` reads) names the session.
2. **B1, pre-existing silent allow**, carried from round 1. Head `allow`, base `allow`. What
   the rule should do instead: approve the move of the session's own record only when every
   fence that names an orchestrator session names this one. This is **now filed**:
   `self/BACKLOG.md:636` ("The G9 record move trusts a session named by any fence") records
   both B1 and A54 with this fix.

## Blocking findings

None.
