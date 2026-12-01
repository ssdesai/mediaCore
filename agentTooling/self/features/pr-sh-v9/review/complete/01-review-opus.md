# 01 — review: pr-sh-v9

Review the diff below against the owner's request (`self/features/pr-sh-v9/OWNER_BRIEF.md`)
and the contracts listed here. Judge what the diff does, not what its commit messages or
the builder's notes say it does. "No findings" is a legitimate verdict: write it when the
diff holds every contract below, and do not invent work to fill the report.

## What the feature was supposed to do

The `pr.sh` template-version bump, 8 → 9, carrying three fixes that waited for it. `pr.sh`
is seeded once into each consuming repo and owned there, so the bump is a hand-merge in
every consumer; no behaviour of `pr.sh` may change beyond items 1 and 2.

1. **`-I` for pr.sh's conformance calls.** `templates/plans/pr.sh` and `self/pr.sh` run
   `conformance.py` for `pr-body` and `deviations` as `python3 -I -B`, as
   `feature-close.sh` and `run-review.sh` already do, so a module planted beside
   `conformance.py` (a `re.py` that exits 0) can no longer empty the PR body or unmark the
   title. The `self/BACKLOG.md` entry "A module planted in the tree still replaces the
   stdlib where the harness runs Python without `-I`" stays, with its "Left:" narrowed to
   `analysis/*.py` and `hooks/*.py`.
2. **Full refspec for every bare `-u` push.** Both `pr.sh` copies push
   `refs/heads/<b>:refs/heads/<b>` with `-u`, the form `push_feature_branch`
   (`plan-runner-roots.sh`) uses, and so does `harness_push` in `harness/lib.sh`. Upstream
   tracking is still set. A branch whose name a bare push would read as a force refspec
   (`+x`) is pushed as a plain update of itself and never force-updates another branch.
   The `self/BACKLOG.md` entry "The other `-u origin <branch>` pushes still take a bare
   branch name" is removed.
3. **Wording.** `pr.sh`'s `mark` line, its `CONFORMANCE_SCRIPT` contract paragraph and the
   comment above the composing block say the `## Needs your decision` section is what marks
   the title, not the deviations section. The `self/BACKLOG.md` entry "`pr.sh`'s `mark` line
   and header still describe the deviations section as what marks a PR" is removed. In the
   same edit, `pr.sh`'s header stops saying to bump "when the body changes" (comments count),
   and the "Five templates' headers still say to bump…" entry is narrowed to the other four.

**The bump:** `# template-version: 9` in `templates/plans/pr.sh` and `self/pr.sh`;
`templates/plans/TEMPLATE_VERSIONS` re-recorded for it; `README.md` gains "Adopting pr.sh
version 9" in the shape of the version-8 section, saying a consumer older than 8 adopts 8
first; `templates/README.md`'s version paragraph names 9; `self/tests/README.md` and every
test pinning the version follow.

**Excluded (not owed):** `-I` or its alternatives for `analysis/*.py` and `hooks/*.py`; any
other change to `pr.sh`'s behaviour; any change to `feature-close.sh`'s hold.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff.

## Contracts to hold it to

- `templates/plans/pr.sh` and `self/pr.sh` carry identical logic below the REPO-SPECIFIC
  line apart from `self/pr.sh`'s `AUTO_MERGE=0` (`self/tests/feature-lifecycle.sh` P1), and
  both read `# template-version: 9`.
- Both `conformance.py` calls in each copy are `python3 -I -B "$CONFORMANCE_SCRIPT" …`; no
  other `python3` call in `pr.sh` runs without `-I`.
- The push in each copy is `git push -q -u origin refs/heads/<b>:refs/heads/<b>`; the
  `  push    <branch> -> origin` and `  fail  could not push <branch>` lines are unchanged.
  `harness_push` in `harness/lib.sh` uses the same refspec and keeps its no-remote and
  failure behaviour.
- `templates/plans/TEMPLATE_VERSIONS` row `pr.sh 9 <sha>` matches the file
  (`self/tests/template-versions.sh`), and the version did not go backwards.
- Tests: with a `re.py` that exits 0 planted beside `conformance.py`, the PR body each copy
  sends begins `## Acceptance` and the title mark is the real helper's decision (a clean
  report unmarked, a `[decide]` deviation marked); a branch named `+x` is pushed as itself,
  a diverged `x` on origin is not force-updated, and `@{upstream}` is `origin/+x` (and the
  same for `harness_push`); `templates/plans/pr.sh` names the "Needs your decision" section
  where it says what marks the title. New gate lines sit beside the related tests, not at
  the end of a list, and the test is listed in `self/tests/README.md`.
- Every test that pinned version 8 (`sync-check.sh` 1d, `feature-lifecycle.sh` P2e,
  `owner-decisions-section.sh` D1, any other) now pins 9, or reads the version rather than
  asserting `pr.sh` was not edited.
- `self/BACKLOG.md`: the two entries above are gone, the `-I` entry is narrowed (not
  removed), and the five-templates entry names four.
- `README.md` → "Adopting pr.sh version 9" exists, is short, lists the hand-merge for a
  customised copy (the two `-I` flags, the push refspec, the reworded comments and mark
  line, the version line) and says a copy older than 8 adopts 8 first.
- In tests, a quiet grep at the end of a pipe is `| grep >/dev/null -<flags>`, never
  `| grep -q`. Named constants for every literal that carries meaning (CONVENTIONS.md).
- No model identifier in any committed file.

## Verdict
