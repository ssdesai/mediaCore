Verdict: clean

# Review: pr-sh-v9

## What the batch was supposed to do

Bump `pr.sh` from template-version 8 to 9, carrying the three `self/BACKLOG.md` fixes that waited for that bump:

1. Run `conformance.py` isolated (`python3 -I -B`) for `pr-body` and `deviations` in both `pr.sh` copies, so a `re.py` committed beside the helper can no longer empty the PR body or remove the title mark. The BACKLOG entry stays, narrowed to `analysis/*.py` and `hooks/*.py`.
2. Push the full refspec `refs/heads/<b>:refs/heads/<b>` in both `pr.sh` copies and in `harness_push`, so a branch named `+x` is never read as a force push of `x`.
3. Reword `pr.sh`'s `mark` line and comments so they name the `## Needs your decision` section as what marks the title.

## Whether it does

Yes, it does all three.

- **`-I`:** Both copies define `CONFORMANCE_PYTHON=(python3 -I -B)` and call the helper through it at both sites (`templates/plans/pr.sh:268,270`, `self/pr.sh:262,264`). No other `python3` call is left in either copy. The contract describes the call as written out literally; a named constant is what `CONVENTIONS.md` asks for, and it runs the same command.
- **Refspec:** Both copies push `"$PUSH_HEADS_PREFIX$current_branch:$PUSH_HEADS_PREFIX$current_branch"` with `-u`. The `push` and `fail` lines are unchanged. `harness_push` (`harness/lib.sh:945-955`) uses the same form and keeps its no-remote no-op and its warn-and-return-1 on failure.
- **Wording:** The `mark` line, the `CONFORMANCE_SCRIPT` contract paragraph, the comment above the composing block, and the comments on `DEVIATIONS_NONE_WORD` and `OWNER_BRIEF_FLAG` now name the decisions section. The template's header now says any edit, comments included, is a bump.
- **The bump itself:**
  - Both copies read `# template-version: 9`.
  - Below the `REPO-SPECIFIC` marker the two copies are byte-identical.
  - `TEMPLATE_VERSIONS` re-records `pr.sh 9 <sha>`, and the gate's template-version check passes.
  - `README.md` → "Adopting pr.sh version 9" is short, lists the hand-merge items and says a copy older than 8 adopts 8 first.
  - `templates/README.md`'s version paragraph names 9.
  - Every test that pinned version 8 has moved: `sync-check.sh` 1d/1f/4b/4d/4g–4i and `feature-lifecycle.sh` P2e now pin 9, and `owner-decisions-section.sh` D1 now reads "8 or past it". The README entries for those tests follow.
  - The `forge.sh`, `feature-close.sh` and `LIFECYCLE.md` mentions of "template-version 8" that remain are historical: version 8 is where the composition came in. They are still accurate.
- **Tests:** The new `self/tests/pr-sh-v9.sh` is wired into `self/gate.sh` beside the pr-body-refresh test and listed in `self/tests/README.md`. It covers:
  - the controls (C1: without `-I` the planted module does take over, and a bare push does force-update `x`);
  - I1 and I2 for each copy with the module planted: the body begins `## Acceptance`, a report with no decision leaves the title unmarked, and a `[decide]` deviation marks it;
  - R1 and H1: `+x` is pushed as itself, `x` is not force-updated, and `+x` tracks `origin/+x`;
  - W1 (wording), V1 (text) and B1 (BACKLOG).
  
  Quiet greps use `grep >/dev/null`, and the literals are named constants.
- **BACKLOG:** The bare-push and mark-wording entries are gone. The `-I` entry is narrowed, not removed, with a new assertion for `analysis/` and `hooks/`. The five-templates entry now names four.
- **Gate:** `self/gate-report.txt` reads `all checks passed`, and no check is listed as SKIPPED.

I found no defect that the green checks would hide. No model identifier was added to any committed file.

## Fixed in this pass

None.

## Escalated to the next round

None.

## Acceptance

| Item | Evidence | Result |
|---|---|---|
| 1 — pr.sh runs conformance.py without -I | `templates/plans/pr.sh:121,268,270`; `self/pr.sh:115,262,264`; `self/tests/pr-sh-v9.sh` C1a–b, I1, I2, V1b; `self/BACKLOG.md` -I entry narrowed (B1c) | done |
| 2 — pr.sh pushes a bare branch name | `templates/plans/pr.sh:225`; `self/pr.sh:219`; `harness/lib.sh:945-955`; `self/tests/pr-sh-v9.sh` C1d, R1a–d, H1a–c, V1c; BACKLOG entry removed (B1a) | done |
| 3 — pr.sh's wording names the deviations section as what marks a PR | `templates/plans/pr.sh` mark line, contract paragraph, composing-block comment; `self/tests/pr-sh-v9.sh` I2, W1a–d; BACKLOG entry removed (B1b) | done |
| Plan: both copies identical below REPO-SPECIFIC, both at template-version 9 | `diff` of the two copies below the marker is empty; `pr-sh-v9.sh` V1a; `feature-lifecycle.sh` P2e | done |
| Plan: TEMPLATE_VERSIONS re-recorded, version not backwards | `templates/plans/TEMPLATE_VERSIONS` `pr.sh 9 6985191d…`; gate's template-versions check green | done |
| Plan: every version-8 pin follows | `sync-check.sh` 1d/1f/4b/4d/4g–4i; `feature-lifecycle.sh` P2e; `owner-decisions-section.sh` D1; `self/tests/README.md` | done |
| Plan: README "Adopting pr.sh version 9", older-than-8 adopts 8 first | `README.md` → "Adopting pr.sh version 9" | done |
| Plan: templates/README.md version paragraph names 9; five-templates entry names four | `templates/README.md:153,167-172,268`; `self/BACKLOG.md` "Four templates' headers…" | done |
| Contract: new gate line sits beside related tests and is listed in self/tests/README.md | `self/gate.sh:926,1180-1184`; `self/tests/README.md` `pr-sh-v9.sh` entry | done |

## Deviations from the brief

[note] Both `conformance.py` calls run through a named array constant `CONFORMANCE_PYTHON=(python3 -I -B)` rather than the literal `python3 -I -B` the plan's contract spells out. The command is the same, and the constant follows `CONVENTIONS.md` → "Named constants".
[note] The wording edit also rewords the comments on `DEVIATIONS_NONE_WORD` and `OWNER_BRIEF_FLAG`, and changes `pr.sh`'s bump note to "comments included". Both are within item 3, and the plan names the second.
