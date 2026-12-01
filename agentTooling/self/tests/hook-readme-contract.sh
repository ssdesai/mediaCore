#!/usr/bin/env bash
set -uo pipefail

# Self-test for "The contract" in hooks/README.md: every guarantee the README states has a
# gate test that exists. Run by self/gate.sh, or by hand:
#   bash self/tests/hook-readme-contract.sh
#
# The section holds one table, `| # | Guarantee | Held by |`, rows G1 to G7 (design
# self/DESIGN-2026-11-19-hook-allowlist.md §5). A "Held by" cell is read as a list of
# names in backticks: a `*.sh` name is a test file under self/tests/ that self/gate.sh
# records, and every other name is a table (`GIT_DENY`, or a family written `ENTRY_*`)
# that one of the test files the same cell names assigns. A numbered check written after a
# file name ("check 3", "checks 1 and 2", "H20", "10d") is looked up in that file's text.
#
# Asserts:
#   1. the README has the section, and its table has the rows G1 to G7, each once;
#   2. no "Held by" cell names a test file that does not exist, a file the gate does not
#      record, a table none of its files assigns, or a numbered check its file lacks; and
#      every cell names at least one test file;
#   3. and so that 2 can fail: the same reading of the README with one cell planted — a
#      cell naming no test, a test file that does not exist, a table no file assigns, a
#      numbered check the file lacks — reports that cell and no other.
#
# No model, no network.

AT="$(cd "$(dirname "$0")/../.." && pwd)"

echo "hook-readme-contract"
python3 -I -B - "$AT" <<'PY'
import os
import re
import sys

ROOT = sys.argv[1]

# Where the contract is, and what holds it
README = os.path.join(ROOT, "hooks", "README.md")
TESTS_DIR = os.path.join(ROOT, "self", "tests")
GATE = os.path.join(ROOT, "self", "gate.sh")
GATE_TEST_PREFIX = "self/tests/"
SECTION_HEADING = "The contract"
HEADING_RE = re.compile(r"^(#+)\s+(.*?)\s*$")
TABLE_HEADER_CELLS = ["#", "Guarantee", "Held by"]
GUARANTEES = ["G%d" % number for number in range(1, 8)]

# How a "Held by" cell is read
NAME_RE = re.compile(r"`([^`]+)`")
TEST_FILE_SUFFIX = ".sh"
FAMILY_MARK = "*"
TABLE_ASSIGNMENT = r"^%s\s*="
FAMILY_ASSIGNMENT = r"^%s\w*\s*="
NUMBERED_RES = [
    (re.compile(r"\bchecks? (\d)(?: and (\d))?"), "check %s"),
    (re.compile(r"\b(H\d+)\b"), "%s"),
    (re.compile(r"\b(\d+[a-z])\b"), "%s"),
]

# The planted cells of assertion 3: (what is wrong, the cell)
PLANTED_ROW = "G7"
PLANTED = [
    ("a cell naming no test", "the orchestrator's tables, as they are"),
    ("a test file that does not exist", "`hook-no-such-test.sh`"),
    ("a table no file assigns", "`hook-orchestrator-role.sh` `NO_SUCH_TABLE`"),
    ("a numbered check the file lacks", "`hook-grammar-differential.sh` check 9"),
]

failures = 0


def check(label, problems, total):
    global failures
    if problems:
        failures += 1
        print("  FAIL  %s: %d of %d" % (label, len(problems), total))
        for problem in problems:
            print("          %s" % (problem,))
    else:
        print("  ok    %s (%d cases)" % (label, total))


def contract_rows(text):
    """The table rows of the section, as (guarantee number, held-by cell); None with no
    section or no table under it."""
    rows, depth, header = [], None, False
    for line in text.split("\n"):
        heading = HEADING_RE.match(line)
        if heading:
            if depth is not None and len(heading.group(1)) <= depth:
                break
            if heading.group(2) == SECTION_HEADING:
                depth = len(heading.group(1))
            continue
        if depth is None or not line.startswith("|"):
            continue
        cells = [cell.strip() for cell in line.strip().strip("|").split("|")]
        if cells == TABLE_HEADER_CELLS:
            header = True
        elif header and len(cells) == len(TABLE_HEADER_CELLS) and cells[0] in GUARANTEES:
            rows.append((cells[0], cells[-1]))
    return rows if header else None


def cell_problems(cell, recorded):
    """What a "Held by" cell names that is not there."""
    problems, files = [], []
    names = NAME_RE.findall(cell)
    for name in names:
        if not name.endswith(TEST_FILE_SUFFIX):
            continue
        if not os.path.isfile(os.path.join(TESTS_DIR, name)):
            problems.append("no test file %s" % name)
        elif GATE_TEST_PREFIX + name not in recorded:
            problems.append("the gate does not record %s" % name)
        else:
            files.append(name)
    if not files and not problems:
        problems.append("names no test")
    texts = {name: open(os.path.join(TESTS_DIR, name), encoding="utf-8").read() for name in files}
    for name in names:
        if name.endswith(TEST_FILE_SUFFIX):
            continue
        form = FAMILY_ASSIGNMENT if name.endswith(FAMILY_MARK) else TABLE_ASSIGNMENT
        wanted = re.compile(form % re.escape(name.rstrip(FAMILY_MARK)), re.MULTILINE)
        if not any(wanted.search(text) for text in texts.values()):
            problems.append("no file of the cell assigns %s" % name)
    # a numbered check belongs to the file named last before it
    pieces = re.split(r"(`[^`]+%s`)" % re.escape(TEST_FILE_SUFFIX), cell)
    for at in range(1, len(pieces), 2):
        name, after = pieces[at].strip("`"), pieces[at + 1]
        for pattern, form in NUMBERED_RES:
            for found in pattern.finditer(NAME_RE.sub("", after)):
                for number in filter(None, found.groups()):
                    if name in texts and (form % number) not in texts[name]:
                        problems.append("%s has no %s" % (name, form % number))
    return problems


def contract_problems(text, recorded):
    rows = contract_rows(text)
    if rows is None:
        return ["no section %r with a %s table" % (SECTION_HEADING, " | ".join(TABLE_HEADER_CELLS))]
    numbers = [number for number, _cell in rows]
    problems = ["row %s is there %d times" % (number, numbers.count(number))
                for number in GUARANTEES if numbers.count(number) != 1]
    for number, cell in rows:
        problems += ["%s: %s" % (number, problem) for problem in cell_problems(cell, recorded)]
    return problems


readme = open(README, encoding="utf-8").read()
recorded = open(GATE, encoding="utf-8").read()
check("the README's contract has rows G1 to G7, and each \"Held by\" cell names tests and "
      "tables that exist", contract_problems(readme, recorded), len(GUARANTEES))

rows = contract_rows(readme) or []
real = dict(rows).get(PLANTED_ROW)
for what, cell in PLANTED:
    if real is None:
        check("planted: %s is reported" % what, ["no row %s to plant in" % PLANTED_ROW], 1)
        continue
    planted = contract_problems(readme.replace(real, cell), recorded)
    before = contract_problems(readme, recorded)
    new = [problem for problem in planted if problem not in before]
    check("planted: %s is reported, on its own row and no other" % what,
          [] if new and all(problem.startswith(PLANTED_ROW + ":") for problem in new)
          else [new or "not reported"], 1)

sys.exit(1 if failures else 0)
PY
rc=$?
if (( rc == 0 )); then echo "hook-readme-contract: all checks passed"; else echo "hook-readme-contract: FAILED"; fi
exit "$rc"
