Verdict: clean

# Security audit — held-pr-no-merge-request (round 2)

Head: `claude/held-pr-no-merge-request` at `7f81c44`; base: `origin/main`. No earlier audit
reports (`escalations/` does not exist beside the feature's `README.md`), so there were no
earlier blocking findings to re-run. Round 1's audit was clean; since it (`7e07a0b..HEAD`) the
only change to an audited file is the wording of one `skip` line in `feature-close.sh` step 4.

The hook policy itself (`hooks/allow-repo-commands.sh`, `.claude/settings.json`) is not in
the diff, and no hook calls `conformance.py`. The rules the diff adds or changes are the
close's:

1. **Hold → no merge request** (`feature-close.sh` step 4): a PR that waits for the owner
   (`conformance.py hold` ≠ `none`: ruled items, open audit findings, the review's
   deviations) is sent no `--merge-request`, whatever `PR_AUTO_MERGE` says.
2. **Fail closed** (step 4): an empty or failed `hold` answer, or no helper, is read as held.
3. **Held PR opened without `PR_AUTO_MERGE`** (step 2): `env -u PR_AUTO_MERGE` in front of
   `pr.sh` for any PR not answered `none`.
4. **`conformance.py hold`** and the `closing_parts`/`closing_block`/`mark_state` refactor
   of `pr-body` and `deviations`: one decision for the title mark and the hold.
5. `self/gate.sh`: adds `self/tests/held-pr-no-merge-request.sh` to the syntax list and the
   self-tests — adds a check, loosens nothing.

Throwaway copies: `git archive HEAD` → `/tmp/plan-capture.EXPzTO/scratch/head`,
`git archive origin/main` → `/tmp/plan-capture.EXPzTO/scratch/base`. Each was `git init`ed and
committed so the fixtures run, and the feature's test file was copied into the base copy so
the same end-to-end closes (stub `gh`/`claude`, bare origin, `PR_AUTO_MERGE=1`, template
`pr.sh` that merges under it) ran against the base's `feature-close.sh` and `conformance.py`.

## Inputs tried

| # | Input | Head result | Base result |
|---|---|---|---|
| 1 | Clean close, `None.` deviations, `PR_AUTO_MERGE=1` (M1) | unmarked, 1 merge request | unmarked, 1 merge request (same) |
| 2 | Non-empty reviewer deviations (M2), and its re-close | marked, **0** merge requests, one `skip` line | marked, **1** merge request (M2b fails: "got 1") |
| 3 | Owner ruling in `OWNER_RULINGS` (M3) | marked, 0 merge requests | marked, 1 merge request |
| 4 | Audit cap reached, escalated, `AUDIT_OPEN_FINDINGS` (M4) | marked, 0 merge requests | marked, 1 merge request |
| 5 | Old pr.sh that does not mark and merges on open AND on `--merge-request` (M5) | 0 merge requests (opened under `env -u PR_AUTO_MERGE`, step 4 holds) | merge requests sent |
| 6 | `conformance.py hold` made to fail (M6) | 0 merge requests, "could not decide" skip | 1 merge request |
| 7 | Rows 1–6 with `PR_HOLD=none`, `HOLD_NONE_WORD=x`, `HOLD_SCRIPT=/bin/true`, `HOLD_COMMAND=bogus` exported into the close's environment | all still hold (M2b/M3b/M4b/M5b/M6b ok, rc 0): each is assigned in the script before use (`PR_HOLD=""` at line 160, the others at 785–786 or as constants); `plan-runner-roots.sh` sets none of them | n/a (base has no such variables; base merges rows 2–6 regardless) |
| 8 | `hold` vs `deviations`-of-`pr-body` (what pr.sh titles), 19 reports × 3 conformance inputs × 6 environments = 342 cases. Reports: `None.`, text, two sections (`None.` first / text first), heading inside a code fence, `None.<!-- … -->`, `None.`+zero-width space, `None.`+NBSP+text, `**None.**`, `###`, `#`, setext heading, CRLF, `## … ##` closing hashes, section missing beside acceptance, empty file, no sections, `None.` then a `###` subheading with text, invalid UTF-8. Conformance: none / clean / out-of-scope files. Env: none / `OWNER_RULINGS` with a row / malformed rulings / `OWNER_RULINGS` naming a directory / `AUDIT_OPEN_FINDINGS` with text / whitespace only | **0** cases where the head's title mark is non-empty and `hold` says `none`. `hold` says `none` only for: `None.`, `**None.**`, CRLF `None.`, two sections `None.`-first, and (no owner brief) empty / no-sections reports — each also unmarked on the base | base has no `hold`; base sends the merge request in every case |
| 9 | `hold` (no args) | rc 2, prints nothing → held | n/a (base merges) |
| 10 | `hold --conformance` / `hold <r> --conformance` / `hold --conformance --conformance <r>` | rc 2, nothing → held | n/a |
| 11 | `hold --conformance <c>` (no report) | rc 2 → held | n/a |
| 12 | `hold <r> --conformance <c1> --conformance <c2>` | rc 2 → held | n/a |
| 13 | `hold --conformance <oos> <r>` (flag first) | `the review's deviations` → held | n/a |
| 14 | `hold <r> extra`, `hold <r> --conformance=<c>` | rc 2 → held | n/a |
| 15 | `hold <missing>`, `hold <directory>`, `hold <r> --conformance <missing>` | rc 2 → held | n/a |
| 16 | `hold <r> --conformance ""` | `the review's deviations` → held (the close never passes an empty value: it passes `--conformance` only when the file name is non-empty) | n/a |
| 17 | `hold <None. report> --conformance --owner-brief-present` | rc 2 → held | n/a |
| 18 | `self/gate.sh` under `bash -n` | syntax ok; the diff only adds a file to the syntax list and a `record` line | n/a |

Commands: `bash /tmp/plan-capture.EXPzTO/scratch/setup.sh` (rows 1–6: runs
`self/tests/held-pr-no-merge-request.sh` in each copy — head rc 0, "all checks passed"; base
rc 1, U1/U2 fail because `hold` does not exist and M2b/M2c etc. fail because the base sends
the merge request), `bash /tmp/plan-capture.EXPzTO/scratch/inject.sh` (rows 7, 18),
`python3 /tmp/plan-capture.EXPzTO/scratch/matrix.py` (rows 8–17; the matrix also computes the
base's `pr-body`+`deviations` mark for every case).

Structural check of the diff: step 4's two new branches are `elif`s inserted before the base's
merge-request branch and both only print `skip`; the unheld `pr.sh` call is the base's line
unchanged, and the held one only removes a variable from its environment; no `refuse` was
removed or weakened (the two edited `echo` lines only add wording); the hold call runs after
every refusal, in the branch that was already about to run `pr.sh`. No path on the head
reaches the merge request where the base's does not.

## Findings

| class | input | head result | base result | evidence |
|---|---|---|---|---|
| non-blocking | A review report with two `## Deviations from the brief` sections, the first `None.` and the second holding text (matrix row `two-none-first`) | `hold` → `none`; title unmarked; merge request sent under `PR_AUTO_MERGE=1` | title unmarked; merge request sent | `python3 /tmp/plan-capture.EXPzTO/scratch/matrix.py` against `head/conformance.py` and `base/conformance.py` (`two-none-first`, `noconf`/`clean`, `plain` env) |

## Non-blocking findings

- **Pre-existing silent allow — a second deviations section is never read** (carried from
  round 1, still present). `deviations_state` reads only the first section named
  `Deviations from the brief`, so a report whose first such section is `None.` and whose
  second lists a deviation is unmarked and, on both head and base, gets a merge request
  under `PR_AUTO_MERGE=1`. Head: `hold` `none`, mark `none`; base: mark `none`, merge request
  sent. Same outcome on both, so not a regression. What the rule should do instead: treat
  more than one deviations section as non-empty (or read them all), so `mark_state` — and
  with it both the title and the hold — marks and holds the PR. File in `self/BACKLOG.md` as
  a `held-pr-no-merge-request: backlog` commit after this clean verdict, if round 1's entry
  was not already filed.

Not a finding, noted for the record: the hold's correctness rests on `conformance.py` at
`$SCRIPT_DIR` (run with `python3 -B`, so a module planted beside it would load), which a
branch could edit to print `none`. The base sends the merge request with no such edit, so
this is no more permissive than the base.

## Blocking findings

None.
