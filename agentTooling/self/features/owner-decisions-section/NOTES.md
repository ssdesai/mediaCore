# Notes: owner-decisions-section

Rulings the implementer made where `OWNER_BRIEF.md` left the choice open, each with its
reason. Built direct (`AGENT_DIRECT.md`); tests first, in
`self/tests/owner-decisions-section.sh`.

## Rulings

- **R1. One list, `decisions()`, in `conformance.py`.** It returns `[(reason, line)]` for
  the audit's open findings, the rulings and the reviewer's `[decide]` lines.
  `compose_body` writes the section from it; `mark_state` reads the section back from the
  composed body (anything but `None` is non-empty); `hold` composes the same body, asks
  `mark_state`, and prints the reasons of that same list. So #180's contract stands: the
  title (`pr.sh` → `deviations`) and the hold (`feature-close.sh` → `hold`) are one
  function over one body. `closing_parts`, `closing_block`, `add_closing_block` and
  `compose_body_without_acceptance` are gone.
- **R2. The section is always written, `None` included, for every report.** The owner brief
  says it "reads `None` when empty". Consequence: a report with no acceptance table is no
  longer passed through unchanged — the body opens with the section, and the report follows
  whole, its text before the first heading under `## Review verdict` (the heading the
  acceptance case already used). One layout, one code path: acceptance (if any), decisions,
  deviations notes (if any), the rest. Why not "unchanged when there is nothing to decide":
  a report could then carry its own `## Needs your decision` section that the mark would
  read and the hold would not.
- **R3. A report cannot write the section.** A `## Needs your decision` section in the
  report is kept under another heading (`REPORT_DECISIONS_HEADING`) and decides nothing; the
  harness's is the only section of that name in the body, and it stands before every
  section the report wrote except the acceptance table.
- **R4. What "a line" of the reviewer's section is: a line (round 2; R18–R21).** Every
  non-blank line of every deviations section is classed on its own, by its own text once its
  indentation, blockquote `>` markers and bullet markers are taken off
  (`deviation_lines`, `LINE_MARKER_RE`). Nothing is carried from one line to the next, so
  no line takes the class of the line above it. The tag is read at the line's start
  (`[decide]`, `**[note]**`, any case; `ENTRY_TAG_RE`, unchanged). Only `note` keeps a line
  out of the section: no tag, an unknown tag (`[info]`), and a sentence that merely starts
  `None` all read as `[decide]`. The section says of an untagged line that it carried no
  tag. A section with nothing to class under its heading is not `None` and holds, as it did
  on the base. *Round 1's rule — an entry is a top-level bullet or a paragraph with the
  lines under it, classed by its first line — is withdrawn:* it let a `[decide]` or untagged
  line ride on the `[note]` above it (the security audit's F1, inputs C7–C12, C20, C42,
  C44, C48).
- **R5. A missing deviations section holds beside an acceptance table even without an owner
  brief,** as the base did (`pr-body` wrote it in as missing and `pr.sh` marked it). The
  owner brief requires it only under an owner brief; nothing was loosened here.
- **R6. `[decide]` lines are copied, not moved.** The deviations notes are the reviewer's
  section as written, `[decide]` lines included; the section carries each as one collapsed
  line. The brief says "copied".
- **R7. The ruling line.** `item N. Conformance check: <answer>. Review: <answer>. Recorded
  by <provenance> (self-reported: …). Ruling: … Reason: … Ruled by: ….` — the harness's
  facts first, the row's free text last (owner item 5). The review's answer is the item's
  result in the report's acceptance table (`no row`, or `no acceptance table`). The fixed
  lead paragraph (`RULINGS_LEAD`) is gone; what it said is in each line.
- **R8. Escaping: `<` becomes `&lt;` in everything the section renders, inside a code span
  or not.** A cell cannot know whether it is inside a code span: a stray backtick in the
  Ruling cell pairs with one in the Reason cell on the same line, so "leave `<` alone inside
  matched backticks" can be made to leave a raw `<!--` outside one. Cost: a cell that quotes
  `<` in code shows `&lt;` there. `&` and `>` are left: neither can open a tag or a comment.
  It covers the ruling's four cells, the provenance, both answers (a conformance result is
  model text), each audit finding and each `[decide]` line. The acceptance table above the
  section has its `<!--` escaped too, since it stands before the section.
- **R9. What is not escaped, filed in `self/BACKLOG.md`.** The acceptance section is
  otherwise copied as written, so a heading the parser does not read as one (an indented
  ATX heading, a setext heading) can draw a look-alike above the harness's section; and the
  deviations notes and the rest of the report are copied unescaped, so a `<!--` there hides
  later sections (never the decisions section). Neither moves the mark or the hold.
- **R10. Audit findings: one line per finding.** A row of the findings table becomes its
  header's `name: cell` pairs; any other non-blank line stands as it is. Every row of the
  `## Findings` section is listed, as the base listed the whole section — not only the rows
  classed `blocking`. Findings text that yields no line (a table with no row) is listed
  whole, so text the close handed over never holds nothing.
- **R11. The BACKLOG file: said in the prompt and enforced in the helper.** The conformance
  prompt tells the check not to list it; `out_of_scope` drops a line naming the path in
  `CONFORMANCE_BACKLOG_PATH`, which `run-review.sh` (for the summary's count) and
  `feature-close.sh` (for the body) export — the path from the git toplevel, as a diff names
  it (`backlog_path_from_top`, `BACKLOG_REL`). The file stays in the diff the check reads: a
  BACKLOG edit can be evidence for an item. An environment variable because `pr.sh` calls
  `pr-body` with fixed arguments and may not change.
- **R12. `pr.sh` is untouched, both copies, version 8.** Its `mark` line and header still
  say the deviations section marks the PR; nothing reads those words; filed in
  `self/BACKLOG.md` for the next version bump.
- **R13. The three hold reasons keep their strings** (`open audit findings`, `ruled items`,
  `the review's deviations`): the close's `skip` line and #180's tests read them, and the
  third still names where the line came from. They now print in the section's order.
- **R14. `mark_state` on a body with no decisions section** (not composed by `pr-body`, or
  one whose acceptance table opened a code fence over the section) falls back to the
  reviewer's lines of that text, where a missing deviations section holds beside an
  acceptance table or under an owner brief. So `deviations <raw report>` still answers, and
  the fenced case reads as held.
- **R15. Order in the section:** audit findings, rulings, reviewer lines — most serious first.
- **R16. The prompts.** Both report-section texts ask for the tag, define `[decide]` in the
  owner's words, say an untagged line reads as `[decide]`, and say what the section is not
  for. The owner-brief variant adds that a ruled item's acceptance row is still the
  reviewer's to judge: no prompt says a ruling means "do not judge".
- **R17. The orchestrator rule** (`ORCHESTRATION.md` → Rules) is its own bullet: the section
  put to the owner verbatim, the owner's typed word in the orchestrator's own session, a
  notes-only PR merged under the standing rule with its notes quoted in the record.

### Round 2 — the rework of the security audit's findings (`escalations/01-audit-opus.md`)

- **R18. A wrapped line under a `[note]` holds unless it opens `[note]` itself (C12).** The
  audit left this to the owner: hold, "as the ruling's words say", or rule that a wrapped
  continuation belongs to its entry. No such ruling exists, so the ruling's literal words
  stand — "A line with neither tag reads as `[decide]`". The cost is a wrapped note that
  holds a PR it need not have; the review prompt now asks for one deviation per line,
  unwrapped, and says a further line without its own `[note]` holds. The other reading
  cannot be had safely anyway: nothing in the text tells the wrapped rest of a note from a
  separate untagged deviation written under it.
- **R19. Lines in a code fence, behind `>`, or indented are classed like any other** (C11,
  C20, C8, C9, C42, C44): the markers are stripped and the line's own tag decides. The
  classing keeps no fence state at all, so there is no fence to open, leave unclosed or
  nest in order to move a line out of the classing.
- **R20. A line of markup alone is skipped, not held** — a bare fence delimiter, a `---` /
  `***` / `___` rule, a setext underline, an empty bullet (`MARKUP_ONLY_RE`: only
  backticks, tildes, `*`, `_`, `=`, `-` and whitespace once the markers are off). The
  brief allowed either, holding being the default, and skipping only if it cannot hide
  content. It cannot: such a line holds no letter or digit, so it states nothing itself,
  and since no state passes between lines its absence changes no other line's class — the
  line after a `---` (C48) and the lines inside a fence (C11) are classed all the same.
  Holding them would mark every PR whose reviewer put a code sample of `[note]` lines or a
  rule in the section, for a line with nothing to decide. What is NOT skipped: a fence line
  with an info string (`` ``` [decide] x ``, which renders invisibly) — it carries text, so
  it is classed and, never opening `[note]`, holds (U10l). A section holding only markup
  lines says neither `None` nor anything else and holds as an empty one (U10q).
- **R21. Every deviations section is classed (F2, C50); `None` is judged per section.**
  `find_sections` returns all of them and `reviewer_decisions` walks each: a section reading
  `None` adds nothing and hides nothing, so `None` in the first no longer hides a `[decide]`
  in the second — a case the base did not hold either (U10k), tightened here because the
  rule "a `[decide]` line holds wherever the report puts it" has no first-section
  exception. The notes are still written from the first section, and a later one is copied
  below under its own heading, as before; neither decides anything. `- None` still holds
  (C40), `None` and `**None.**` still read as none (C1, C39).
- **R22. A `[decide]` line wrapped over several lines yields one section line per line,**
  the later ones marked as carrying no tag. Joining them would need the entry notion R4
  withdrew; all of them hold either way, and the prompt asks for unwrapped lines.
- **R23. Mark and hold are still one computation.** `reviewer_decisions` lost its
  `report_text` argument (it reads the sections it is given) and is still called from
  `decisions` for the composed body and from `mark_state`'s fallback; `cmd_hold` is
  untouched.

## Existing tests whose expectations changed

No assertion was weakened; each moved with what the owner brief changes.

- `self/tests/held-pr-no-merge-request.sh` **U1c**: out-of-scope files alone now read `none`
  (item 2: they are notes).
- `self/tests/brief-conformance.sh`: **K2c** (three headings, the decisions section second);
  **U1k** (out-of-scope files alone: `deviations` says `none`, item 2); **U1l** (a report
  with no acceptance table is no longer passed through: R2); the **P1** block (the findings
  are an `audit finding` line of the decisions section, not text under a lead line in the
  deviations section — item 1; the "byte for byte the report" check became "the section
  reads `None`, unmarked, every report line kept" — R2). K2e and N2b pass unchanged: their
  deviation is untagged, which holds.
- `self/tests/owner-brief-scope.sh`: **U5c, U5i, U5j, U5k, U5d, U5f, K2c, K2g, K2h, R2e,
  R2g, A1e, A1f** read the ruling's line from the decisions section, where the check's
  answer and the provenance now stand before the ruling's cells (items 1 and 5). U5d also
  asserts the deviations notes still read `None`.
- `self/tests/owner-decisions-section.sh` **M4f**, after its own first commit: the close
  appends a `## Rounds` table, which the expected heading list now names.
- `self/tests/owner-decisions-section.sh` **U1f**, in round 2: it no longer expects a
  `[note]` wrapped onto an untagged second line to be unheld. That is the audit's C12, and
  U10g now asserts it holds (R18) — a tightening, the one expectation round 2 moved.

## Checked by hand, not a test

- A differential run of `hold` on `origin/main`'s `conformance.py` against this one, over
  2,484 generated cases (five report shapes × thirty deviations bodies × no / clean / stray
  conformance report × no input, a ruling, a ruling with empty cells, six shapes of audit
  findings): the head is looser than the base in 96 cases, every one of them a `[note]`-only
  section or out-of-scope files alone with nothing else to decide; in no case do the head's
  `hold` and its mark (`deviations` of the composed `pr-body`) disagree, and none leaves a
  raw `<!--` at or above the decisions section. It found one real gap, since closed and
  tested (U2g): a deviations section with nothing under its heading held on the base and
  did not here.

- Round 2: the audit's fifty inputs C1–C50 re-run from a scratch driver (`hold`, and
  `deviations` of the composed `pr-body`) against the round-2 tree, `decbb30` and
  `origin/main`, with eighteen more probes (a tilde fence, a nested quote, an HTML comment
  line, a table row, a `###` line, `\r` / form feed / U+2028 as the line break, a bullet
  with no space, an unclosed fence running into the next section). Every finding input
  (C7–C12, C20, C42, C44, C48, C50) holds; C4, C14–C16, C19, C32, C33, C47 stay unheld;
  every other input keeps the audit's head result; nothing is looser than `decbb30`; hold
  and mark agree in all sixty-eight.

## Not done here

- The whole gate is the coordinator's by `AGENT_DIRECT.md`; this brief asked for one run at
  the end, and its verdict is in `CHECKPOINT.md`.
- This feature changes `conformance.py`, `run-review.sh`, `feature-close.sh`,
  `plan-runner-roots.sh`, `self/gate.sh` and `hooks/README.md`, all audit paths, so its
  review round owes a security audit. The intended loosenings are item 2 (a `[note]`-only
  section and out-of-scope files no longer mark or hold) and item 3 (the BACKLOG file out of
  the out-of-scope notes). Everything else is at least as strict as the base.
