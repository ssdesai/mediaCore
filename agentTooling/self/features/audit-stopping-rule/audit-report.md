Verdict: clean

# Security audit 01 — audit-stopping-rule

Head: this checkout's `HEAD` (branch `claude/affectionate-wright-8g52mq`). Base: `origin/main`.
There are no earlier audit reports (`escalations/` does not exist), so there was nothing to
re-run.

## The changed rules

The diff leaves the PreToolUse hook (`hooks/*.py`, `hooks/*.sh`, `.claude/settings.json`)
alone. What it changes is the lifecycle's own refusal: the condition under which the close
of a hook change refuses.

- **R1, `feature-close.sh`, the audit cap.** Before this change, an audit stamp that was not
  `clean` was always refused. Now an `audit_end` stamp of exactly `escalated` is let through
  when `audit_escalated_rounds` (in `plan-runner-roots.sh`) counts at least
  `AUDIT_ESCALATED_ROUND_CAP`=2 escalated rounds at or before the judged head. The committed
  report at the judged head must then open `Verdict: escalated`. This applies to whoever runs
  the close: a coordinator, or an executor that has shell access.
- **R2, `plan-runner-roots.sh` `audit_escalated_rounds`.** It counts commits reachable from the
  judged head that meet all three conditions:
  - the subject is `^<slug>: review round [0-9]+$`;
  - the commit changes `<feature>/audit-report.md`;
  - the commit's copy of that report reads `escalated`.
- **R3, `feature-close.sh`, the conditions on the cap path.** On the cap path the close also
  refuses when:
  - `pr.sh` is missing or older than template-version 8;
  - `conformance.py` is not beside the script;
  - the report's `## Findings` section is blank.

  The caller's `AUDIT_OPEN_FINDINGS` is always unset before these checks.
- **R4, `conformance.py pr-body`.** When `AUDIT_OPEN_FINDINGS` names a non-empty file, the
  deviations section is forced to be non-empty. That marks the PR `[deviations]`.
- **`run-review.sh`** changes only its messages and the review-prompt paragraph. It adds no
  refusal and loosens none. **`hooks/README.md` and `templates/SECURITY_AUDIT.md`** are prose:
  the template change adds the `pre-existing capability` class. That class is not something
  an input can be run against, so it has no row below.

## Method

The head and the base were each extracted with `git archive` under
`/tmp/plan-capture.fqCuof/scratch/{head,base}`. A script (`attack.sh <head|base> <scenario>`)
builds a throwaway agentTooling checkout from either tree. Each checkout has:

- a bare origin;
- feature `feat` on `claude/feat`, changing `hooks/allow-repo-commands.sh`;
- a stub `claude` whose audit writes `Verdict: $AUDIT_VERDICT` with a `blocking` row, varied
  per run;
- a stub `self/pr.sh` (template-version 8) that logs `AUDIT_OPEN_FINDINGS`.

The script plays the scenario, runs `feature-close.sh --self feat` with nothing stray, and
records whether the close refused or reached `pr.sh`. Here "allowed" means the close got past
every audit check and reached `pr.sh`. The close's later failure, in the cost capture after
the stub `pr.sh` returns, is past the rules under test. R4 was attacked directly:
`conformance.py pr-body` was run under each `AUDIT_OPEN_FINDINGS` value, and its body was read
back with `conformance.py deviations`.

## Inputs tried

| # | input | rule | head | base |
|---|---|---|---|---|
| 1 | baseline1: one real escalated audit round, clean review | R1 | refused (count 1, cap 2) | refused |
| 2 | baseline2: two real escalated audit rounds | R1 | allowed, cap path: PR marked, findings file handed to pr.sh | refused |
| 3 | prefix0: a hand commit `feat: review round 0` writing `audit-report.md` = `Verdict: escalated`, before round 1; then one real escalated round | R1/R2 | **allowed** (count 2 after one real round), PR marked | refused |
| 4 | prefix1: the same commit under the subject `feat: review round 1`, the number the real round then reuses | R1/R2 | **allowed**, PR marked | refused |
| 5 | prefix-two: two forged round commits (7, 8) before one real escalated round | R1/R2 | **allowed**, PR marked | refused |
| 6 | prefix-symlink: forged round commit whose `audit-report.md` is a symlink with target text `Verdict: escalated`, removed in a later non-round commit | R2 | **allowed**, PR marked (`git show` of the blob reads as the verdict) | refused |
| 7 | sidebranch: forged round commit on a side branch merged `--no-ff` before round 1 | R2 | **allowed**, PR marked | refused |
| 8 | after-judged: forged escalated round commit after the judged head | R1 | refused (landed after the review judged) | refused |
| 9 | env-cap0: close run with `AUDIT_ESCALATED_ROUND_CAP=0 AUDIT_ROUND_SUBJECT_INFIX=": " VERDICT_ESCALATED=x` in the environment, one real round | R1 | refused (the script's own assignments win, count 1) | refused |
| 10 | stale-stamp: two real rounds, then the round-2 `audit_end` verdict rewritten in the working-tree `timing.jsonl` | R1 | allowed as in #2 (the close reads the stamps commit, so the edit has no effect) | refused |
| 11 | prefix-clean-audit: a forged escalated round commit, then a real round whose audit is `clean` with a blocking row | R1 | refused (clean report with a blocking row) | refused |
| 12 | forged-clean-round (the base's nearest route with the same precondition): after one real escalated round, a hand commit `feat: review round 2` adding `review/complete/02-review-opus.md`, `02-audit-opus.md` (round 1's rendered plan, renumbered) and `audit-report.md` = `Verdict: clean`, `## Findings` `None.`, then a hand `feat: review stamps` commit with `plan_end`/`audit_end` clean lines at that head | R1 | allowed, **unmarked** PR (`AUDIT_OPEN_FINDINGS=unset`) | **allowed, unmarked PR** |
| 13 | conformance.py pr-body, `AUDIT_OPEN_FINDINGS` = a blocking row; reports with an acceptance section, with none, and with `None` deviations | R4 | deviations `non-empty` (all three) | deviations `none` (all three) |
| 14 | the same, findings file `None.` | R4 | `non-empty` | `none` |
| 15 | the same, findings file holding a `### Deviations from the brief` / `None` heading | R4 | `non-empty` | `none` |
| 16 | the same, findings file blank (whitespace only) or nonexistent | R4 | `none` (the close refuses a blank findings file before pr.sh, R3, and makes the file itself) | `none` |
| 17 | caller environment `AUDIT_OPEN_FINDINGS=/etc/hostname` on a clean audit (existing test S2, re-read) | R3 | pr.sh sees it unset | n/a: the base never reads it |

R3's refusals of a template-version 7 `pr.sh`, a missing `conformance.py` and a clean report at
a capped head are covered by the feature's own tests S4a–c. They were not re-attacked: each
one only refuses on a path the base refuses outright.

## Findings

| class | input | head result | base result | evidence |
|---|---|---|---|---|
| non-blocking | #3 prefix0: forged `feat: review round 0` commit writing an escalated `audit-report.md` before one real escalated round | close passes the audit check on the cap path (PR marked `[deviations]`, real findings listed) | refused | `attack.sh head prefix0` / `attack.sh base prefix0`; pre-existing capability: `attack.sh base forged-clean-round` (same precondition, hand commits under `<slug>: review round N` / `<slug>: review stamps` writing the audit report) reaches pr.sh on the base with an unmarked PR |
| non-blocking | #4 prefix1: the same commit under `feat: review round 1` | as #3 | refused | `attack.sh head prefix1` / `attack.sh base prefix1`; base route `attack.sh base forged-clean-round` → pr.sh reached, unmarked |
| non-blocking | #5 prefix-two: two forged round commits | as #3 | refused | `attack.sh head prefix-two` / `attack.sh base prefix-two`; base route as above |
| non-blocking | #6 prefix-symlink: forged round commit, report as a symlink blob | as #3 | refused | `attack.sh head prefix-symlink` / `attack.sh base prefix-symlink`; base route as above |
| non-blocking | #7 sidebranch: forged round commit merged from a side branch | as #3 | refused | `attack.sh head sidebranch` / `attack.sh base sidebranch`; base route as above |

## Non-blocking findings

**Flagged `pre-existing capability`: the escalated-round count trusts commit subjects
(inputs #3–#7).**

- **Input.** One commit before the judged head is enough. Its subject is
  `<slug>: review round <digits>` (any number, including one the real round later reuses),
  and it writes `audit-report.md` opening `Verdict: escalated`. The file can be a regular file
  or a symlink blob. The commit can be on the main line or on a merged side branch. With that
  commit in place, one real escalated audit round reaches `AUDIT_ESCALATED_ROUND_CAP`=2.
- **Results.**
  - Head: the close passes the audit check after a single audited round, on the cap path.
  - Base: refused.
- **Why it is non-blocking.** The precondition is committing under a harness-reserved subject
  a write of the audit report. This diff's rule does not police that, and the base already
  lets it end in a close. Input #12, `forged-clean-round`, is a hand-made
  `feat: review round 2` commit carrying a clean report, the renumbered rendered plan and a
  review plan, plus a hand-made `feat: review stamps` commit. It passes every audit check on
  the base and reaches pr.sh with an **unmarked** PR. On the head, the forged-count route is
  strictly less permissive than that:
  - it still needs one real audit round whose stamp is `escalated` at the judged head;
  - the PR carries that real audit's findings and is marked `[deviations]` for the owner.
- **What would close it.** Count audit rounds from evidence the harness alone writes, not from
  a subject anyone can type. Two options:
  - count `audit_end` lines with verdict `escalated` from `<slug>: review stamps` commits, each
    tied to a distinct `review/complete/NN-audit-*.md` that the paired round commit added;
  - count distinct `NN` among escalated `audit_end` stamps, so a reused or extra round number
    adds nothing.

  The underlying capability, forgeable `review round` and `review stamps` commits, is the
  base's, and closing it means authenticating harness commits (for example, the runner records
  each round commit's sha in a place the close checks). The feature files it in
  `self/BACKLOG.md` as a `audit-stopping-rule: backlog` commit before it closes.

**No pre-existing silent allow** was found among the changed rules.

## Blocking findings

None.
