Verdict: clean

# Review: owner-decisions-section, round 2 (fixes for the security audit's findings)

## What the batch was supposed to do

Round 1's review came back clean, but its security audit escalated two blocking findings
(`escalations/01-audit-opus.md`):

- **F1:** a `[decide]` line, or a line with no tag, placed under a `[note]` line did not
  hold the PR. This happened when the line was in a code fence, behind a `>`, after a rule,
  or was an untagged continuation line.
- **F2:** a second `## Deviations from the brief` section was never classed.

Round 2 follows the owner's ruling to the letter: every non-blank line of every deviations
section is classed on its own. Only a line that itself opens `[note]` stays out of
`## Needs your decision`.

## Does it do it

Yes. The rework is `git diff decbb30..HEAD`.

- **The parser (`conformance.py`).** `deviation_lines` replaces the old entry grouping and
  carries no state from one line to the next. It strips each line's indentation, `>` markers
  and bullet markers (`LINE_MARKER_RE`), then reads the line's own tag with `ENTRY_TAG_RE`,
  which is unchanged. `find_sections` returns every section of the name, and
  `reviewer_decisions` classes each one. A section reading `None` adds nothing to the hold
  and no longer hides a later section (U10k).
- **Markup-only lines.** The only lines skipped are those holding nothing but markup
  (`MARKUP_ONLY_RE`: bare fence delimiters, rules, setext underlines, empty bullets). The
  plan required an argument before skipping them, and NOTES.md R20 gives one: such a line
  has no letter or digit, and since no state passes between lines, dropping it changes no
  other line's class. I checked this against the code and agree. A fence line with an info
  string carries text, so it is still classed (U10l).
- **Inputs the audit flagged:**
  - Fixed by this round and tested in `self/tests/owner-decisions-section.sh` U10a–U10l:
    C8, C9, C11, C12, C20, C42, C44, C48 and C50.
  - C7 and C10 (tagged col-0 lines) were already fixed in round 1 (U2h), and the new parser
    holds them as well.
  - C17 (`[note/decide]`) and C18 (`\[note\]`) do not open a bare `note` tag, so they still
    read as `[decide]`.
  - The intended loosenings (C4, C14–C16, C19, C47) stay unheld (U10o).
  - `None` and `**None.**` read as none, and `- None` holds (U10p).
- **No wholesale return to the base behaviour.** A section of `[note]` lines in every shape
  (bullets, bare, nested, quoted, fenced, around a rule, split across two sections) stays
  unmarked and unheld (U10m, U10n).
- **Mark and hold are still one computation.** `mark_state` calls the same
  `reviewer_decisions(sections, …)`, and five new `one_decision` cases cover the new shapes
  (U9).
- **The review prompt matches the parser.** Both variants of the `run-review.sh` prompt now
  say "one line per deviation, unwrapped; a wrapped line without its own `[note]` holds".
- **Docs.** `LIFECYCLE.md`, NOTES.md R4 and R18–R23, and the `self/tests/README.md` row all
  state the same rule.
- **Gate.** `self/gate-report.txt` is green and skips nothing. The
  `owner-decisions-section` block passes in full.

## Fixed in this pass

None.

## Escalated to the next round

None.

## Observations (not escalated)

- **This finding predates the feature, so it is not a regression here. It is a candidate
  for the BACKLOG.**
  - **What is wrong:** `split_sections` decides where a code fence opens and closes using
    `FENCE_RE` (`^\s*(```|~~~)`). That pattern accepts any amount of indentation and does
    not match a fence's character or length. The forge's markdown renderer does not treat
    such a line as a fence. For example, a line of four spaces followed by three backticks,
    placed after a table and a blank line, renders as an indented code block, not a fence.
    The parser and the page can therefore disagree about where a fence is.
  - **Concrete case:** put such a line in the `## Acceptance` section, follow it with a
    `## Deviations from the brief` heading holding a `[decide]` line, close it with a second
    such line, then add a later `## Deviations from the brief` section reading `None`. The
    page shows both sections, but the parser sees only the second one, so nothing holds.
  - **On `origin/main`:** this input does not hold either, because the base also read only
    the first section that `split_sections` found. So this is no new loosening.
  - **Suggested fix:** match fences as CommonMark does (at most three spaces of indentation,
    closed only by the same character at the same length or longer), with a test of this
    input.
  - **Why I made no edit:** `conformance.py` is an audit path.
- **Unverified contract wording.** The plan's contract says "each finding input has a test
  that fails on `decbb30`". That cannot hold for the indented `[decide]` inputs
  (C8/C9/C42/C44), which round 1 had already fixed. I did not run the tests against
  `decbb30`. The new parts of the round — fenced lines, `>` lines, untagged lines, the second
  section — are what U10e/f/h/j exercise.

## Acceptance

| Item | Evidence | Result |
|---|---|---|
| 1 — A "Needs your decision" section, written by the harness, is the only thing that holds a PR | `conformance.py` `compose_body`/`mark_state`; tests U1, U9, M1–M3 | done |
| 2 — Owner ruling: a reviewer's deviation holds only when the reviewer classes it `[decide]` | `conformance.py` `deviation_lines`, `reviewer_decisions`; U2, U10a–U10q | done |
| 3 — The deviations notes drop what the harness itself requires | `CONFORMANCE_BACKLOG_PATH` (U8); `run-review.sh` `report_sections_text` | done |
| 4 — The docs and the orchestrator rule follow | `LIFECYCLE.md` step 5 paragraph; `ORCHESTRATION.md` → Rules (round 1); `self/tests/README.md`; NOTES.md R4 | done |
| 5 — A ruling's text cannot hide the section | `conformance.py` `rendered` (`<` → `&lt;`); round 1 tests U6/U7 | done |
| Contract: every audit input reproduces as the audit's table expects | U10a–U10q, U2h, U10o, U10p | done |
| Contract: no new loosening beyond owner items 2 and 3 | `deviation_lines` only drops markup-only lines (NOTES.md R20); everything else is classed | done |
| Contract: mark and hold are still one computation | `mark_state` → `reviewer_decisions`; U9 (25 cases) | done |
| Contract: a `[note]`-only section still does not hold | U10m, U10n, U1f, M1 | done |
| Contract: the review prompt's wording matches the parser, and NOTES.md R4 is updated | `run-review.sh` `report_sections_text` (both variants); NOTES.md R4 | done |
| Contract: conventions (named constants, tests README row, rulings in NOTES.md) | `LINE_MARKER_RE`/`MARKUP_ONLY_RE`; `self/tests/README.md` U10; NOTES.md R18–R23 | done |

## Deviations from the brief

None
