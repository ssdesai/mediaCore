#!/usr/bin/env python3
"""The brief-conformance helper (self/features/brief-conformance-checks/, rulings R2-R6, R13).

One parser for the three report shapes the owner's-brief checks read, so the runner, the
close and pr.sh agree on what a table row or a deviations section is. EXECUTED, never
imported: run-review.sh, feature-close.sh and templates/plans/pr.sh (self/pr.sh) call it,
and it is an audit path (plan-runner-roots.sh -> AUDIT_TOOLING_PATHS) because the close
refuses on what it prints. Pure standard library; reads files, writes stdout.

Subcommands (stdout; problems and diagnostics on stderr):

  items <owner-brief>
      One `<id><TAB><title>` line per owner-brief item TO JUDGE (R3, R17;
      self/features/owner-brief-scope/). The items: every markdown heading whose text starts
      with a number and `.` or `)` is item <number>; with no such heading, every top-level
      (column 0) numbered list item is, numbered BY POSITION as a renderer numbers it (the
      list's first number, then +1 — a list ends at a heading, a column-0 fence, or a
      column-0 line after a blank one), titled by its opening bold span or else its line,
      emphasis markers removed; a brief with neither is one item, id `1`. Headings win when
      both exist. Nothing inside a code fence is an item. Two items with one id refuse the
      brief. The items to judge are the ones the brief's Scope section lists as owned (every
      item when it has no Scope section). An owner ruling takes no item out of them: a ruled
      item is judged like any other, and only the close reads the rulings (check-close).
  scope <owner-brief>
      One `<id><TAB><class><TAB><title>` line per item, class `owned`, `not owed` or
      `process`. The Scope section is a heading, at any
      level, whose text is `Scope` (a parenthesis may follow), up to the next heading. In it
      three top-level bullets (indented at most three spaces, where a renderer still shows
      them at the top level), each exactly once, open with the labels `Owned`, `Not owed` and
      `Process` (or `Process items`; any case, bold or not, a colon after or not). A bullet
      names its items by id: its text is split at commas, semicolons, dashes (`—`, `–`), the
      word `and` and sentence ends, and every piece that is a bare number is an id; anything
      else is prose. Every item sits in exactly one list and at least one is owned; a brief
      with no numbered item is one item, the whole request, owned without being named.
      A fourth bullet is optional, `Round budget` (round-budget below). A line of the section
      — or the heading that ends it — that carries one of the four labels and a colon-like
      character without being such a bullet refuses the brief: it would render as a list the
      parser never read. Read fail-closed (decoy_text; self/features/conformance-parser-
      hardening/, item 3): in NFKC, case-folded, with format characters, HTML tags, task
      markers, emphasis marks, code quotes, table pipes, `#`s and backslashes taken off — a
      numbered item, a paragraph, a nested or quoted bullet, a fullwidth colon, `<b>Owned:</b>`,
      a zero-width space in the label, `*Owned:*`, a table row, a heading, a task item and
      an escaped list marker all refuse.
      A code fence, here and in `items` and every section parser, is one CommonMark reads
      (fence_step): three or more backticks or tildes at most three spaces in, closed only by
      the same character at least as long with nothing after it.
      Exit 5, every item printed as owned, when the brief has no Scope section.
  round-budget <owner-brief>
      `<cap><TAB><extra>` when the brief's Scope section declares a round budget
      (`- **Round budget:** cap 3, extra 2.` — the bullet's two numbers, in that order: the
      last round that needs nothing, and how many docs-only or merge-only rounds past it the
      owner approves in advance; self/features/conformance-carry-forward/), nothing when it
      declares none. run-review.sh reads it before a pass and decides from git whether a
      round past the cap is covered (plan-runner-roots.sh, round_rework_uncovered). A bullet
      with any other count of numbers, a cap below 1 or above ROUND_BUDGET_MAX_CAP, or
      more than ROUND_BUDGET_MAX_EXTRA extra rounds refuses the brief, here and in `scope` and `items`.
  rulings <rulings-file>
      One `<id><TAB><ruling><TAB><reason><TAB><ruled by>` line per row of the table under
      `## Rulings` (header `| Item | Ruling | Reason | Ruled by |`): the owner's recorded
      rulings on items. A missing table, a row with an empty ruling, reason or ruled-by cell,
      or an item ruled twice refuses the file.
  table <report> <heading>
      The table under `## <heading>` as `<id><TAB><result><TAB><evidence>` lines, result
      normalised to `done`, `partial`, `not done`, or `unknown:<raw>` for anything
      else (R4).
  check-close --owner-brief <f> --review <f> --conformance <f> [--rulings <f>]
              [--tracked <f> [--bookkeeping <f>] --round <report> <changed> [--round ...]]
              [--carried-out <f>]
      One problem per line, naming the row or the disagreement (R11); nothing when the
      review's acceptance table, its deviations section and the conformance report agree
      that every item the close holds to `done` is done. It holds every owned item to it
      but the ones a ruling names: an item the Scope lists as not owed or process, and an
      owned item a ruling names, is no reason to refuse whatever either table says of it,
      and needs no row. In the REVIEW's table that covers only the item's OWN row — a first
      cell that is the item's id alone, or its id and its title (`3`, `3 — Measure the
      fleet`): the table also holds the review's own acceptance lines, and one that merely
      opens with the same number (`3. plan line: gate green`) is refused like any other row
      that is not done. A rulings file that `rulings` would refuse, or that names an id the
      brief does not define, is a problem.
      A conformance downgrade is no disagreement when nothing under it changed
      (self/features/conformance-carry-forward/). `--tracked` lists the paths tracked at the
      judged head; each `--round`, newest first, is an earlier round's conformance report
      and the paths changed since the tree that round judged (NUL- or newline-separated). An
      item is carried forward as done, with a `carried` line on stderr (and one line in the
      `--carried-out` file, which pr-body lists as a note through CONFORMANCE_CARRIED), when
      all of these hold: the review says done now; the newest earlier round that marked it
      done named a tracked file in its evidence; and no evidence for the item, from that
      round through this one, is about a path changed since that round. "About" is
      deliberately broad: the path, its file name, its module stem or a folder holding it,
      compared in NFC with `<folder>/.` read as `<folder>/`. Evidence holding any of `*?[{`
      carries nothing. `--bookkeeping` lists the feature directory's bookkeeping
      (`<feature-rel>/<member>`, one per line; the close leaves it out of `--tracked` and of
      every changed list), and evidence naming an entry — whole, or a tail of it from a later
      path component standing where no path character precedes it — carries nothing
      (self/features/conformance-parser-hardening/, item 4). Everything else stands, so a
      genuinely new gap still fails closed.
      `--round` without `--tracked` is a usage error.
  pr-body <report> [--conformance <f>]
      The PR body (R13; self/features/owner-decisions-section/): `## Acceptance` first when
      the report has one, then `## Needs your decision`, then `## Deviations from the
      brief` (the notes), then the rest of the report in its order, the text before its
      first heading under `## Review verdict`. The decisions section is COMPOSED HERE, from
      inputs, and never copied from the report — a section of that name the report wrote
      itself is re-headed and decides nothing. It reads `None`, or holds one line per thing
      the owner has to decide, tagged by kind:
        `audit finding`    each finding of the file AUDIT_OPEN_FINDINGS names (the security
                           audit's findings, its round cap reached);
        `ruling`           each row of the rulings file OWNER_RULINGS names: the conformance
                           check's ACTUAL answer for the item (its result in --conformance's
                           table, `no row`, or that no report was given), the review's own
                           (its acceptance row), the provenance of the commit that last
                           wrote the file (OWNER_RULINGS_PROVENANCE, labelled self-reported)
                           and only then the ruling, its reason and who ruled;
        `reviewer: decide` each entry of the report's deviations section the reviewer did
                           not class `[note]` — one that opens `[decide]`, with no tag, or
                           with any other — and a deviations section that is missing beside
                           an acceptance table or under an owner brief (which is what
                           --conformance says).
      Every cell, finding and line it renders has `<` escaped, so HTML in none of them can
      hide the section or what follows. The acceptance section is its heading and its table
      rows alone, a `<` outside a code span escaped in them (render_acceptance), so nothing
      written there can draw a look-alike of the section above it; and every `<!--` the
      report wrote is escaped wherever the body carries it — the rows, the notes, the
      verdict, every other section (self/features/conformance-parser-hardening/, item 2).
      The notes are the report's deviations section as written — `[note]` entries
      and `[decide]` ones alike — and the conformance report's out-of-scope files (R12),
      without the repo's BACKLOG file when CONFORMANCE_BACKLOG_PATH names it: the lifecycle
      requires that file of every feature — and the items the close carried forward, one
      line each from the file CONFORMANCE_CARRIED names. Notes hold no PR.
  deviations <body> [--owner-brief-present]
      `none` or `non-empty` (R5, R17): whether the body's `## Needs your decision` section
      holds anything — THE decision whether pr.sh titles the PR `[deviations]`. A body with
      no such section (one `pr-body` did not compose) is decided as `pr-body` would decide
      the reviewer's lines of that text, where a missing deviations section reads as
      non-empty beside an acceptance table, or when told the feature has an owner brief
      (`--owner-brief-present`; the reason on stderr either way).
  hold <report> [--conformance <f>]
      Whether the PR for <report> WAITS FOR THE OWNER, which is whether pr.sh marks it
      (self/features/held-pr-no-merge-request/): `none`, or one line per reason — `open
      audit findings`, `ruled items`, `the review's deviations` (a `reviewer: decide`
      line) — for the kinds of line in the decisions section. It composes the body
      `pr-body` composes from the same arguments and environment and reads it with the
      function `deviations` reads it with — told of an owner brief exactly when
      --conformance is given, as pr.sh tells it — so the mark and the hold are one decision.
      feature-close.sh asks it before the merge request and sends none unless the answer is
      `none`; any failure prints nothing.
  summary --owner-brief <f> --conformance <f>
      One line counting the conformance report's verdicts on the items to judge and its
      out-of-scope files, then how many items the Scope leaves unjudged, when there are any.

Exit codes: 0 success (check-close: no problem; table: a table was found); 1 check-close
found a problem; 2 usage, or a file that cannot be read; 3 table: the section or its table
is missing; 4 the owner brief or the rulings file is refused, each problem on stderr; 5
scope: the brief has no Scope section.
"""
import os
import re
import sys
import unicodedata

# The security audit's open findings (self/features/audit-stopping-rule/): feature-close.sh
# exports AUDIT_OPEN_FINDINGS, a file holding the audit report's `## Findings` section, only
# when the audit round cap was reached with the audit still escalated. pr-body then writes
# one `audit finding` line per finding into the decisions section — a table row as its
# header's `name: cell` pairs, any other line as it stands — so pr.sh marks the PR
# `[deviations]`. Text that yields no line at all (a table with no row) is listed whole
# under AUDIT_UNREADABLE: findings the close handed over are never silently nothing.
AUDIT_OPEN_FINDINGS_ENV = "AUDIT_OPEN_FINDINGS"
AUDIT_FINDING_LINE = "open at the audit round cap, yours to rule on at the merge — %s"
AUDIT_CELL = "%s: %s"
AUDIT_CELL_SEPARATOR = "; "
AUDIT_UNREADABLE = "the audit's findings section, which holds no finding this could read: %s"

# Exit codes
EXIT_OK = 0
EXIT_PROBLEMS = 1
EXIT_USAGE = 2
EXIT_NO_TABLE = 3
EXIT_REFUSED = 4
EXIT_NO_SCOPE = 5

# The owner's rulings at the close (self/features/owner-brief-scope/): feature-close.sh
# exports OWNER_RULINGS, the feature's rulings.md as git holds it, when it has rows, and
# OWNER_RULINGS_PROVENANCE, one line naming the commit that last wrote that file (short sha,
# subject, author, its Claude-Session trailer). pr-body then writes one `ruling` line per row
# into the decisions section: what the conformance check and the review actually answered for
# the item and that provenance FIRST, the row's own free text last, so nothing a cell holds
# can stand in front of them (self/features/owner-decisions-section/, owner item 5). A ruling
# is a row in a tracked file, which the harness cannot tie to the owner, and a commit's
# subject, author and trailer are whatever its writer typed: the line says both.
OWNER_RULINGS_ENV = "OWNER_RULINGS"
OWNER_RULINGS_PROVENANCE_ENV = "OWNER_RULINGS_PROVENANCE"
RULING_LINE = ("item %s. Conformance check: %s. Review: %s. Recorded by %s (self-reported: the "
               "harness cannot tell who wrote the file — confirm this ruling is yours). "
               "Ruling: %s. Reason: %s. Ruled by: %s.")
RULING_RESULT_QUOTE = "`%s`"
RULING_NO_CONFORMANCE_REPORT = "no report was given"
RULING_NO_ACCEPTANCE_TABLE = "no acceptance table"
RULING_NO_PROVENANCE = "a commit this listing was not told: no provenance given"
RULINGS_FLAG = "--rulings"

# The hold (self/features/held-pr-no-merge-request/): what `hold` prints for a PR nothing
# holds, and the reason it prints for each kind of line in the decisions section —
# feature-close.sh repeats them in its `skip` line (its HOLD_NONE_WORD is the first)
HOLD_NONE = "none"
HOLD_RULED = "ruled items"
HOLD_AUDIT = "open audit findings"
HOLD_DEVIATIONS = "the review's deviations"

# The decisions section (self/features/owner-decisions-section/): its heading, what it reads
# when empty, the shape of a line and the tag of each kind — and the heading a section of
# that name the REPORT wrote is given instead, so the harness's is the only one
DECISIONS_HEADING = "Needs your decision"
DECISIONS_NONE = "None"
DECISION_LINE = "- **%s** — %s"
KIND_AUDIT = "audit finding"
KIND_RULING = "ruling"
KIND_REVIEWER = "reviewer: decide"
REPORT_DECISIONS_HEADING = ("The review report's own section of that name (it decides nothing: "
                            "the harness's is above)")
# The reviewer's classing of a deviations line (owner item 2: "A line with neither tag reads
# as `[decide]`"): the tag that opens it. Only TAG_NOTE keeps a line out of the decisions
# section; no tag, or any other, reads as TAG_DECIDE. EVERY line of EVERY deviations section
# is classed on its own, by its own text — what is left once its indentation, blockquote
# markers and bullet markers (LINE_MARKER_RE, one marker per match) are taken off — wherever
# it stands: under another line, in a code fence, behind a `>`. No line inherits the class
# of the line above it, so a wrapped line that does not open `[note]` itself holds. The one
# line that is not classed is a line of markup alone (MARKUP_ONLY_RE: a bare fence
# delimiter, a `---` or `***` rule, a setext underline, an empty bullet): it holds no
# letter or digit, so it says nothing, and leaving it out changes no other line's class.
TAG_DECIDE = "decide"
TAG_NOTE = "note"
ENTRY_TAG_RE = re.compile(r"^(?:\*\*|__|`)?\[\s*([^\[\]]*?)\s*\](?:\*\*|__|`)?\s*[:—–-]?\s*")
LINE_MARKER_RE = re.compile(r"^(?:\s+|>|(?:[-*+]|\d+[.)])(?=\s))")
MARKUP_ONLY_RE = re.compile(r"^[`~*_=\s-]*$")
UNTAGGED_NOTE = "%s (no `[decide]` or `[note]` tag opens this line, so it is read as `[decide]`)"
DEVIATIONS_MISSING_DECISION = ("the review report has no `## Deviations from the brief` section, "
                               "so nothing in it was classed: read the report before merging")
DEVIATIONS_EMPTY_DECISION = ("the review report's `## Deviations from the brief` section is empty "
                             "— it says neither `None` nor anything else: read the report "
                             "before merging")
# What the section may never carry raw, and what stands in its place: an HTML tag or comment
# opener in a rendered cell would hide the rest of the body on the forge
HTML_OPEN = "<"
HTML_OPEN_ESCAPED = "&lt;"
COMMENT_OPEN = "<!--"
COMMENT_OPEN_ESCAPED = "&lt;!--"
# The acceptance table as the body renders it (render_acceptance): a row opens with a pipe,
# a cell ends at a pipe no backslash escapes, a table opens with a header and a delimiter
# row, and a code span is a run of backticks closed by a run of the same length
TABLE_PIPE = "|"
TABLE_HEAD_ROWS = 2
CELL_SPLIT_RE = re.compile(r"(?<!\\)\|")
BACKSLASH = "\\"
BACKTICK_RUN_RE = re.compile(r"`+")
# The repo's BACKLOG file, as the conformance report's out-of-scope lines would name it (its
# path from the repository's top): feature-close.sh and run-review.sh export it, and
# out_of_scope leaves that file out — the lifecycle requires it of every feature (item 3)
BACKLOG_PATH_ENV = "CONFORMANCE_BACKLOG_PATH"
OUT_OF_SCOPE_PATH_RE = re.compile(r"^\s*(?:[-*+]\s+)?`?([^\s`]+)`?")
CURRENT_DIR_PREFIX = "./"
CONFORMANCE_FLAG = "--conformance"
RULINGS_HEADING = "Rulings"
RULING_CELLS = 4  # item, ruling, reason, ruled by

# The Scope section (self/features/owner-brief-scope/)
SCOPE_HEADING_RE = re.compile(r"^#{1,6}\s+scope\b\s*(\(.*\))?\s*#*\s*$", re.IGNORECASE)
ANY_HEADING_RE = re.compile(r"^#{1,6}\s")
# A top-level bullet: at column 0 or indented at most three spaces, which a markdown
# renderer still shows at the top level (four is a nested item or a code block). Reading only
# column 0 let an indented `  - **Owned:** 1, 2.` show in the rendered brief beside a
# column-0 list the parser read alone (security audit 01, X1).
SCOPE_BULLET_RE = re.compile(r"^ {0,3}[-*+]\s+(.*)$")
SCOPE_LABEL_RE = re.compile(r"^(owned|not owed|process|round budget)(?:\s+items)?\b\s*:?\s*(.*)$",
                            re.IGNORECASE)
SCOPE_ID_SPLIT_RE = re.compile(r",|;|—|–|\band\b|\.(?=\s|$)")
BARE_NUMBER_RE = re.compile(r"^\d+$")
SCOPE_OWNED = "owned"
SCOPE_NOT_OWED = "not owed"
SCOPE_PROCESS = "process"
SCOPE_LISTS = (SCOPE_OWNED, SCOPE_NOT_OWED, SCOPE_PROCESS)
SCOPE_SPELLING = "`- **Owned:** 1, 2.`, `- **Not owed:** 3.`, `- **Process:** 4.`"

# Item enumeration (R3)
ITEM_HEADING_RE = re.compile(r"^#{1,6}\s+(\d+)[.)]\s*(.*?)\s*#*\s*$")
ITEM_LIST_RE = re.compile(r"^(\d+)[.)]\s+(.*?)\s*$")  # column 0 only: nested items are not owner items
BOLD_OPEN_RE = re.compile(r"^(\*\*|__)(.+?)\1")
EMPHASIS_RE = re.compile(r"\*\*|__")
FALLBACK_ITEM_ID = "1"
FALLBACK_ITEM_TITLE = "the owner's request"
# A code fence as CommonMark reads one (fence_step): it opens at an indent of at most three
# spaces with three or more backticks (an info string holding no backtick after them) or
# three or more tildes, and closes only with a run of the same character at least as long,
# at most three spaces in, with nothing but whitespace after it. A tab is no such indent.
FENCE_OPEN_RE = re.compile(r"^ {0,3}(`{3,}(?=[^`]*$)|~{3,})")
FENCE_CLOSE_RE = re.compile(r"^ {0,3}(`{3,}|~{3,})[ \t]*$")

# Report shapes (R4-R6)
ACCEPTANCE_HEADING = "Acceptance"
DEVIATIONS_HEADING = "Deviations from the brief"
CONFORMANCE_HEADING = "Conformance"
OUT_OF_SCOPE_HEADING = "Out of scope"
SECTION_RE = re.compile(r"^##\s+(.*?)\s*#*\s*$")
HEADER_FIRST_CELL = "item"
ROW_ID_RE = re.compile(r"^`?(\d+)(?=$|[\s.:)`—–-])")
# An owner item's OWN row in the review's acceptance table (security audit 01, finding C):
# its first cell, emphasis and code marks removed, is the item's id and then nothing, or a
# separator and the item's title (`3`, `3 — Measure the fleet`, `3. Measure the fleet`). The
# table also holds the review's own acceptance lines, and one that opens with a number is
# NOT the item of that number.
OWN_ROW_RE = re.compile(r"^(\d+)\s*[.):—–-]?\s*(.*)$")
ROW_MARKS_RE = re.compile(r"\*\*|__|`")
OWN_ROW_HINT = ("it opens with the number of item %s, which the close does not hold to done, "
                "but is not that item's own row (`%s` alone, or `%s — %s`) — the row of an "
                "acceptance line of the review's own opens with a word, never a number")
SEPARATOR_CELL_RE = re.compile(r"^:?-+:?$")
RESULT_DONE = "done"
RESULT_PARTIAL = "partial"
RESULT_NOT_DONE = "not done"
RESULT_UNKNOWN_PREFIX = "unknown:"
RESULT_NOISE = "`*_. "
NONE_WORD = "none"
NONE_NOISE = "`*_. \t"
DEVIATIONS_NONE = "none"
DEVIATIONS_NON_EMPTY = "non-empty"
OWNER_BRIEF_PRESENT_FLAG = "--owner-brief-present"
DEVIATIONS_MISSING_NOTE = "the review report has no '## Deviations from the brief' section"
DEVIATIONS_MISSING_BODY = ("Section missing from the review report, which is listed under "
                           "`## Needs your decision` above.")
PREAMBLE_HEADING = "Review verdict"
OUT_OF_SCOPE_LEAD = "Files the conformance check could not tie to an owner item:"
NO_ITEM_ROW = "no row"
PIPE_ESCAPE = "\\|"
PIPE_PLACEHOLDER = "\x00"

# Carry-forward (self/features/conformance-carry-forward/): `--tracked <file>` (the paths
# tracked at the judged head) and `--round <report> <changed>` per earlier round, newest
# first. Evidence is matched against those path lists as text, never parsed for paths, so an
# absolute, `~`, spaced, non-ASCII, extensionless or dotted name is still seen.
TRACKED_OPTION = "--tracked"
ROUND_OPTION = "--round"
CARRIED_OUT_OPTION = "--carried-out"
# The feature directory's bookkeeping (plan-runner-roots.sh's CONFORMANCE_BOOKKEEPING, one
# `<feature-rel>/<member>` per line): no change list carries it, so evidence naming it
# carries nothing (bookkeeping_patterns). A member ending `/` is a directory; a `*` is a
# wildcard within one path component; a tail of the entry counts only where no path
# character stands before it
BOOKKEEPING_OPTION = "--bookkeeping"
BOOKKEEPING_WILDCARD = "*"
BOOKKEEPING_WILDCARD_RE = r"[^/\s]*"
BOOKKEEPING_BEFORE = r"(?<![\w./-])"
PATH_SEPARATOR = "/"
EXTENSION_DOT = "."
NUL = "\0"
PATH_LIST_TRIM = "\n\r"
PATH_LIST_DECODE_ERRORS = "surrogateescape"
# A name stands alone when no name character touches it on either side
WORD_BEFORE = r"(?<![\w-])"
WORD_AFTER = r"(?![\w-])"
# A folder written `<folder>/` and ending there (a following name means a file inside it)
FOLDER_AFTER = r"(?![\w.-])"
# Evidence holding a glob or brace character carries nothing (the owner's ruling, 2026-11-21):
# matching every pattern spelling (`*.sh.`, `*.{sh,py}`, …) found new gaps each audit round
GLOB_FAIL_CHARS = "*?[{"
# The same for a spelling that renders as another name (this feature's audits 01 and 02): a
# Markdown backslash escape, an HTML character reference, an HTML tag or comment
RENDER_FAIL_CHARS = "\\&<>"
CARRY_FAIL_CHARS = GLOB_FAIL_CHARS + RENDER_FAIL_CHARS
# Beyond those, a carry rests on plain text only — an allowlist, since each list of invisible
# characters missed some: printable ASCII, a tab or a newline, and outside ASCII a cased
# letter, a dash, a curly quote or a maths sign (an arrow). A combining mark, a format or
# control character, a blank-rendering letter and every script without case carry nothing.
PLAIN_ASCII_FIRST = " "
PLAIN_ASCII_LAST = "~"
PLAIN_WHITESPACE = "\t\n"
PLAIN_UNICODE_CATEGORIES = frozenset(("Ll", "Lu", "Lt", "Pd", "Pi", "Pf", "Sm"))
# A code quote with a name character on both sides opens or closes a span mid-name
# (`` `hooks/fr`ob.sh `` renders `hooks/frob.sh`)
CODE_QUOTE_MID_NAME_RE = re.compile(r"[\w./~-]`+[\w./~-]")
# An anchor is a tracked file named whole, delimited on both sides (audit 02: a list of what
# may NOT follow kept missing `~`, `,v`, `+old`). Before its path or file name: the start,
# whitespace or an opening bracket or quote — never a `/`, so a path under any prefix
# (absolute, or `xdocs/other.md`) is another file and anchors nothing. After it: closing brackets, quotes,
# commas and semicolons, then at most a sentence's full stop or colon, then whitespace or
# the end; or a `:12`, `:12-14` line suffix ending the same way.
ANCHOR_BEFORE = r"""(?<![^\s('"])"""
ANCHOR_CLOSE = r"""[)\]'",;]*"""
ANCHOR_AFTER = (r"(?=" + ANCHOR_CLOSE + r"[.:]?(?:\s|$)|:\d[\d,:-]*" + ANCHOR_CLOSE
                + r"\.?(?:\s|$))")
# Evidence and path lists are compared in one Unicode form, and `<folder>/.` reads as `<folder>/`
UNICODE_FORM = "NFC"
CURRENT_FOLDER_RE = re.compile(r"/\.(?=/|[^\w.-]|$)")
CODE_QUOTE = "`"
CARRIED_NOTE = ("carried  owner item %s (%s): conformance said done in an earlier round and says "
                "%s now, and nothing its evidence is about (%s) changed since — carried forward as done")
# The same carry as the PR's notes list it: feature-close.sh exports CONFORMANCE_CARRIED, the
# file check-close wrote under --carried-out, and pr-body lists its lines under CARRIED_LEAD
CARRIED_ENV = "CONFORMANCE_CARRIED"
CARRIED_LINE = ("- item %s (%s): the conformance check says `%s` this round and said `done` in an "
                "earlier one; nothing its evidence names (%s) has changed since")
CARRIED_LEAD = ("Carried forward by the close — a conformance `done` does not regress on "
                "unchanged evidence:")
ANCHOR_SEPARATOR = ", "

# The round budget (self/features/conformance-carry-forward/): an optional Scope bullet,
# `- **Round budget:** cap 3, extra 2.` — its two numbers are the cap and the extra rounds.
# "A small budget" is the owner's word, so more than ROUND_BUDGET_MAX_EXTRA refuses the brief.
SCOPE_ROUND_BUDGET = "round budget"
ROUND_BUDGET_NUMBER_RE = re.compile(r"\d+")
ROUND_BUDGET_NUMBERS = 2  # the cap, then the extra rounds
ROUND_BUDGET_MIN_CAP = 1
ROUND_BUDGET_MAX_EXTRA = 3
# A cap no feature reaches would turn the budget off (and overflow the shell's arithmetic)
ROUND_BUDGET_MAX_CAP = 20
ROUND_BUDGET_SPELLING = "`- **Round budget:** cap 3, extra 2.`"
ROUND_BUDGET_LINE = "%d\t%d"
# A Scope line that carries a label and a colon-like character without being a top-level
# bullet the parser read (owner-brief-scope's audit X6/X7; conformance-carry-forward's audit
# D6-D14), and the heading that ends the section: the line is read in NFKC, case-folded,
# with its format characters (category Cf), HTML tags, task markers and every emphasis mark,
# code quote, table pipe, heading `#` and backslash taken off, then its indentation,
# blockquote markers and list markers; a label word standing anywhere in what is left, a
# colon-like character after it, refuses the brief, which fails closed on a spelling that
# renders as a label list the parser never read
SCOPE_DECOY_MARKER_RE = re.compile(r"^(?:\s+|>|(?:[-*+]|\d+[.)])(?=\s))")
SCOPE_DECOY_FORM = "NFKC"
SCOPE_DECOY_FORMAT_CATEGORY = "Cf"
SCOPE_DECOY_TAG_RE = re.compile(r"<[^<>]*>")
SCOPE_DECOY_TASK_RE = re.compile(r"\[[ xX]\]")
SCOPE_DECOY_MARKS_RE = re.compile(r"[*_`|#\\]")
# A colon and what reads as one: the fullwidth, small and vertical forms NFKC already folds,
# the ratio, modifier-letter and triangular colons, and the Hebrew, Armenian and Ethiopic marks
SCOPE_DECOY_COLONS = ":：﹕︓∶꞉˸ː׃։፡"
SCOPE_DECOY_LABEL_RE = re.compile(r"(?<![^\W\d_])(owned|not\s+owed|process|round\s+budget)"
                                  r"(?:\s+items)?\s*[" + SCOPE_DECOY_COLONS + r"]")


def read(path):
    try:
        with open(path, encoding="utf-8") as handle:
            return handle.read()
    except (OSError, UnicodeDecodeError) as error:
        print("conformance.py: cannot read %s: %s" % (path, error), file=sys.stderr)
        sys.exit(EXIT_USAGE)


def fence_step(line, fence):
    """(whether <line> is a fence line, the fence open after it) — <fence> the run that
    opened the fence <line> stands in, or None outside one. Outside a fence a line opens one
    when FENCE_OPEN_RE matches it; inside, only a line FENCE_CLOSE_RE matches with the same
    character, at least as long, closes it; any other line is the fence's text."""
    if fence is None:
        opened = FENCE_OPEN_RE.match(line)
        return (True, opened.group(1)) if opened else (False, None)
    closed = FENCE_CLOSE_RE.match(line)
    if closed and closed.group(1)[0] == fence[0] and len(closed.group(1)) >= len(fence):
        return True, None
    return False, fence


def numbered_items(text):
    """[(id, title)] in file order for the brief's numbered headings, else its top-level
    numbered list items; [] for a brief with neither (R3). A list item is numbered by
    position, as a renderer numbers it: the list's first number, then one more each. A list
    ends at a heading, at a fence that opens at column 0, and at a column-0 line that
    follows a blank one."""
    headings, listed, fence = [], [], None
    next_number, after_blank = None, False
    for line in text.splitlines():
        fence_line, after = fence_step(line, fence)
        if fence_line:
            fence = after
            if not line[:1].isspace():
                next_number = None
            continue
        if fence is not None:
            continue
        if not line.strip():
            after_blank = True
            continue
        was_after_blank, after_blank = after_blank, False
        if ANY_HEADING_RE.match(line):
            next_number = None
            match = ITEM_HEADING_RE.match(line)
            if match:
                headings.append((match.group(1), match.group(2)))
            continue
        match = ITEM_LIST_RE.match(line)
        if match:
            number = int(match.group(1)) if next_number is None else next_number
            next_number = number + 1
            listed.append((str(number), list_item_title(match.group(2))))
        elif was_after_blank and not line[:1].isspace():
            next_number = None
    # Numbered headings win; a top-level numbered list counts only when there is no such heading
    return headings or listed


def parse_items(text):
    """numbered_items, or the one fallback item for a brief with none (R3)."""
    return numbered_items(text) or [(FALLBACK_ITEM_ID, FALLBACK_ITEM_TITLE)]


def duplicate_id_problems(items):
    """One problem per id that more than one item carries: one row would clear them all."""
    titles = {}
    for item_id, title in items:
        titles.setdefault(item_id, []).append(title)
    return ["id %s is used by %d items (%s) — give each item its own number"
            % (item_id, len(found), "; ".join(found))
            for item_id, found in titles.items() if len(found) > 1]


def scope_sections(text, with_end=False):
    """The body lines of each Scope section: a heading, at any level, whose text is `Scope`,
    up to the next heading. A heading inside a code fence is text. With <with_end>, each
    section also holds the heading that ends it, for the decoy rule: `### Owned: 2` there
    renders as a label the parser never read."""
    found, current, fence = [], None, None
    for line in text.splitlines():
        fence = fence_step(line, fence)[1]
        if fence is None and ANY_HEADING_RE.match(line):
            if current is not None and with_end:
                current.append(line)
            current = None
            if SCOPE_HEADING_RE.match(line):
                current = []
                found.append(current)
            continue
        if current is not None:
            current.append(line)
    return found


def scope_lists(lines):
    """list name -> [text of each top-level bullet (SCOPE_BULLET_RE) that opens with its
    label]. A bullet's text runs over the lines under it, to the next bullet or blank line."""
    lists, current = {}, None
    for line in lines:
        bullet = SCOPE_BULLET_RE.match(line)
        if bullet:
            current = None
            label = SCOPE_LABEL_RE.match(EMPHASIS_RE.sub("", bullet.group(1)).strip())
            if label:
                current = [label.group(2)]
                lists.setdefault(label.group(1).lower(), []).append(current)
        elif not line.strip():
            current = None
        elif current is not None:
            current.append(line.strip())
    return {name: [" ".join(parts) for parts in texts] for name, texts in lists.items()}


def scope_ids(text):
    """The item ids a Scope bullet names: its pieces that are bare numbers."""
    pieces = (piece.strip() for piece in SCOPE_ID_SPLIT_RE.split(text))
    return [str(int(piece)) for piece in pieces if BARE_NUMBER_RE.match(piece)]


def parse_scope(text, items, numbered):
    """(classes, problems): id -> SCOPE_OWNED / SCOPE_NOT_OWED / SCOPE_PROCESS for every
    item, and what is wrong with the section. classes is None when the brief has no Scope
    section. <numbered> is false for the one fallback item, which is owned without being
    named: a brief with no numbered item has nothing to name it by."""
    sections = scope_sections(text)
    if not sections:
        return None, []
    if len(sections) > 1:
        return {}, ["the brief has %d Scope sections — write one" % len(sections)]
    lists, named = scope_lists(sections[0]), {}
    problems = scope_decoy_problems(scope_sections(text, with_end=True)[0])
    problems.extend(round_budget(lists)[1])
    for name in SCOPE_LISTS:
        written = lists.get(name, [])
        if not written:
            problems.append("the Scope section has no '%s' list — write all three, with `none` "
                            "for an empty one (%s)" % (name.capitalize(), SCOPE_SPELLING))
        elif len(written) > 1:
            problems.append("the Scope section has its '%s' list more than once" % name.capitalize())
        for bullet in written:
            for item_id in scope_ids(bullet):
                if name not in named.setdefault(item_id, []):
                    named[item_id].append(name)
    titles = dict(items)
    for item_id, names in named.items():
        if item_id not in titles:
            problems.append("id %s in the Scope's '%s' list is not an item of the brief"
                            % (item_id, names[0]))
        elif len(names) > 1:
            problems.append("item %s (%s) is in more than one Scope list: %s"
                            % (item_id, titles[item_id], " and ".join(names)))
    classes = {}
    for item_id, title in items:
        names = named.get(item_id) or ([] if numbered else [SCOPE_OWNED])
        if not names:
            problems.append("item %s (%s) is in no Scope list — each list names its items by id, "
                            "bare numbers set off by commas (%s)" % (item_id, title, SCOPE_SPELLING))
        classes[item_id] = names[0] if names else SCOPE_OWNED
    if not problems and SCOPE_OWNED not in classes.values():
        problems.append("the Scope section owns no item — a feature that owns nothing has no yardstick")
    return classes, problems


def scope_decoy_problems(lines):
    """One problem per line of a Scope section that carries a label and a colon without being
    a top-level bullet scope_lists read: a numbered item, a paragraph, a nested or quoted
    bullet. It renders as a list of the brief and the parser never saw it."""
    problems = []
    for line in lines:
        bullet = SCOPE_BULLET_RE.match(line)
        if bullet and SCOPE_LABEL_RE.match(EMPHASIS_RE.sub("", bullet.group(1)).strip()):
            continue
        label = SCOPE_DECOY_LABEL_RE.search(decoy_text(line))
        if label:
            problems.append("the Scope section has a '%s' label the parser did not read as a "
                            "list — `%s` — write each list once, as a top-level bullet (%s)"
                            % (" ".join(label.group(1).split()).capitalize(), line.strip(),
                               SCOPE_SPELLING))
    return problems


def decoy_text(line):
    """A Scope line as the decoy rule reads it (SCOPE_DECOY_LABEL_RE's comment)."""
    text = unicodedata.normalize(SCOPE_DECOY_FORM, line).casefold()
    text = "".join(char for char in text
                   if unicodedata.category(char) != SCOPE_DECOY_FORMAT_CATEGORY)
    text = SCOPE_DECOY_MARKS_RE.sub("", SCOPE_DECOY_TASK_RE.sub("", SCOPE_DECOY_TAG_RE.sub("", text)))
    marker = SCOPE_DECOY_MARKER_RE.match(text)
    while marker:
        text = text[marker.end():]
        marker = SCOPE_DECOY_MARKER_RE.match(text)
    return text


def round_budget(lists):
    """((cap, extra) or None, problems) from scope_lists' answer: the optional `Round budget`
    bullet's two numbers. None with no problem when the Scope declares none."""
    written = lists.get(SCOPE_ROUND_BUDGET, [])
    if not written:
        return None, []
    if len(written) > 1:
        return None, ["the Scope section has its 'Round budget' bullet more than once"]
    numbers = [int(number) for number in ROUND_BUDGET_NUMBER_RE.findall(written[0])]
    if len(numbers) != ROUND_BUDGET_NUMBERS:
        return None, ["the Scope's 'Round budget' bullet holds %d number(s), not the cap and the "
                      "extra rounds (%s)" % (len(numbers), ROUND_BUDGET_SPELLING)]
    cap, extra = numbers
    if cap < ROUND_BUDGET_MIN_CAP:
        return None, ["the Scope's 'Round budget' cap is %d — the first round is round %d (%s)"
                      % (cap, ROUND_BUDGET_MIN_CAP, ROUND_BUDGET_SPELLING)]
    if cap > ROUND_BUDGET_MAX_CAP:
        return None, ["the Scope's 'Round budget' cap is %d — a cap is at most %d rounds (%s)"
                      % (cap, ROUND_BUDGET_MAX_CAP, ROUND_BUDGET_SPELLING)]
    if extra > ROUND_BUDGET_MAX_EXTRA:
        return None, ["the Scope's 'Round budget' pre-approves %d extra rounds — a small budget "
                      "is at most %d (%s)" % (extra, ROUND_BUDGET_MAX_EXTRA, ROUND_BUDGET_SPELLING)]
    return (cap, extra), []


def refuse(what, problems):
    for problem in problems:
        print("conformance.py: %s is refused: %s" % (what, problem), file=sys.stderr)
    sys.exit(EXIT_REFUSED)


def load_brief(path):
    """(items, classes, has_scope) of the owner brief at <path>; exits EXIT_REFUSED on a
    brief whose ids collide or whose Scope section is wrong. With no Scope section every
    item is owned — the behaviour before the section existed."""
    text = read(path)
    numbered = numbered_items(text)
    items = numbered or [(FALLBACK_ITEM_ID, FALLBACK_ITEM_TITLE)]
    problems = duplicate_id_problems(items)
    classes, scope_problems = parse_scope(text, items, bool(numbered))
    if problems or scope_problems:
        refuse("the owner brief", problems + scope_problems)
    if classes is None:
        return items, {item_id: SCOPE_OWNED for item_id, _ in items}, False
    return items, classes, True


def parse_rulings(text):
    """([(id, ruling, reason, ruled by)], problems) from the table under `## Rulings`."""
    section = find_section(split_sections(text), RULINGS_HEADING)
    if section is None:
        return [], ["the file has no '## %s' table (| Item | Ruling | Reason | Ruled by |)"
                    % RULINGS_HEADING]
    rows, problems, seen = [], [], set()
    for line in section[1][1:]:
        if not line.lstrip().startswith("|"):
            continue
        cells = split_cells(line)
        if is_table_furniture(cells):
            continue
        cells += [""] * (RULING_CELLS - len(cells))
        item_id, ruling, reason, who = row_id(cells[0]), cells[1], " | ".join(cells[2:-1]), cells[-1]
        if not ruling:
            problems.append("the row for item %s has no ruling" % item_id)
        if not reason:
            problems.append("the row for item %s has no reason" % item_id)
        if not who:
            problems.append("the row for item %s names nobody under 'Ruled by'" % item_id)
        if item_id in seen:
            problems.append("item %s is ruled on twice — one row per item" % item_id)
        seen.add(item_id)
        rows.append((item_id, ruling, reason, who))
    return rows, problems


def ruled_ids(classes, rows):
    """(the ids of the owned items the rulings name, problems for ids the brief does not
    define). A ruling on an item that is not owed or process changes nothing."""
    ruled, problems = set(), []
    for item_id, _, _, _ in rows:
        if item_id not in classes:
            problems.append("item %s is not an item of the brief" % item_id)
        elif classes[item_id] == SCOPE_OWNED:
            ruled.add(item_id)
    return ruled, problems


def is_own_row(cell, item_id, title):
    """True when an acceptance row's first cell is the item's own: its id alone, or its id,
    a separator and its title (case, spacing, emphasis and code marks ignored; the cell may
    say more after the title). An item with no title has only the id-alone spelling."""
    match = OWN_ROW_RE.match(ROW_MARKS_RE.sub("", cell).strip())
    if not match or match.group(1) != item_id:
        return False
    rest = " ".join(match.group(2).lower().split())
    wanted = " ".join(ROW_MARKS_RE.sub("", title).lower().split())
    return not rest or bool(wanted) and rest.startswith(wanted)


def list_item_title(text):
    """A list item's title: the opening bold span when it opens with one, else the whole
    line, with `**` / `__` emphasis markers removed."""
    bold = BOLD_OPEN_RE.match(text)
    return (bold.group(2) if bold else EMPHASIS_RE.sub("", text)).strip()


def split_sections(text):
    """[(heading-or-None, [lines])]: the preamble first, then each `## ` section. A heading
    inside a code fence is text, not a section."""
    sections, current, fence = [], [None, []], None
    for line in text.splitlines():
        fence = fence_step(line, fence)[1]
        match = None if fence is not None else SECTION_RE.match(line)
        if match:
            sections.append(current)
            current = [match.group(1), [line]]
        else:
            current[1].append(line)
    sections.append(current)
    return sections


def find_sections(sections, heading):
    """Every section whose heading equals <heading>, case and spacing ignored, in order."""
    wanted = " ".join(heading.lower().split())
    return [section for section in sections
            if section[0] is not None and " ".join(section[0].lower().split()) == wanted]


def find_section(sections, heading):
    """The first section whose heading equals <heading> (find_sections), or None."""
    found = find_sections(sections, heading)
    return found[0] if found else None


def reads_none(lines):
    """True when a section's body (its lines under the heading) is the word `None` alone."""
    return "\n".join(lines).strip().strip(NONE_NOISE).lower() == NONE_WORD


def normalise_result(raw):
    value = " ".join(raw.strip(RESULT_NOISE).lower().split())
    if value in (RESULT_DONE, RESULT_PARTIAL, RESULT_NOT_DONE):
        return value
    return RESULT_UNKNOWN_PREFIX + raw.strip()


def split_cells(line):
    inner = line.strip()
    if inner.startswith("|"):
        inner = inner[1:]
    if inner.endswith("|") and not inner.endswith(PIPE_ESCAPE):
        inner = inner[:-1]
    inner = inner.replace(PIPE_ESCAPE, PIPE_PLACEHOLDER)
    return [cell.replace(PIPE_PLACEHOLDER, "|").strip() for cell in inner.split("|")]


def row_id(cell):
    """The id a row's first cell names: its leading number, else the whole cell (a review's
    own acceptance line)."""
    match = ROW_ID_RE.match(cell.strip())
    return match.group(1) if match else cell.strip().strip("`")


def is_table_furniture(cells):
    """True for a table's separator row and for its header row (first cell `Item`)."""
    if all(SEPARATOR_CELL_RE.match(cell) for cell in cells if cell) and any(cells):
        return True
    return cells[0].strip("` ").lower() == HEADER_FIRST_CELL


def parse_table_cells(section):
    """[(first cell, result, evidence)] for the table rows of a section, or None when it has
    no table line at all. The first cell is the item and the last the result; whatever lies
    between is the evidence, so a `|` inside it cannot move the result."""
    rows, seen_table = [], False
    for line in section[1][1:]:
        if not line.lstrip().startswith("|"):
            continue
        seen_table = True
        cells = split_cells(line)
        if is_table_furniture(cells):
            continue
        if len(cells) < 2:
            rows.append((cells[0], normalise_result(""), ""))
            continue
        rows.append((cells[0], normalise_result(cells[-1]), " | ".join(cells[1:-1])))
    return rows if seen_table else None


def parse_table(section):
    """parse_table_cells with each first cell read as the id it names: [(id, result, evidence)]."""
    rows = parse_table_cells(section)
    return None if rows is None else [(row_id(cell), result, evidence) for cell, result, evidence in rows]


def section_rows(text, heading):
    section = find_section(split_sections(text), heading)
    return None if section is None else parse_table(section)


def section_cell_rows(text, heading):
    """section_rows with each row's first cell as written (parse_table_cells)."""
    section = find_section(split_sections(text), heading)
    return None if section is None else parse_table_cells(section)


def result_by_id(rows):
    """id -> result. A duplicated id keeps its worst result, so a second row cannot launder
    a first one that was not done."""
    out = {}
    for item_id, result, _ in rows:
        if item_id not in out or result != RESULT_DONE:
            out[item_id] = result
    return out


def deviations_state(text):
    """DEVIATIONS_NONE, DEVIATIONS_NON_EMPTY, or None for a missing section (R5) — of the
    FIRST deviations section, the one the notes are written from; what holds a PR is read
    from every section of the name (reviewer_decisions)."""
    section = find_section(split_sections(text), DEVIATIONS_HEADING)
    if section is None:
        return None
    return DEVIATIONS_NONE if reads_none(section[1][1:]) else DEVIATIONS_NON_EMPTY


def out_of_scope(text):
    """The `- <path> — <why>` lines of the conformance report's out-of-scope section."""
    section = find_section(split_sections(text), OUT_OF_SCOPE_HEADING)
    if section is None:
        return []
    lines = [line.rstrip() for line in section[1][1:] if line.strip()]
    if len(lines) == 1 and lines[0].strip("-* ").strip(NONE_NOISE).lower() == NONE_WORD:
        return []
    backlog = os.environ.get(BACKLOG_PATH_ENV, "").strip()
    return [line for line in lines if not (backlog and names_path(line, backlog))]


def names_path(line, path):
    """True when an out-of-scope line (`- <path> — <why>`, the path in backticks or not) is
    the line of <path>."""
    match = OUT_OF_SCOPE_PATH_RE.match(line)
    return bool(match) and plain_path(match.group(1)) == plain_path(path)


def plain_path(path):
    return path[len(CURRENT_DIR_PREFIX):] if path.startswith(CURRENT_DIR_PREFIX) else path


def render_acceptance(section):
    """The acceptance section as the body carries it: its heading and its table rows alone
    (each line that opens with `|`, its indentation taken off), so nothing else the report
    wrote there — a heading the section parser does not read as one, a setext underline, a
    block of HTML — can render above the decisions section. In the rows a `<` outside a code
    span is escaped, cell by cell as a table renders them, so an inline `<h2>` cannot draw a
    heading inside the table either; when the rows do not open with a header and a
    delimiter row of its width they render as a paragraph, where a code span can pair across
    cells, and every `<` is escaped. `<!--` is escaped everywhere, inside a code span too."""
    rows = [line.strip() for line in section[1][1:] if line.lstrip().startswith(TABLE_PIPE)]
    is_table = (len(rows) >= TABLE_HEAD_ROWS and is_separator_row(split_cells(rows[1]))
                and len(split_cells(rows[0])) == len(split_cells(rows[1])))
    rendered_rows = [escape_row(row) if is_table else row.replace(HTML_OPEN, HTML_OPEN_ESCAPED)
                     for row in rows]
    text = "\n".join([section[1][0], ""] + rendered_rows) if rows else section[1][0]
    return uncommented(text)


def escape_row(row):
    """A table row with every `<` outside a code span escaped, its cells split where a
    table splits them (at a `|` no backslash escapes) and each read on its own."""
    return TABLE_PIPE.join(escape_outside_code(cell) for cell in CELL_SPLIT_RE.split(row))


def escape_outside_code(text):
    """<text> with every `<` that is not inside a code span, and not backslash-escaped,
    written `&lt;`. A run of backticks opens a span only when a run of exactly its length
    follows; an unmatched run is literal text."""
    out, index = [], 0
    while index < len(text):
        char = text[index]
        if char == BACKSLASH and index + 1 < len(text):
            out.append(text[index:index + 2])
            index += 2
        elif char == CODE_QUOTE:
            run = BACKTICK_RUN_RE.match(text, index).group(0)
            closing = re.compile(r"(?<!`)" + re.escape(run) + r"(?!`)").search(text, index + len(run))
            end = closing.end() if closing else index + len(run)
            out.append(text[index:end])
            index = end
        else:
            out.append(HTML_OPEN_ESCAPED if char == HTML_OPEN else char)
            index += 1
    return "".join(out)


def cmd_items(args):
    if len(args) != 1:
        return usage()
    items, classes, _ = load_brief(args[0])
    for item_id, title in items:
        if classes[item_id] == SCOPE_OWNED:
            print("%s\t%s" % (item_id, title))
    return EXIT_OK


def cmd_scope(args):
    if len(args) != 1:
        return usage()
    items, classes, has_scope = load_brief(args[0])
    for item_id, title in items:
        print("%s\t%s\t%s" % (item_id, classes[item_id], title))
    if not has_scope:
        print("conformance.py: the owner brief has no '## Scope' section", file=sys.stderr)
        return EXIT_NO_SCOPE
    return EXIT_OK


def cmd_round_budget(args):
    if len(args) != 1:
        return usage()
    load_brief(args[0])  # a brief `scope` refuses is refused here, for the same reasons
    sections = scope_sections(read(args[0]))
    budget = round_budget(scope_lists(sections[0]))[0] if sections else None
    if budget:
        print(ROUND_BUDGET_LINE % budget)
    return EXIT_OK


def cmd_rulings(args):
    if len(args) != 1:
        return usage()
    rows, problems = parse_rulings(read(args[0]))
    if problems:
        refuse("the rulings file", problems)
    for row in rows:
        print("\t".join(row))
    return EXIT_OK


def cmd_table(args):
    if len(args) != 2:
        return usage()
    rows = section_rows(read(args[0]), args[1])
    if rows is None:
        print("conformance.py: no table under '## %s' in %s" % (args[1], args[0]), file=sys.stderr)
        return EXIT_NO_TABLE
    for item_id, result, evidence in rows:
        print("%s\t%s\t%s" % (item_id, result, evidence))
    return EXIT_OK


def option(args, name):
    return args[args.index(name) + 1] if name in args and args.index(name) + 1 < len(args) else None


def cmd_check_close(args):
    brief, review, conformance = (option(args, "--owner-brief"), option(args, "--review"),
                                  option(args, "--conformance"))
    if not (brief and review and conformance):
        return usage()
    items, classes, _ = load_brief(brief)
    review_text, conformance_text = read(review), read(conformance)
    problems = []
    rulings, ruled = option(args, RULINGS_FLAG), set()
    if rulings:
        rows, ruling_problems = parse_rulings(read(rulings))
        ruled, undefined = ruled_ids(classes, rows)
        problems.extend("rulings: " + problem for problem in ruling_problems + undefined)
    # Only an owned item no ruling names is held to `done`. The others — not owed, process,
    # ruled — are no reason to refuse whatever either table says of them, and need no row
    titles = dict(items)
    cleared = {item_id for item_id, item_class in classes.items()
               if item_class != SCOPE_OWNED or item_id in ruled}
    items = [(item_id, title) for item_id, title in items if item_id not in cleared]
    review_rows = section_cell_rows(review_text, ACCEPTANCE_HEADING)
    if not review_rows:
        problems.append("the review report has no '## %s' table" % ACCEPTANCE_HEADING)
        review_by_id = {}
    else:
        review_by_id = result_by_id([(row_id(cell), result, evidence)
                                     for cell, result, evidence in review_rows])
        for cell, result, evidence in review_rows:
            item_id = row_id(cell)
            if result == RESULT_DONE:
                continue
            # A cleared item's OWN row is cleared; a row of the review's own that merely
            # opens with that number is refused like any other (finding C)
            named, hint = item_id, ""
            if item_id in cleared:
                if is_own_row(cell, item_id, titles[item_id]):
                    continue
                named = cell.strip()
                hint = " — " + OWN_ROW_HINT % (item_id, item_id, item_id, titles[item_id])
            problems.append("acceptance row '%s' is '%s', not done%s%s"
                            % (named, result, (": " + evidence) if evidence else "", hint))
        for item_id, title in items:
            if item_id not in review_by_id:
                problems.append("owner item %s (%s) has no row in the review's '## %s' table"
                                % (item_id, title, ACCEPTANCE_HEADING))
    if deviations_state(review_text) is None:
        problems.append(DEVIATIONS_MISSING_NOTE)
    conformance_rows = section_rows(conformance_text, CONFORMANCE_HEADING)
    if not conformance_rows:
        problems.append("the conformance report has no '## %s' table" % CONFORMANCE_HEADING)
        return finish(problems)
    conformance_by_id = result_by_id(conformance_rows)
    carry = carry_forward(args, conformance_rows)
    if carry is None:
        return usage()
    carried_lines = []
    for item_id, title in items:
        said = conformance_by_id.get(item_id, NO_ITEM_ROW)
        if said == RESULT_DONE:
            continue
        review_said = review_by_id.get(item_id, NO_ITEM_ROW)
        anchors = carry(item_id) if review_said == RESULT_DONE else None
        if anchors:
            named = ANCHOR_SEPARATOR.join(sorted(anchors))
            print(CARRIED_NOTE % (item_id, title, said, named), file=sys.stderr)
            carried_lines.append(CARRIED_LINE % (rendered(item_id), rendered(title),
                                                 rendered(said).replace(CODE_QUOTE, ""),
                                                 rendered(named)))
            continue
        problems.append("owner item %s (%s): review says %s, conformance says %s"
                        % (item_id, title, review_said, said))
    carried_out = option(args, CARRIED_OUT_OPTION)
    if carried_out and not problems:
        write_lines(carried_out, carried_lines)
    return finish(problems)


def write_lines(path, lines):
    """Write <lines> to <path>, one per line; a path that cannot be written is a usage exit,
    so the close never goes on believing a listing it could not write."""
    try:
        with open(path, "w", encoding="utf-8", errors=PATH_LIST_DECODE_ERRORS) as handle:
            handle.write("".join(line + "\n" for line in lines))
    except OSError as error:
        print("conformance.py: cannot write %s: %s" % (path, error), file=sys.stderr)
        sys.exit(EXIT_USAGE)

def bounded(word):
    """A pattern for `word` standing alone in evidence text: not inside a longer name."""
    return re.compile(WORD_BEFORE + re.escape(word) + WORD_AFTER)


def evidence_names(text, path):
    """True when evidence `text` names `path`: the path itself anywhere (an absolute, `~/`,
    `./` or vendored spelling contains it), or its file name standing alone."""
    base = path.rsplit(PATH_SEPARATOR, 1)[-1]
    return path in text or bool(base and bounded(base).search(text))


def anchor_names(text, path):
    """True when evidence `text` names tracked `path` whole — the path or its file name,
    delimited on both sides (ANCHOR_BEFORE, ANCHOR_AFTER) — and not as part of a longer
    name. Narrower than evidence_names, because a false yes here carries."""
    base = path.rsplit(PATH_SEPARATOR, 1)[-1]
    if re.search(ANCHOR_BEFORE + re.escape(path) + ANCHOR_AFTER, text):
        return True
    return bool(base and re.search(ANCHOR_BEFORE + re.escape(base) + ANCHOR_AFTER, text))


def plain(char):
    """True for a character a carry may rest on (PLAIN_UNICODE_CATEGORIES' comment)."""
    if char in CARRY_FAIL_CHARS:
        return False
    if PLAIN_ASCII_FIRST <= char <= PLAIN_ASCII_LAST or char in PLAIN_WHITESPACE:
        return True
    return not char.isascii() and unicodedata.category(char) in PLAIN_UNICODE_CATEGORIES


def carries_nothing(raw):
    """True for evidence no carry may rest on, read before `normalised` takes its code
    quotes: it holds a character that is not plain text (a glob, a brace, a backslash, `&`,
    `<`, `>`, anything invisible or combining), or a code span opened or closed mid-name."""
    text = unicodedata.normalize(UNICODE_FORM, raw)
    return bool(CODE_QUOTE_MID_NAME_RE.search(text)) or not all(plain(char) for char in text)


def touched(text, changed):
    """True when evidence `text` could be about any changed path. Deliberately broad, since a
    false yes only refuses the carry: the path or its file name; its module stem standing
    alone (`shared_rules` in `shared_rules.ROOTS_CLI_GO_AHEAD`); or a folder holding it,
    written `<folder>/`. A glob never gets here: carry_forward refuses evidence carries_nothing names."""
    for path in changed:
        if evidence_names(text, path):
            return True
        base = path.rsplit(PATH_SEPARATOR, 1)[-1]
        stem = base.split(EXTENSION_DOT, 1)[0]
        if stem and bounded(stem).search(text):
            return True
        parts = path.split(PATH_SEPARATOR)[:-1]
        for depth in range(1, len(parts) + 1):
            folder = PATH_SEPARATOR.join(parts[:depth]) + PATH_SEPARATOR
            if re.search(re.escape(folder) + FOLDER_AFTER, text):
                return True
    return False


def normalised(text):
    """Evidence text as the matchers read it: one Unicode form, code quotes as spaces, and
    `/./` or a trailing `/.` read as `/`."""
    text = unicodedata.normalize(UNICODE_FORM, text).replace(CODE_QUOTE, " ")
    return CURRENT_FOLDER_RE.sub(PATH_SEPARATOR, text)


def evidence_by_id(rows):
    """id -> every evidence cell the table holds for it, joined."""
    out = {}
    for item_id, _, evidence in rows:
        out[item_id] = (out.get(item_id, "") + " " + evidence).strip()
    return out


def path_list(path):
    """A list of paths from a file, in NFC: NUL-separated (`git … -z`), else one per line."""
    try:
        # git writes path bytes as they are; a non-UTF-8 name must not make the close unreadable
        with open(path, encoding="utf-8", errors=PATH_LIST_DECODE_ERRORS) as handle:
            text = handle.read()
    except OSError as error:
        print("conformance.py: cannot read %s: %s" % (path, error), file=sys.stderr)
        sys.exit(EXIT_USAGE)
    parts = text.split(NUL) if NUL in text else text.splitlines()
    return [unicodedata.normalize(UNICODE_FORM, part)
            for part in (raw.strip(PATH_LIST_TRIM) for raw in parts) if part]


def bookkeeping_patterns(entries):
    """One pattern per spelling evidence may name a bookkeeping entry by: the entry whole,
    anywhere (an absolute or vendored spelling contains it), and each tail of it from a later
    path component on (`NOTES.md`, `<slug>/NOTES.md`, `escalations/`), standing where no path
    character precedes it — so `hooks/README.md` is not the feature's manifest README.md,
    while a bare `README.md` may be. A file entry ends where no name character follows; a
    `*` in an entry matches within one path component."""
    patterns = []
    for entry in entries:
        directory = entry.endswith(PATH_SEPARATOR)
        parts = entry.rstrip(PATH_SEPARATOR).split(PATH_SEPARATOR)
        after = "" if directory else WORD_AFTER
        for start in range(len(parts)):
            tail = PATH_SEPARATOR.join(parts[start:]) + (PATH_SEPARATOR if directory else "")
            body = re.escape(tail).replace(re.escape(BOOKKEEPING_WILDCARD), BOOKKEEPING_WILDCARD_RE)
            patterns.append(re.compile(("" if start == 0 else BOOKKEEPING_BEFORE) + body + after))
    return patterns


def carry_options(args):
    """(tracked file, [(report, changed file)] newest first, bookkeeping file or None), or
    None for a malformed set: `--round` takes two values and needs `--tracked`."""
    tracked, rounds, bookkeeping, index = None, [], None, 0
    while index < len(args):
        if args[index] == TRACKED_OPTION and index + 1 < len(args):
            tracked, index = args[index + 1], index + 2
        elif args[index] == BOOKKEEPING_OPTION and index + 1 < len(args):
            bookkeeping, index = args[index + 1], index + 2
        elif args[index] == ROUND_OPTION:
            if index + 2 >= len(args):
                return None
            rounds.append((args[index + 1], args[index + 2]))
            index += 3
        else:
            index += 1
    if rounds and tracked is None:
        return None
    return tracked, rounds, bookkeeping


def carry_forward(args, conformance_rows):
    """A function item_id -> the tracked files that anchor its carried `done`, or None when
    its downgrade stands; None (usage) for malformed options. With no `--round`, nothing is
    carried. Fail closed: the anchor is the newest earlier round that marked the item done,
    its evidence must name a file tracked at the judged head, and no evidence for the item
    from that round on (current included) may be about a path changed since that round's
    tree, name a `--bookkeeping` entry (bookkeeping_patterns: no change list sees such a
    file change), nor be anything carries_nothing refuses (a glob, a brace, text that is
    not plain)."""
    parsed = carry_options(args)
    if parsed is None:
        return None
    tracked_file, round_files, bookkeeping_file = parsed
    if not round_files:
        return lambda item_id: None
    tracked = path_list(tracked_file)
    bookkeeping = bookkeeping_patterns(path_list(bookkeeping_file) if bookkeeping_file else [])
    rounds = []
    for report, changed in round_files:
        rows = section_rows(read(report), CONFORMANCE_HEADING) or []
        rounds.append((result_by_id(rows), evidence_by_id(rows), path_list(changed)))
    current_evidence = evidence_by_id(conformance_rows)

    def carried(item_id):
        raws = [current_evidence.get(item_id, "")]
        texts = [normalised(raws[0])]
        for results, evidence, changed in rounds:
            raws.append(evidence.get(item_id, ""))
            texts.append(normalised(raws[-1]))
            if results.get(item_id) != RESULT_DONE:
                continue
            if any(carries_nothing(raw) for raw in raws):
                return None
            if any(pattern.search(text) for pattern in bookkeeping for text in texts):
                return None
            anchors = {path for path in tracked if anchor_names(texts[-1], path)}
            if not anchors or any(touched(text, changed) for text in texts):
                return None
            return anchors
        return None
    return carried



def finish(problems):
    for problem in problems:
        print(problem)
    return EXIT_PROBLEMS if problems else EXIT_OK


def read_env_file(variable):
    """The text of the file the environment variable names, stripped; "" when the variable is
    unset or empty or names a file that is missing, unreadable or blank."""
    path = os.environ.get(variable, "")
    if not path:
        return ""
    try:
        with open(path, encoding="utf-8") as handle:
            return handle.read().strip()
    except (OSError, UnicodeDecodeError):
        return ""


def rendered(text):
    """<text> as one line the decisions section can carry: whitespace runs collapsed, and
    every `<` escaped, inside a code span or not — a cell with a stray backtick can pair
    with one in the cell before it, so "inside a code span" is not something one cell can
    know of itself, and a raw `<!--` hides the rest of the body on the forge."""
    return " ".join(text.split()).replace(HTML_OPEN, HTML_OPEN_ESCAPED)


def answer_for(item_id, table_text, heading, no_table):
    """What the table under `## <heading>` of <table_text> says of the item: its result in
    a code span, NO_ITEM_ROW, or <no_table> when there is no such text or table."""
    rows = section_rows(table_text, heading) if table_text else None
    if not rows:
        return no_table
    said = result_by_id(rows)
    return rendered(RULING_RESULT_QUOTE % said[item_id]) if item_id in said else NO_ITEM_ROW


def ruling_lines(rulings, report_text, conformance_text):
    """One line per ruling: what the conformance check and the review actually answered for
    the item (answer_for), the provenance of the rulings file
    (OWNER_RULINGS_PROVENANCE_ENV), and then the row's own cells."""
    provenance = rendered(os.environ.get(OWNER_RULINGS_PROVENANCE_ENV, "")) or RULING_NO_PROVENANCE
    return [RULING_LINE % (rendered(item_id),
                           answer_for(item_id, conformance_text, CONFORMANCE_HEADING,
                                      RULING_NO_CONFORMANCE_REPORT),
                           answer_for(item_id, report_text, ACCEPTANCE_HEADING,
                                      RULING_NO_ACCEPTANCE_TABLE),
                           provenance, rendered(ruling), rendered(reason), rendered(who))
            for item_id, ruling, reason, who in rulings]


def is_separator_row(cells):
    return any(cells) and all(SEPARATOR_CELL_RE.match(cell) for cell in cells if cell)


def audit_finding_lines(findings):
    """One line per finding of the audit's `## Findings` text: a table row as its header's
    `name: cell` pairs (its cells alone when the table has no header of that width), any
    other non-blank line as it stands. Never empty for text that is not: text that yields
    no line is listed whole (AUDIT_UNREADABLE)."""
    lines, header = [], None
    raw = [line for line in findings.splitlines() if line.strip()]
    for index, line in enumerate(raw):
        if not line.lstrip().startswith("|"):
            header = None
            lines.append(rendered(line))
            continue
        cells = split_cells(line)
        if is_separator_row(cells):
            continue
        following = raw[index + 1] if index + 1 < len(raw) else ""
        if following.lstrip().startswith("|") and is_separator_row(split_cells(following)):
            header = cells
            continue
        if header and len(header) == len(cells):
            cells = [AUDIT_CELL % pair for pair in zip(header, cells)]
        lines.append(rendered(AUDIT_CELL_SEPARATOR.join(cells)))
    if findings and not lines:
        lines.append(AUDIT_UNREADABLE % rendered(findings))
    return [AUDIT_FINDING_LINE % line for line in lines]


def deviation_lines(lines):
    """The lines of a deviations section's body that are classed, each as its own text:
    every non-blank line with its indentation, blockquote markers and bullet markers taken
    off, a line inside a code fence like any other. A line of markup alone is left out
    (MARKUP_ONLY_RE's comment). No state is carried from one line to the next: what a line
    stands under never decides its class."""
    texts = []
    for line in lines:
        text = line
        marker = LINE_MARKER_RE.match(text)
        while marker:
            text = text[marker.end():]
            marker = LINE_MARKER_RE.match(text)
        if not MARKUP_ONLY_RE.match(text):
            texts.append(text.strip())
    return texts


def reviewer_decisions(sections, owner_brief_present):
    """The `reviewer: decide` lines of a report (owner item 2): every line of every one of
    its deviations sections that does not itself open `[note]` (deviation_lines), a
    `[decide]` one without its tag and any other with a note that it carried none; one line
    for a section that is missing beside an acceptance table or under an owner brief; and
    one for each section with nothing to class under its heading. [] when every section
    reads `None` or holds only lines that open `[note]`. A section reading `None` adds
    nothing and hides nothing: the next section of the name is classed all the same."""
    deviations = find_sections(sections, DEVIATIONS_HEADING)
    if not deviations:
        held = owner_brief_present or find_section(sections, ACCEPTANCE_HEADING) is not None
        return [DEVIATIONS_MISSING_DECISION] if held else []
    decided = []
    for section in deviations:
        body = section[1][1:]
        if reads_none(body):
            continue
        texts = deviation_lines(body)
        for text in texts:
            tag = ENTRY_TAG_RE.match(text)
            name = tag.group(1).lower() if tag else ""
            if name == TAG_NOTE:
                continue
            if name == TAG_DECIDE:
                decided.append(rendered(text[tag.end():]))
            else:
                decided.append(UNTAGGED_NOTE % rendered(text))
        if not texts:
            # Neither `None` nor anything else: an empty section was never a clean one
            decided.append(DEVIATIONS_EMPTY_DECISION)
    return decided


def decisions(report_text, conformance_text, owner_brief_present):
    """[(reason, line)] — every line of the decisions section, in its order, each with the
    reason `hold` gives for its kind: the audit's open findings (AUDIT_OPEN_FINDINGS), every
    owner ruling OWNER_RULINGS holds, the reviewer's `[decide]` lines. The ONE list the
    section, the title mark and the hold all come from; [] is a PR nothing holds."""
    kinds = []
    findings = read_env_file(AUDIT_OPEN_FINDINGS_ENV)
    kinds.append((HOLD_AUDIT, KIND_AUDIT, audit_finding_lines(findings)))
    rulings, _ = parse_rulings(read_env_file(OWNER_RULINGS_ENV))
    kinds.append((HOLD_RULED, KIND_RULING, ruling_lines(rulings, report_text, conformance_text)))
    kinds.append((HOLD_DEVIATIONS, KIND_REVIEWER,
                  reviewer_decisions(split_sections(report_text), owner_brief_present)))
    return [(reason, DECISION_LINE % (kind, line)) for reason, kind, lines in kinds for line in lines]


def notes_text(report_text, sections, conformance_text):
    """The text of the `## Deviations from the brief` notes, or None when the body carries
    no such section: the report's own section as written, then the conformance report's
    out-of-scope files (in place of a `None` section). A section missing beside an
    acceptance table is written in as missing."""
    deviations = find_section(sections, DEVIATIONS_HEADING)
    scoped = out_of_scope(conformance_text) if conformance_text else []
    listing = "%s\n\n%s" % (OUT_OF_SCOPE_LEAD, "\n".join(scoped)) if scoped else ""
    carried = read_env_file(CARRIED_ENV)
    if carried:
        # Written by check-close, every cell escaped there; a line is a note and holds nothing
        listing = "\n\n".join(part for part in (listing, "%s\n\n%s" % (CARRIED_LEAD, carried)) if part)
    if deviations is None:
        if find_section(sections, ACCEPTANCE_HEADING) is None:
            return listing or None
        text = DEVIATIONS_MISSING_BODY
    elif deviations_state(report_text) == DEVIATIONS_NONE and listing:
        return listing
    else:
        text = "\n".join(deviations[1][1:]).strip()
    return "%s\n\n%s" % (text, listing) if listing else text


def compose_body(report_text, conformance_text="", owner_brief_present=False):
    """(the PR body, decisions(...)) — `pr-body`'s docstring is the layout."""
    sections = split_sections(report_text)
    acceptance = find_section(sections, ACCEPTANCE_HEADING)
    deviations = find_section(sections, DEVIATIONS_HEADING)
    decided = decisions(report_text, conformance_text, owner_brief_present)
    parts = []
    if acceptance is not None:
        parts.append(render_acceptance(acceptance))
    parts.append("## %s\n\n%s" % (DECISIONS_HEADING,
                                  "\n".join(line for _, line in decided) or DECISIONS_NONE))
    notes = notes_text(report_text, sections, conformance_text)
    if notes is not None:
        # A comment opener anywhere the report wrote would hide every section after it
        parts.append("## %s\n\n%s" % (DEVIATIONS_HEADING, uncommented(notes)))
    for section in sections:
        if section is acceptance or section is deviations:
            continue
        lines = list(section[1])
        if section[0] is None:
            # The text before the report's first heading (its verdict line) would read as
            # part of the section it now follows; a heading of its own keeps it apart
            text = uncommented("\n".join(lines).strip())
            parts.append("## %s\n\n%s" % (PREAMBLE_HEADING, text) if text else "")
            continue
        if find_section([section], DECISIONS_HEADING) is not None:
            # The report's own section of the harness's name: kept, under another heading
            lines[0] = "## %s" % REPORT_DECISIONS_HEADING
        parts.append(uncommented("\n".join(lines).rstrip()))
    return "\n\n".join(part for part in parts if part.strip()) + "\n", decided


def uncommented(text):
    """<text> with every `<!--` escaped, inside a code span or fence too: the body is read on
    the forge, where a comment opener the parser took for code may be none."""
    return text.replace(COMMENT_OPEN, COMMENT_OPEN_ESCAPED)


def cmd_pr_body(args):
    if not args:
        return usage()
    conformance = option(args, CONFORMANCE_FLAG)
    conformance_text = read(conformance) if conformance else ""
    # pr.sh passes --owner-brief-present to `deviations` exactly when it passes --conformance
    body, _ = compose_body(read(args[0]), conformance_text, bool(conformance))
    sys.stdout.write(body)
    return EXIT_OK


def mark_state(body, owner_brief_present):
    """(DEVIATIONS_NONE or DEVIATIONS_NON_EMPTY, whether the deviations section was looked
    for and is missing) for a PR body: THE decision whether a PR is marked `[deviations]`,
    and so whether it waits for the owner. pr.sh asks it through `deviations` for the title
    and feature-close.sh through `hold` for the merge request; nothing else decides either.
    It reads the body's `## Needs your decision` section, which compose_body wrote from
    decisions(): anything but `None` there is non-empty. A body without that section is not
    one compose_body wrote (or one whose acceptance table opened a code fence over it), and
    is decided by the reviewer's lines of that text (reviewer_decisions), where a missing
    deviations section reads as non-empty beside an acceptance table or under an owner
    brief (R5, R17)."""
    sections = split_sections(body)
    composed = find_section(sections, DECISIONS_HEADING)
    if composed is not None:
        text = "\n".join(composed[1][1:]).strip()
        empty = text.strip(NONE_NOISE).lower() == NONE_WORD
        return (DEVIATIONS_NONE if empty else DEVIATIONS_NON_EMPTY), False
    held = reviewer_decisions(sections, owner_brief_present)
    missing = find_section(sections, DEVIATIONS_HEADING) is None
    return (DEVIATIONS_NON_EMPTY if held else DEVIATIONS_NONE), missing


def cmd_deviations(args):
    present = OWNER_BRIEF_PRESENT_FLAG in args
    rest = [arg for arg in args if arg != OWNER_BRIEF_PRESENT_FLAG]
    if len(rest) != 1:
        return usage()
    state, missing = mark_state(read(rest[0]), present)
    if missing:
        print(DEVIATIONS_MISSING_NOTE.replace("the review report", "the report"), file=sys.stderr)
    print(state)
    return EXIT_OK


def cmd_hold(args):
    conformance = option(args, CONFORMANCE_FLAG)
    rest = list(args)
    if CONFORMANCE_FLAG in rest:
        if conformance is None:
            return usage()
        del rest[rest.index(CONFORMANCE_FLAG):rest.index(CONFORMANCE_FLAG) + 2]
    if len(rest) != 1:
        return usage()
    report_text = read(rest[0])
    conformance_text = read(conformance) if conformance else ""
    # pr.sh passes --owner-brief-present exactly when it passes --conformance
    owner_brief_present = bool(conformance)
    body, decided = compose_body(report_text, conformance_text, owner_brief_present)
    if mark_state(body, owner_brief_present)[0] == DEVIATIONS_NONE:
        print(HOLD_NONE)
        return EXIT_OK
    # Held. Why: the kinds of line in the section, each once and in its order — and a body
    # mark_state holds with no line to show for it is held all the same
    reasons = []
    for reason, _ in decided:
        if reason not in reasons:
            reasons.append(reason)
    print("\n".join(reasons or [HOLD_DEVIATIONS]))
    return EXIT_OK


def cmd_summary(args):
    brief, conformance = option(args, "--owner-brief"), option(args, "--conformance")
    if not (brief and conformance):
        return usage()
    items, classes, _ = load_brief(brief)
    text = read(conformance)
    rows = section_rows(text, CONFORMANCE_HEADING)
    if not rows:
        print("conformance: the report has no '## %s' table" % CONFORMANCE_HEADING)
        return EXIT_OK
    by_id = result_by_id(rows)
    counts = {RESULT_DONE: 0, RESULT_PARTIAL: 0, RESULT_NOT_DONE: 0}
    for item_id, _ in items:
        if classes[item_id] != SCOPE_OWNED:
            continue
        said = by_id.get(item_id, RESULT_NOT_DONE)
        counts[said if said in counts else RESULT_NOT_DONE] += 1
    line = ("conformance: %d item(s) - %d done, %d partial, %d not done; %d file(s) out of scope"
            % (sum(counts.values()), counts[RESULT_DONE], counts[RESULT_PARTIAL],
               counts[RESULT_NOT_DONE], len(out_of_scope(text))))
    held = list(classes.values())
    unjudged = held.count(SCOPE_NOT_OWED) + held.count(SCOPE_PROCESS)
    if unjudged:
        line += "; %d item(s) not judged (not owed or process)" % unjudged
    print(line)
    return EXIT_OK


COMMANDS = {"items": cmd_items, "scope": cmd_scope, "round-budget": cmd_round_budget,
            "rulings": cmd_rulings,
            "table": cmd_table, "check-close": cmd_check_close,
            "pr-body": cmd_pr_body, "deviations": cmd_deviations, "hold": cmd_hold,
            "summary": cmd_summary}


def usage():
    print(__doc__.split("Exit codes:")[0].strip().splitlines()[0] + "\nsubcommands: "
          + ", ".join(COMMANDS), file=sys.stderr)
    return EXIT_USAGE


def main(argv):
    if len(argv) < 2 or argv[1] not in COMMANDS:
        return usage()
    return COMMANDS[argv[1]](argv[2:])


if __name__ == "__main__":
    sys.exit(main(sys.argv))
