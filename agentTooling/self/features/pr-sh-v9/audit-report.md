Verdict: clean

# Security audit 01 (opus): pr-sh-v9

**Round:** discovery. `git log --format=%H -- self/features/pr-sh-v9/audit-report.md` printed
nothing.

**In scope:** `self/gate.sh`, the only hook-policy-adjacent file in the diff
(`git diff origin/main...HEAD -- self/gate.sh`). The diff adds two things and changes
nothing that already exists:

1. **Rule A.** `self/tests/pr-sh-v9.sh` is added to `shell_scripts`. That gives the gate a
   new blocking check, `bash -n self/tests/pr-sh-v9.sh`, and puts the file in the
   informational shellcheck pass. It denies (fails the gate) for whoever runs the gate when
   the file is missing or does not parse.
2. **Rule B.** `record "pr.sh v9 self-test" bash self/tests/pr-sh-v9.sh` is a new blocking
   check. It fails the gate when the self-test exits non-zero. That happens when either
   `pr.sh` copy or `harness_push` regresses the `-I` isolation or the written-out refspec,
   or when the wording or BACKLOG assertions fail.

Neither rule removes, weakens or reorders an existing check. The gate-state reuse key is
`label` plus `cmd`, and both are new and unique. The label sanitizes to
`pr_sh_v9_self-test` and no other label shares it. Reuse also needs line 2 to match the
command, so a new label cannot pick up another check's pass.

**Method:** I built two throwaway copies under the scratch directory: `head` from
`git archive HEAD` and `base` from `git archive origin/main`, each `git init`-ed. I ran the
full `self/gate.sh` in each. I then ran the two commands the new lines record on tampered
copies of each side (`scratch/tamper.sh`). Finally I ran the new test and base's existing
fixture tests with `GIT_DIR` exported to the outer repo, which had a separate bare origin
(`scratch/gitdir-base.sh`, `scratch/gitdir-origin.sh`).

## Inputs tried

| # | Input (writer) | Head result | Base result |
|---|---|---|---|
| 1 | Pristine tree, full `bash self/gate.sh` | `ok bash -n self/tests/pr-sh-v9.sh`, `ok pr.sh v9 self-test`. Other FAILs: `template versions` and `template version bump`, because the copy has no `main` or `origin/main` ("base branch available") | No such checks. Other FAIL: `hook orchestrator role self-test` (environmental) |
| 2 | `self/tests/pr-sh-v9.sh` deleted (implementer) | Denied: `bash -n` rc 127, test rc 127, both blocking | No check names the file. Passes: the base never had it |
| 3 | Test replaced by `if then` (implementer) | Denied: `bash -n` rc 2, test rc 2 | Not run by the base gate |
| 4 | Test replaced by `exit 0` (implementer) | Allowed: rc 0 / rc 0 | Allowed: not run by the base gate (no check). Same outcome |
| 5 | `harness/lib.sh` reverted to base, so the bare `-u origin <branch>` push returns (implementer) | Denied: test rc 1, "3 check(s) FAILED" (H1) | Allowed: no check |
| 6 | Both `pr.sh` copies reverted to base, so un-isolated conformance.py and the bare push return (implementer) | Denied: test rc 1, "25 check(s) FAILED" | Allowed: no check |
| 7 | Gate and test run with `GIT_DIR` exported to the outer repo (anyone with a shell, or a git hook environment) | The test's fixture git calls act on the outer repo. It created `+x` on the outer origin, moved `main` (fast-forward), switched the outer `HEAD` to `refs/heads/+x`. Test rc 1. No non-fast-forward update of origin's `x` was observed | Same class of outcome from existing base tests. `cloud-checkpoint-push.sh` moved origin `main` and switched `HEAD` to `claude/someone-else`. `review-base.sh` moved origin `main`. `feature-lifecycle.sh` moved origin `main`, created `other` and switched `HEAD` to `claude/lifecycle-cloud-own`. `pr-body-refresh.sh` wrote refs into the outer repo |
| 8 | Label collision: a sanitized label equal to `pr_sh_v9_self-test` | None exists (`grep` of `record` labels). Reuse also needs a `cmd` match (`gate_state_reusable`, line 2) | n/a |

The wrapper, quoting, glob and variable families do not apply. Neither rule parses a
command line or a tool payload: both run a fixed literal command named in `gate.sh`. The
only trusted file is the test itself, covered by rows 2–4.

## Findings

| class | input | head result | base result | evidence |
|---|---|---|---|---|
| non-blocking | `self/gate.sh` run with `GIT_DIR` exported (pre-existing capability) | New test `self/tests/pr-sh-v9.sh` writes refs into the outer repo, pushes `+x` and `main` to the outer origin, and switches the outer `HEAD` | Base tests already do the same under the same precondition: `cloud-checkpoint-push.sh`, `review-base.sh` and `feature-lifecycle.sh` move origin `main` and switch `HEAD`, and `feature-lifecycle.sh` creates origin `other` | `bash scratch/gitdir-origin.sh`: head copy `GIT_DIR=<copy>/.git bash self/tests/pr-sh-v9.sh`, base copy `GIT_DIR=<copy>/.git bash self/tests/{pr-body-refresh,cloud-checkpoint-push,review-base,feature-lifecycle}.sh`, origin refs compared before and after with `merge-base --is-ancestor` |

## Non-blocking findings

- **Pre-existing capability: fixture tests act on the outer repo under an exported
  `GIT_DIR`.**
  - **Input:** run `self/gate.sh`, or any `self/tests/*.sh`, with `GIT_DIR` (or
    `GIT_WORK_TREE` / `GIT_INDEX_FILE`) exported, as happens when the gate runs from a git
    hook.
  - **Writer:** anyone with a shell in the checkout, or a git hook's environment. The
    policed session does not write it.
  - **Head:** `pr-sh-v9.sh`'s `git -C "$d/repo" …` calls resolve to the outer repo. The
    test creates `+x` and `x` refs there and pushes `main` and `+x` to the outer origin. Its
    control C1d deliberately runs a bare `git push -u origin +x`, a force push of `x`. In
    this run that push did not force-update origin's `x`, but nothing stops it under a
    different outer state. It also switches the outer `HEAD`.
  - **Base:** `cloud-checkpoint-push.sh`, `review-base.sh` and `feature-lifecycle.sh`
    already push to the outer origin and switch the outer `HEAD` under the same
    precondition. That is why this is not a regression.
  - **What would close it:** `self/gate.sh` should `unset GIT_DIR GIT_WORK_TREE
    GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY` (or `env -u` them for every
    `record`) at the top. Each fixture-building test in `self/tests/` should do the same
    before its first `git`. File in `self/BACKLOG.md`.

## Blocking findings

None.
