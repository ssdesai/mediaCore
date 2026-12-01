Verdict: clean

# Security audit 02 — gate-speed (later round)

`git log --format=%H -- self/features/gate-speed/audit-report.md` printed `e27cde2`
("gate-speed: review round 1"), so this is a LATER ROUND. The prior round's head is its
parent, `41c950f`. The audit there was clean: the feature has no `escalations/` directory and
no earlier `NN-audit-*.md` there, so there are no earlier blocking findings to re-run.

**The fix's own diff is empty.** `git diff 41c950f..HEAD -- analysis/README.md
analysis/capture_planning.py self/gate.sh` prints nothing. The commits since the prior round
(`e27cde2`, `6fd0c25`, `9c20de6`, `08812b9`, `ef795e8`) touch only the feature record,
`self/BACKLOG.md` and `self/tests/hook_driver.py`, a five-line edit the review made. None of
the audited files or the hook changed. The `cmp` in `scratch/copies.sh` confirms it on
throwaway copies: `git archive HEAD` vs `git archive 41c950f`, identical for the three audited
files, `hooks/allow-repo-commands.sh` and `.claude/settings.json`, and `diff -r` of `hooks/`
and `.claude/` is empty. This round has no new rule to attack. The discovery round's input
table in `e27cde2:self/features/gate-speed/audit-report.md` stands for this head unchanged.
Its one non-blocking finding is filed in `self/BACKLOG.md` (`9c20de6`).

## Inputs tried

### Copy identity (`scratch/copies.sh`)

| Input | Head vs prior head (`41c950f`) |
|---|---|
| `cmp analysis/README.md` | identical |
| `cmp analysis/capture_planning.py` | identical |
| `cmp self/gate.sh` | identical |
| `cmp hooks/allow-repo-commands.sh` | identical |
| `cmp .claude/settings.json` | identical |
| `diff -r hooks/`, `diff -r .claude/` | no difference |

### Hook payloads, re-run as a sanity check (`scratch/hook.py`: PreToolUse JSON on stdin, `CLAUDE_PROJECT_DIR` = the copy)

| Input (`tool_input.command`) | Head | Prior head |
|---|---|---|
| `python3 analysis/capture_planning.py --self --list-subagents` | allow | allow |
| `python3 analysis/capture_planning.py --self --claim-check gate-speed` | ask | ask |
| `python3 analysis/capture_planning.py --self gate-speed` | ask | ask |
| `env python3 analysis/capture_planning.py --self gate-speed` | ask | ask |
| `python3 analysis/capture_planning.py --self --list-subagents \| sh` | deny | deny |
| `bash -c 'python3 analysis/capture_planning.py --self gate-speed'` | ask (this driver reused one `session_id`, and the policy stops correcting after two denials in a session) | ask (same) |
| `python3 -m py_compile self/tests/hook_driver.py` | allow | allow |
| `./self/gate.sh` | allow | allow |
| `./self/gate.sh > out.log` | ask | ask |
| `python3 self/tests/hook_driver.py` | ask | ask |

### Gate check

| Input | Head |
|---|---|
| `python3 -m py_compile self/tests/hook_driver.py` on the head copy (driver edited by the review since the prior round) | rc 0 (the gate's check passes) |

## Findings

None.

## Non-blocking findings

None. The discovery round's non-blocking finding (claim check passes over an unreadable
transcript, flagged `stricter overall` and `pre-existing capability`) is unchanged on this
head and already filed in `self/BACKLOG.md`.

## Blocking findings

None.
