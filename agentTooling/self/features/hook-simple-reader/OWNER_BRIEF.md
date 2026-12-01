# Owner brief — hook-simple-reader

The owner's request (handoff of 2026-11-23, "Queue, by importance", item 3, as the queue
records it): "hook allowlist build (DESIGN-2026-11-19-hook-allowlist.md §8; remove 3
planted-link approvals)". On 2026-11-23 the owner answered "Yes" to building it.

`self/DESIGN-2026-11-19-hook-allowlist.md` §8 builds the allowlist as three features in a
fixed order. This is the first, `hook-simple-reader`: the reader and the harness, with no
verdict changes. The items below are §8's own bullets for it. The three planted-link
approvals are removed by the second feature (`hook-allowlist-approval`), which reads through
this one's reader, so they are not owed here.

## 1. The reader

`hooks/simple_line.py`: the grammar of the design's §1 as one function, its character sets
named constants, stdlib only, with its row in `hooks/README.md`.

## 2. The differential harness

`self/tests/hook-grammar-differential.sh`, checks 1 and 2 of the design's §4, recorded by
`self/gate.sh` and listed in `self/tests/README.md`. Checks 1 and 2 pass under every shell
found.

## 3. The grammar table

A table of lines in and outside the grammar, one per condition of §1, each outside row with
the condition that refuses it.

## 4. No verdict changes

The hook's own tests are untouched and green, and `git diff` of
`hooks/allow-repo-commands.sh` is empty.

## Scope

- **Owned:** 1, 2, 3, 4.
- **Not owed:** none. Outside this feature and not numbered above: the second and third
  build features of the design (`hook-allowlist-approval`, which removes the three
  planted-link approvals, and `hook-allowlist-deny`), the differential's two later checks,
  and the rest of the queue — later features.
- **Process:** none. Starting the feature, the gate, the review and the close are process
  and carry no item number.
