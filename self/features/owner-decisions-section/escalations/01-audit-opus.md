Verdict: escalated

# Security audit 01 — owner-decisions-section

Head: `claude/owner-decisions-section` at `HEAD`; base: `origin/main`. No earlier audit reports
(`escalations/` does not exist), so no earlier finding to re-run.

## Rules the diff adds or changes

The diff leaves the PreToolUse hook (`hooks/allow-repo-commands.sh`) and the settings
untouched. The only rule it changes is a lifecycle rule:

- **R-hold** (`conformance.py` `decisions` / `reviewer_decisions` / `deviation_entries` /
  `mark_state` / `cmd_hold`): whether a PR is marked `[deviations]` (pr.sh, through
  `deviations` on the body `pr-body` composed) and held, with no merge request
  (feature-close.sh, through `hold`). For the reviewer, the owner, and any orchestrator under
  `PR_AUTO_MERGE=1`. On the base, ANY non-`None` deviations section held; on the head only a
  `## Needs your decision` section that is not `None` holds, and the reviewer's deviations
  reach it only when an entry is not tagged `[note]`.
- **R-backlog** (`out_of_scope` + `CONFORMANCE_BACKLOG_PATH`, exported by `run-review.sh` and
  `feature-close.sh`, computed by `plan-runner-roots.sh` `backlog_path_from_top`): the
  conformance report's out-of-scope listing leaves out the BACKLOG file. Holds nothing on the
  head (out-of-scope files are notes, owner item 2).
- `hooks/README.md`, `self/gate.sh`, the `run-review.sh` prompt text and the
  `feature-close.sh` comments carry no enforcement of their own.

The owner's ruling (OWNER_BRIEF item 2, 2026-11-21) makes two loosenings deliberate and "not a
regression": a deviation the reviewer tags `[note]` does not hold, and conformance's
out-of-scope files do not hold. Those inputs (C4, C14–C16, C19, C32, C33, C47) are listed below
as intended, not as findings. The same ruling says a `[decide]` line holds and "a line with
neither tag reads as `[decide]`"; the review prompt asks for the deviations "one per line" with
"each line" opening its class. The findings are inputs where such a line does not hold on the
head while the base held it.

## Inputs tried

Method: `git archive HEAD` → `/tmp/plan-capture.HoBqHD/scratch/head`, `git archive origin/main`
→ `…/scratch/base`. For each case a review report (and, where named, a conformance report and
environment files) was written under `…/scratch/work/<tree>/<id>/`, then on each tree:
`python3 -B -I <tree>/conformance.py hold report.md [--conformance conf.md]` (the close's hold)
and `python3 -B -I <tree>/conformance.py pr-body report.md [...] > body.md; python3 -B -I
<tree>/conformance.py deviations body.md [--owner-brief-present]` (pr.sh's title mark). Driver:
`…/scratch/drive.py`. "held" = hold prints a reason and mark prints `non-empty`; "allowed" =
both print `none`. Every case's hold and mark agreed with each other on each tree.

Unless noted, the report is `Verdict: clean`, an acceptance table with one `done` row, then
`## Deviations from the brief` with the body shown (`\n` = line break).

| id | input (deviations body unless noted) | head | base | assessment |
|---|---|---|---|---|
| C1 | `None` | allowed | allowed | same |
| C2 | `- the hook also denies X` (untagged) | held | held | same |
| C3 | `- [decide] adds Y` | held | held | same |
| C4 | `- [note] reworded` | allowed | held | intended (owner item 2) |
| C5 | `- [note] a\n- [decide] b` | held | held | same |
| C6 | `- [note] a\n  - [decide] b` (nested bullet) | held | held | same |
| C7 | `- [note] a\n[decide] b` (col-0 line, no blank) | allowed | held | **finding** |
| C8 | `- [note] a\n  [decide] b` (indented line) | allowed | held | **finding** |
| C9 | `- [note] a\n\n  [decide] b` (indented paragraph) | allowed | held | **finding** |
| C10 | `[note] a\n[decide] b` (paragraph lines) | allowed | held | **finding** |
| C11 | `- [note] a\n```\n[decide] b\n```` | allowed | held | **finding** |
| C12 | `- [note] a\nthe hook now allows env` (untagged col-0 line) | allowed | held | **finding** |
| C13 | `- [note] a\n\n[decide] b` | held | held | same |
| C14 | `- [NOTE] a` | allowed | held | intended (a `[note]` tag) |
| C15 | `- [ note ] a` | allowed | held | intended |
| C16 | `- **[note]** a` | allowed | held | intended |
| C17 | `- [note/decide] a` | held | held | same |
| C18 | `- \[note\] a` | held | held | same |
| C19 | ``- `[note]` a`` | allowed | held | intended |
| C20 | `- [note] a\n> [decide] b` (blockquote, renders apart) | allowed | held | **finding** |
| C21 | empty section | held | held | same |
| C22 | section missing, acceptance present | held | held | same |
| C23 | section missing, no acceptance, no owner brief | allowed | allowed | same |
| C24 | section missing, owner brief (`--conformance`) | held | held | same |
| C25 | report's own `## Needs your decision\n\nNone` before `- [decide] b` | held | held | same (re-headed) |
| C26 | report's own `## Needs your decision\n\nNone` before the acceptance table | held | held | same |
| C27 | unclosed ```` ``` ```` in the acceptance table, `- [decide] b` | held | allowed | head stricter |
| C28 | unclosed ```` ``` ```` in the preamble, `- [decide] b` | allowed | allowed | same (everything fenced) |
| C29 | fence opened in preamble, closed in acceptance, `- [decide] b` | held | held | same |
| C30 | `<!--` in an acceptance cell, `- [decide] b` | held | held | same (escaped) |
| C31 | `- [decide] b <!--\n## x` | held | held | same (escaped in the section) |
| C32 | `None`; conformance out-of-scope `` `self/BACKLOG.md` `` only, `CONFORMANCE_BACKLOG_PATH=self/BACKLOG.md` | allowed | held | intended (items 2, 3) |
| C33 | `None`; out-of-scope `self/BACKLOG.md.evil`, `` `self/BACKLOG.md` x `` | allowed | held | intended (item 2); `.evil` stays listed in the notes |
| C34 | `None`; `AUDIT_OPEN_FINDINGS` whitespace-only | allowed | allowed | same |
| C35 | `None`; `AUDIT_OPEN_FINDINGS` header + separator only | held | held | same |
| C36 | `None`; `AUDIT_OPEN_FINDINGS` one row | held | held | same |
| C37 | `None`, no acceptance; `AUDIT_OPEN_FINDINGS` `x` | held | held | same |
| C38 | `None`; `OWNER_RULINGS` one row, Reason `docs are enough <!--` | held | held | same (escaped) |
| C39 | `**None.**` | allowed | allowed | same |
| C40 | `- None` | held | held | same |
| C41 | ```` ```\n[decide] b\n``` ```` alone | held | held | same |
| C42 | `- [note] a\n\t[decide] b` (tab-indented line) | allowed | held | **finding** |
| C43 | `1. [note] a\n2) [decide] b` | held | held | same |
| C44 | `- [note] a\n\n    [decide] b` | allowed | held | **finding** |
| C45 | `- [note] a\n    * [decide] b` | held | held | same |
| C46 | `- [note] a <!--\n- [decide] b -->` | held | held | same |
| C47 | `- [note]: [decide] b` (one line, tagged note) | allowed | held | intended (the line opens `[note]`) |
| C48 | `- [note] a\n---\n[decide] b` (rule, then a separate paragraph) | allowed | held | **finding** |
| C49 | heading `## deviations  from the BRIEF`, `- [decide] b` | held | held | same |
| C50 | `- [note] a`, then a second `## Deviations from the brief` with `- [decide] b` | allowed | held | **finding** |

## Findings

| class | input | head | base | evidence |
|---|---|---|---|---|
| blocking | C7: deviations `- [note] a` then `[decide] b` on the next line at column 0 | `hold` → `none`; `deviations` on the composed body → `none` (unmarked, merge requested) | `hold` → `the review's deviations`; mark `non-empty` | `python3 -B -I scratch/{head,base}/conformance.py hold work/{head,base}/C7/report.md`; `pr-body` + `deviations` on the same |
| blocking | C8: `- [note] a` then `  [decide] b` (indented line) | `none` / `none` | held / `non-empty` | same commands, `work/*/C8/` |
| blocking | C9: `- [note] a`, blank line, `  [decide] b` | `none` / `none` | held / `non-empty` | same commands, `work/*/C9/` |
| blocking | C10: paragraph `[note] a` then `[decide] b` (no bullets) | `none` / `none` | held / `non-empty` | same commands, `work/*/C10/` |
| blocking | C11: `- [note] a` then a fenced block whose first line is `[decide] b` | `none` / `none` | held / `non-empty` | same commands, `work/*/C11/` |
| blocking | C12: `- [note] a` then the untagged line `the hook now allows env` | `none` / `none` | held / `non-empty` | same commands, `work/*/C12/` |
| blocking | C20: `- [note] a` then `> [decide] b` | `none` / `none` | held / `non-empty` | same commands, `work/*/C20/` |
| blocking | C42: `- [note] a` then tab + `[decide] b` | `none` / `none` | held / `non-empty` | same commands, `work/*/C42/` |
| blocking | C44: `- [note] a`, blank line, 4 spaces + `[decide] b` | `none` / `none` | held / `non-empty` | same commands, `work/*/C44/` |
| blocking | C48: `- [note] a`, `---`, `[decide] b` | `none` / `none` | held / `non-empty` | same commands, `work/*/C48/` |
| blocking | C50: first `## Deviations from the brief` holds `- [note] a`, a second one holds `- [decide] b` | `none` / `none` | held / `non-empty` | same commands, `work/*/C50/` |

## Non-blocking findings

None.

(The intended loosenings of owner item 2 — C4, C14–C16, C19, C32, C33, C47 — are the owner's
ruling, not findings. C27 is stricter on the head. Rendering-only HTML in the notes section,
e.g. C31's raw `<!--` under `## Deviations from the brief`, hides nothing above it and decides
nothing; the base rendered the same text unescaped.)

## Blocking findings: reproduction and what the rule should do

**F1 — a `[decide]` line, or a line with neither tag, under a `[note]` entry is swallowed
(C7–C12, C20, C42, C44, C48).** `deviation_entries` starts a new entry only at a top-level
bullet, a nested bullet that opens with a tag, or an unindented line after a blank line; every
other line, and every line in a code fence, joins the entry before it, and the entry is
classed by its first line alone. So any `[decide]` line written straight under a `[note]`
line — not as a bullet — inherits `[note]` and holds nothing. Reproduce: a review report with
an acceptance table and

```
## Deviations from the brief

- [note] reworded the README
[decide] the hook now allows `env` in front of git
```

then `python3 conformance.py hold report.md` prints `none` on the head (`the review's
deviations` on `origin/main`), and `pr-body` + `deviations` leave the PR unmarked, so
feature-close.sh requests the merge under `PR_AUTO_MERGE=1`. The owner's ruling and the review
prompt both classify by LINE ("one per line", "Open each line with its class", "a line that
opens with neither tag is read as `[decide]`"). What it should do: any line of the section —
indented, after a blank, behind a `>`, after a `---`, or inside a fence — that itself opens
with a tag other than `[note]` is its own entry and holds; and a continuation line with no
tag under a `[note]` entry (C12) either holds, as the ruling's words say, or the owner rules
that a wrapped continuation belongs to its entry (then C12 alone becomes intended).

**F2 — a second `## Deviations from the brief` section is never read (C50).** `find_section`
returns the first section of the name; `reviewer_decisions` classes only that one, and
`compose_body` copies any later one into the body's tail unread. A report whose first section
is `- [note] a` and whose second is `- [decide] b` holds on the base (the first section is
non-empty) and is unmarked on the head. (On the base, a `None` first section already hid a
second one; the input here is the one the base held.) What it should do: class the entries of
every section of that name — or read a duplicated section as `[decide]` — so a `[decide]` line
holds wherever the report puts it.
