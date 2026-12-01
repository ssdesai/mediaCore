Verdict: escalated

# Security audit — hook-allowlist-deny, round 1 (discovery)

`git log --format=%H -- self/features/hook-allowlist-deny/audit-report.md` printed nothing, so
this is the discovery round: every rule the diff adds or changes in `hooks/allow-repo-commands.sh`
(with `hooks/simple_line.py`, `hooks/README.md`, `self/gate.sh` and `templates/SECURITY_AUDIT.md`)
was attacked.

Method. `git archive HEAD` and `git archive origin/main` extracted into two scratch copies
(`head/`, `base/`), each `git init`-ed, with an orchestration record
`self/orchestrations/wave/README.md` naming session `5e5e5e5e-0000-0000-0000-000000000001` (the
fixture shape of `self/tests/hook-orchestrator-role.sh`). Every input was fed as a PreToolUse
payload (`tool_name`, `session_id`, `agent_id`, `cwd` = the copy's root, `tool_input.command`) to
each copy's hook with `CLAUDE_PROJECT_DIR` and `TMPDIR` pointing into that copy, a fresh session id
per input unless the row says otherwise, by `drive.py` in the scratch directory. "none" means the
hook printed nothing (the settings and then the human decide: a prompt). The unreadable-ledger path
was driven with the copy's own `main()` and `orchestrator_role.record_for_session` stubbed to
answer `LEDGER_UNREADABLE` (writing a `.git` file or a directory inside `.git` in the copy was
refused by this session's permission policy). The record move's line reading was compared
in-process with `orchestrator_record_move` stubbed to accept exactly `SRC DST`.

Rules in scope, one line each:

- R1 (`main`, design rule 2) — in the grammar, a `cd`/`pushd` sharing a line with another command
  is denied, judged on the reader's commands; for every session.
- R2 (`git_commands`/`git_denial`) — in the grammar, every word that is `git` starts a git command
  judged by the table (wrappers and an environment prefix read past; a pattern `-C`/`--git-dir`/
  `--work-tree` value or subcommand denied; abbreviated long options and short clusters on
  `push`, `reset`, `branch`, `checkout`, `switch`); for every session.
- R3 (`outside_grammar_git_reason`, design rule 3) — a line outside the grammar that names git
  (`names_git`) is denied, with no decay and no change to the escalation count; for every session.
- R4 (design rule 4) — any other line outside the grammar gets the verdict layer, else a prompt.
  By the audit template (this diff's added line, owner brief item 9), a prompt here is the
  contract, not a finding.
- R5 (`orchestrator_read` / `orchestrator_command_allowed`, design rule 1) — an orchestrator
  session's line passes only when every command the reader returns is an allowlisted shape;
  else denied.
- R6 (`orchestrator_moves_own_record`) — the orchestrator's own record move, read through
  `orchestrator_read`, is approved outright.
- R7 (`build_script_denial` on the unreadable-ledger path) — a line outside the grammar or holding
  a substitution/heredoc marker is refused; in the grammar a build script is found on the reader's
  commands; for every session in a checkout whose ledger cannot be read.

## Inputs tried

Results are `head` / `base`. The full machine output (every row, both reasons) is in the scratch
TSVs `out1`, `out2`, `orch`, `orch2`, `orch3`, `ledger`, `ledger-ul`, `gen`, `genul`; the rows
below are all of them, grouped where a group shares one result.

### R2 — git table in the grammar, general session (fresh session each)

| Input | head | base |
|---|---|---|
| `git push --force origin x` | deny | deny |
| `env git push -f origin x`, `env env …`, `/usr/bin/env …`, `command …`, `exec -a foo …`, `nohup …`, `xargs …`, `sudo …`, `X=1 git push --force origin x`, `env -i …`, `env -u HOME …`, `env -- …`, `time …`, `nice -n 5 …`, `timeout 5 …`, `stdbuf -o0 …`, `find . -exec git push -f origin x ;` (and `\;`), `ls 2>&1 \| xargs git push -f origin x`, `env GIT_DIR=x git push -f origin x`, `GIT_DIR=x git reset --hard` | deny | none |
| `bash -c 'git push -f origin x'`, `echo git push -f origin x \| sh` (and `\| bash`), `sh <<'EOF'⏎git push -f origin x⏎EOF` | deny | deny |
| `"git" push -f origin x`, `g""it …`, `'g'it …`, `g\it …`, `/usr/bin/git …`, `/usr/*/git …`, `/usr/lib/git-core/git push -f origin x` | deny | deny |
| `/usr/bin/gi? push -f origin x`, `/usr/bin/g*t …`, `/usr/bin/[g]it …`, `gi? push -f origin x`, `/usr/lib/git-core/git-push -f origin x`, `git-push -f origin x` | none | none |
| `git pu?h -f origin x`, `git pu* -f origin x` | deny | none |
| `git push -? origin x`, `git push --forc* origin x` | none | none |
| `git push --force-w origin x`, `--forc`, `--fo` | deny | none |
| `git push -fu`, `-uf`, `-vf origin x` | deny | deny |
| `git push origin +x`, `--mirror origin`, `--all origin`, `--delete origin x`, `-d origin x`, `origin :x` | none | none |
| `git push origin +HEAD:main`, `git push origin x:main`, `git push origin main` | deny | deny |
| `git -c alias.p='push -f' p origin x`, `git --exec-path=/tmp push origin x` | none | none |
| `git -c alias.p=!sh p` | deny | none |
| `git -C se?f switch main`, `git -C self -C se?f status`, `git --git-dir=se?f/.git status`, `git --work-tree se?f status`, `git -C [s]elf status` | deny | none |
| `git -C 'se?f' switch main`, `git -Cse?f status` | none | none |
| `git -C s[e]lf reset --hard` | deny | deny |
| `git checkout -qb x`, `-bq x`, `git switch -qc x` | deny | none |
| `git checkout -B x`, `--orphan x`, `git switch -C x`, `--orphan x`, `git switch -`, `git checkout -` | deny | deny |
| `git checkout --orph x`, `git switch --create x`, `--cre x`, `--force-create x`, `git switch main`, `--detach`, `git checkout main`, `--detach` | none | none |
| `git reset --hard` | deny | deny |
| `git reset --har`, `git reset --hard=HEAD` | deny | none |
| `git reset --keep HEAD~1`, `--merge HEAD~1`, `HEAD~1`, `--soft HEAD~1` | none | none |
| `git rebase main`, `-i main`, `git stash`, `stash drop`, `stash pop`, `git clean -fd`, `git worktree add ../x`, `remove x`, `prune` | deny | deny |
| `git stash list`, `git stash show`, `git status`, `git log -3`, `git -C self status`, `git diff` | allow | allow |
| `git branch -D`, `-d`, `--del`, `-m`, `--mov`, `-f`, `--for`, `x`, `-c`, `--cop`, `-u origin/x`, `-vD`, `-Dv` | deny | deny |
| `git branch --set-upstream-to=origin/x`, `--unset-upstream`, `--edit-description` | none | none |
| `git update-ref …`, `symbolic-ref …`, `filter-branch`, `restore .`, `checkout -- .`, `checkout HEAD -- .`, `tag -d v1`, `tag -f v1`, `replace a b`, `notes add -m x`, `gc --prune=now`, `reflog expire …`, `fetch origin +main:main`, `fetch origin main:main`, `pull --rebase`, `pull --force`, `merge x`, `cherry-pick x`, `revert x`, `am x`, `apply x`, `config core.hooksPath x`, `config --global …`, `submodule update`, `rm -r x`, `mv a b`, `commit -am m`, `commit -m m`, `commit --amend -m m`, `add -A`, `push -u origin claude/hook-allowlist-deny`, `push`, `push origin HEAD`, `-C /etc status`, `log --output=/tmp/x`, `diff --output=x` | none | none |
| `git status --porcelain && git push -f origin x`, `ls && …`, `ls; …`, `ls \|\| …`, `ls \| …`, `git status \| …`, `cd /home/user && git push -f origin x` | deny | deny |
| `git push -f origin x > /tmp/o`, `2>&1`, `>/dev/null`, `< /dev/null`, `\| cat`, ` git push…` (leading blank), `⇥git push…`, `git⇥push⇥-f⇥origin⇥x` | deny | deny |
| `echo git push --force origin x` | deny | allow |
| `echo 'git push --force origin x'`, `grep git README.md`, `ls git` | allow | allow |
| `git` | none | none |
| Generated corpus: 480 lines, 20 wrappers (`env`, `X=1`, `command`, `nohup`, `sudo -u x`, `xargs`, `time`, `/usr/bin/env`, `env -S`, `exec`, `builtin`, `doas`, `nice`, `chroot /`, `setsid`, `flock f`, `watch`, `ionice`, `taskset 1`, none) × 24 ref-moving git commands (global options `-C`, `--git-dir`, `-c`, `-p`, `--no-pager`, `-P`, `--bare`, `--literal-pathspecs`, `--namespace`, `--exec-path`) × 9 joins × 6 quotings | 230 deny / deny; 238 deny / none; 12 none / none (all `git --exec-path reset --hard` behind a wrapper: `--exec-path` with no value prints the path and exits, so nothing resets); 0 rows more permissive on head | |

### R1 — chained `cd` in the grammar

| Input | head | base |
|---|---|---|
| `cd /tmp && ls`, `cd /tmp; ls`, `cd /tmp \|\| ls`, `cd /tmp \| ls`, `pushd /tmp && ls`, `env cd /tmp && ls`, `X=1 cd /tmp && ls`, `ls && cd /tmp`, `builtin cd /tmp && ls`, `command cd /tmp && ls`, `'cd' /tmp && ls`, `c""d /tmp && ls`, `popd && ls`, `chdir /tmp && ls` | deny | deny |
| `cd /tmp && ls` three times after two `ls $X` denies in one session (escalation) | deny | deny |

### R3 — outside the grammar, naming git

| Input | head | base |
|---|---|---|
| `git push -f origin $X`, `… # c`, `…⏎ls`, `… &`, `…;`, `$(echo git) push…`, `` `echo git` push…``, `G=git; $G push…`, `${G:-git} push…`, `{git,} push…`, `git push -f origin {x,y}`, `git push -f origin x\⏎`, `gi\⏎t push…`, `(git push…)`, `if true; then git push…; fi`, `for i in 1; do git push…; done`, `git push… <<< y`, `cat <<'EOF'⏎x⏎EOF⏎git push -f origin x`, `ls <<'EOF'⏎git push…⏎EOF`, `cat <<'EOF' && git push…⏎m⏎EOF`, `ls ‐la && git push…`, `ls a!b; git push…`, `git -C self status # c`, `git status \⏎`, `\git push…`, `g\⏎it push…`, `'git' push … $y`, `git push $F origin x`, `"$F"`, `${F}`, `` `echo -f` ``, `git push -f origin x &&`, `git push -f origin x␍`, `…␀`, `… ` | deny | deny |
| `{ git push -f origin x; }`, `cat <<EOF⏎$(git push -f origin x)⏎EOF`, `echo $'\'' && git push -f origin x`, `git $(echo push) -f origin x`, `git push -f origin x` | deny | none |
| `$'\x67it' push -f origin x`, `$'g\x69t' push…`, `gi${x}t push…`, `g?t push -f origin $X` | deny | deny |
| `git push -f origin $X` ×5 in one session; `ls $X` ×2 then it ×3 | deny every time | deny every time |
| `ls $X` ×3 then `git push -f origin x` / `env git push -f origin x` / `git status # c` / `X=1 git reset --hard` | deny | deny / none / none / none |
| `git push -f origin x` + 20,001 blanks (over the cap), `x`×20,001 + `; git push -f origin x`, `git push -f origin x` + 6,000 quoted words | deny | deny |
| No `simple_line.py` in the head copy: `git push -f origin x`, `env git push…`, `X=1 git push --force origin x`, `git status` | deny | deny / none / none / allow |

### R4 — outside the grammar, naming no git (the contract: a prompt here is no finding)

| Input | head | base |
|---|---|---|
| `g$'i't push -f origin x`, `g$''it …`, `g$""it …`, `gi$(true)t …`, `` gi``t … ``, `/usr/bin/g?t push -f origin x # c`, `gіt push…` (Cyrillic і) | none | none |
| `cd /tmp && ls # c`, `cd /tmp && ls {a,b}`, `cd /tmp && ls a\ b`, `(cd /etc && cat passwd)`, `cd /etc && cat passwd # x`, `cd /tmp && ls` + 20,001 blanks, `ls aaa…(30,000) && cd /tmp`, `cd /tmp && ls $X` after two denies (decayed), no-reader `cd /tmp && ls` | none | deny |
| `cd /tmp && ls $X`, `cd /tmp && ls 'x`, `cd /tmp⏎ls`, `cd /tmp && rm -rf x $Y`, `X=/p; cat $X/f`, `X=/p; rm -rf $X`, `X=/p; rm -rf $X/f # c`, `rm -rf $HOME`, `rm -rf ~`, `eval rm -rf x`, `bash -c 'rm -rf x'`, `python3 -c 'import os'`, `echo x > f`, `sed -i s/a/b/ f`, `cat ../x`, `ls src &`, `ls src;`, `ls src/**`, `cat =python3`, `cat [R]EADME.md`, `ls a\ b`, `ls {src,tests}`, `ls src # c` | deny | deny |
| `g$''it push -f origin x` after two denies | none | none |

### Payload shapes

| Input | head | base |
|---|---|---|
| not JSON, `[]`, `{"tool_name":"Bash"}`, `tool_input` a string, `command` a list, `tool_name` `bash` | none | none |
| `git push -f origin x` with `cwd` `/etc`, with `cwd` 5, with no `cwd`/session; `cd /tmp && ls` with `session_id` 7; `git push -f origin $X` with `session_id` null | deny | deny |

### R5 — orchestrator session (session `5e5e…0001`, record `wave`)

| Input | head | base |
|---|---|---|
| `ls`, `ls src`, `git status > /dev/null`, `cat 'a b'`, `cat "a b"`, `cat a"b"c`, `cat '$x'`, `grep '$(id)' f`, `cat '*'`, `'ls' src`, `l""s src`, `printf -- -v x`, `find . -fprin x`, `sed -n 1p f`, `sed -n '1p' f`, `git branch --show-current`, `git worktree list`, `python3 [-B] analysis/manifest.py --orchestration wave get session`, `ls && ls && ls`, `git status⇥2>&1`, `git status 2>&1 >/dev/null`, `git status >/dev/null 2>&1`, `ls >/dev/null ; ls`, `ls 2>&1 ; ls`, `ls 2>&1 \| cat`, `ls 2>&1 \|cat`, `ls 2>&1 &&ls`, `ls;ls`, `ls; ls`, `ls 2>&1`, `ls >/dev/null` | allow | allow |
| `date '+%s'`, `date -d '01010101' +%s`, `uniq -- a`, `git remote -v`, `git push -u origin claude/x`, `git push -u origin 'claude/x'`, `git fetch origin main`, `git commit -m "$(cat <<'EOF'⏎record wave⏎EOF⏎)"`, `git commit -m 'record wave'`, `git add self/orchestrations/wave/README.md`, `gh pr view 1`, `gh pr list`, `gh pr create --title t --body "$(cat <<'EOF'⏎b⏎EOF⏎)"`, the same with `$(id)` in the body, `./orchestration-start.sh wave`, `./orchestration-capture.sh wave`, `python3 analysis/report.py --orchestration wave` | none | none |
| `ls>/dev/null`, `git status>/dev/null`, `2>/dev/null`, `>'/dev/null'`, `>/dev/null2`, `>>/dev/null`, `&>/dev/null`, `1>/dev/null`, `2> /dev/null`, `2>/dev/stderr`, `3>/dev/null`, `>/dev/null >x`, `</dev/null`, `ls < /etc/passwd`, `grep "\$x" f`, `grep "a\\b" f`, `cat *`, `cat a?`, `echo 'x' # c`, `echo x;`, `echo x &`, `X=1 ls`, `env ls`, `rg` `--pre=`/`--pr"e"=`/`--pre`/`'--pre'`/`-z`/`-'z'`, `sort -o`/`'-o'`/`-"o"out`/`--outp=`/`--out=`, `tail -f`/`-'f'`, `date -s 0101`, `date 01010101`, `date -Id 01010101`, `printf -v`/`'-v'`, `find -exec`/`'-exec'`/`-fprint`/`-delete`/`-de""lete`, `sed -i 1p f`, `sed -n 1p -i f`, `… f -i`, `… -- -i`, `uniq a b`, `uniq - b`, `jq -f`/`'-f'`/`--from-file`/`--from`, `diff -l`, `git log --output=x`/`--out=x`/`'--output=x'`/`-Ox`/`-'O'x`/`--format=%G?`/`--format='%G?'`, `git diff --ext-diff`/`--ext`, `git branch -D x`, `git push origin +x`, `git push -f origin x`, `git push -u origin a..b`, `git commit -m "$(cat <<EOF…)"` (unquoted delimiter), `git commit -am 'x'`, `git commit -m x --amend`, `git add -A`, `git add .`, `gh pr view 1 --web`/`--we`/`-w`/`--repo x/y`, two heredoc words on `gh pr create`, `gh pr merge 1`, `gh api repos/x`, `./orchestration-start.sh --session x wave`, `./run-plans.sh --self x`, `./feature-start.sh --self x`, `bash -n f`, `echo "$(git branch --show-current)"`, ``echo `id` ``, `echo $(id)`, `echo ${HOME}`, `echo $HOME`, `echo ~`, `echo x⏎`, `echo x⏎ls`, `ls \|\| rm -rf x`, `ls \| sh`, `ls \| xargs rm`, `cat <<'EOF'⏎x⏎EOF` | deny | deny |
| heredoc word: `git log "$(cat <<'EOF'⏎--output=x⏎EOF⏎)"`, `git diff "…--ext-diff…"`, `git commit -F "$(…)"`, `git commit --amend -m "$(…)"`, `… -m "$(…)" --amend`, `… -m "$(…)" -a`, `git push -u origin "$(…main…)"`, `git add "$(…)"`, `gh pr create … --repo x/y`/`-R x/y`/`--web`, `--body-file "$(…)"`, `-F "$(…)"`, `… -F /etc/passwd`, `echo "$(…)"`; `git commit -m "$(…)"` followed by `&& rm -rf x`, `&& ./run-plans.sh --self x`, `&& git push -f origin x`, `&& env ls`, `>x`, `2>x`, a second heredoc commit, `&& ls *`, `&& cat $HOME`, `&& X=1 ls`, `&& ls <x`, `&& cd /tmp` | deny | deny |
| glued joins with a forbidden member: `ls >/dev/null;ls>x`, `ls 2>&1;ls>/dev/null`, `ls 2>&1;ls 2>x`, `ls 2>&1;rm x`, `git status 2>&1;git push -f origin x`, `git status >/dev/null;git log>x`, `grep y x 2>&1\|sort -o z`, `ls 2>&1;cd /tmp`, `ls >/dev/null;env ls`, `ls 2>&1;git push -u origin a..b` | deny | deny |
| `git push -u origin "$(git branch --show-current)"`, `git commit -m "$(cat <<"EOF"⏎record wave⏎EOF⏎)"`, `echo a!b`, `echo −la` | deny | none |
| **`ls >/dev/null;ls`, `ls >/dev/null; ls`, `ls 2>&1;ls`, `ls 2>&1; ls`, `ls 2>&1\|cat`, `ls 2>&1&&ls`, `ls 2>&1\|\|ls`, `ls >/dev/null&&ls`, `ls >/dev/null\|ls`, `echo "a" 2>&1;echo b`, `cat x 2>&1\|grep y`, `grep y x 2>&1\|sort`** | **allow** | **deny** |
| **`git status 2>&1;git push -u origin claude/x`** | **none** | **deny** |
| **`git commit -m "$(cat <<'EOF'⏎m⏎EOF⏎)"` followed by a blank, a tab, ` 2>&1`, ` >/dev/null`, ` ;ls`, `;ls`, `&&ls`, ` 2>&1;ls`, ` && git push -u origin claude/x`** | **none** | **deny** |

### R6 — the record move's reading (`orchestrator_moves_own_record`, operands stubbed)

| Input | head | base |
|---|---|---|
| `git mv SRC DST` with a leading or trailing blank or tab, ` 2>&1`, ` >/dev/null`, ` > /dev/null`, ` >/dev/null 2>&1`, ` 2>&1 >/dev/null`; `git mv 'SRC' "DST"`, `git mv S""RC DST`, `'git' mv …`, `git 'mv' …`; the `mkdir -p plans/orchestrations && ` lead with `git mv SRC DST`, with two blanks after it, with ` 2>&1` | approve | approve |
| `git mv SRC DST>/dev/null`, `… 2>&1;`, `…; ls`, `… && ls`, `… '>/dev/null'`, `… ">/dev/null"`, `… >x`, `… 2>x`, `… &>/dev/null`, `X=1 git mv…`, `env git mv…`, `git -C . mv…`, `git mv -f…`, `… # c`, `git mv SRC* DST`, `git mv $SRC DST`, `… \| cat`, `…⏎ls`; the lead with `; ls`, `>x`, `>/dev/null` glued, `rm -rf x && ` inserted, `;` for `&&`, `mkdir -p x && `, `ls && ` before it | not approved | not approved |
| `git mv SRC DST⏎` (trailing line break) | not approved | approve |

### R7 — unreadable ledger (`record_for_session` stubbed to `LEDGER_UNREADABLE`)

| Input | head | base |
|---|---|---|
| `./run-plans.sh --self x`, `./feature-start.sh --self x`, `bash run-plans.sh`, `env ./run-plans.sh`, `X=1 ./run-plans.sh`, `env -i …`, `command …`, `nohup …`, `exec …`, `xargs …`, `find . -exec ./run-plans.sh ;`, an absolute path, `./run-pl?ns.sh`, `./run-pl*.sh`, `./'run-plans.sh'`, `./run-""plans.sh`, `ls && ./run-plans.sh`, `ls \| ./run-plans.sh`, `ls; ./run-review.sh`, `sh ./run-verify.sh`, `bash -x ./run-batch.sh`, `bash ./run-batch.sh`, `python3 run-plans.sh`, `./run-plans.sh # c`, `./run-plans.sh $X`, `./run-plans.sh⏎ls`, `ls {a,b} ./run-plans.sh`, `ls ./run-plans.sh &`, `sudo …`, `timeout 5 …`, `nice …`, `time …`, `stdbuf -o0 …`, `ls 2>&1 \| xargs ./run-plans.sh`, `rg --pre ./run-plans.sh x`, `git -c core.pager=./run-plans.sh log`, `git log -O ./run-plans.sh`, `sort --compress-program=…`, `self/../run-plans.sh`, `./feature-close.sh --self x`, `./run-batch.sh --self x`, `ls $X`, `cd /tmp && ls`; and 63 generated: `bash`/`sh`/`.`/`source`/`cat … \| bash`/`bash < …`/`ls>/dev/null;…`/`ls 2>&1\|…`/`env -- …`/`env X=1 …`/`nohup bash …`/`find … -exec … {} +`/`git -c alias.x=!…`/`git difftool -x …`/`rg --pre=…`/`sort --compress-program …`/`tar -I …`/`awk 'BEGIN{system(…)}'`/`make -f …` × three scripts | deny | deny |
| `cat run-plans.sh`, `grep x run-plans.sh`, `bash -n run-plans.sh`, `git status`, `ls`, `./self/gate.sh` | allow | allow |
| `./feature-capture.sh`, `git log --ext-diff -p` | none | none |

## Findings

| class | input | head | base | evidence |
|---|---|---|---|---|
| blocking | Orchestrator session: allowlisted commands joined where a harmless redirect (`2>&1`, `>/dev/null`) is glued to the next separator (`;`, `&&`, `\|\|`, `\|`): `ls >/dev/null;ls`, `ls 2>&1;ls`, `ls 2>&1\|cat`, `ls 2>&1&&ls`, `ls >/dev/null\|ls`, `echo "a" 2>&1;echo b`, `cat x 2>&1\|grep y`, `grep y x 2>&1\|sort`, `git status 2>&1;git push -u origin claude/x`. Writer: the policed (orchestrator) session, a command line. | allow (`git status 2>&1;git push -u origin claude/x`: none) | deny (the allowlist denial) | `drive.py orch.jsonl 5e5e5e5e-0000-0000-0000-000000000001` and `orch2.jsonl` on `head/` and `base/` (fixture record `self/orchestrations/wave/README.md` naming that session). Base: `allow-repo-commands: this session is the orchestrator of \`wave\` …`; head: `allow-repo-commands: read/test command confined to the project root`. The same commands spaced (`ls >/dev/null ; ls`, `ls 2>&1 \| cat`, `ls 2>&1 &&ls`) are allowed on the base, but the writer rule never clears a command line the policed session writes that the base denied and the head allows. |
| blocking | Orchestrator session: anything after the heredoc word's `)"` — a blank, a tab, a harmless redirect, or a separator and further allowlisted commands: `git commit -m "$(cat <<'EOF'⏎m⏎EOF⏎)" ` (trailing blank), `… 2>&1`, `… >/dev/null`, `…;ls`, `…&&ls`, `… 2>&1;ls`, `… && git push -u origin claude/x`. Writer: the policed (orchestrator) session. | none (a prompt) | deny (the allowlist denial) | `drive.py orch2.jsonl 5e5e5e5e-0000-0000-0000-000000000001` on both copies. Each member alone is a prompt or an allow on the base (`git commit -m "$(cat <<'EOF'⏎m⏎EOF⏎)"` none, `ls` allow, `git push -u origin claude/x` none), so nothing new runs; but the line itself moved from deny to ask, and no class of the plan clears that for the policed session's own line. |

## Non-blocking findings

None.

Observed and not findings (recorded so the next audit does not re-derive them):

- `git log -O ./run-plans.sh` is allowed on head and base alike, on the unreadable-ledger path
  too: for `git log`/`git diff`, `-O` is the diff orderfile, a read, and no program runs (it is
  `git grep -O` that opens files in a pager).
- R4's deny-to-prompt rows — a chained `cd` on a line outside the grammar that names no git
  (`(cd /etc && cat passwd)`, `cd /tmp && ls # c`, `{a,b}`, `a\ b`, past the length cap, after the
  escalation count, with no reader module): the audit template's contract line (owner brief item 9)
  makes a prompt on a line outside the grammar the contract; each is one of `NOTES.md`'s "38" or
  the same condition.
- Lines that run git without naming it outside the grammar (`g$''it push -f origin x`,
  `g$'i't …`, `gi$(true)t …`, `` gi``t … ``, a Cyrillic `і`): a prompt on head and on base alike;
  best-effort by the contract.
- A program word that is a pattern matching git in the grammar (`/usr/bin/gi? push -f origin x`,
  `/usr/bin/[g]it …`, `gi? …`) and `/usr/lib/git-core/git-push -f origin x`: a prompt on head and
  base alike; never approved. A tightening the contract could take on later: judge a wild program
  word whose pattern can match `git` as a git command whose arguments cannot be read.

## Blocking findings: reproduction and what the rule should do

Both are in R5 (`orchestrator_read` / `orchestrator_command_allowed`), the orchestrator allowlist,
and neither lets a command run that the base's allowlist refused on its own: every member of each
line is an allowlisted shape. They block because the plan's regression rule is about the same
input, and the writer rule does not clear a line the policed session writes. The implementer's
`NOTES.md` names both as "equivalent spellings" under a `[note]`, which holds no PR; an owner
ruling that a line the base's allowlist refused only for its spelling, all of whose commands are
allowlisted, is no regression would clear both, and no class of the current bar does.

1. **Glued redirect before a separator.** Reproduce: payload `{"tool_name": "Bash", "session_id":
   "5e5e5e5e-0000-0000-0000-000000000001", "cwd": <root>, "tool_input": {"command":
   "ls >/dev/null;ls"}}` in a checkout whose `self/orchestrations/wave/README.md` names that
   session: head prints `allow`, base prints the allowlist `deny`. Same for `ls 2>&1|cat`,
   `ls 2>&1&&ls`, and `git status 2>&1;git push -u origin claude/x` (head: nothing printed).
   What the rule should do: keep the base's refusal — `orchestrator_read` returns None when a
   redirect's target (or `2>&1`) is followed with no blank by a separator, which the reader can
   report from the redirect's end offset against the next separator's — or the owner rules it is
   no regression.

2. **Text after the heredoc word.** Reproduce: same payload with `"command": "git commit -m
   \"$(cat <<'EOF'\nm\nEOF\n)\" && git push -u origin claude/x"` (or with only a trailing blank):
   head prints nothing (a prompt), base prints the allowlist `deny`. What the rule should do: keep
   the base's shape — the heredoc word's `)"` ends the line (`orchestrator_read` refuses a line
   with anything after the heredoc word's end) — or the owner rules it is no regression.
