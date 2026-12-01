# 01 — review: hook-editable-inputs

Review of `hook-editable-inputs`, written before the build from `../../OWNER_BRIEF.md` and the
three `self/BACKLOG.md` entries it names (as they stand on `origin/main`). "No findings" is a
legitimate verdict.

## What the feature was supposed to do

The hook decides on inputs an agent can change. The Edit and Write tools are already asked or
denied on each; this feature closes the Bash-subprocess side and replaces the git-config
denylist. Four owned items (`OWNER_BRIEF.md`):

1. **A Bash write to a feature's rulings is never left to the permission mode.** A Bash line
   naming `plans/features/<slug>/rulings.md` or `self/features/<slug>/rulings.md` as anything
   but the argument of an approved read gets an explicit ask or a deny from the hook, never
   silence (silence lets `acceptEdits` run a `cp`). `cp`, `mv`, `tee` and a redirect into the
   file are not approved; `cat` of it still is. `hooks/README.md` and `LIFECYCLE.md` rule 6
   say what stays best-effort.
2. **An edited classifier cannot approve a record move.** With the vendored
   `analysis/roots.py`'s `legacy_record_claim` edited to answer stranded always, an
   orchestrator's move of agentTooling's shipped record is not approved; an untouched
   classifier still approves the move of a genuinely stranded own record.
   `orchestration-start.sh` is held to the same, or the gap is filed in `self/BACKLOG.md`. A
   Bash write to the files the hook runs or imports to decide gets item 1's treatment.
3. **Approved git commands run against a config the hook allows.** Every silently approved
   git command (read-only forms and the cloud's own-branch push) is approved only when the
   effective config holds no key outside a hook-owned allowlist, or runs under a config the
   hook controls. A repo `.git/config`, a global config and an included file each holding a
   `!` alias, `core.pager`, `diff.external`, `core.fsmonitor`, `core.hooksPath` or an unknown
   key make `git log` and `git status` not approved; the cloud container's own
   `~/.gitconfig`, and a config of common identity, colour and branch keys, still approve. A
   Bash write to `.git/config` or `.git/config.worktree` gets item 1's treatment.
4. **The contract and the backlog.** "The contract" in `hooks/README.md` gains a row per new
   guarantee, each held by a named test; the best-effort list names what is left. The three
   backlog entries are removed by name or narrowed to what is left open.

Excluded: the rest of the backlog queue (readable gate failures, the orchestration and
classifier gaps such as last-fence counting and `repo` normalisation, the quoted pattern
character entry), a run under the owner's Mac shells, and `hooks/policy.py`'s git table.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when there
is no `origin`: one older than this feature's branch point puts already-merged commits in
the diff.

## Contracts to hold it to

- **No approval widens.** For any line of your own, the head may approve it only if
  `git show origin/main:hooks/allow-repo-commands.sh` approves it too under the same files
  and config. A line the head approves and main did not is blocking.
- **The assertions hold as black boxes.** Each item's assertion is a test row that feeds the
  real hook the real payload, in a throwaway root, and would fail on `origin/main`. Check
  that each is present and fails against the base hook (run it there, or read why it must).
- **Item 1 is not a filename match that a spelling defeats inside the grammar.** Try a
  relative path, `./`, a doubled slash, a quoted segment, a glob (`rul*.md`), `-t` targets,
  `cp -r` of the parent directory, `ln`, `install`, `rsync`, `dd of=`, `sed -i`, `git
  apply`, `git checkout -- <file>`, `git restore`, and `cd` into the directory then a bare
  `rulings.md`. What the build does not catch must be named in the best-effort list, not
  silently missed.
- **Item 2 decides without trusting the edited file.** Look at how the record move is
  decided now: an in-process decision, a content check, or a refusal when the file changed;
  the edited classifier, a symlinked or missing one, a stub that prints the go-ahead token
  and a `__pycache__` or sibling-module plant are all not approved.
- **Item 3 is an allowlist, not a longer denylist.** An unknown key, a key in an
  `include.path` or `includeIf` file, `GIT_CONFIG_COUNT`/`GIT_CONFIG_KEY_n` in the
  environment, `GIT_CONFIG_GLOBAL`, `GIT_CONFIG_SYSTEM` and a `config.worktree` each stop the
  approval. A probe failure or timeout approves nothing. The existing own-push probes keep
  every refusal they had.
- **Nothing the harness needs stops working.** The gate's own git reads, the orchestrator
  allowlist, the cloud own-branch push and the cloud container's actual global config
  (`git config --list --show-origin` in this container) still approve; say what a typical
  developer's `~/.gitconfig` would now prompt on, if anything, and whether `NOTES.md`
  records it.
- **Tests were not weakened.** No existing row deleted or moved toward an approval; every
  row that changed verdict is listed in `NOTES.md` with why.
- Named constants for every new literal; `hooks/README.md` (the contract table and the
  best-effort list), `self/tests/README.md`, `LIFECYCLE.md` rule 6, the feature's
  `README.md`, `NOTES.md` and `CHECKPOINT.md` are current; `hook-readme-contract.sh` passes;
  `./self/gate.sh` is green on the head; the three backlog entries are removed or narrowed by
  name, and only those.
- Deviations from the owner brief are recorded in `NOTES.md`, tagged `[decide]` or `[note]`.

## Verdict
