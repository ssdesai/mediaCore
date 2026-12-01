# Notes: hook-editable-inputs

Rulings made while building, each with its reason. `[note]` is a call the owner need not
decide; `[decide]` would hold the PR for one. There is no `[decide]` here.

## Item 1 — a Bash line that names an editable input

- `[note]` **`ask` when attended, `deny` under `AGENTTOOLING_HEADLESS`.** Silence is what
  `acceptEdits` approves, and an explicit `ask` is the one decision a mode does not answer for
  the human. Under a headless runner nobody can answer, and what a headless `claude -p` does
  with a hook's `ask` is Claude Code's to say, so the hook says `deny` there itself. This
  matches the Edit rule on the same files: prompted when attended, refused headless.
- `[note]` **The rule only tightens (round 2; it replaced the line's verdict in round 1).**
  It answers where the hook would have printed nothing: for a line read and not vouched
  for, and for a line the rewrite deny has been spent on, where a headless run decays into
  silence (the hole) and an attended one is asked anyway. A line sent back with a rewrite
  (`echo x > rulings.md`, `bash -c '…'`, a `$VAR`) is still sent back, with the rewrite's
  reason and count. Round 1 put the rule ahead of the rewrite deny, so appending any
  protected path to a line bought a prompt in place of a deny (security audit round 1, B1).
- `[note]` **What is protected is wider than the brief's list, in the same family.** The
  brief names `hooks/*.py` and `hooks/allow-repo-commands.sh`; the rule covers everything
  under the hook's own `hooks/` directory, because the hook's Python imports from that
  directory first: a planted `hooks/json.py` or a `__pycache__/*.pyc` is an input as much as
  `policy.py` is. It also covers a git directory's `hooks/` beside `config` and
  `config.worktree`, because `git status` runs `post-index-change` from there. The cost is
  that a shell write to `hooks/README.md` is asked about too.
- `[note]` **The directory that holds the file counts as the file.** `cp -r x <feature
  dir>`, `cp -t <feature dir> rulings.md`, `cp x .` from inside it and `cp -r x .git` write
  the file without its name on the line. One level only: a directory further up (`cp -r tree
  self/features`) is best-effort, listed in the contract. `mkdir self/features/<slug>` is
  therefore asked about; the lifecycle scripts make that directory, not a Bash line.
- `[note]` **A pattern is matched where it is one.** In the grammar a word is expanded
  only when the reader marked an unquoted `*` or `?` in it (`ls '*'` names nothing), and a
  match that is a protected directory counts (`rm -rf *` at agentTooling's root matches
  `hooks`). Outside the grammar a pattern is matched against files alone: `for f in *` is
  a loop, and asking about every bare `*` there changed the answer of lines `main` sent
  back with a rewrite (hook-orchestrator-role.sh H20's comparison with `origin/main`).
- `[note]` **A pattern past `PROTECTED_MAX_MATCHES` (256) paths fails closed in the grammar**
  (asked about, with a reason that says the pattern was not read to its end) and open
  outside it, where the search is best-effort anyway.
- `[note]` **Six positions are not "naming".** A `cd`'s directory and the value of git's own
  location options (`-C`, `--git-dir`, `--work-tree`) are the last two: neither is written,
  and `git --git-dir=<root>/.git push …` is a row of hook-cloud-profile.sh that must stay
  the prompt it was. The other four: The program a command runs and the script an
  interpreter is handed (so `python3 -B hooks/wire-settings.py --self --repo . --write`,
  which a `--self` build must run after changing the policy, keeps the answer it had);
  every word of `git add` and `git commit` (a `--self` build commits its hook changes, and
  the brief leaves the commit that records a ruling as it was); the heredoc word; a `gh`
  argument holding a blank (a PR body that mentions `hooks/policy.py`). Each is a position
  where the file is not written.
- `[note]` **`git config`, `git remote add` and `git branch -u` are not this rule's.** They
  write `.git/config` without naming it. `acceptEdits` does not approve them (it approves
  file commands), so they prompt as before, and whatever they wrote is judged by item 3 at
  the next git command. Handing every `git config` to the human, the `--get` forms included,
  would have refused headless executors a read.
- `[note]` **Case-folded.** `Rulings.MD` opens the same file on a case-insensitive
  filesystem (the owner's Macs), so every comparison is case-folded; on Linux that asks
  about a differently-cased file that is not the rulings, which costs one prompt.
- `[note]` **Outside the grammar it is a raw-text search**, with quotes and backslashes
  deleted and brace groups expanded, and the hook's own files found by their tail
  (`…/hooks/x.py`) because the front of a path may be a variable there. A comment that
  mentions such a path is therefore asked about rather than sent back for its comment.

## Item 2 — the record move

- `[note]` **Decided in-process, and the vendored `analysis/roots.py` is no longer run.**
  The brief's guidance preferred this over a pinned digest; a digest would also have left the
  sibling modules `roots.py` imports (`routing.py`, `capture_planning.py`) and their
  bytecode as inputs.
- `[note]` **The hook's rule is stricter than `legacy_record_claim`.** Same last-fence test,
  plus: no fence anywhere in the file may list an agentTooling feature or fail to parse as a
  record. So a record whose earlier fence lists an agentTooling feature is no longer moved
  by the hook, where `roots.py` still calls it stranded. That is the "only the last fence is
  counted" backlog entry seen from the hook's side; the entry itself is about `roots.py` and
  is left as it is, out of scope.
- `[note]` **One verdict can differ from `main` in the approving direction, in theory.**
  `main` refused the move of a genuinely stranded own record when the classifier was broken
  or edited to answer "no"; the head approves it, because the classifier's answer is no
  longer an input. For every record, the head approves only what an untouched `roots.py`
  answers "stranded" to (`CLASSIFIER_AGREES`). The file must still be present, regular and no
  symlink, so the two fail-closed cases `main` had (missing, symlinked) refuse as before.
- `[note]` **`orchestration-start.sh` still asks `roots.py`.** Left open and filed in
  `self/BACKLOG.md` (the narrowed "An edited `analysis/roots.py`…" entry): the start is a
  script the human or an orchestrator's allowlist runs, it cannot import the hook, and a
  second in-process copy of the rule in shell is its own feature.
- `[note]` **Two more backlog entries changed, because item 2 made them false.** "The
  record-move classifier can run three times for one denied line" described three
  subprocesses and a 45 s worst case; there is no subprocess now, so it is removed. "No
  test pins the record-move classifier's fail-closed paths" is closed by the two rows at the
  end of the G9 block and removed. The review brief says "only those three"; leaving two
  entries that describe code this feature deleted seemed the worse reading.

## Item 3 — the config allowlist

- `[note]` **An allowlist over `git config --list -z`, not a config the hook controls.**
  The hook cannot set the environment of the command it approves, so "runs under a config the
  hook controls" was not available; the listing where the command runs covers every scope
  the command reads, includes and `GIT_CONFIG_COUNT` among them.
- `[note]` **Two probes.** The keys are listed a second time with `--name-only`, because in
  `key\nvalue\0` a key whose subsection holds a line break reads as a shorter key and a
  value. Each approved git command costs two `git config` runs (about 5 ms each here).
- `[note]` **The criterion for a key:** whatever its value, no approved command runs a
  program for it, writes a file for it, or contacts another host because of it. Keys that
  fail it only for some values are pinned to values: an alias not starting `!`, `pager.<cmd>`
  as a boolean, `filter.lfs.*` exactly as `git lfs install` writes it (the cloud container's
  `/etc/gitconfig` has the `--skip` forms).
- `[note]` **`gpg.*` is allowed, and the signature options are refused instead.** The cloud
  container's own config sets `gpg.ssh.program=/tmp/code-sign`, so refusing the key would
  have refused every git read there. A read verifies a signature only when asked to, so
  `--show-signature` (any prefix), a `%G` format and, since round 2, the ref-filter
  `signature` atom in a `--format=` or `--sort=` value (`git branch
  '--format=%(signature:grade)'`, any letter case) are no longer approved, and
  `log.showSignature`, `format.pretty` and `pretty.*` are on no list. Rows that changed
  verdict: `git log --show-signature` and `git log --format=%G?` were approved on `main` and
  prompt now. No existing test row held either.
- `[note]` **Read-only commands take more keys than the push.** They contact no remote, so
  `credential.*`, `http.*`, `include.path`, `includeIf.*.path`, `core.sshCommand`,
  `core.askPass`, `remote.pushDefault`, `branch.*.pushRemote` and `push.followTags` are
  allowed for them: a Mac's system config sets `credential.helper=osxkeychain`, and refusing
  it would have turned every `git status` into a prompt. An included file's own keys are in
  the listing and judged like any other. The push takes none of them and keeps every refusal
  `own_push_config_allows` had; the brief's "credential keys only where they were already
  allowed" is read that way.
- `[note]` **The orchestrator's record move is held to the allowlist too**, with the push's
  stricter set. The brief lists the read-only forms and the own-branch push; the `git mv` of
  a stranded record is the third git command the hook approves outright, so leaving it out
  would have made the contract row false. Under a key off the list the move is a prompt.
- `[note]` **`core.editor`, `sequence.editor`, `merge.tool`, `diff.tool`, `difftool.*`,
  `mergetool.*` are allowed** though they name programs: no approved command opens an editor
  or a merge tool, and they are in most developers' configs.
- `[note]` **`submodule.*` is not allowed**, so a repository with initialised submodules
  prompts on every git read. `git status` reads a submodule's own config from inside it,
  which the listing does not show; that gap is older than this feature and is filed.
- `[note]` **What a typical `~/.gitconfig` now prompts on** is listed in `hooks/README.md` →
  "Editable inputs": a pager set to a program (`delta`), a `!` alias, a custom diff or merge
  driver, a filter other than git-lfs, `format.pretty`, `init.templateDir`,
  `core.hooksPath`, `sendemail.*`, and any key the table has not met. `core.pager` is in the
  brief's own list of keys that must not approve. Adding a key is a one-line change to
  `CONFIG_ALLOWED_KEYS` with a row in `COMMON_KEYS`.
- `[note]` **This container still approves**: `self/tests/hook-editable-inputs.sh` runs
  `git log` and `git status` under the container's live config when it runs in one, and
  under a fixture copy of it everywhere.

## Rows that changed in existing tests

No existing row was deleted, and none moved toward an approval. What changed:

- `self/tests/hook-cloud-profile.sh` **X1, X1b, X2** asserted that a read runs no git at
  all, locally and in the cloud. An approved git read now runs the two `git config --list
  -z` probes, in every profile, so the three rows assert "no git but a read's config
  listing" (X2 counts them: two per git read), and a new **X1c** holds that a local command
  that is no approved git read still runs none. The verdicts of the commands are unchanged.
- `self/tests/shared-rules.sh` S3's `DIFFERENT_MEANING` table gained
  `("hooks/allow-repo-commands.sh", "REPO_URL_SUFFIX")`: a remote url's `.git` suffix, the
  same exemption `capture_planning.GIT_REMOTE_SUFFIX` has. No assertion changed.
- `self/tests/hook-orchestrator-role.sh`: two comments (the fixture carries `analysis/`
  because the file must exist, not because it is run). H28's rows and H20's 133-command
  comparison with `origin/main`'s hook pass unchanged.
- `self/tests/allow-repo-commands.sh`, `hook-escalation.sh`, `hook-grammar-differential.sh`
  and `hook-orchestrator-role.sh` now hand the hook `GIT_CONFIG_GLOBAL=/dev/null` and
  `GIT_CONFIG_NOSYSTEM=1` (as `hook-cloud-profile.sh` already did), so their approve rows
  do not depend on the config of the machine the gate runs on. Checked by running all six
  hook test files under a `HOME` whose `.gitconfig` holds `core.pager`, a `!` alias and an
  unknown key. No row's expectation changed.
- Verdicts that changed with no existing row holding them: `git log --show-signature` and a
  `%G` format (approved on `main`, a prompt now); every approved git read under a config
  holding a key off the allowlist (approved on `main`, a prompt now); a not-approved line
  naming an editable input (silence or a rewrite deny on `main`, `ask` or the headless
  `deny` now). Each is a row of `self/tests/hook-editable-inputs.sh`.

## Round 2 (the review's two escalated items and the audit's B1)

- `[note]` **The `signature` atom is matched as a substring of the whole `--format=` or
  `--sort=` word, case-folded**, not parsed as `%(signature…)`. It is in both forms
  (`%(signature:grade)`, `--sort=-signature`), and a format holding the bare word for
  another reason (`--format=signature: %(refname)`) costs one prompt. The check runs on
  every read-only git subcommand; only `git branch` takes a ref-filter value among them.
- `[note]` **A git command's words are read from where git runs, and only from there.**
  The review offered the fix or a best-effort line; this is the fix. Each `-C <dir>` is
  joined onto the last, as `read_location_options` joins them, in the walker
  `protected_command_texts` already had for git's global options, not by calling that
  function: it is written for words `git_location_args` has already confined to location
  options, and reads `git --no-pager -C <dir> …` or `-c k=v -C <dir>` wrongly. A redirect's
  target stays read from the payload's cwd, since the shell opens it. A `-C` value written
  as a pattern is not followed: the git table denies every git line with one, before the
  rule. A line outside the grammar that names git is denied whole, so what is left is a
  `git -C` inside a string handed to an interpreter (`bash -c 'git -C <dir> restore
  rulings.md'`), whose pieces are read from the payload's cwd: in the best-effort list.
- `[note]` **Three lines lost the rule's answer by this**, each a path that is an input
  only when read from the payload's cwd, which is not where git reads it: `git -C plans
  restore agentTooling/hooks/policy.py` (and `…/analysis/roots.py`, and `git -C self restore
  hooks/policy.py`). Round 1 asked about them; `main` did not; they are `LOCATED_UNTOUCHED`
  rows. A rulings path and a `.git/config` are matched by their tail wherever they are
  read from, so no such line changed for those.
- `[note]` **B1: the rewrite deny keeps its reason and its count.** The audit allowed
  either reason for the deny; the rewrite's is kept, because it names the fix for the
  shape (use the Edit tool, write a script), and the Edit tool is where a change to one of
  these files is asked about. Past `OPAQUE_REWRITE_ATTEMPTS` the rule answers (`ask`,
  headless `deny`) where the hook asked or fell silent. A named line with no rewrite shape
  now clears the session's rewrite count, as the silence it replaces did on `main`; round
  1 left the count alone, which let a later unreadable line reach the escalation `ask`
  one attempt sooner than on `main`.
- `[note]` **Lines outside the grammar that name an input are a deny for the first two
  attempts again**, as on `main` (the audit's rows 30 to 34, which it did not count as a
  finding either way), and the rule's answer after.
- `[note]` **Rows that changed in `self/tests/hook-editable-inputs.sh`.** The 300-path
  pattern row used `sed -i s/a/b/ <dir>/*` and expected `ask`; `sed -i` is a rewrite shape,
  so the row now uses `rm <dir>/*` (same expectation), and `sed -i` with a protected path
  is a `REWRITE_SHAPES` row expecting the deny. Two rows written in the round-2 tests
  commit were dropped with the fix: `git -C plans restore ../.git/config` is a `..` rewrite
  (a deny, which is right, but not this rule's reason), and the `-C` pattern rows assert
  the git table's deny rather than this rule's answer. The round-1 "asked, never left to
  the mode" rows already took `ask` or `deny`, and pass unchanged.
- The audit's round-1 report lists no non-blocking finding, so nothing was filed in
  `self/BACKLOG.md` from it.

## Found and not fixed (filed in `self/BACKLOG.md`)

- `orchestration-start.sh` trusts the vendored `analysis/roots.py` (the narrowed entry).
- A submodule's own config is read by `git status` and is in no listing.
- Programs the environment names (`GIT_EXTERNAL_DIFF`, `GIT_PAGER`) are not judged by the
  config allowlist.
- A git directory's `hooks/` is not checked before a read-only git is approved.
