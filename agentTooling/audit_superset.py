#!/usr/bin/env python3
"""The superset rule of the audit bar, decided mechanically (self/features/audit-bar/;
LIFECYCLE.md -> "The security audit", "The bar a finding has to clear").

A security audit that meets an input the head accepts and the base refused only by accident
tabulates that input's FAMILY -- every tampering of the same file or field it tried -- and
this script says, per row, whether the superset rule makes the row non-blocking. The auditor
supplies what it observed; the rule is applied here, not judged. EXECUTED, never imported:
templates/SECURITY_AUDIT.md tells the audit to run the copy in its throwaway checkout of the
head. It enforces nothing by itself (the close never calls it), so it is no audit path. Pure
standard library; reads one file, writes stdout.

Usage: audit_superset.py <family.tsv>

Input: one row per line, four TAB-separated cells, `#` lines and blank lines skipped:

  <input>  <head result>  <base result>  <base refusal>

  result        `allow`, `ask` or `deny` (for a lifecycle script, going on is `allow` and
                refusing is `deny`)
  base refusal  why the base did not allow it: `reason` (a rule of the base names the
                condition), `accident` (a crash, a traceback, a missing file, an unrelated
                error exit) or `none` (the base allowed it)

Output: one `<class><TAB><input>` line per row, in order, class one of

  no-regression  the head is not more permissive than the base for this input
  non-blocking   the head is more permissive, the base refused by accident, and across the
                 family the head refuses a superset of what the base refused for a reason:
                 at least one row is refused by the base for a reason, and no such row is
                 more permissive on the head (flag it `stricter overall`)
  blocking       every other regression

Exit 0 with the lines; exit 2, printing nothing on stdout, for a file it cannot read, a row
that is not four cells, an unknown result or refusal, an empty family, or a refusal that
contradicts the base's result (fail closed: the finding then stays blocking).
"""
import sys

# Results, least permissive first: a regression is a higher rank on the head
RESULT_RANK = {"deny": 0, "ask": 1, "allow": 2}
RESULT_ALLOW = "allow"
# Why the base did not allow an input
REFUSAL_REASON = "reason"
REFUSAL_ACCIDENT = "accident"
REFUSAL_NONE = "none"
REFUSALS = (REFUSAL_REASON, REFUSAL_ACCIDENT, REFUSAL_NONE)
# The classes printed
CLASS_NO_REGRESSION = "no-regression"
CLASS_NON_BLOCKING = "non-blocking"
CLASS_BLOCKING = "blocking"
# The input format
CELL_SEPARATOR = "\t"
CELL_COUNT = 4
COMMENT_PREFIX = "#"
# Exit codes
EXIT_OK = 0
EXIT_UNREADABLE = 2
USAGE = "usage: audit_superset.py <family.tsv>"


class FamilyError(Exception):
    """The family table cannot be read as one."""


def parse_family(text):
    """[(input, head, base, refusal)] for the table's rows, or FamilyError."""
    rows = []
    for number, line in enumerate(text.split("\n"), start=1):
        if not line.strip() or line.startswith(COMMENT_PREFIX):
            continue
        cells = [cell.strip() for cell in line.split(CELL_SEPARATOR)]
        if len(cells) != CELL_COUNT or not cells[0]:
            raise FamilyError(f"line {number}: not {CELL_COUNT} tab-separated cells")
        label, head, base, refusal = cells
        if head not in RESULT_RANK or base not in RESULT_RANK:
            raise FamilyError(f"line {number}: a result is one of {sorted(RESULT_RANK)}")
        if refusal not in REFUSALS:
            raise FamilyError(f"line {number}: a base refusal is one of {list(REFUSALS)}")
        if (base == RESULT_ALLOW) != (refusal == REFUSAL_NONE):
            raise FamilyError(f"line {number}: base result {base} with refusal {refusal}")
        rows.append((label, head, base, refusal))
    if not rows:
        raise FamilyError("no rows")
    return rows


def is_regression(head, base):
    """True when the head is more permissive than the base."""
    return RESULT_RANK[head] > RESULT_RANK[base]


def classify(rows):
    """[(class, input)] for the family: the superset rule applied to every row."""
    reasoned = [row for row in rows if row[3] == REFUSAL_REASON]
    superset_holds = bool(reasoned) and not any(
        is_regression(head, base) for _, head, base, _ in reasoned)
    classes = []
    for label, head, base, refusal in rows:
        if not is_regression(head, base):
            verdict = CLASS_NO_REGRESSION
        elif refusal == REFUSAL_ACCIDENT and superset_holds:
            verdict = CLASS_NON_BLOCKING
        else:
            verdict = CLASS_BLOCKING
        classes.append((verdict, label))
    return classes


def main(argv):
    if len(argv) != 2:
        print(USAGE, file=sys.stderr)
        return EXIT_UNREADABLE
    try:
        with open(argv[1], encoding="utf-8", newline="") as handle:
            rows = parse_family(handle.read())
    except (OSError, UnicodeDecodeError, FamilyError) as error:
        print(f"audit_superset: {error}", file=sys.stderr)
        return EXIT_UNREADABLE
    for verdict, label in classify(rows):
        print(f"{verdict}{CELL_SEPARATOR}{label}")
    return EXIT_OK


if __name__ == "__main__":
    sys.exit(main(sys.argv))
