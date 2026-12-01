Verdict: clean

# Review: pull-agenttooling-pr205 (round 1)

## What the batch was supposed to do

This feature pulls agentTooling `main` into mediaCore's vendored `agentTooling/`. It brings in split `fe4721842519a6a106fa23050ac164a690e18334`, the merge of PR #205, which covers PRs #176–#205 except #196. It then runs `sync-plans.sh` and hand-merges two repo-owned files that the sync reported as `DRIFT`:

- `plans/gate.sh`, from template version 3 to 4;
- `plans/pr.sh`, from template version 8 to 9.

`src/`, `tests/`, `scripts/` and `fixtures/` were to stay untouched. The spec is the opening paragraph and the "Deliberately excluded" list of the manifest (`plans/features/pull-agenttooling-pr205/README.md`).

## Does it do it

Yes. Each of the brief's contracts was checked against the tree:

1. **What was pulled.**
   - Merge `302c1066` has parents `5eb4c6f7` (the feature start) and `dbafaba9`. `dbafaba9` is the squash `b9b7f2d4..fe472184`.
   - The squash message ends `git-subtree-dir: agentTooling` / `git-subtree-split: fe4721842519a6a106fa23050ac164a690e18334`.
   - Its log has #176 and #178 as direct commits, the merges of #177, #179–#195 and #197–#205, and no #196.
2. **The prefix is upstream's tree.**
   - `git diff fe472184 HEAD:agentTooling` is empty.
   - `git log --no-merges origin/main..HEAD -- agentTooling` is empty, so no commit other than the subtree merge touches the prefix.
3. **Outside the prefix**, the diff touches only these files:
   - the five synced stubs;
   - `.claude/settings.json`, where the one added ask rule is `Edit(**/plans/features/*/rulings.md)`;
   - `plans/gate.sh`, `plans/pr.sh` and `plans/PROJECT_FACTS.md`;
   - the feature folder.

   `src`, `tests`, `scripts` and `fixtures` have an empty diff.
4. **`plans/gate.sh` 3 → 4.**
   - `git diff --no-index` against the template differs only in the three REPO-SPECIFIC blocks and in `FAILURE_MARKERS` plus its comment.
   - The toolchain block and the checks are the v3 copy's, unchanged: install, lint, fixture idempotent, wheel contains fixture, tests.
   - `FAILURE_MARKERS=("FAILED" "ERROR")`, and the header reads `# template-version: 4`.
   - The empty reset block's claim holds. The checks write only into:
     - `mktemp -d` directories they remove themselves;
     - `.venv`;
     - the tracked `fixtures/its-saxy/`;
     - the tests' own `tmp_path` directories;
     - gitignored caches that no check expects to find in any state.
   - The template copy has no parallel scheduler, so the checks' order dependency still holds: fixture before wheel before tests.
5. **`plans/pr.sh` 8 → 9.** `git diff --no-index` against the template is empty.
6. **`sync-plans.sh --check`.** Every line is `in-sync`, ending "plans/ and the hook wiring are in sync with agentTooling/." That includes `gate.sh (template-version 4)` and `pr.sh (template-version 9)`.
7. **Gate.** `plans/gate-report.txt` ends `# VERDICT` / `all checks passed`.
8. **READMEs.** `plans/PROJECT_FACTS.md` → "This repo's `plans/` contents" now records:
   - the gate's `FAILURE_MARKERS`;
   - why the reset block is empty.

   `plans/README.md` is generated, and it was changed only by the sync.

No new code outside `agentTooling/` introduces a magic literal. The hand-merged blocks are the v3 copy's, and the template's new constants are upstream's.

## Fixed in this pass

None.

## Escalated to the next round

None.

## Deviations from the brief

None
