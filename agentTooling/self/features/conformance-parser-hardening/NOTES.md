# conformance-parser-hardening — notes

Four `self/BACKLOG.md` entries, closed in `conformance.py` with one change to the close's
carry-forward lists in `feature-close.sh`.

## Item 1 — fences

`fence_step(line, fence)` is the one matcher; `numbered_items`, `scope_sections` and
`split_sections` all call it (`FENCE_RE` is gone). Open: `^ {0,3}` then three or more
backticks (the rest of the line holding no backtick) or three or more tildes. Close: the same
character, a run at least as long, at most three spaces in, nothing but spaces or tabs after.
A tab is no indent of at most three spaces (CommonMark expands it to the next tab stop).

Not done, and filed as a new BACKLOG entry: container blocks. A fence opened one to three
spaces in under a list item ends, for a renderer, where the item ends; the parser keeps it
open. `main`'s `FENCE_RE` read it the same way, so this is no regression, but it is the one
place the parser and the page can still disagree about a fence. The narrowed "four crafted
report shapes" entry points at it.

## Item 2 — the PR body

What changes in `pr-body`'s output for a report, all documented in `LIFECYCLE.md` rule 4 and
the docstring:

- The acceptance section is its heading, a blank line and its table rows (lines that open
  with `|`, indentation stripped). Every archived `review-report.md` in `self/features/`
  has nothing else there (surveyed at the start), so for them the section is byte for byte
  what it was apart from the next point (`owner-decisions-section.sh` U12g pins the
  ordinary case).
- In the rows a `<` outside a code span is written `&lt;` (renders the same; a raw `<h2>`
  in a cell no longer draws a heading inside the table). Cells are split at a `|` no
  backslash escapes, as GFM splits them before inline parsing, so a code span is read per
  cell. Rows with no header-and-delimiter pair render as a paragraph, where a span can pair
  across cells, so there every `<` is escaped.
- `<!--` is escaped everywhere the body carries report text: the notes, the verdict
  preamble and every other section (before: only the acceptance table). Inside a code span
  or fence this now shows as `&lt;!--` — the parser cannot know which fences the forge
  reads (item 1's residue), so the escape does not try.

## Item 3 — Scope decoys

`decoy_text` normalises a line (NFKC, case-fold, Cf removed, HTML tags, `[ ]`/`[x]` task
markers, `* _ \` | # \\` removed, then indentation, `>` and list markers stripped), and
`SCOPE_DECOY_LABEL_RE` searches it ANYWHERE for a label word (not preceded by a letter)
followed by a colon-like character. Anywhere, not only at the start, because a table row's
label can sit in a later cell. A well-formed bullet `scope_lists` read is skipped first, as
before. The colon set is `:` plus look-alikes NFKC does not fold (ratio `∶`, modifier-letter
`꞉`, `˸`, `ː`, Hebrew `׃`, Armenian `։`, Ethiopic `፡`); the fullwidth, small and vertical
colons NFKC folds are listed too, for the reader.

`### Owned: 2` (D11) is a heading, and a heading ends the Scope section, so the decoy never
reached the rule. `scope_sections(text, with_end=True)` appends the heading that ends each
section, and only the decoy rule reads that form; `scope_lists` and `round_budget` still read
the body alone.

Cost of failing closed: a continuation line of a Scope bullet that says, say, `the review
process: none` now refuses the brief. The refusal names the line and the spelling to use.

## Item 4 — bookkeeping and the carry

- `feature-close.sh`: `--tracked` is now `git diff -z --no-renames --name-only <empty tree>
  <judged head> -- :(top) <the CONFORMANCE_EXCLUDES pathspecs>`, the same pathspecs every
  `--round` list uses, so both lists leave out exactly the same files. `ls-tree` takes no
  exclude pathspec, hence the diff from git's empty tree (`git hash-object -t tree
  /dev/null`, which works for a SHA-1 or SHA-256 repository).
- `--bookkeeping <file>`: one `<feature-rel>/<member>` per line, written from
  `CONFORMANCE_BOOKKEEPING` (never restated). `bookkeeping_patterns` matches the entry
  whole anywhere (an absolute or vendored spelling contains it), and every tail of it from a
  later component (`NOTES.md`, `<slug>/NOTES.md`, `escalations/`) only where no `\w . / -`
  stands before it. So `hooks/README.md` is another file, while a bare `README.md` may be
  the feature's manifest and refuses the carry. `*` (the gate-report member) matches within
  one component. Without `--bookkeeping` nothing changes (the unit tests' direct calls).
- Cost: a done whose evidence says just `README.md` is no longer carried. Fail-closed is
  what the entry asked; an evidence cell naming the README by its folder still carries.
