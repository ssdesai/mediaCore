# 02 — review: conformance-parser-hardening

Round 2. Round 1 (review, security audit and conformance check) came back clean. Since its
judged head, two commits landed: `conformance-parser-hardening: backlog`, filing the
audit's eight non-blocking findings and round 1's two review suggestions in
`self/BACKLOG.md`, and `conformance-parser-hardening: manifest`, filling the feature
manifest's prose (`self/features/conformance-parser-hardening/README.md`, above its
machine-readable fence) which the close refused as still the template's text. Nothing
else changed. Review the whole diff against the items below as round 1 did, and check that
the manifest prose and the new BACKLOG entries describe the work truly. "No findings" is a
legitimate verdict: report a finding only when you can name the input that shows it.

## What the feature was supposed to do

The owner reads the PR page; the close reads `conformance.py`. Wherever the two disagree
about where a fence, a section or a Scope label is, a report or brief can show the owner one
thing and the close another. Four items close four such gaps, from the owner's brief
(`self/features/conformance-parser-hardening/OWNER_BRIEF.md`) and the four `self/BACKLOG.md`
entries it names.

1. **Fences as CommonMark reads them.** A fence opens only at an indent of at most three
   spaces and closes only with the same character at the same length or longer, nothing but
   whitespace after it; a backtick fence's info string holds no backtick. One shared matcher
   serves `split_sections`, `numbered_items` and `scope_sections`. Test: an indented
   pseudo-fence around a `[decide]` deviations section, followed by a later `None` section,
   still holds the PR; a well-formed fenced block is still read as before.
2. **No look-alike decisions heading.** `pr-body` renders the acceptance section as its
   heading and table rows only, and escapes `<!--` in every report section the body
   carries. Test: a report whose acceptance section holds ` ## Needs your decision` and
   `None` yields a body whose first rendered heading of that name is the harness's; a report
   whose deviations section ends `<!--` yields a body in which `## Review verdict` still
   renders. Ordinary output unchanged apart from what the feature documents.
3. **Scope decoys fail closed.** Any Scope line that — case-folded, with format characters,
   HTML tags, emphasis, task markers, table pipes, heading `#`s and backslash escapes
   removed — holds a label word followed by a colon-like character, and was not read as a
   bullet, refuses the brief. Test: each of the eight spellings refuses in
   `self/tests/owner-brief-scope.sh`; a well-formed Scope still passes.
4. **Bookkeeping anchors no carry.** `feature-close.sh` leaves `CONFORMANCE_BOOKKEEPING` out
   of `--tracked` as well, and the carry is refused when any evidence text names a
   bookkeeping path. Test: with an earlier round's `done` citing the feature's `NOTES.md`
   and that file changed since, the close refuses on the item.

Also owed: `LIFECYCLE.md` and `self/tests/README.md` updated where they describe these, the
four BACKLOG entries removed, and the "four crafted report shapes" entry narrowed where
item 1 closes its FENCE_RE part.

Excluded: the other three crafted report shapes; `templates/plans/pr.sh` and `self/pr.sh`;
`analysis/capture_planning.py` and the claim-check block of `feature-close.sh`.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff.

## Contracts to hold it to

- `conformance.py` stays one executed, pure-stdlib script, run as `python3 -I -B` by the
  close; its exit codes (0–5) and subcommand output shapes do not change.
- One fence matcher, used by all three parsers.
- `pr-body` and `hold` still compose one body, so the title mark and the hold stay one
  decision; the decisions section is still composed, never copied, and stands second.
- The decoy rule never refuses a well-formed Scope.
- `feature-close.sh`: only the carry-forward's `--tracked`/`--round` lists change; the
  bookkeeping list is `plan-runner-roots.sh`'s `CONFORMANCE_BOOKKEEPING`, never restated.
- Magic values are named constants; READMEs touched where their folder changed.
- The manifest's machine-readable fence is untouched by hand; its prose is true of the diff.
- `./self/gate.sh` passes.

## Verdict
