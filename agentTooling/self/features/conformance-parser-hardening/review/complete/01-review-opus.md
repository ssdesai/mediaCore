# 01 — review: conformance-parser-hardening

Review the diff against the four items below, taken from the owner's brief
(`self/features/conformance-parser-hardening/OWNER_BRIEF.md`) and the four `self/BACKLOG.md`
entries it names. Judge what the diff does against what they ask, not against the builder's
notes. "No findings" is a legitimate verdict: report a finding only when you can name the
input that shows it.

## What the feature was supposed to do

The owner reads the PR page; the close reads `conformance.py`. Wherever the two disagree
about where a fence, a section or a Scope label is, a report or brief can show the owner one
thing and the close another. Four items close four such gaps.

1. **Fences as CommonMark reads them** (entry "`conformance.py` reads a code fence where a
   renderer reads none, and the reverse"). A fence opens only at an indent of at most three
   spaces (a tab is not such an indent) and closes only with the same character at the same
   length or longer, nothing but whitespace after it; a backtick fence's info string holds
   no backtick. One shared matcher serves `split_sections`, `numbered_items` and
   `scope_sections`. Test: an indented pseudo-fence (four spaces) around a `[decide]`
   deviations section, followed by a later `None` section, still holds the PR; a well-formed
   fenced block is still read as before (a heading inside it is text).
2. **No look-alike decisions heading** (entry "A review report can still draw a look-alike
   'Needs your decision' heading above the harness's…"). `pr-body` renders the acceptance
   section as its heading and its table rows only, and escapes comment openers (`<!--`) in
   every report section the body carries — the deviations notes, the verdict preamble and
   every other section. Test: a report whose acceptance section holds
   ` ## Needs your decision` and `None` yields a body whose first rendered heading of that
   name is the harness's; a report whose deviations section ends `<!--` yields a body in
   which `## Review verdict` still renders. `pr-body`'s output for an ordinary report is
   unchanged apart from what the feature documents.
3. **Scope decoys fail closed** (entry "Scope decoys the decoy rule does not see"). Any
   Scope line that — case-folded, with format characters (Unicode category Cf), HTML tags,
   emphasis, task markers, table pipes, heading `#`s and backslash escapes removed — holds a
   label word followed by a colon-like character, and was not read as a bullet, refuses the
   brief. Test: each of the eight spellings (fullwidth colon, HTML tag, zero-width character
   inside the label, single-asterisk emphasis, table row, heading, task marker,
   backslash-escaped list marker) refuses in `self/tests/owner-brief-scope.sh`; a well-formed
   Scope still passes.
4. **Bookkeeping anchors no carry** (entry "The conformance carry-forward does not see a
   change to a bookkeeping file in the feature's own directory…"). `feature-close.sh`
   leaves the feature directory's `CONFORMANCE_BOOKKEEPING` out of `--tracked` as it does
   out of each `--round` list, and `conformance.py check-close` refuses a carry when any
   evidence text it reads for the item names a bookkeeping path. Test: with an earlier
   round's `done` citing the feature's `NOTES.md` and that file changed since, the close
   refuses on the item.

Also owed: `LIFECYCLE.md` and `self/tests/README.md` updated where they describe these, the
four `self/BACKLOG.md` entries removed, and the "four crafted report shapes" entry narrowed
where item 1 closes its FENCE_RE part.

Excluded: the other three crafted report shapes of that entry (code spans against
punctuation, an opener after a non-space, line-break characters, a second `## Conformance`
heading); `templates/plans/pr.sh` and `self/pr.sh` (untouched, waiting for a template bump);
`analysis/capture_planning.py` and the claim-check block of `feature-close.sh` (a sibling
feature's).

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff.

## Contracts to hold it to

- `conformance.py` stays one executed, pure-stdlib script, run as `python3 -I -B` by the
  close; its exit codes (0–5) and subcommand output shapes do not change. Its module
  docstring describes the fence rule, the acceptance rendering, the comment-opener escape,
  the decoy rule and the bookkeeping refusal as built.
- One fence matcher, used by all three parsers; no caller keeps `FENCE_RE`'s old
  any-indent, either-character toggle. `numbered_items` still ends a list at a fence at
  column 0.
- `pr-body` and `hold` still compose one body, so the title mark and the hold stay one
  decision (`self/tests/owner-decisions-section.sh` U9, `held-pr-no-merge-request.sh` U2).
  The decisions section is still composed, never copied, and still stands second.
- The decoy rule never refuses a well-formed Scope (the existing fixtures of
  `owner-brief-scope.sh`, `brief-conformance.sh`, `held-pr-no-merge-request.sh` and
  `owner-decisions-section.sh` still start), nor a wrapped bullet line that merely uses a
  label word without a colon.
- `feature-close.sh`: only the carry-forward's `--tracked`/`--round` lists change; the
  bookkeeping list is `plan-runner-roots.sh`'s `CONFORMANCE_BOOKKEEPING`, read, never
  restated. A carry still fails closed: every case of `brief-conformance.sh` V1/V2/Z3 holds.
- Magic values are named constants at the top of the file (`CONVENTIONS.md` → "Named
  constants"); READMEs touched where their folder changed.
- New assertions sit beside the related ones in `brief-conformance.sh`,
  `owner-brief-scope.sh` and `owner-decisions-section.sh`, and fail on `main`'s
  `conformance.py`. In tests, a quiet grep at the end of a pipe is `| grep >/dev/null`.
- `./self/gate.sh` passes.

## Verdict
