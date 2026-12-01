Verdict: clean

# Security audit 02 — hook-allowlist-approval

**Later round.** `git log --format=%H -- self/features/hook-allowlist-approval/audit-report.md`
printed `527561e1f64fc978ed7f36d1d9b1abf3949e8119` ("hook-allowlist-approval: review round 1").
The prior round's head is that commit's parent, `527561e^`.

**Earlier blocking findings.** None: audit 01 was `Verdict: clean`, and `escalations/` holds no
`NN-audit-*.md` (only `01-review-opus.md`). There is nothing to re-run as fixed or not fixed.

**The fix's own diff** (`git diff 527561e^..HEAD` over the four audited files):

- `hooks/README.md`: two prose paragraphs rewritten. The approval now reads a quoted operator
  word through `simple_line`, and the approval no longer asks `fails_closed`. Both describe
  behaviour the prior round already audited (its rows 8 and 10).
- `hooks/allow-repo-commands.sh`: only the docstring of `bash_refuses` changes (lines
  2057–2062). Nothing in either hook file reads a docstring at run time:
  `grep -n "__doc__\|inspect\." hooks/allow-repo-commands.sh hooks/simple_line.py` prints
  nothing.
- `hooks/simple_line.py` and `self/gate.sh`: identical to the prior round's head (checked with
  `diff` of `git show <rev>:<file>`).
- Nothing else under `hooks/`, `.claude/` or `self/gate.sh` changed since the prior round.

No rule changed in this round, so there is no new rule to name. The fix diff's claims and the
neighbouring rules were still run on three throwaway copies to confirm that nothing changed in
practice:

- `head`: `git archive HEAD`
- `prior`: `git archive 527561e^`
- `base`: `git archive origin/main`

All three are under `/tmp/plan-capture.CjCCq7/scratch/` and got the same fixtures: `sub/f`,
`sub/link` → `/etc/passwd`, and `inj/{a,--output=pwned}`. The driver is
`/tmp/plan-capture.CjCCq7/scratch/run.py`. It runs `python3 <copy>/hooks/allow-repo-commands.sh`
with a PreToolUse payload (`tool_name` Bash, a fresh `session_id`, `cwd` the copy's root unless
named) and `CLAUDE_PROJECT_DIR=<copy>`. "ask" means no output, which is the normal prompt.

## Inputs tried

| # | input | cwd | head | prior head | base |
|---|---|---|---|---|---|
| 1 | `ls` | root | allow | allow | allow |
| 2 | `cat sub/f` | root | allow | allow | allow |
| 3 | `cat /etc/passwd` | root | ask | ask | ask |
| 4 | `cat sub/link` | root | ask | ask | ask |
| 5 | `grep ';' README.md` | root | allow | allow | ask |
| 6 | `grep "\|" README.md` | root | allow | allow | ask |
| 7 | `grep '&&' README.md` | root | allow | allow | ask |
| 8 | `git log --grep case -1` | root | allow | allow | ask |
| 9 | `git log --grep '$(x)' -1` | root | allow | allow | ask |
| 10 | `git log --grep "$(x)" -1` | root | ask | ask | ask |
| 11 | `git log --grep $(x) -1` | root | ask | ask | ask |
| 12 | `git log <<EOF` | root | deny | deny | deny |
| 13 | `git log -1 <(cat)` | root | ask | ask | ask |
| 14 | ``git log -1 `x` `` | root | ask | ask | ask |
| 15 | `git push -o ';' origin HEAD:main` | root | deny | deny | deny |
| 16 | `git push origin main` | root | deny | deny | deny |
| 17 | `echo $(git push origin main)` | root | deny | deny | deny |
| 18 | `echo "$(git push origin main)"` | root | ask | ask | ask |
| 19 | `ls ; rm -rf sub` | root | deny | deny | deny |
| 20 | `grep ';' sub/f ; rm -rf sub` | root | deny | deny | ask |
| 21 | `grep ';' /etc/passwd` | root | ask | ask | ask |
| 22 | `env cat sub/f` | root | ask | ask | ask |
| 23 | `bash -c ls` | root | deny | deny | deny |
| 24 | `ls \| sh` | root | deny | deny | deny |
| 25 | `find . -exec rm x ';'` | root | ask | ask | ask |
| 26 | `ls # x` | root | deny | deny | allow |
| 27 | `ls {sub,hooks}` | root | deny | deny | allow |
| 28 | `cat sub/l*` | root | ask | ask | ask |
| 29 | `cat sub/f > /dev/null` | root | allow | allow | allow |
| 30 | `cat sub/f > out.txt` | root | ask | ask | ask |
| 31 | `sort *` | inj | allow | allow | allow |
| 32 | `git log --grep case -1 ; rm -rf sub` | root | deny | deny | ask |
| 33 | `git log --grep 'case' --output=/tmp/x -1` | root | ask | ask | ask |
| 34 | `git -c core.pager=sh log --grep case` | root | ask | ask | ask |
| 35 | `X=1 ls` | root | ask | ask | ask |

**Head against prior head.** Every row gives the same result, which matches a fix diff that
changes only documentation.

**Head against base.** The head is more permissive than the base only in rows 5–9. These are
the quoted-operator-word and `case`/single-quoted-`$(` literals that
`self/DESIGN-2026-11-19-hook-allowlist.md` §1 names as becoming approvable. Audit 01 judged them
not findings (its rows 8 and 10): both shells read them as literal arguments of a confined read.

**Head stricter than base.** Rows 20, 26, 27 and 32 are stricter on the head.

**Row 31** is audit 01's NB-1, a pre-existing silent allow. It is unchanged and already
reported.

## Findings

None.

## Non-blocking findings

None.

This round found nothing new. Audit 01's four non-blocking findings (NB-1 to NB-4) still stand
as that report describes them, and still go in `self/BACKLOG.md` before the close:

- NB-1 and NB-2: pre-existing silent allows.
- NB-3 and NB-4: pre-existing capabilities.

## Blocking findings

None.
