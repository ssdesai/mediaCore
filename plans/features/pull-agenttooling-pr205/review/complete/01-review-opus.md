# 01 — review: pull-agenttooling-pr205

A hand build: the coordinator built this feature itself, so there is no build plan and no
builder's brief. Review the diff against the spec below — never against the builder's
account of it — and say "no findings" when there are none: that is a legitimate verdict
(AGENT_PLANS.md → "Review plans").

## What the feature was supposed to do

The spec is the manifest, `plans/features/pull-agenttooling-pr205/README.md`: its opening paragraph (what
the feature delivers and why) and its "Deliberately excluded" list. Read it before the
diff. If that paragraph is still the template's `<One paragraph: …>` placeholder there is
no spec to review against: say so and return `Verdict: escalated`.
`plans/features/pull-agenttooling-pr205/NOTES.md` is the builder's record — its rulings and what it left
undone. Read it after the diff, to check its claims, not to learn what was intended.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff.

## Contracts to hold it to

- Every behaviour the spec names is implemented, and nothing the spec excludes is.
- New or changed behaviour has a test that would fail without it, and the gate
  (`plans/gate.sh`) is green on this tree: its report says so, and the review does
  not re-run it.
- Every folder the diff touches has a README that still describes it (CONVENTIONS.md →
  "Keeping READMEs up to date"); a generated README is changed only through the file its
  header names.
- No magic literal in new code that CONVENTIONS.md → "Named constants" would name.
- NOTES.md's claims hold: what it says was done is in the diff, and what it says was left
  is not silently half-done.

### This pull's own contracts

This is a propagation pull (`agentTooling/LIFECYCLE.md` → "Propagate"). There is no
NOTES.md; the manifest's paragraph is the builder's whole account. Hold the diff to these:

1. **What was pulled.**
   - It brings agentTooling `main` at split `fe4721842519a6a106fa23050ac164a690e18334`,
     which is the merge of PR #205 (`pr-sh-v9`).
   - The previous split was `b9b7f2d4` (PR #175). The range is agentTooling PRs #176–#205:
     #176 and #178 are direct commits, and the rest are merges except #196, which is
     still open.
   - The pull is the merge commit `302c1066`. Its second parent is the squash `dbafaba9`,
     whose message carries `git-subtree-dir: agentTooling` and
     `git-subtree-split: fe4721842519a6a106fa23050ac164a690e18334`.
   - `update.sh`'s chain line read `intact`, and the pull did not conflict.
2. **The prefix diff is exactly the upstream range and nothing else.**
   - `git diff fe472184 HEAD:agentTooling` must be empty: the vendored tree is upstream's,
     byte for byte, with no local edit under `agentTooling/`. Upstream is reachable here as
     `fe472184`; if it is not, `git fetch https://github.com/ssdesai/agentTooling.git main`.
   - No commit on the branch other than the subtree merge touches `agentTooling/`.
3. **Outside the prefix**, the diff may touch only these, and nothing under `src/`,
   `tests/`, `scripts/` or `fixtures/`:
   - the sync's output: `plans/README.md`, `plans/features/README.md`,
     `plans/features/TEMPLATE.md`, `plans/ORCHESTRATOR_BRIEF.md`,
     `plans/ORCHESTRATOR_SESSION_BRIEF.md`, and the one added ask rule
     `Edit(**/plans/features/*/rulings.md)` in `.claude/settings.json`;
   - the two hand-merges and `plans/PROJECT_FACTS.md`;
   - this feature's own folder.

   The generated stubs must equal what `sync-plans.sh` writes from
   `agentTooling/templates/`.
4. **Hand-merge `plans/gate.sh` 3 → 4**, per `agentTooling/README.md` → "Adopting gate.sh
   version 4".
   - `git diff --no-index plans/gate.sh agentTooling/templates/plans/gate.sh` should differ
     only inside the three REPO-SPECIFIC blocks and in `FAILURE_MARKERS` plus its comment.
   - The toolchain and checks blocks must be the version-3 copy's, unchanged: install,
     lint, fixture idempotent, wheel contains fixture, tests.
   - `FAILURE_MARKERS=("FAILED" "ERROR")`, which is what pytest prints on a failure.
   - The reset block is deliberately empty, and its comment says why. Check that claim:
     the checks leave nothing outside `mktemp -d` directories they remove themselves,
     `.venv`, and the tracked `fixtures/its-saxy/`.
   - `# template-version: 4`.
5. **Hand-merge `plans/pr.sh` 8 → 9**, per "Adopting pr.sh version 9". The v8 copy had no
   customisation, so it should now be byte-identical to `agentTooling/templates/plans/pr.sh`:
   `git diff --no-index` empty.
6. **`agentTooling/sync-plans.sh --check` is clean.** Every line is `in-sync`, ending
   "plans/ and the hook wiring are in sync with agentTooling/." The coordinator ran it after
   the hand-merges.
7. **The gate is green on this tree.** Read `plans/gate-report.txt`: its verdict must be
   "all checks passed".
8. **READMEs.** `plans/PROJECT_FACTS.md` → "This repo's `plans/` contents" describes
   `gate.sh`'s REPO-SPECIFIC parts, including the new markers and the reset block, because
   `plans/README.md` is generated and may not be edited.

Out of scope for findings: anything inside `agentTooling/`. It is upstream's tree, and a
defect there is filed for agentTooling's backlog, not fixed here. The security audit
covers the `hooks/` change.

## Verdict
