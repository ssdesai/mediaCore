# 01 — review: merge-handoff-clause

Review a docs-only change. "No findings" is a legitimate verdict; report only what the
contracts below show broken.

## What the feature was supposed to do

A parent session that cannot merge a consumer's propagation PR hands the merge to the owner
only, as the hand-off block of `ORCHESTRATION.md` Rules ("Every hand-off to the owner…"): the
child's session URL and the words to type there, or GitHub with "Create a merge commit". The
clause "or to a session that holds the repo" is cut from `ORCHESTRATION.md` ("The parent
merges only in its own GitHub scope") and `LIFECYCLE.md` ("Propagate", step 4), leaving one
sentence in each, not two that overlap; `LIFECYCLE.md` points to the `ORCHESTRATION.md` rule
rather than restating the block. Excluded: any change to which PRs may merge without the
owner's word, any other edit to either file, and any script, hook or test change.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff.

## Contracts to hold it to

- `grep -rn 'holds the repo'` finds the phrase nowhere outside `self/features/*` records
  (OWNER_BRIEF, and earlier features' notes and reports, which are history and stay).
- `ORCHESTRATION.md` bullet "The parent merges only in its own GitHub scope" still says the
  parent merges only where the repo is in its session's scope, and that a merge it cannot
  make goes to the owner as the hand-off block, never as a word relayed to the child.
- `LIFECYCLE.md` "Propagate" step 4 names the owner only and points to `ORCHESTRATION.md`
  → "Cloud sessions"; it does not restate the block.
- No other line of either file changed; no script, hook or test changed; the diff adds this
  feature's own records under `self/features/merge-handoff-clause/` only.
- No test pins the removed text (check `self/tests/` and `self/tests/README.md`).

## Verdict
