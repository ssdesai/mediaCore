# 03 — review: start-light-path

Round 3. Round 2 judged this feature clean at its earlier head. Since then the branch has
taken one sync: `origin/main` at 14038dd (the `review-runner-resume` merge, #193) is merged in
by `feature-sync.sh` as `start-light-path: merge origin/main`, and a BACKLOG and NOTES commit
follows it. Judge that merge and that commit, from the spec in
`self/features/start-light-path/OWNER_BRIEF.md` (items 1, 5 and 7), never from the builder's
notes. Then confirm that the whole diff still meets the contracts below. "No findings" is a
legitimate verdict: report only what is wrong, missing or inconsistent with the contracts,
each with its file and line.

## What changed since round 2

- **The merge.** #193 and this branch both touch `self/gate.sh`, `self/tests/README.md`,
  `LIFECYCLE.md` and the root `README.md`. `feature-sync.sh` merged them with no conflict.
  Check that both sides survive in each of those files:
  - #193 added a gate record for `self/tests/security-audit.sh` (`record "security audit
    self-test" …`). It goes through `_record` like every other check, so it prints this
    feature's `  run   <label>` line and ends with `(<N>s)`.
  - #193's `self/tests/README.md` entries and this feature's sit side by side.
  - Each `LIFECYCLE.md` and root `README.md` passage describes both features' behaviour
    correctly.
- **BACKLOG.** With #193's fixes on `origin/main` (`reconcile_review_plans` in
  `run-review.sh` adds every queued review stem to `plans`, and `conformance_vendored_last`
  puts the vendored tree last in the conformance diff), the last two #190 entries are removed
  from `self/BACKLOG.md`:
  - "Review passes the runner launches are not added to the manifest's `plans`";
  - "The conformance check reads a vendored subtree first…".

  Item 5 asks that each #190 entry whose fix is on `origin/main` after the sync be removed.
  Check that no #190 entry is left whose fix is now on main, and that no other entry was
  removed.
- **NOTES.md** item 5's BACKLOG paragraph says which entries went at which sync.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff. To look at the merge alone, run `git show --remerge-diff HEAD~1`, or
use whichever commit `git log --merges -1` names.

## Contracts to hold it to

**`feature-start.sh`**
- The existing refusals apply unchanged to `--backlog`: slug pattern, `--branch` rules,
  detached HEAD without `--branch`, second feature in a container, dirty tree, orchestrator
  session.
- Flags that write a record (`--method`, `--pin`, `--session`, `--owner-brief`,
  `--orchestration`, `--open`, `--base`) are refused with `--backlog`, not silently ignored.
- The ordinary start's outputs are unchanged (manifest fence keys, the `gate` record, `from`,
  the routing-record rules), except that a cloud coordinator whose transcript begins in this
  checkout is in `sessions`.
- `analysis/manifest.py init --session`, or `pin-session` on a resumed start, is the only
  writer of the start's pin. The fence is never edited by hand or by `sed`.

**The `--backlog` close**
- It never calls `feature-capture.sh`, `run-review.sh` or `pr.sh --merge-request`.
- Before `pr.sh` runs it refuses a dirty tree, an existing feature record for the slug, and
  the base branch.
- It compares paths NUL-separated, with renames off and submodules never ignored. So each of
  these is a refusal: a rename, a deletion, a mode change, a gitlink beside the backlog file,
  and a path holding a newline.

**`self/gate.sh`**
- It keeps its contract with `run-batch.sh`: exit codes, the report format, resume at check
  granularity. Only its stdout gains lines.

**Repository rules**
- READMEs of every touched folder still describe it, and the README-index check passes.
- No model identifier in a committed file.
- No edit under `.claude/`.
- No edit in another feature's folder, except the removal of
  `self/features/backlog-cost-capture-gaps/`.
- No change of this feature's to `run-review.sh` or `analysis/orchestration_capture.py`.
  #193's changes reach them through the merge, and are not this feature's.

## Verdict
