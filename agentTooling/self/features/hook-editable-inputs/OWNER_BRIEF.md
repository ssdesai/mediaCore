# Owner brief — hook-editable-inputs

The owner's request (backlog queue item 4, "hook trusts editable inputs (roots.py, git
config, shell cp into rulings.md)"). After PR #186 (`hook-allowlist-deny`) the owner said
"Merge and move on" (2026-11-25), which is the go-ahead for this item.

The hook decides on inputs an agent can change: the vendored classifier it runs, the git
config every approved git command reads, and a feature's `rulings.md` that the close trusts.
The Edit and Write tools are already asked or denied on each; a Bash subprocess write is
not, and the effective git config is trusted as a denylist. The items below are the three
`self/BACKLOG.md` entries this queue item names, by their assertions.

## 1. A Bash write to a feature's rulings is never left to the permission mode

The `self/BACKLOG.md` entry "A shell-side write of a feature's `rulings.md` is seen by no
rule". A Bash line that names a `rulings.md` under a features directory, in either layout
(`plans/features/<slug>/rulings.md`, `self/features/<slug>/rulings.md`), as anything but the
argument of an approved read gets a decision from the hook that a mode cannot approve, an
explicit ask or a deny, and never the silence that lets `acceptEdits` run a `cp`. Assertion:
a headless executor's `cp x self/features/<slug>/rulings.md` is not approved, and neither is
`mv`, `tee`, or a redirect into that file; `cat self/features/<slug>/rulings.md` is still
approved. The README and `LIFECYCLE.md` rule 6 say what is still best-effort (a path built
at run time, a script that writes the file).

## 2. An edited classifier cannot approve a record move

The `self/BACKLOG.md` entry "An edited `analysis/roots.py` defeats the legacy-record
classifier". Assertion: with the vendored `analysis/roots.py`'s `legacy_record_claim` edited
to answer stranded always, an orchestrator's move of agentTooling's shipped record is not
approved, and an untouched classifier still approves a move of a genuinely stranded own
record. `orchestration-start.sh`'s use of the same classifier is held to the same
assertion or recorded as left open in `self/BACKLOG.md`. A Bash write to the files the hook
runs or imports to decide (the vendored `analysis/roots.py`, `hooks/*.py`,
`hooks/allow-repo-commands.sh`) gets the same treatment as item 1.

## 3. Approved git commands run against a config the hook allows

The `self/BACKLOG.md` entry "A writable git config defeats the hook's approvals generally".
Every silently approved git command (the read-only forms and the cloud's own-branch push)
is approved only when the effective config holds no key outside an allowlist the hook owns,
in place of today's denylist of keys, or runs under a config the hook controls. Assertion: a
repository `.git/config`, a global config and an included file each holding one of a `!`
alias, `core.pager`, `diff.external`, `core.fsmonitor`, `core.hooksPath` or an unknown key
make `git log` and `git status` not approved; the cloud container's own `~/.gitconfig`, and
a config holding only common identity, colour and branch keys, still approve. A Bash write
to `.git/config` or `.git/config.worktree` gets the same treatment as item 1.

## 4. The contract and the backlog

`hooks/README.md` → "The contract" gains a row for each guarantee items 1 to 3 add, held by
a named test, and the best-effort list names what is left. The three backlog entries above
are removed from `self/BACKLOG.md` by name, or narrowed to what is left open.

## Scope

- **Owned:** 1, 2, 3, 4.
- **Not owed:** the rest of the backlog queue (readable gate failures, the orchestration and
  classifier gaps, the quoted pattern character entry), and a run of the harness under the
  owner's Mac shells.
- **Process:** none. Starting the feature, the gate, the review and the close are process and
  carry no item number.
