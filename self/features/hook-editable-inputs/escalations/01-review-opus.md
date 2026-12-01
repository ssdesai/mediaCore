Verdict: escalated

# Review, round 1: hook-editable-inputs

## What the batch was supposed to do

Close the Bash-subprocess side of three inputs the permission hook decides on, and replace the git-config denylist with an allowlist (`OWNER_BRIEF.md` items 1 to 4):

1. A Bash line that names a feature's `rulings.md` and is not an approved read gets `ask`, or `deny` under a headless runner. It is never left to the permission mode.
2. An edited `analysis/roots.py` cannot approve the orchestrator's record move. A Bash write to the hook's own inputs gets the same treatment as item 1.
3. Every silently approved git command runs only when every key of the effective config is on an allowlist the hook owns.
4. The contract rows exist, the best-effort list says what is left, and the three backlog entries are removed or narrowed.

## Does it do it

Mostly. The design is sound and the tests are thorough. `self/gate.sh` is green on the head, and I did not re-run it.

- **Item 1.** `names_protected_path` covers every spelling the plan asked about. `PROTECTED_WRITES` holds about 35 shapes in both layouts, attended and headless, including relative paths, `./`, a doubled slash, quoted segments, globs, case changes, `-t`, `cp -r` of the parent, `ln`, `install`, `rsync`, `dd of=`, `sed -i`, `git restore`, `git checkout --` and `bash -c`. `cat` of the file is still approved.
- **Item 2.** The record move is now decided in the hook's own process, so the classifier is no longer run. The G9 tests cover seven states of the classifier file: untouched, edited, a stub, a planted `routing.py`, a symlink, missing, and a planted `__pycache__` or sibling module. They also cover four records that are not stranded. `CLASSIFIER_AGREES` holds the hook's answer against `roots.py stranded` record by record. I checked that the consumer's name comes out the same way as `capture_planning.corpus_identity`: both use `features_dir.parents[1]`, the consumer root.
- **Item 3.** `config_allows` runs `git config --list -z` twice, once with `--name-only`, where the command runs. The G10 tests cover nine config sources: the repository, global, include, includeIf, a repository include, `config.worktree`, `GIT_CONFIG_COUNT`, `GIT_CONFIG_GLOBAL` and `GIT_CONFIG_SYSTEM`. They also cover a probe failure, a listing that does not parse, and this container's live config.

One gap remains, and I confirmed it by running it. The batch allows the whole `gpg.*` section on the stated premise that "no approved command signs or verifies" (`hooks/allow-repo-commands.sh` comment above `CONFIG_ALLOWED_SECTIONS`; `hooks/README.md` → "Editable inputs", G10; `NOTES.md` item 3). That premise is false. `git branch` is approved with `--format=` and `--sort=` values (`GIT_BRANCH_ALLOWED_FLAG_PREFIXES`). Git's ref-filter `signature` atom verifies each branch tip, which runs the program that `gpg.program` or `gpg.ssh.program` names. `verifies_a_signature` refuses only `--show-signature` and `%G`, so this read is still approved under a config that names a program.

## Fixed in this pass

Nothing. I tried to fix the escalated item below locally. The fix was one constant and one condition in `verifies_a_signature`, plus test rows. The Edit was refused: `hooks/**` is an ask rule, and this run is headless. I put back the test rows I had added, so the tree is as the build left it.

## Escalated to the next round

1. **`git branch` with the `signature` atom runs a config-named program under an approved read (G10).**
   - **Reproduction, git 2.43.0, in this container.**
     - With `GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=gpg.program GIT_CONFIG_VALUE_0=<script>` in the environment, the head's hook answers `allow` to `git branch '--format=%(signature:grade)'` from the repository root.
     - With `gpg.ssh.program` or `gpg.program` set to a script that touches a file, that same command touches the file. `git branch '--format=%(refname:short) %(signature:grade)' --list main` printed `main N`, and the file was created.
   - **Fix.** In `hooks/allow-repo-commands.sh`, have `verifies_a_signature` also return True for any word that starts with `--format=` or `--sort=` and contains `signature`, in any letter case. `--sort=signature:grade` verifies too. Name the two prefixes once, for example `GIT_REF_FILTER_OPTIONS = ("--format=", "--sort=")`, and have `GIT_BRANCH_ALLOWED_FLAG_PREFIXES` reuse it.
   - **Rows to add.** In `self/tests/hook-editable-inputs.sh`, add these to the signature list near the end, each not approved:
     - `git branch '--format=%(signature:grade)'`
     - `git branch '--format=%(refname) %(signature)'`
     - `git branch --sort=signature:grade`
     - `git branch '--format=%(Signature)'`

     And these, still approved:
     - `git branch '--format=%(refname:short)'`
     - `git branch --sort=-committerdate`
   - **Docs to fix.** Update the comment above `GIT_SIGNATURE_OPTION`, the "Editable inputs" G10 paragraph in `hooks/README.md` ("a read carrying `--show-signature` … or a `%G` format is not approved") and `NOTES.md`'s `gpg.*` line, so they name the atom.
   - **Why it blocks.** `origin/main` approved the same read under the same config, so this does not widen any approval. It is a hole in the guarantee this feature adds: G10's criterion is that no approved command runs a program for an allowed key. The cloud container's own `gpg.ssh.program` is why `gpg.*` had to be allowed in the first place.
2. **A relative path behind `git -C <dir>` is resolved from the wrong directory (G8).** `protected_command_texts` skips the value of git's `-C` by design. `names_protected_path` then resolves every other relative piece against the payload's cwd, not the `-C` location. So `git -C self/features/<slug> restore --source=HEAD~3 rulings.md` (or `checkout <ref> -- rulings.md`) names the file and goes unseen, and it is not in the best-effort list under "The contract" (`hooks/README.md`, the "An editable input the line does not write out" bullet). No permission mode but `bypassPermissions` approves a `git restore`, so the practical exposure is small. Still, the review brief requires every miss to be named rather than silently missed. Either of these fixes it:
   - resolve the pieces of a `git` command against the location that `read_location_options` computes;
   - or add the case to that best-effort bullet.

   Add a `PROTECTED_WRITES` row (fix) or a doc line (best-effort).

The security audit's own blocking finding B1 is reported in `audit-report.md`, not repeated here: naming a protected path turns a rewrite deny into an `ask`. I reached the same reading of `main()` independently. The fix the audit gives is the right one.

## Acceptance

| Item | Evidence | Result |
|---|---|---|
| 1 — A Bash write to a feature's rulings is never left to the permission mode | `self/tests/hook-editable-inputs.sh` `PROTECTED_WRITES` (cp, mv, tee, redirect, attended and headless, both layouts), `PROTECTED_READS` (`cat` still approved); `hooks/allow-repo-commands.sh` `main()` → `names_protected_path` | done |
| 2 — An edited classifier cannot approve a record move | `hook-editable-inputs.sh` G9 `CLASSIFIERS` × `NOT_STRANDED`, `CLASSIFIER_AGREES`; `orchestrator_record_is_stranded`; `orchestration-start.sh` gap filed in `self/BACKLOG.md` ("An edited `analysis/roots.py` still decides…") | done |
| 3 — Approved git commands run against a config the hook allows | `hook-editable-inputs.sh` G10 `SOURCES` × `BAD_KEYS`, `COMMON_KEYS`, `CLOUD_KEYS`, live row; `config_allows`; `hook-cloud-profile.sh` Q11 | done |
| 4 — The contract and the backlog | `hooks/README.md` contract rows G8–G10 and best-effort list; `self/BACKLOG.md` three entries narrowed by name. But the best-effort list omits the `git -C <dir>` relative-path miss, and G10's text claims no approved read verifies a signature (escalated items 1 and 2) | partial |
| Contract: no approval widens | `allow` output is ANDed with new conditions (`read_config_allows`, `move_config_allows`, `verifies_a_signature`). The one theoretical widening, the record move under a classifier edited to say no, is recorded in `NOTES.md` and is reachable on `main` by undoing the edit. The deny-to-`ask` loosening is the audit's B1 | done |
| Contract: assertions hold as black boxes | `hook-editable-inputs.sh` drives the real hook with real payloads in a throwaway root; G8/G9/G10 rows would fail on `origin/main` (silence, classifier run, denylist) | done |
| Contract: item 1 is not a filename match a spelling defeats | `PROTECTED_WRITES`; miss: `git -C <feature dir> restore rulings.md`, unnamed in the best-effort list | partial |
| Contract: item 2 decides without trusting the edited file | G9 `CLASSIFIERS` (edited, stub, planted routing, symlink, missing, `__pycache__`/sibling) | done |
| Contract: item 3 is an allowlist, not a longer denylist | `CONFIG_ALLOWED_*` tables; `zz.unknownKey` rows; but `gpg.*` is allowed on a premise the `signature` atom of an approved `git branch` breaks | not done |
| Contract: nothing the harness needs stops working | G10 live row under this container's config; `hook-cloud-profile.sh`; gate green | done |
| Contract: tests were not weakened | `NOTES.md` "Rows that changed in existing tests"; diffs of `hook-cloud-profile.sh` X1/X1b/X2 keep verdicts, other files only add an env | done |
| Contract: named constants, docs current, gate green, backlog by name | `self/gate-report.txt` all checks passed; docs current except escalated items 1 and 2; two further backlog entries removed (deviation below) | partial |
| Contract: deviations recorded in `NOTES.md` | `NOTES.md` items 1–3, all `[note]` | done |

## Deviations from the brief

- [note] The protected set is wider than the brief's list: all of the hook's `hooks/` directory (bytecode and a planted sibling module included) and a git directory's `hooks/` beside `config` and `config.worktree`. A shell write to `hooks/README.md` and `mkdir self/features/<slug>` are now asked about.
- [note] Two backlog entries beyond the three named were removed, because the code they described was deleted or the tests they asked for were added: "The record-move classifier can run three times…" and "No test pins the record-move classifier's fail-closed paths". The review brief said "only those three".
- [note] The orchestrator's record move is held to the config allowlist with the push's stricter key set, as a third silently approved git command.
- [note] `git log --show-signature` (any prefix) and `%G` formats were approved on `main` and are now a prompt, because `gpg.*` is on the allowlist.
- [note] The record move of a genuinely stranded own record is approved even when `roots.py` is edited or broken to answer no. `main` refused it; `NOTES.md` records this.
- [note] `orchestration-start.sh` still asks the vendored `roots.py`. That is left open and filed in `self/BACKLOG.md`, as the brief allows.
