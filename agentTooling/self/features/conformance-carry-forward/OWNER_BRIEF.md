# Owner brief — conformance-carry-forward

The owner's request (handoff of 2026-11-23, "Queue, by importance", item 1, with the entry to
file first and the small items to fold in; the owner's words, unchanged): work through
`self/BACKLOG.md` by importance, fixing the design issue behind each item, one feature at a
time. "start with the highest priority item".

## 1. Conformance carry-forward

Conformance flips an owned item from done to partial with no change to its evidence, which
costs a round. The design is already in the backlog: carry an item forward as done while its
evidence files are unchanged (`check-close --tracked`/`--round`).

## 2. A docs-only round budget

Pair it with the last unbuilt proposal of the close rework: a brief can pre-approve a small
budget of docs-only or merge-only rounds past the cap. This must be a mechanical rule with a
test.

## 3. Small items folded in, where this feature touches the same file

Small items to fold into whichever feature touches the same file:

- `python3 -I` for the harness's Python calls (a planted `re.py` can replace the stdlib);
- a Scope label in the brief that the parser doesn't read still renders;
- the TMPDIR-with-a-space temp file left behind;
- `run-review.sh` adding the audit stem to plans twice.

## 4. File the FENCE_RE gap first

To file first, before item 1. This entry isn't in `self/BACKLOG.md` yet:

- Gap: `split_sections` in `conformance.py` matches code fences with `FENCE_RE`
  (`^\s*(```|~~~)`). That pattern accepts any indentation and doesn't check the fence
  character or length. The parser and GitHub's page can therefore disagree about where a
  fence opens and closes, which hides a `[decide]` line from the parser while the page shows
  it.
- Status: main already behaves the same way, so #181 didn't loosen anything.
- Fix: match fences as CommonMark does: at most 3 spaces of indent, closed only by the same
  character at the same length or longer.
- Assertion: an indented pseudo-fence around a `[decide]` deviations section, followed by a
  later `None` section, still holds the PR.
- Raised by: owner-decisions-section's round-2 review.

File it; do not fix it here unless it naturally falls in scope.

## Scope

- **Owned:** 1, 2, 3, 4.
- **Not owed:** none. Outside this feature and not numbered above: fixing the FENCE_RE gap
  itself, `pr.sh`'s wording about what marks a PR (its next template-version bump), the
  look-alike `## Needs your decision` heading inside the report's acceptance section, the
  audit bar, and the rest of the queue — later features.
- **Process:** none. Starting the feature, the gate, the review and the close are process
  and carry no item number.
