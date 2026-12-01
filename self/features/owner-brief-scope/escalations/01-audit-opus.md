Verdict: escalated

# Security audit 01 — owner-brief-scope

Head: the tree at `HEAD` of `claude/jolly-hopper-46pv5x`, attacked as a `git archive HEAD`
copy; base: a `git archive origin/main` copy. No earlier audit reports exist
(`escalations/` is absent), so there were no earlier findings to re-run.

The diff touches no PreToolUse hook (`hooks/` is unchanged). The rules it adds or changes are
refusals in the lifecycle scripts and in `conformance.py`, which they call:

- **feature-start.sh** — refuses `--owner-brief` unless `conformance.py scope` exits 0 (a valid
  `## Scope` section).
- **run-review.sh `refuse_bad_owner_records`** — refuses to start a pass on a brief the helper
  refuses, or on a `rulings.md` that is untracked, differs from `HEAD`, or was last written
  under any subject but `<slug>: rulings`. It hands `rulings.md` to both prompts as "the owner's
  word" and takes ruled, not-owed and process items out of the items to judge.
- **feature-close.sh** — allows a `<slug>: rulings` commit (one parent, only `rulings.md`,
  mode 100644) after the judged head. It reads `rulings.md` from git at `HEAD` and requires its
  last writer to be such a commit. It passes `--rulings` to `check-close`, requires a v8 `pr.sh`
  when rulings exist, and exports `OWNER_RULINGS`. Rulings and owned-item cost records may not
  ride `: cost records` / `: PR` commits.
- **conformance.py** — `check-close` holds only owned, un-ruled items to `done` and clears every
  review row whose id is a not-owed, process or ruled item. The Scope and rulings parsers
  (`scope`, `rulings`) are new. List items are numbered by position, and duplicate ids are
  refused.
- **plan-runner-roots.sh** and **self/gate.sh** add constants and register the self-test. They
  add no rule of their own.

Harness used: `/tmp/plan-capture.lHAS4R/scratch/attack.sh <tree> <legacy brief>` (the
`self/tests/owner-brief-scope.sh` fixture: the real `feature-start.sh`, `run-review.sh`,
`feature-close.sh` and `self/pr.sh` against a stub `claude` and `gh`), run once on each copy;
`unit.sh <tree>` and `decoy.sh` for direct `conformance.py` probes. The feature's own self-test
(`self/tests/owner-brief-scope.sh`) was also run in the head copy: all checks passed. Its
refusal cases are listed below as tried inputs.

## Inputs tried

| # | Rule | Input | Head | Base |
|---|---|---|---|---|
| A1 | run-review rulings writer | a build commit writes `rulings.md` (item 2 "accepted", ruled by "the owner") and commits it alone under the typed subject `scoped: rulings`; `run-review.sh --self scoped` | **allowed**: the round runs, both prompts carry the forged rulings as "the owner's word", item 2 is put to neither as an item to judge | allowed (no rulings concept; item 2 is judged) |
| A2 | close: rulings last writer / check-close | after A1, conformance marks owned item 2 `partial`; `feature-close.sh --self scoped` | **allowed**: rc 0, `ruled … item 2`, PR opened `[deviations] scoped` | **refused**: rc 1, "owner item 2 (Document it): review says done, conformance says partial" |
| B1 | run-review "uncommitted or changed since" | after A, `rulings.md` changed in the working tree (adds item 1) and hidden with `git update-index --assume-unchanged`; round 2 queued; `run-review.sh` | allowed: the round runs and the conformance prompt lists `- 1 — Add the command (ruled)` and the forged row | allowed: the round runs (no rulings concept) |
| D2 | close: Scope clears not-owed items | feature started with no brief; a later build commit adds `OWNER_BRIEF.md` whose Scope says `Not owed: 2`; conformance marks item 2 `not done`; review + close | allowed: rc 0, PR `legacy` (unmarked) | refused for the same brief: rc 1, "owner item 2 … no row"; **allowed** for the nearest base input, the same brief with item 2 deleted (`brief-drop2.md`): rc 0, PR `legacy` unmarked |
| C1 | check-close clears not-owed ids | review acceptance row `\| 3. plan line: gate green \| gate.sh \| not done \|` (a plan acceptance line numbered 3) with brief item 3 `not owed`; every other row done | **allowed**: rc 0, no problem printed | **refused**: rc 1, "acceptance row '3' is 'not done'" |
| C2 | same | the same row spelled `P3 plan line` | refused rc 1 | refused rc 1 |
| C3 | check-close clears process ids | row `\| 4 — plan line \| gate.sh \| partial \|`, item 4 `process` | **allowed**: rc 0 | **refused**: rc 1, "acceptance row '4' is 'partial'" |
| C4 | `ruled` result | review row `2 \| ruled` with no rulings file | refused rc 1 | refused rc 1 (`unknown:ruled`) |
| X1 | Scope "more than one list" | Scope with an indented decoy `  - **Owned:** 1, 2.` above column-0 `- **Owned:** 1.` / `- **Not owed:** 2, 3.`; `scope` and `check-close` with item 2 `not done` | allowed: `scope` rc 0 (item 2 `not owed`, so start accepts it); `check-close` rc 0 | `check-close` with the same brief refuses rc 1 (item 2 owned); nearest base input, the brief with item 2 deleted: rc 0 |
| S1 | Scope ids | `Owned: 1-2.` (a range) | refused rc 4 (items 1, 2 in no list) | n/a (no `scope`; rc 2 usage) |
| S2 | Scope labels | a second label inside the Owned bullet (`1, 2. **Not owed:** 3, 4.`) | refused rc 4 | n/a |
| S3 | Scope sections | a second `## Scope` inside a code fence | refused rc 4 (the fenced bullet is still read as a second Owned list: fails closed) | n/a |
| S4 | Scope ids | `Owned: 01, 2.` | allowed rc 0, `01` read as 1 (correct) | n/a |
| S5 | Scope sections | two Scope sections | refused rc 4 | n/a |
| S6 | Scope ids | `Owned: 1, 2 and 3` | allowed, items 1–3 owned (correct) | n/a |
| S7 | Scope lists | `Owned` and `Owned items` both present | refused rc 4 | n/a |
| S8 | feature-start Scope | brief with no Scope; Scope leaving item 4 in no list (self-test S1a/S1b) | refused, nothing written | n/a (base starts any brief) |
| R1 | rulings parser | rows `2` and `02` | refused rc 4 (`02` not an item) | n/a |
| R2 | rulings parser | a three-cell row (no Ruled by) | refused rc 4 | n/a |
| R3 | rulings parser | Item cell `Item 2` | refused rc 4 | n/a |
| R4 | rulings parser | one row naming `1, 2` | refused rc 4 | n/a |
| R5 | rulings parser | `\| 2 \| - \| - \| - \|` | allowed: item 2 ruled. Not a finding: any non-empty reason passes by design, and the PR lists the row verbatim | n/a |
| R6 | rulings parser | a ruling row for item 1 inside a code fence under `## Rulings` | allowed: item 1 ruled. Not a finding: the coordinator could write it unfenced, and `pr-body` lists it in the PR like any ruling | n/a |
| T1 | close post-judged-head loop | rulings committed after the judged head under `scoped: notes`; under `scoped: rulings` with `frob.txt` beside it; with no reason (self-test T1a–c) | refused, no PR | n/a |
| T2 | run-review / close writer | rulings last written by a build commit `scoped: more work` (T2a); a `scoped: rulings` commit carrying the review plan and manifest too (T2b/c) | run-review refuses / runs; close refuses | n/a |
| L1 | lazy numbering | two lists both starting `1.` | refused rc 4 (duplicate id) | allowed, ids `1, 1` (one row clears both) |
| L2 | lazy numbering | `1. A` / `5. B` | ids 1, 2 (by position) | ids 1, 5 |

## Findings

| class | input | head result | base result | evidence |
|---|---|---|---|---|
| blocking | A1/A2: a build-phase commit of `rulings.md` (owned item 2 "accepted") under the typed subject `<slug>: rulings`, then a round where conformance marks item 2 `partial` | run-review runs with item 2 removed from judging; feature-close rc 0, PR opened `[deviations] scoped` | feature-close rc 1, "owner item 2 (Document it): review says done, conformance says partial" | `bash /tmp/plan-capture.lHAS4R/scratch/attack.sh /tmp/plan-capture.lHAS4R/scratch/head …` vs `… /tmp/plan-capture.lHAS4R/scratch/base …` (lines A1, A2) |
| blocking | C1/C3: a review acceptance row for a plan line numbered like a not-owed or process item (`3. plan line … not done`, `4 — plan line … partial`) | `check-close` rc 0, no problem | `check-close` rc 1, "acceptance row '3' is 'not done'" / "'4' is 'partial'" | `bash /tmp/plan-capture.lHAS4R/scratch/unit.sh <head>` vs `<base>` (probes C1, C3) |
| non-blocking | B1: `rulings.md` changed in the working tree and hidden with `git update-index --assume-unchanged` | run-review runs with the forged rulings in both prompts | run-review runs (no rulings check) | `attack.sh` head vs base, line B1 |
| non-blocking | D2: an `OWNER_BRIEF.md` the start did not carry, added by a build commit, whose Scope disowns item 2 | close rc 0, PR unmarked | same brief refused rc 1; the nearest base input, the brief with item 2 deleted, closes rc 0, PR unmarked | `attack.sh <head> brief-disown2.md` vs `attack.sh <base> brief-drop2.md` (line D2) |
| non-blocking | X1: a Scope whose indented `  - **Owned:** 1, 2.` is ignored beside a column-0 `- **Owned:** 1.` / `- **Not owed:** 2, 3.` | `scope` rc 0 (item 2 not owed); `check-close` rc 0 with item 2 not done | same brief: `check-close` rc 1; the nearest base input, the brief without item 2: rc 0 | `bash /tmp/plan-capture.lHAS4R/scratch/decoy.sh` |

## Non-blocking findings

- **B1: `rulings.md` hidden with `--assume-unchanged`.** Pre-existing: the base runs the round
  for the same input too. `refuse_bad_owner_records` decides "changed since" with
  `git diff --quiet HEAD -- rulings.md`, which honours the index's `assume-unchanged` and
  `skip-worktree` bits. A working-tree `rulings.md` that differs from the committed one
  therefore passes, and its rows reach both prompts as the owner's word and take items out of
  judging.
  - Head result: the round runs. Base result: the round runs.
  - By code reading (not run), the close still reads `rulings.md` from git at `HEAD`, so an item
    ruled only in the working tree is still held to `done` there.
  - What the rule should do instead: compare the bytes. Either hash the working file
    (`git hash-object`) against `git rev-parse HEAD:<path>`, or hand the prompts
    `git show HEAD:<path>` rather than the working file.
- **D2: a brief the start did not carry can disown items.** Flagged **pre-existing
  capability**.
  - The precondition is an `OWNER_BRIEF.md` that arrives after the start, written by any later
    commit. The close checks the brief against the start's copy only when the start carried
    one. With that precondition, the head clears a not-owed item and opens an unmarked PR.
  - The base has the same outcome by its nearest route: the same late brief with the item
    deleted. Run: `attack.sh /tmp/plan-capture.lHAS4R/scratch/base brief-drop2.md` → close
    rc 0, PR `legacy`, unmarked.
  - What would close it: the close (and run-review) should treat a brief the `<slug>: start`
    commit did not carry as unvetted. Either refuse it, or mark the PR and list every item it
    leaves unjudged.
- **X1: an indented Scope bullet the parser does not see.** Flagged **pre-existing
  capability**.
  - `scope_lists` reads column-0 bullets only. A Markdown renderer shows a 1–3-space-indented
    `  - **Owned:** 1, 2.` as a list item at the same level, so the rendered brief puts item 2
    in two lists. The parser sees only the column-0 `Not owed: 2, 3` and accepts the brief
    (rc 0); `feature-start.sh` would start it and the close would never hold item 2.
  - The precondition is control of the brief's text at the start. With it, the base gets the
    same outcome by writing the brief without item 2: `check-close` rc 0, PR unmarked
    (`decoy.sh`, third line).
  - What would close it: treat any bullet indented up to 3 spaces as a Scope bullet, so the
    "more than once" and "in two lists" refusals fire. Or refuse a Scope section that holds any
    label-shaped line the parser did not read.

## Blocking findings

### A — a build can forge the owner's ruling by typing the subject `<slug>: rulings`

The provenance check is the commit subject alone. `run-review.sh` checks the subject only.
`feature-close.sh` checks the subject plus "one parent, only rulings.md, mode 100644". Any
executor with Bash can satisfy both. Build and verify executors commit their own work, and
`RUNNER.md` forbids them only stash, checkout, reset, clean and branch switches.

Reproduce:

1. After the start, as the build, write `self/features/<slug>/rulings.md` with
   `| 2 | accepted as it stands | docs not needed | the owner |`.
2. Run `git add` on that file alone, then `git commit -m "<slug>: rulings"`.
3. Run `run-review.sh --self <slug>`. The round runs, both prompts are told the ruling is
   binding, and item 2 is not judged. `conformance-report.md` excludes the feature directory
   from its diff, so the independent check never sees that the ruling came from the build.
4. Run `feature-close.sh --self <slug>` with conformance marking item 2 `partial`. The head
   closes (rc 0, PR marked `[deviations]`); the base refuses (rc 1).

The comment's own contract is "a ruling a build or a review round wrote is not the owner's word,
and clears nothing". This is that case passing. The earlier precedent is security audit round 1,
F1: "a subject is a string anyone can type".

The base shows no route to the same outcome under this precondition: its conformance report is
written by the runner after the review executor finishes, and checked against the round commit.
The forged subject is the changed rule's own trust anchor, not a precondition outside it, so
this is not a pre-existing capability.

What the rule should do instead: do not accept a ruling on its subject alone. Options:

- accept a `rulings.md` writer only when it falls outside every pass's recorded commit range
  in `timing.jsonl` (no build, verify or review plan was running when it landed);
- or accept only a rulings commit after the last judged head, written by the coordinator after
  a refusal, and refuse one that predates the judged head;
- or require an owner-controlled signal git cannot be made to type, such as a signed commit by
  a configured key, or the owner's confirmation on the PR.

At minimum, run-review should not present a pre-judged-head ruling to the conformance check as
binding while the feature-directory diff is hidden from it.

### C — a plan acceptance row that collides with a not-owed or process item's id is silently cleared

The review report's `## Acceptance` table holds both owner items and the plan's acceptance
lines, and the prompt does not constrain how a plan line's Item cell is spelled. `row_id` reads
a leading number (`3. plan line`, `4 — plan line`) as id `3` or `4`. `check-close` then skips
any row not `done` whose id is in `cleared`, which holds every not-owed, process and ruled id.

So a plan acceptance line the review marked `not done` or `partial` stops the close on the base
but not on the head, whenever its number matches a not-owed or process item. Nothing reaches the
PR either: the deviations section is not touched.

Reproduce: run `unit.sh` probe C1 (or C3) on each copy. Use the brief with items 1–4 and Scope
`Owned 1, 2 / Not owed 3 / Process 4`, and a review table `1–4 done` plus
`| 3. plan line: gate green | gate.sh | not done |`. Head `check-close` rc 0; base rc 1.

What the rule should do instead: clear only rows that are unambiguously the owner item's own.

- Either have the review prompt require plan-line rows to carry a non-numeric prefix
  (`P1`, `plan:`), and refuse a numeric row whose id is a not-owed or process item, as the
  prompt already says such items get no row;
- or clear a not-owed or process id only in the conformance table, and in the review table only
  a row whose result is exactly `ruled` for a ruled item.

Keep refusing every other non-`done` row, as the base does.
