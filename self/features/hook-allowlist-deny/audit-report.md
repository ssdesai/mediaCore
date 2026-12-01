Verdict: clean

# Security audit — hook-allowlist-deny, round 3 (later round)

`git log --format=%H -- self/features/hook-allowlist-deny/audit-report.md` printed
`a3958cd39876f05c26e118164d77934f596cc2a2` and `d0e00f38805c95065ae411899c027f7e6712a5ac`, so this
is a later round. The prior round's head is `a3958cd^` = `c6daa6a`. This round does two things:

1. It re-runs the earlier blocking findings' reproductions. The only earlier report with any is
   `escalations/01-audit-opus.md` (round 1); round 2 was clean and left none.
2. It attacks the fix's own diff:
   `git diff c6daa6a..HEAD -- hooks/README.md hooks/allow-repo-commands.sh hooks/simple_line.py self/gate.sh templates/SECURITY_AUDIT.md`.
   That diff is **empty**. Since the prior round, the commits touched only the feature
   directory, `self/BACKLOG.md`, `self/tests/README.md` and `self/tests/hook-cloud-profile.sh`.
   The hook's whole module set is byte-identical between the head copy and the prior-head copy
   (`cmp`): `allow-repo-commands.sh`, `simple_line.py`, `policy.py`, `orchestrator_role.py`,
   `shared_rules.py`, `env_profile.py` and `brief_header.py`, together with `hooks/README.md`,
   `self/gate.sh` and `templates/SECURITY_AUDIT.md`. No rule changed, so there is no new rule
   to attack this round.

Method. I built three throwaway copies with `git archive` in the scratch directory: `head`
(`HEAD`), `prior` (`c6daa6a`) and `base` (`origin/main`). Each got `git init` and the
orchestration record `self/orchestrations/wave/README.md` naming session
`5e5e5e5e-0000-0000-0000-000000000001` (the fixture shape of
`self/tests/hook-orchestrator-role.sh`). `drive.py` fed each input as a PreToolUse payload
(`tool_name`, `session_id`, `cwd`, `tool_input.command`) to the hook in all three copies, with
`CLAUDE_PROJECT_DIR`, `TMPDIR` and `HOME` inside that copy. The orchestrator rows ran under that
session. The general rows each ran under a fresh other session. "none" means the hook printed
nothing, which leaves the decision to a prompt.

Rules in scope, one line each:

- R5 (`orchestrator_read` / `orchestrator_command_allowed` with `orchestrator_ends_at_blank`):
  for an orchestrator session, a line passes only when every command is an allowlisted shape.
  A redirect glued to the next character, or anything after the heredoc word, means the line is
  denied. This is where round 1's two blocking findings were, re-run here.
- No rule changed since the prior round (empty diff), so no other rule is in scope.

## Inputs tried

Results are given as head / prior / base.

### Round 1's blocking reproductions (orchestrator session)

| Input | head | prior | base |
|---|---|---|---|
| `ls >/dev/null;ls`, `ls >/dev/null; ls`, `ls 2>&1;ls`, `ls 2>&1; ls`, `ls 2>&1\|cat`, `ls 2>&1&&ls`, `ls 2>&1\|\|ls`, `ls >/dev/null&&ls`, `ls >/dev/null\|ls`, `echo "a" 2>&1;echo b`, `cat x 2>&1\|grep y`, `grep y x 2>&1\|sort` | deny | deny | deny |
| `git status 2>&1;git push -u origin claude/x` | deny | deny | deny |
| `git commit -m "$(cat <<'EOF'⏎m⏎EOF⏎)"` followed by a blank, a tab, ` 2>&1`, ` >/dev/null`, ` ;ls`, `;ls`, `&&ls`, ` 2>&1;ls`, ` && git push -u origin claude/x` | deny | deny | deny |

### Controls and the round 2 attacks (orchestrator session)

| Input | head | prior | base |
|---|---|---|---|
| `ls 2>&1 ; ls`, `ls >/dev/null`, `ls 2>&1` | allow | allow | allow |
| `git commit -m "$(cat <<'EOF'⏎m⏎EOF⏎)"`, `ls; git commit -m "$(…)"` | none | none | none |
| `ls >/dev/null 2>&1;ls`, `ls 2>&1 && ls 2>&1;ls`, `ls 2>&1;git commit -m "$(…)"` | deny | deny | deny |
| `ls 2>&1␍;ls` | deny | deny | none |

### Other sessions (fresh session per row)

| Input | head | prior | base |
|---|---|---|---|
| `ls >/dev/null;ls`, `git status` | allow | allow | allow |
| `git push -f origin x`, `git status 2>&1;git push -f origin x`, `cd /tmp && ls`, `ls $X` | deny | deny | deny |
| `env git push -f origin x` | deny | deny | none |

Every head row is the same as the prior head's. No row is more permissive on the head than on
the base or on the prior head.

## Findings

None.

## Non-blocking findings

None.

Observed and not findings:

- `ls 2>&1␍;ls` and `env git push -f origin x` are denied on the head and printed nothing on
  the base. Both are stricter on the head.

## Round 1's blocking findings

1. **Glued redirect before a separator**: fixed. Every reproduction is denied on the head, as on
   the base.
2. **Text after the heredoc word**: fixed. Every reproduction is denied on the head, as on the
   base.
