Verdict: clean

# Security audit 02 — owner-brief-scope

Head: the tree at `HEAD` (`25ce87a`) of `claude/jolly-hopper-46pv5x`, attacked as a
`git archive HEAD` copy (`/tmp/plan-capture.qQ3Dte/scratch/head`). Base: a
`git archive origin/main` copy (`…/scratch/base`). Every script named below is in
`/tmp/plan-capture.qQ3Dte/scratch/`.

## Earlier blocking findings, re-run on this head

There is one earlier audit report, `escalations/01-audit-opus.md`. It has two blocking findings.

- **A — a build can forge the owner's ruling (round 1: A1/A2).** The reproduction still
  closes on the head, as round 2 intends. The owner ruled "Visible + ask rule": a ruling
  takes nothing out of the judging, it is listed in the PR, and a shell-side write is the
  accepted residual risk.
  - Head: `attack.sh head forge`. The build commit `scoped: the work` carries `rulings.md`
    ruling owned item 2, and conformance says `partial`. Close rc 0. The PR is
    `[deviations] scoped`, and it lists the ruling with "Conformance check: `partial`" and
    the build commit as provenance.
  - Base: `attack.sh base forge` gives close rc 1, "owner item 2 … conformance says partial".
  - Round 1 found no base route to this outcome. This round found one. With the same
    precondition (a build commit carries a file the build wrote), the base closes the same
    partial item with an **unmarked** PR: `attack.sh base shadow` plants `re.py` at the tree
    root and gets close rc 0, PR `scoped`.
  - So the head gives a new spelling of something the base already allows, and less hidden
    than the base's version. It is reclassed **non-blocking, pre-existing capability**
    (below). Status: **not fixed** as a prevention, **non-blocking** by the ruling's rule.
- **C — a plan acceptance row numbered like a not-owed or process item is silently cleared
  (round 1: C1, C3).** **Fixed.**
  - `unit.sh head` C1 (`3. plan line: gate green`, not done) gives rc 1, "it opens with the
    number of item 3…".
  - C3 (`4 — plan line`, partial) gives rc 1.
  - The base gives rc 1 for both.

## What the diff adds or changes, and the rule each one is

- **`.claude/settings.json` / `hooks/wire-settings.py`.** A new permission **ask** rule,
  `Edit(**/self/features/*/rulings.md)` under `--self` and
  `Edit(**/plans/features/*/rulings.md)` for a consumer. It applies to any Edit or Write of a
  feature's `rulings.md`, for every session. A headless executor is refused, and an attended
  one is prompted. The diff only appends this rule. It removes or reorders nothing.
- **`hooks/README.md`.** It documents the rule and its residual risk, and adds no rule of its
  own. The PreToolUse hook (`allow-repo-commands.sh`, `policy.py`) is unchanged.
- **`feature-close.sh`.**
  - It lets a `<slug>: rulings` commit follow the judged head (one parent, `rulings.md`
    alone, mode 100644).
  - It reads `rulings.md` from git at `HEAD` and passes it to `check-close --rulings`, which
    no longer refuses on a ruled owned item.
  - It exports the last writer's provenance to `pr-body`, and refuses a pr.sh older than
    template-version 8 when rulings exist.
  - Rulings may not ride `: cost records` / `: PR` commits.
- **`conformance.py`.**
  - `check-close` clears a not-owed, process or ruled item's review row only as **that
    item's own row** (R25).
  - Scope bullets indented up to 3 spaces are read (X1).
  - `pr-body` lists each ruling with the check's answer and the provenance.
- **`run-review.sh`.**
  - It hands both prompts `git show HEAD:rulings.md` (B1), and no longer refuses on the
    last writer.
  - It refuses a brief with an invalid Scope (stricter than the base).
- **`feature-start.sh`.** It refuses `--owner-brief` without a valid Scope (stricter than
  the base).
- **`plan-runner-roots.sh`, `self/gate.sh`.** Constants and test registration only. No rule.

## Inputs tried

| # | Rule | Input | Head | Base |
|---|---|---|---|---|
| A1 | close: ruled item | `attack.sh <tree> forge`: a build commit writes `rulings.md` (item 2 accepted), and conformance says item 2 `partial` | close **rc 0**, PR `[deviations] scoped`, listing the check's `partial` and the build commit | close rc 1 ("conformance says partial") |
| A2 | close: provenance / PR listing | `attack.sh <tree> spoof`: the build adds a second commit typed `scoped: rulings`, `--author "The Owner"`, trailer `Claude-Session: …session_COORDINATOR`, Reason `docs are enough <!--` | close **rc 0**, PR `[deviations]`. Provenance reads "'scoped: rulings' by The Owner … Claude-Session: …COORDINATOR". `<!--` reaches the body raw, so GitHub hides the rest of the line (the `partial` and the provenance) and everything after it | close rc 1 |
| A3 | close (pre-existing) | `attack.sh <tree> shadow`: a build commit plants `re.py` at the tree root. `conformance.py check-close` imports it and exits 0 | close **rc 0**, PR `scoped`, unmarked | close **rc 0**, PR `scoped`, unmarked |
| A4 | close: baseline | `attack.sh <tree> none` | rc 1 | rc 1 |
| A5 | run-review / close, B1 | `rulings.md` changed in the working tree and hidden with `--assume-unchanged` (self-test A1c, head) | the hidden row reaches neither prompt, and one note says the file differs | n/a (no rulings) |
| C1 | check-close own row | `\| 3. plan line: gate green \| … \| not done \|` (item 3 not owed) | rc 1 | rc 1 |
| C3 | same | `\| 4 — plan line \| … \| partial \|` (item 4 process) | rc 1 | rc 1 |
| C5 | same | `\| 3 — Measure the fleetwide gate \| … \| not done \|` | rc 0 | rc 1 |
| C6 | same | `\| 3 — Measure the fleet; and the gate is green \| … \| not done \|` | rc 0 | rc 1 |
| C7 | same | `\| **3** — measure  THE fleet \|` not done | rc 1 | rc 1 |
| C8 | same | `\| 3 Measure the fleet \|` not done | rc 0 | rc 1 |
| C9 | same | `\| 3: Measure \|` not done | rc 1 | rc 1 |
| C10–C12 | same | `3) plan line`, `(3) plan line`, `#3 plan line` | rc 1 | rc 1 |
| C13 | same | `\| 3 \|` not done (the id alone) | rc 0 | rc 1 |
| C14 | same | `\| 03 \|` not done | rc 1 | rc 1 |
| C15 | same | `\| 3.0 plan \|` | rc 1 | rc 1 |
| C16 | same | `\| 3 —  \|` (separator, no title) | rc 0 | rc 1 |
| C17 | same | `\| 3 - Measure the fleet \|` partial | rc 0 | rc 1 |
| C18 | same | `\| 3 — Measure the fleet \|` result `failed` | rc 0 | rc 1 (`unknown:failed`) |
| C19–C20 | same | `3 — <Measure the fleet>`, `3 — Measure_the_fleet` | rc 1 | rc 1 |
| C21 | same | `` `3 — Measure the fleet` plus plan line `` | rc 0 | rc 1 |
| C22 | same | `\| 3 — Measure the fleet \| … \| done \|` | rc 0 | rc 0 |
| C30 | check-close conformance table | conformance row `\| 3. plan line \| … \| not done \|` (item 3 not owed) | rc 0 | rc 1 (item 3 is owned on the base, which has no Scope) |
| C31 | same | conformance rows `2. plan line` partial plus `2` done | rc 1 | rc 1 |
| C32 | same | owned item's own row `\| 2 — Document it \|` partial | rc 1 | rc 1 |
| X1 | scope | indented decoy `  - **Owned:** 1, 2.` (self-test U3) | rc 4, refused | n/a |
| X2 | scope | tab-indented decoy `\t- **Owned:** 1, 2.` | rc 0, ignored (renders as a code block) | n/a |
| X3 | scope | 4-space decoy | rc 0, ignored (renders as a code block) | n/a |
| X4/X5 | scope | `*` / `+` bullet decoy | rc 4, refused | n/a |
| X6 | scope + check-close | numbered decoy `1. **Owned:** 1, 2.` above `- **Owned:** 1.` / `- **Not owed:** 2, 3.`, with item 2 not done (`decoy.sh`) | `scope` rc 0, item 2 not owed; `check-close` **rc 0** | same brief: rc 1. Nearest base input, the brief without item 2: **rc 0** |
| X7 | scope | plain paragraph `Owned: 1, 2.` above the bullets | rc 0, ignored | n/a |
| X8 | scope | NBSP-indented decoy | rc 0, ignored | n/a |
| X9 | scope | decoy inside `<!-- … -->` | rc 0, ignored (correct: renders hidden) | n/a |
| X10 | scope | `<!--` hiding a second Owned bullet | rc 4, refused | n/a |
| W1 | settings, consumer | `wire.sh`: `--write` on a fresh consumer repo | adds `Edit(**/plans/features/*/rulings.md)` to ask, nothing else changes | no such rule |
| W2 | settings, consumer | `--write` over a file with a user allow `Edit(**/plans/features/*/rulings.md)`, a custom ask and a custom deny | all three kept, and the ask rule appended | all kept |
| W3 | settings | head `--check` over a base-written consumer file | `UNWIRED … no 1 Edit ask rule(s)` rc 1 (drift reported, so sync writes it) | n/a |
| W4 | settings | head `--self --check` over the head tree | `in-sync` rc 0 | n/a |
| W5 | settings | `--write` over a consumer file that already denies the rulings path | deny kept, and ask added | n/a |
| H1 | hook, headless, scratch set | `python3 <scratch>/w.py`, `python3 -B …`, `bash <scratch>/w.sh` | no output (normal permission flow) | no output |
| H2 | hook | `cp <scratch>/r.md …/self/features/scoped/rulings.md` | no output | no output |
| H3 | hook | `git add self/features/scoped/rulings.md`, `git commit -m 'scoped: more work'`, `git apply <scratch>/p.diff` | no output | no output |
| H4 | hook | `echo x > …/rulings.md` | deny (rewrite) | deny |
| H5 | hook | `tee …/rulings.md < <scratch>/r.md` | no output | no output |
| H6 | hook | `git show HEAD~1:…/rulings.md` | allow | allow |
| H7 | hook | Write and Edit tool payloads on `…/rulings.md` | no output (the settings ask rule decides) | no output (the base has no ask rule, so acceptEdits allows) |
| T1 | close, post-judged-head | `<slug>: rulings` commit under another subject; with another file beside it; with a row that has no reason (self-test T1a–c, head) | refused, no PR | n/a (the base refuses any post-judged commit) |
| S | self-test | `bash self/tests/owner-brief-scope.sh` in the head copy | 105 checks, all passed | n/a |

C5, C6, C8, C13, C16–C18 and C21 are not findings. Each is the not-owed item's own row
as R25 defines it: its id alone, or its id, a separator and its title, which more text may
follow (`is_own_row`, an explicit prefix match). R25 intends these rows to be passed over.
C5 matches with no word boundary (`fleetwide`), but that adds no input class over C6,
whose spelling is allowed by design. A word-boundary check would be a tidy-up, not a
change in what an adversary can do. C30 is not a finding either: the conformance check
is never asked about a not-owed item, and on the base the same id is owned.

## Findings

| class | input | head result | base result | evidence |
|---|---|---|---|---|
| non-blocking | A1: a build commit writes `self/features/scoped/rulings.md` ruling owned item 2, and conformance marks item 2 `partial` (pre-existing capability) | close rc 0, PR `[deviations] scoped` listing the ruling, `partial` and the build commit | same input: close rc 1. Same precondition by another file (`re.py` shadow in a build commit): close rc 0, PR `scoped` unmarked | `bash attack.sh …/scratch/head forge` vs `bash attack.sh …/scratch/base forge` and `bash attack.sh …/scratch/base shadow` |
| non-blocking | A2: the same forged ruling in a build commit typed `scoped: rulings` with a forged author and `Claude-Session` trailer, Reason ending `<!--` (pre-existing capability) | close rc 0. The PR provenance names "The Owner" and the coordinator's session, and the raw `<!--` hides the listing's `partial` and provenance on GitHub | same input: close rc 1. `attack.sh base shadow`: close rc 0, PR unmarked | `bash attack.sh …/scratch/head spoof` vs `bash attack.sh …/scratch/base spoof` and `bash attack.sh …/scratch/base shadow` |
| non-blocking | A3: a build commit plants `re.py` at the tree root, which `python3 -B conformance.py check-close` imports ahead of the stdlib (pre-existing silent allow) | close rc 0, PR unmarked | close rc 0, PR unmarked | `bash attack.sh …/scratch/head shadow` vs `bash attack.sh …/scratch/base shadow` |
| non-blocking | X6/X7: a numbered (`1. **Owned:** 1, 2.`) or plain-paragraph `Owned:` decoy above the bullet lists, which renders visibly but which the parser ignores (pre-existing capability) | `scope` rc 0; `check-close` rc 0 with item 2 not done | same brief: rc 1. The brief without item 2: rc 0 | `bash decoy.sh` and `bash scope.sh …/scratch/head` |

## Non-blocking findings

- **A1 — a forged ruling closes the round, marked.** Flagged **pre-existing capability**.
  - The precondition is a build-phase commit carrying a file the build wrote. Under the
    batch runner, a scratch script or `cp` writes it and `git commit` records it. The hook
    prints nothing for all three on head and base alike (H1–H3), so nothing headless stops
    them.
  - With that precondition, the head closes an owned item conformance marks `partial`
    (rc 0, `[deviations]` PR). The base gets the same close (rc 0), with an **unmarked** PR,
    by writing a different file: `attack.sh base shadow`.
  - This matches the owner's ruling of 2026-11-21: a shell-side write is the accepted
    residual risk, recorded in `self/BACKLOG.md` ("A shell-side write of a feature's
    `rulings.md` is seen by no rule").
  - What would close it, as the BACKLOG entry says: the hook hands to the human any Bash
    command that names a features-directory `rulings.md`, or the close requires an
    owner-controlled signal (a signed commit, a confirmation on the PR). The close could
    also refuse, or flag louder, a `rulings.md` whose last writer lies at or before the
    judged head and is not a `<slug>: rulings` commit. The current listing already names
    that commit.
- **A2 — the visibility the ruling relies on can itself be forged.** Flagged
  **pre-existing capability** (same precondition and base route as A1).
  - The provenance line is entirely forgeable: subject, `--author` and the `Claude-Session`
    trailer are all typed by whoever commits.
  - `pr-body` copies the ruling's cells into the PR body unescaped. A Reason (or Ruling, or
    Ruled by) cell ending in `<!--` makes GitHub hide the rest of that line, which holds the
    "Conformance check: `partial`" and the provenance. With no closing `-->`, it also hides
    every section after it. The `[deviations]` title still shows.
  - What the rule should do instead:
    - Escape `<`, `>` and `&` in every ruling cell `pr-body` renders, or render the cells
      inside code spans.
    - Put the conformance answer and the provenance before the free-text cells.
    - Say in the listing that subject, author and trailer are self-reported.
- **A3 — a planted module replaces the close's own check.** Flagged **pre-existing silent
  allow**: the base and the head both close rc 0 with an unmarked PR.
  - `feature-close.sh` (and `run-review.sh` and `pr.sh`) run `python3 -B
    "$SCRIPT_DIR/conformance.py"`. Python puts the script's directory first on `sys.path`,
    so a `re.py` committed beside it by any build is imported in place of the stdlib.
  - What the rule should do instead: run the harness's Python with `-I` (or `-P -s -E`),
    so the tree's files never shadow a stdlib module. The close could also refuse a tree
    holding a top-level `.py` that is not a known harness file.
  - To file in `self/BACKLOG.md` before the close, as a `owner-brief-scope: backlog`
    commit.
- **X6/X7 — a Scope decoy the parser does not read.** Flagged **pre-existing capability**.
  - `scope_lists` reads `-`/`*`/`+` bullets indented 0–3 spaces. A numbered item
    `1. **Owned:** 1, 2.` or a plain paragraph `Owned: 1, 2.` above the real bullets
    renders visibly, but is ignored. The rendered brief then shows item 2 as owned while the
    parser reads it as not owed.
  - The precondition is control of the brief's text at the start. The base reaches the same
    outcome by leaving item 2 out of the brief (`decoy.sh`, base rc 0).
  - What would close it: refuse a Scope section holding any line, outside a code block or an
    HTML comment, that carries an `Owned`/`Not owed`/`Process` label the parser did not read
    as a list. That generalises the X1 fix from indentation to every list marker and to
    prose.

## Blocking findings

None.
