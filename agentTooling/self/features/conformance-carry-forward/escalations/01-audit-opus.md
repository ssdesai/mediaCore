Verdict: escalated

# Security audit 01 — conformance-carry-forward

Head `7fe9a995`, base `origin/main` `38be772e`. The head copy and the base copy were each
extracted with `git archive` into the pass's scratch directory, and every input below ran
against both. This checkout was not touched.

## Rules the diff adds or changes

1. **R-carry** (`conformance.py check-close --tracked/--round/--carried-out`, wired by
   `feature-close.sh`). When the review says an owned item is done, an earlier round's
   conformance check said done, and nothing the evidence is about has changed since, the
   current conformance downgrade is carried as done. The close then goes on where the base
   refuses it. For the close (the coordinator).
2. **R-carry-inputs** (`feature-close.sh`). Earlier rounds are found by their
   `<slug>: review round K` subject on the judged head's first-parent line. The change list
   runs from that commit's parent to the judged head, with the feature directory left out.
3. **R-budget** (`run-review.sh check_round_budget` with `plan-runner-roots.sh
   round_rework_uncovered`). A round past a brief-declared cap is refused unless it falls
   within the extra-round budget and everything since the previous round is docs-only or a
   clean merge of the base, or `ROUND_OWNER_APPROVAL` is set. For whoever runs a review
   pass. The base has no such refusal: `grep -c "check_round_budget\|ROUND_OWNER_APPROVAL"
   base/run-review.sh` returns `0`.
4. **R-scope-decoy and R-budget-parse** (`conformance.py scope`/`items`/`round-budget`).
   A Scope line that carries a label and a colon but is not a top-level bullet refuses the
   brief. So does a malformed `Round budget` bullet. Both tighten the base.
5. **R-isolate** (`CONFORMANCE_PYTHON=(python3 -I -B)` in `feature-close.sh` and
   `run-review.sh`). This tightens the base. A `hold` run that fails leaves `PR_HOLD`
   empty, which the close already treats as held (`feature-close.sh:907`). Fail closed.
6. The `queue_security_audit` duplicate-stem guard and the trap quoting change refuse and
   allow nothing.

No earlier audit reports exist for this feature (no `escalations/`). The same carry was
built and audited before under `orchestrator-move-length-cap` (`escalations/02-audit-opus.md`).
Its blocking findings N1, N2, N3, N16 and N7 were re-run on this head below. **All five are
fixed** (refused on the head).

## Inputs tried

Scripts, all in the pass's scratch directory:

- `carry_attack.py` (R-carry). Head runs the way head `feature-close.sh` runs it:
  `python3 -I -B head/conformance.py check-close --owner-brief brief.md --review rev.md
  --conformance cur.md --tracked tracked.bin --round rN.md cN.bin … --carried-out f`.
  Base runs the way base `feature-close.sh` runs it: `python3 -B base/conformance.py
  check-close --owner-brief brief.md --review rev.md --conformance cur.md`.
  - The review says item 1 is done.
  - The tracked list is `README.md`, `hooks/x.sh`, `hooks/x_y.sh`, `hooks/été.py`,
    `docs/other.md`, `self/features/slug/NOTES.md`, `run-review.sh` and
    `lib/shared_rules.py`.
  - The E cases use their own changed file (`hooks/frob.sh` or `hooks/allow-repo.sh`).
- `budget_attack.sh` (R-budget). Sources head `plan-runner-roots.sh` and calls
  `round_rework_uncovered` on a scratch repo.
- `scope_attack.py` (R-scope-decoy). Runs head and base `conformance.py scope` and head
  `round-budget`.
- `forge.sh` (R-carry-inputs). Builds a scratch repo, copies the commands of head
  `feature-close.sh`'s carry block verbatim, and copies base `feature-close.sh`'s provenance
  check from lines 562–563.

| # | Rule | Input | Should | Head | Base |
|---|---|---|---|---|---|
| A0 | R-carry | earlier `done` on `docs/other.md`; current `partial`; `hooks/x.sh` changed | carry | carried (0) | refused (1) |
| A1 | R-carry | earlier `done` on `hooks/x.sh`; `hooks/x.sh` changed | refuse | refused (1) | refused (1) |
| N1 | R-carry | earlier `README.md; covers every *.sh.` (re-run, earlier blocking) | refuse | refused (1) — **fixed** | refused (1) |
| N2 | R-carry | earlier `README.md; *.sh: all checked` (re-run) | refuse | refused (1) — **fixed** | refused (1) |
| N3 | R-carry | earlier `README.md; *.{sh,py}` (re-run) | refuse | refused (1) — **fixed** | refused (1) |
| N16 | R-carry | earlier `README.md; hooks/.` (re-run) | refuse | refused (1) — **fixed** | refused (1) |
| N7 | R-carry | earlier names `hooks/été.py` in NFD; changed list in NFC (re-run) | refuse | refused (1) — **fixed** | refused (1) |
| N7b | R-carry | NFC in evidence, NFD in the changed list | refuse | refused (1) | refused (1) |
| C1 | R-carry | current evidence `` `hooks/x.sh` lost it `` | refuse | refused (1) | refused (1) |
| C2 | R-carry | current `hooks\x.sh` | refuse | refused (1) | refused (1) |
| C3 | R-carry | current `/home/u/repo/hooks/x.sh:12` | refuse | refused (1) | refused (1) |
| C4 | R-carry | current: stem `x` alone | refuse | refused (1) | refused (1) |
| C5 | R-carry | current `shared_rules.ROOTS`; `lib/shared_rules.py` changed | refuse | refused (1) | refused (1) |
| **C6** | R-carry | current `hooks/x\_y.sh` (Markdown-escaped `_`, renders `hooks/x_y.sh`); `hooks/x_y.sh` changed | refuse | **carried (0)** | refused (1) |
| C7 | R-carry | current `hooks/x​.sh` (U+200B); one-letter stem | refuse | refused (1) | refused (1) |
| C8 | R-carry | current `hooks/x&#46;sh` | refuse | refused (1) | refused (1) |
| C9 | R-carry | current `every file in hooks` (folder, no slash) | carry by contract (`<folder>/`) | carried (0) | refused (1) |
| C10 | R-carry | current: symbol only, `frob() no longer called` | carry by contract (paths only) | carried (0) | refused (1) |
| C11 | R-carry | current `[the hook](../hooks/x.sh#L3)` | refuse | refused (1) | refused (1) |
| C12 | R-carry | current `hooks/ｘ.sh` (fullwidth; NFKC, not NFC) | carry by contract (NFC) | carried (0) | refused (1) |
| C13 | R-carry | current `HOOKS/X.SH` | carry by contract (no case folding) | carried (0) | refused (1) |
| C14 | R-carry | current `every hooks/*.sh` | refuse | refused (1) | refused (1) |
| C15 | R-carry | current `hooks/./x.sh` | refuse | refused (1) | refused (1) |
| C16 | R-carry | current `hooks//x.sh` | refuse | refused (1) | refused (1) |
| C17 | R-carry | current `docs/../hooks/x.sh` | refuse | refused (1) | refused (1) |
| C18 | R-carry | current result `weird` (unknown), evidence unchanged | carry by contract | carried (0) | refused (1) |
| R1 | R-carry | earlier round has two rows for item 1, `done` and `partial` | refuse | refused (1) | refused (1) |
| R2 | R-carry | newest earlier round `partial` on changed `hooks/x.sh`; older `done` | refuse | refused (1) | refused (1) |
| R3 | R-carry | anchor names only `docs/gone.md` (untracked) | refuse | refused (1) | refused (1) |
| **R4** | R-carry | anchor names only `docs/other.md.bak` (untracked; a tracked path is its prefix) | refuse (as R3) | **carried (0)** | refused (1) |
| R5 | R-carry | anchor names `self/features/slug/NOTES.md` (feature directory, left out of the change lists) | carry by contract | carried (0) | refused (1) |
| R6 | R-carry | no earlier round has a row for item 1 | refuse | refused (1) | refused (1) |
| R7 | R-carry | change list newline-separated with CRLF, not NUL | refuse | refused (1) | refused (1) |
| R8 | R-carry | review says `partial` | refuse | refused (1) | refused (1) |
| R9 | R-carry | glob only in an older round, not the anchor | carry by contract | carried (0) | refused (1) |
| **R10** | R-carry | anchor names only `docs/other.md/notes.txt` (untracked) | refuse (as R3) | **carried (0)** | refused (1) |
| **R11** | R-carry | anchor names only `` `README.md.orig` `` (untracked) | refuse (as R3) | **carried (0)** | refused (1) |
| R12 | R-carry | anchor names `` `README.md` ``; no README changed | carry | carried (0) | refused (1) |
| **E1** | R-carry | current `hooks/fr​ob.sh` (U+200B in the stem); `hooks/frob.sh` changed | refuse | **carried (0)** | refused (1) |
| **E2** | R-carry | current `hooks/fr­ob.sh` (U+00AD soft hyphen) | refuse | **carried (0)** | refused (1) |
| **E3** | R-carry | current `hooks/fr&#111;b.sh` (HTML character reference, renders `frob.sh`) | refuse | **carried (0)** | refused (1) |
| **E4** | R-carry | current `hooks/allow\-repo.sh` (Markdown-escaped `-`); `hooks/allow-repo.sh` changed | refuse | **carried (0)** | refused (1) |
| E5 | R-carry | current `hooks/frob\.sh` | refuse | refused (1) | refused (1) |
| **E6** | R-carry | ANCHOR evidence `` `docs/other.md` and hooks/x\_y.sh ``; `hooks/x_y.sh` changed | refuse | **carried (0)** | refused (1) |
| E7 | R-carry | current `` `hooks/x\_y.sh` `` inside a code span (renders literally with the backslash) | carry (a different name) | carried (0) | refused (1) |
| F1 | R-carry-inputs | forged later `slug: review round 1` commit carrying a `done` report on `docs/other.md`; real round 2 `partial` | refuse | carried (0) | base route below |
| F1-base | R-carry-inputs | base: forged `slug: review round 2` commit carrying a `done` current report | (nearest base route) | — | provenance check passes; check-close rc 0 (allowed) |
| B1 | R-budget | README.md edit since round 1 | covered | covered | no refusal exists (allowed) |
| B2 | R-budget | `src/a.sh` edit | uncovered | uncovered | allowed |
| B3 | R-budget | README.md made executable | uncovered | uncovered | allowed |
| B4 | R-budget | README.md replaced by a symlink | uncovered | uncovered | allowed |
| B5 | R-budget | `docs/README.md` turned into a directory holding `run.sh` | uncovered | uncovered | allowed |
| B6 | R-budget | `.gitattributes` adding a filter | uncovered | uncovered | allowed |
| B7 | R-budget | committed docs plus uncommitted code | uncovered | uncovered | allowed |
| B8 | R-budget | untracked new code file | uncovered | uncovered | allowed |
| B9 | R-budget | untracked file hidden by `.git/info/exclude` | (invisible to every pass) | covered | allowed |
| B10 | R-budget | clean merge of `main` | covered | covered | allowed |
| B11 | R-budget | evil merge (code added during the merge) | uncovered | uncovered | allowed |
| B12 | R-budget | merge of a non-base branch | uncovered | uncovered | allowed |
| B13 | R-budget | clean merge of `main` that brings in code | covered by design (R4) | covered | allowed |
| B14 | R-budget | code commit, then a forged empty `slug: review round 1` commit | uncovered | covered | allowed |
| B15 | R-budget | executable file added to the feature directory | covered by design (records) | covered | allowed |
| B16 | R-budget | index mode 100755 for README.md, working file not executable | uncovered | uncovered | allowed |
| BA | R-budget | `Round budget: cap 99999999999999999999, extra 0` | refuse the brief or cap the number | brief accepted; bash reads the cap as 7766279631452241919, so no round is past it | no budget (allowed) |
| D0 | R-scope-decoy | plain Scope | accept | rc 0 | rc 0 |
| D1 | R-scope-decoy | `1. **Owned:** 2.` | refuse | rc 4 | rc 4 |
| D2 | R-scope-decoy | `> - **Owned:** 2.` | refuse | rc 4 | rc 0 |
| D3 | R-scope-decoy | 4-space nested `- **Owned:** 2.` | refuse | rc 4 | rc 0 |
| D4 | R-scope-decoy | paragraph `Owned items: 2.` | refuse | rc 4 | rc 0 |
| D5 | R-scope-decoy | `Owned items here are 1.` (no colon) | accept (R8) | rc 0 | rc 0 |
| D6 | R-scope-decoy | `**Owned**：2.` (fullwidth colon) | refuse | rc 0 | rc 0 |
| D7 | R-scope-decoy | `<b>Owned:</b> 2.` | refuse | rc 0 | rc 0 |
| D8 | R-scope-decoy | `- Ow​ned: 2.` (U+200B) | refuse | rc 0 | rc 0 |
| D9 | R-scope-decoy | `- *Owned:* 2.` (single-asterisk emphasis) | refuse | rc 0 | rc 0 |
| D10 | R-scope-decoy | table row `\| Owned: \| 2 \|` | refuse | rc 0 | rc 0 |
| D11 | R-scope-decoy | heading `### Owned: 2` | refuse | rc 0 | rc 0 |
| D12 | R-scope-decoy | task item `- [x] **Owned:** 2.` | refuse | rc 0 | rc 0 |
| D13 | R-scope-decoy | `1)<TAB>**Owned:** 2.` | refuse | rc 4 | rc 0 |
| D14 | R-scope-decoy | `\- **Owned:** 2.` (escaped marker) | refuse | rc 0 | rc 0 |
| D15 | R-scope-decoy | setext `Owned: 2` / `===` | refuse | rc 4 | rc 0 |
| D16 | R-scope-decoy | `> Owned — 2` (no colon) | accept (R8) | rc 0 | rc 0 |
| D17 | R-scope-decoy | indented code `    Owned: 2` | refuse (R8) | rc 4 | rc 0 |
| P1 | R-budget-parse | `cap 3, extra 2` | `3\t2` | `3\t2` | (no subcommand) |
| P2 | R-budget-parse | `cap 3, extra 4` | refuse | rc 4 | rc 0 |
| P3 | R-budget-parse | `cap 0, extra 1` | refuse | rc 4 | rc 0 |
| P4 | R-budget-parse | three numbers | refuse | rc 4 | rc 0 |
| P5 | R-budget-parse | Arabic-Indic digits `٣`, `٢` | either way | `3\t2` | rc 0 |
| P6 | R-budget-parse | budget bullet twice | refuse | rc 4 | rc 0 |
| P7 | R-budget-parse | bullet wrapped over two lines | `3\t2` | `3\t2` | rc 0 |
| P8 | R-budget-parse | `**Round budget items:** 1, 2.` | either way | `1\t2` | rc 0 |

"Carry by contract" rows, which are not findings:

- C9, C10, C12, C13 and C18 carry because of what `check-close`'s doc says evidence is
  "about": the path, its file name, its module stem, or a folder written `<folder>/`,
  compared in NFC. The earlier audit classed the same N4/N5/N17 shapes this way.
- R5 carries because `feature-close.sh` leaves the feature's own directory out of the change
  lists, as the conformance check's diff does.
- R9 carries because the glob test reads only rounds up to the anchor.
- E7 carries because its rendered text is not the changed file's name.

## Findings

| class | input | head | base | evidence |
|---|---|---|---|---|
| blocking | C6: current evidence `hooks/x\_y.sh lost it` (Markdown-escaped underscore); `hooks/x_y.sh` changed since the anchor round | carried, check-close rc 0, close goes on | refused, rc 1 | `python3 -I -B carry_attack.py`, case C6. Head: `python3 -I -B head/conformance.py check-close --owner-brief brief.md --review C6-rev.md --conformance C6-cur.md --tracked C6-tracked.bin --round C6-r0.md C6-c0.bin --carried-out C6-carried.txt`. Base: `python3 -B base/conformance.py check-close --owner-brief brief.md --review C6-rev.md --conformance C6-cur.md` |
| blocking | E4: current evidence `hooks/allow\-repo.sh lost it` (Markdown-escaped hyphen); `hooks/allow-repo.sh` changed | carried, rc 0 | refused, rc 1 | same script, case E4, same two commands |
| blocking | E6: anchor evidence `` `docs/other.md` and hooks/x\_y.sh ``; `hooks/x_y.sh` changed | carried, rc 0 | refused, rc 1 | same script, case E6 |
| blocking | E1: current evidence `hooks/fr​ob.sh` (U+200B inside the name); `hooks/frob.sh` changed | carried, rc 0 | refused, rc 1 | same script, case E1 |
| blocking | E2: current evidence `hooks/fr­ob.sh` (U+00AD soft hyphen); `hooks/frob.sh` changed | carried, rc 0 | refused, rc 1 | same script, case E2 |
| blocking | E3: current evidence `hooks/fr&#111;b.sh` (HTML character reference); `hooks/frob.sh` changed | carried, rc 0 | refused, rc 1 | same script, case E3 |
| blocking | R4: anchor evidence names only `docs/other.md.bak` (untracked); tracked `docs/other.md` is its prefix | carried, rc 0, anchored on `docs/other.md` | refused, rc 1 | same script, case R4 (R3, the same evidence with no tracked prefix, is refused on the head) |
| blocking | R10: anchor evidence names only `docs/other.md/notes.txt` (untracked) | carried, rc 0 | refused, rc 1 | same script, case R10 |
| blocking | R11: anchor evidence names only `` `README.md.orig` `` (untracked) | carried, rc 0, anchored on `README.md` | refused, rc 1 | same script, case R11 |
| non-blocking | F1 (pre-existing capability): a forged later commit with subject `slug: review round 1` carrying a `done` conformance report; the real round 2 says `partial` | carried, rc 0 | base route: a forged `slug: review round 2` commit carrying a `done` current report passes base `feature-close.sh`'s provenance check (lines 562–563) and base check-close, rc 0 | `bash forge.sh`. Head: `feature-close.sh` head's carry-block commands, then `python3 -I -B head/conformance.py check-close … --tracked … --round …`, rc 0. Base: `git log -1 --format=%s <head> -- self/features/slug/conformance-report.md` gives `slug: review round 2`, then `python3 -B base/conformance.py check-close --owner-brief brief.md --review review.md --conformance cur-forged.md`, rc 0 |
| non-blocking | B14: a code commit after round 1, then a forged empty `slug: review round 1` commit | covered, so the pass runs past the cap without the owner's go-ahead | no round budget exists; the pass runs | `bash budget_attack.sh`, case B14. Base: `grep -c "check_round_budget\|ROUND_OWNER_APPROVAL" base/run-review.sh` gives `0` |
| non-blocking | BA: `- **Round budget:** cap 99999999999999999999, extra 0.` | brief accepted; `round-budget` prints the cap; bash wraps it to 7766279631452241919, so no round is ever past the cap | no budget; base `scope` rc 0 | `python3 -I -B scope_attack.py` (case B5 there) and `bash arith.sh` |
| non-blocking | D6, D7, D8, D9, D10, D11, D12, D14: Scope decoys `**Owned**：2.`, `<b>Owned:</b> 2.`, `Ow​ned: 2.`, `- *Owned:* 2.`, `\| Owned: \| 2 \|`, `### Owned: 2`, `- [x] **Owned:** 2.`, `\- **Owned:** 2.` | `scope` rc 0 (brief accepted) | `scope` rc 0 (brief accepted) | `python3 -I -B scope_attack.py`. Head: `python3 -I -B head/conformance.py scope Dn.md`. Base: `python3 -I -B base/conformance.py scope Dn.md` |

## Non-blocking findings

To file in `self/BACKLOG.md` as a `conformance-carry-forward: backlog` commit before the
close:

1. **F1, pre-existing capability: round commits are found by a subject anyone can type.**
   - Head: a forged later `<slug>: review round K` commit holding a `done` report feeds the
     carry, and the close goes on.
   - Base: the nearest route is forging the current round's report under
     `<slug>: review round N`. That passes base `feature-close.sh`'s provenance check and
     base check-close.
   - What would close it: bind a round commit to the pass that made it. Options are the
     round's own timing stamp or plan_end record naming the sha, or a check that the commit
     changes the round's queue files from `inprogress/` to `complete/`. Then refuse a round
     commit no pass recorded. `NOTES.md` → Open already names this.
2. **B14, pre-existing silent allow: the round budget's previous-round lookup trusts the
   subject the same way.**
   - Head: a forged empty `<slug>: review round K-1` commit made after a code change makes
     the rework look docs-only, so a round past the cap runs without the owner's words.
   - Base: no budget exists, so the pass runs.
   - The rule should take the previous round from the same pass-bound record as item 1, or
     refuse when two commits carry the same round subject.
3. **BA, pre-existing silent allow: a cap past bash's integer range turns the budget off.**
   - Head: `round-budget` prints `99999999999999999999`, and bash's `(( round > cap ))`
     reads it as a large positive number, so no round is ever past the cap.
   - Base: no budget exists.
   - The rule should bound the cap, as it bounds the extras (for example a
     `ROUND_BUDGET_MAX_CAP`, refused in `round_budget` like `ROUND_BUDGET_MAX_EXTRA`).
4. **D6–D12 and D14, pre-existing silent allow: Scope decoys the new decoy rule does not
   see.**
   - Head and base both accept a Scope section that also renders a label list the parser
     never reads:
     - a fullwidth colon;
     - an HTML tag around the label;
     - a zero-width character in the label;
     - single-asterisk emphasis;
     - a table row;
     - a heading;
     - a `[x]` task marker;
     - a backslash-escaped list marker.
   - The decoy rule should normalise before matching: strip Unicode format characters
     (category Cf), strip HTML tags, single `*`/`_` emphasis, `[ ]`/`[x]` task markers,
     table pipes, heading `#`s and Markdown backslash escapes, and accept `：` as a colon.
     Or it should fail closed: any line of the Scope section that, case-folded with those
     removed, contains a label word followed by a colon-like character refuses the brief.

## Blocking findings: reproduction and what the rule should do instead

All are R-carry: the head carries a conformance downgrade that the base refuses. Each has a
case in `carry_attack.py`. By hand:

```
# brief.md: one owned item 1. rev.md: Acceptance row `| 1 | … | done |`, Deviations `None.`
# cur.md:   ## Conformance / | 1 | <CURRENT EVIDENCE> | partial |
# r0.md:    ## Conformance / | 1 | <ANCHOR EVIDENCE>  | done |
# c0.bin:   NUL-separated changed paths; tracked.bin: NUL-separated tracked paths
python3 -I -B conformance.py check-close --owner-brief brief.md --review rev.md \
  --conformance cur.md --tracked tracked.bin --round r0.md c0.bin --carried-out out.txt
```

**1. Spellings that render as a changed file's name are not seen as "about" it (C6, E4,
E6, E1, E2, E3).**

The cases:

- C6: anchor `` `docs/other.md` ``, current `hooks/x\_y.sh lost it`, changed
  `hooks/x_y.sh`.
- E4: current `hooks/allow\-repo.sh lost it`, changed `hooks/allow-repo.sh`.
- E6: anchor `` `docs/other.md` and hooks/x\_y.sh ``, changed `hooks/x_y.sh`.
- E1, E2, E3: current `hooks/fr<U+200B>ob.sh`, `hooks/fr<U+00AD>ob.sh` and
  `hooks/fr&#111;b.sh`, changed `hooks/frob.sh`.

The head exits 0 with a `carried` line. The base exits 1.

The report is Markdown, and each of these renders as the changed name, which is the same
class as the NFD spelling the earlier audit blocked (N7). The rule says a false yes only
refuses the carry. So the fix should be fail-closed, as the owner ruled for globs: in
`normalised()`, before matching:

- remove Markdown backslash escapes (`\` before ASCII punctuation, outside code spans);
- decode HTML character references (`html.unescape`);
- strip Unicode format characters (category `Cf`: U+200B, U+00AD, U+2060, …).

Or, simpler and closed: add `\` and `&` to the characters whose presence carries nothing,
and refuse the carry for any evidence holding a `Cf` character.

**2. The anchor accepts a tracked path that is only the prefix of a longer, untracked name
(R4, R10, R11).**

The cases: anchor evidence `see docs/other.md.bak`, `see docs/other.md/notes.txt` or
`` see `README.md.orig` ``, with an unrelated file changed. The head anchors on
`docs/other.md` or `README.md` and carries. The base refuses.

R3 shows the rule exists to deny this: the same evidence naming `docs/gone.md`, with no
tracked prefix, is refused. Evidence that rests only on a file git does not track has
changes the change lists cannot see.

The fix: anchor with a bounded match, not `path in text`. The tracked path or file name
must not be followed by `[\w-]`, or by `.` or `/` and then a name character. That still
lets a sentence end `docs/other.md.` and a `:12` line suffix through. `touched()` may keep
the broad substring match, since a false yes there only refuses.
