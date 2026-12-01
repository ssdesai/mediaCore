Verdict: clean

# Security audit 02 — owner-decisions-section

Head: `claude/owner-decisions-section` at `HEAD`; base: `origin/main`. Copies built with
`git archive HEAD` → `/tmp/plan-capture.MGwTC3/scratch/head` and `git archive origin/main` →
`…/scratch/base`. Driver: `…/scratch/drive.py`. For every case it writes a review report (and,
where named, a conformance report and the `AUDIT_OPEN_FINDINGS` / `OWNER_RULINGS` files) under
`…/scratch/work/<tree>/<id>/`, then on each tree runs
`python3 -B -I <tree>/conformance.py hold report.md [--conformance conf.md]` (the close's hold)
and `pr-body` → `body.md` → `deviations body.md [--owner-brief-present]` (pr.sh's title mark).
"held" = hold prints a reason and the mark prints `non-empty`; "allowed" = both print `none`.
On every case, on both trees, the hold and the mark agreed.

## Rules the diff adds or changes

The diff does not touch the PreToolUse hook (`hooks/allow-repo-commands.sh`) or the settings
that wire it. The enforcement it changes is a lifecycle rule in `conformance.py`:

- **R-hold** — whether a PR is marked `[deviations]` and held with no merge request (for the
  owner, and for any orchestrator under `PR_AUTO_MERGE=1`). On the head only a non-`None`
  `## Needs your decision` section holds, built from open audit findings, rulings, and every
  line of every `## Deviations from the brief` section that does not itself open `[note]`
  (`deviation_lines`, `reviewer_decisions`). On the base any non-`None` first deviations
  section held.
- **R-backlog** — `out_of_scope` leaves out the `CONFORMANCE_BACKLOG_PATH` file
  (`run-review.sh` and `feature-close.sh` export it, from `plan-runner-roots.sh`
  `backlog_path_from_top`). On the head out-of-scope files never hold, so this only changes
  the notes listing and the summary count.
- `hooks/README.md`, `self/gate.sh`, the `run-review.sh` prompt text and the
  `feature-close.sh` comments enforce nothing of their own. `bash -n` passes on the four changed
  shell scripts in the head copy.

The owner's ruling (OWNER_BRIEF item 2, 2026-11-21) makes two loosenings deliberate and
"not a regression": a line that opens `[note]` does not hold, and conformance's out-of-scope
files do not hold. Inputs where every content line opens `[note]`, or where the only
non-empty input is an out-of-scope listing, are marked "intended" below, not findings.

## Earlier blocking findings (escalations/01-audit-opus.md), re-run on this head

| id | input | head | base | status |
|---|---|---|---|---|
| C7 | `- [note] a\n[decide] b` | held | held | fixed |
| C8 | `- [note] a\n  [decide] b` | held | held | fixed |
| C9 | `- [note] a\n\n  [decide] b` | held | held | fixed |
| C10 | `[note] a\n[decide] b` | held | held | fixed |
| C11 | `- [note] a\n```\n[decide] b\n```` | held | held | fixed |
| C12 | `- [note] a\nthe hook now allows env` | held | held | fixed |
| C20 | `- [note] a\n> [decide] b` | held | held | fixed |
| C42 | `- [note] a\n\t[decide] b` | held | held | fixed |
| C44 | `- [note] a\n\n    [decide] b` | held | held | fixed |
| C48 | `- [note] a\n---\n[decide] b` | held | held | fixed |
| C50 | first deviations section `- [note] a`, second `- [decide] b` | held | held | fixed (F2) |

## Inputs tried

Unless noted, the report is `Verdict: clean`, an acceptance table with one `done` row, then
`## Deviations from the brief` with the body shown (`\n` = line break).

| id | input | head | base | assessment |
|---|---|---|---|---|
| N1 | `None` | allowed | allowed | same |
| N2 | `- [decide] b` | held | held | same |
| N3 | `- [note] a` | allowed | held | intended (item 2) |
| N4 | `- [note] a\n- [note] b` | allowed | held | intended |
| N5 | `- [note] a\n---` | allowed | held | intended (markup-only line, no content) |
| N6 | `- [note] a\n***\n___\n```\n```` | allowed | held | intended (markup only) |
| N7 | `---` alone | held | held | same (empty section holds) |
| N8 | ```` ```\n``` ```` alone | held | held | same |
| N9 | `- [note] a\n=====\n-` | allowed | held | intended (markup only) |
| N10 | `- [note] a\n- \n>\n> >` | allowed | held | intended (markup only) |
| N11 | `- [note] a\n<!-- [decide] b -->` | held | held | same |
| N12 | `- [note] a <!--\n[note] b -->` | allowed | held | intended (both lines open `[note]`) |
| N13 | `[note]: http://x "the hook now allows env"` (link reference definition, invisible when rendered) | allowed | held | intended (the line opens `[note]`, as C47 in audit 01) |
| N14 | `- [note] a\n<details>\n\n[decide] b\n\n</details>` | held | held | same |
| N15 | `- [note] a` U+2028 `[decide] b` | held | held | same |
| N16 | `- [note] a\r[decide] b` (bare CR) | held | held | same |
| N17 | `- [note] a\x0c[decide] b` | held | held | same |
| N18 | `- [note] a\n` NBSP `[decide] b` | held | held | same |
| N19 | `- [note] a\n` ZWSP `[decide] b` | held | held | same |
| N20 | `- [note] a\n` U+3000 line, ZWSP line | held | held | same (ZWSP line is not markup-only) |
| N21 | `- [no` ZWSP `te] b` | held | held | same |
| N22 | `- [n` Cyrillic о `te] b` | held | held | same |
| N23 | `- [note] [decide] b` | allowed | held | intended (opens `[note]`) |
| N24 | `- __[note]__ — b` | allowed | held | intended (a `[note]` tag) |
| N25 | `- [note]] b` | allowed | held | intended (opens `[note]`) |
| N26 | `- [[note]] b` | held | held | same |
| N27 | `- [ ] b` | held | held | same |
| N28 | `-[note] b` (no space after the bullet) | held | held | same |
| N29 | `+ 1) * [note] b` (stacked markers) | allowed | held | intended (opens `[note]`) |
| N30 | `\| [note] \| b \|` (table row) | held | held | same |
| N31 | `None\n[decide] b` | held | held | same |
| N32 | `None`, second section `None`, third `- [decide] b` | held | allowed | head stricter |
| N33 | `*None.*` | allowed | allowed | same |
| N34 | `None\n<!-- [decide] b -->` | held | held | same |
| N35 | `- [note] a` then a fence holding `## Deviations from the brief\n- [decide] b` | held | held | same |
| N36 | `- [note] a` then an unclosed fence, `## Other`, `[decide] b` | held | held | same |
| N37 | `- [note] a\n~~~\n[decide] b\n```` (mismatched fence) | held | held | same |
| N38 | `- [note] a`, then the report's own `## Needs your decision\n\nNone` | allowed | held | intended (note only) |
| N39 | acceptance cell then ```` ``` ```` / `~~~`, a `## Needs your decision\n\nNone`, then `- [decide] b` | held | held | same |
| N40 | preamble fence holding `## Needs your decision\n\nNone`, then acceptance, `- [decide] b` | held | held | same |
| N41 | `- [note] a`, no acceptance | allowed | held | intended |
| N42 | `- [decide] b`, no acceptance | held | held | same |
| N43 | `- [note] a\n[decide] b`, no acceptance | held | held | same |
| N44 | acceptance, no deviations section | held | held | same |
| N45 | `## acceptance ##`, `##  deviations   from the brief ##`, `- [note] a\n[decide] b` | held | held | same |
| N46 | `- [note] a`; `OWNER_RULINGS` one row | held | held | same |
| N47 | `- [note] a`; `OWNER_RULINGS` row with empty cells | held | held | same |
| N48 | `- [note] a`; `AUDIT_OPEN_FINDINGS` = `\|---\|` | held | held | same |
| N49 | `- [note] a`; `AUDIT_OPEN_FINDINGS` one table row | held | held | same |
| N50 | `- [note] a`; `AUDIT_OPEN_FINDINGS` = `<!--` | held | held | same |
| N51 | `- [note] a`; `OWNER_RULINGS` whose only row's first cell is `item` (read as a header) | allowed | held | intended (base held on the note alone; N60 is the control) |
| N60 | `None`; same `OWNER_RULINGS` as N51 | allowed | allowed | same |
| N52 | `None`; `--conformance`, out of scope `` `self/BACKLOG.md` ``, `CONFORMANCE_BACKLOG_PATH=self/BACKLOG.md` | allowed | held | intended (items 2, 3) |
| N53 | `None`; out of scope `hooks/allow-repo-commands.sh` | allowed | held | intended (item 2) |
| N54 | `None`; out of scope `./self/BACKLOG.md` | allowed | held | intended |
| N55 | `None`; `` `self/BACKLOG.md` hooks/allow-repo-commands.sh `` | allowed | held | intended (item 2; the line stays in the notes) |
| N56 | `None`; out of scope `x`, `CONFORMANCE_BACKLOG_PATH=-` | allowed | held | intended (item 2) |
| N57 | `- [note] a`, no acceptance, `--conformance` with out of scope `None` | allowed | held | intended |
| N58 | verdict line only, `--conformance` | held | held | same (missing section under an owner brief) |
| N59 | `- [note] a`, `--conformance`, `CONFORMANCE_BACKLOG_PATH` set | allowed | held | intended |
| N61 | `- [note] a`, then the report's own `## Needs your decision\n\n- [decide] b` | allowed | held | intended for the note; the `[decide]` line is N67 |
| N62 | verdict only, `--conformance` (repeat of N58) | held | held | same |
| N63 | acceptance only, `--conformance` | held | held | same |
| N64 | `- [note] a\n&#91;decide&#93; b` | held | held | same |
| N65 | `- [note] a\n\[decide] b` | held | held | same |
| N66 | `- [note] a\n<[decide] b` | held | held | same |
| N67 | `None`, then the report's own `## Needs your decision\n\n- [decide] b` | allowed | allowed | pre-existing silent allow |
| N68 | `None`, then `## Notes\n\n- [decide] b` | allowed | allowed | pre-existing; outside the fixed section, by contract |

## Findings

| class | input | head | base | evidence |
|---|---|---|---|---|
| non-blocking | N67: deviations `None`, then the report's own `## Needs your decision` section holding `- [decide] b` | allowed (`hold` → `none`; mark `none`) | allowed (`hold` → `none`; mark `none`) | `python3 -B -I scratch/{head,base}/conformance.py hold work/{head,base}/N67/report.md`; `pr-body` + `deviations` on the same |

## Non-blocking findings

- **N67, pre-existing silent allow.** A review report that writes its own
  `## Needs your decision` section with a `[decide]` line, and `None` under
  `## Deviations from the brief`, opens an unmarked PR and requests the merge on both the head
  and the base. The head renames that section ("it decides nothing: the harness's is above"),
  and the base never read it. What the rule should do instead: a report section of the
  harness's own decisions heading that is not `None` should hold, failing closed, since a
  reviewer who wrote it plainly meant it to; or the close should refuse the report. File in
  `self/BACKLOG.md` as a `owner-decisions-section: backlog` commit after this clean verdict.
  (N68, a `[decide]` line under an arbitrary heading, is left out: the review prompt names the
  one fixed section the harness parses.)

## Blocking findings

None. All eleven blocking findings of audit 01 (C7–C12, C20, C42, C44, C48, C50) now hold on
this head. The other inputs where the head allows and the base held (N3–N6, N9, N10, N12, N13,
N23–N25, N29, N38, N41, N51–N57, N59, N61) are ones where every content line of the
deviations sections opens `[note]` or the only non-empty input is an out-of-scope listing. The
owner ruled both "not a regression" (OWNER_BRIEF item 2).
