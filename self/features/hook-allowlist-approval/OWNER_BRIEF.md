# Owner brief — hook-allowlist-approval

The owner's request (handoff of 2026-11-23, "Queue, by importance", item 3, as the queue
records it): "hook allowlist build (DESIGN-2026-11-19-hook-allowlist.md §8; remove 3
planted-link approvals)". The owner chose "Three features, as designed" on 2026-11-23, and on
2026-11-23 (10:12 PM ET), after the first feature merged as PR #184, asked: "Have a new
implementer do the next feature".

`self/DESIGN-2026-11-19-hook-allowlist.md` §8 builds the allowlist as three features in a
fixed order. This is the second, `hook-allowlist-approval`: `command_allowed` reads through
the reader the first feature added (`hooks/simple_line.py`). It can only narrow what the hook
approves, except for the three kinds of line the design's §1 names as newly approvable. The
items below are §8's own bullets and assertions for it.

## 1. The approval reads through the reader

`command_allowed` in `hooks/allow-repo-commands.sh` asks `simple_line` for the line's
commands and applies the design's §1 "Approvable" tier before today's per-command rules,
which do not change. `shlex`, `shell_active_outside_quotes`, `braces_simple`, the brace
expansion, `quoted_separator_word`, `HARMLESS_REDIRECT_RE` and `fails_closed` leave the
approval path.

## 2. bash is asked before an ALLOW

`bash_refuses` is asked about every line `command_allowed` is about to approve, and a refusal
withdraws the approval. The fail-closed cases of `hook-cloud-profile.sh` H20 (no bash, a
timeout, any output) withdraw an approval.

## 3. The new reasons

Each shape of the design's §1 table "What is approved today and falls outside" is sent back
with a reason naming its rewrite. The eleven rows of the design's §6 that move from ALLOW to
sent back are moved to a REWRITE table with the reason asserted, never deleted.

## 4. The planted-link approvals are gone

The three lines of the design's "The defect" (`cat 'a >/dev/null b'`, `cat dir/[^i]*`, and
the double-quoted backslash-backtick path), each with its link planted, are not approved.
Nor are `ls src &`, `ls src;` and `cat =python3`.

## 5. Nothing else moves towards an approval

Every other row of the seven approval tables keeps its verdict, and no row anywhere moves
towards an approval, beyond the three kinds of line the design's §1 names as becoming
approvable.

## 6. Differential check 3

`self/tests/hook-grammar-differential.sh` gains check 3 of the design's §4 (a line the hook's
`main()` approves that is not approvable under §1 fails the gate), and it passes under every
shell found.

## 7. The conventions

`CONVENTIONS.md` § Shell commands gains the rows for the shapes of item 3. `hooks/README.md`
and the READMEs of every folder touched describe the approval as it now is.

## Scope

- **Owned:** 1, 2, 3, 4, 5, 6, 7.
- **Not owed:** none. Outside this feature and not numbered above: the third build feature
  of the design (`hook-allowlist-deny`: the deny side, the deletions, the README contract
  section, the differential's last check, the backlog entries removed by name), a run of the
  harness under the owner's Mac shells, and the rest of the queue.
- **Process:** none. Starting the feature, the gate, the review and the close are process
  and carry no item number.
