#!/usr/bin/env bash
set -uo pipefail

# The differential harness for `simple_line` in hooks/simple_line.py, the reader of the
# simple-line grammar (self/DESIGN-2026-11-19-hook-allowlist.md §1, §4), with the shells
# themselves as the oracle. Run by self/gate.sh, or by hand:
#   bash self/tests/hook-grammar-differential.sh
#
# A reader that models a shell is checked against the shell. Four things are put to it:
#
#   the tables     IN_GRAMMAR and OUTSIDE_GRAMMAR: one line per condition of §1, each inside
#                  row with the reading the reader owes and each outside row with the
#                  condition that refuses it. Read, never run (their words are paths).
#   corpus A       every string of up to EXHAUSTIVE_MAX tokens after a fixed `p0 `, and
#                  RANDOM_CASES longer ones from a fixed seed, over an alphabet holding every
#                  character class the grammar admits or refuses.
#   corpus B       BUILT_CASES lines built FROM the grammar's productions, heredoc words with
#                  hostile bodies included, each with the reading the production implies.
#   corpus C       CHECK4_CASES lines that each hold a ref-moving git command, for check 4.
#
# Every line of A the reader places in the grammar, and every line of B, is then run by each
# shell found (bash always; zsh when installed: Claude Code runs the Bash tool in the user's
# own shell, and on macOS that is zsh by default): `eval`ed in a subshell whose PATH names
# nothing, in an empty directory of its own that is also its HOME, with `p0`, `a`, `b`, `git`
# and `cd` defined as functions that log their arguments. No alphabet holds a `/`, so no line
# can name a path outside its directory, and nothing but the logging functions (and a `cat`
# that only copies the heredoc word's body) can run.
#
# Asserts, as the design's §4 numbers them:
#   1. per shell, on every line the reader places in the grammar: each invocation the shell
#      made is a command the reader returned (the same program, the same words, a pattern
#      standing for itself or for the names it matched, the same `V` environment prefix);
#      each file the shell created is a redirect target the reader returned; the shell's
#      own `-n` finds no syntax error; and every command the line owes was invoked (each
#      stub succeeds, so a command runs unless a `||` skips it: a shell that stops on an
#      expansion error the reader did not foresee fails here, where "ran nothing" would
#      otherwise pass).
#   2. every line of corpus B is in the grammar, and the reader's reading is the one the
#      production implies.
#   3. no line the hook's `main()` approves is outside §1's "Approvable" tier: every line of
#      both corpora and of the tables is put to hooks/allow-repo-commands.sh, loaded and
#      called in-process with an empty fixture directory as the project root and the stubs
#      `p0`, `a` and `b` added to its read-only programs, and each line it answers `allow` for
#      must be one the reader places in the grammar with no environment prefix, no heredoc
#      word, no line break or `..` in a word, and no redirect but `2>&1` and an output
#      redirect to `/dev/null` — the tier as this file states it, apart from the hook.
#   4. per shell, on every line of corpus C: when the shell
#      itself invoked `git` with arguments the hook's `git_mutates` calls ref-moving, the
#      hook's `main()` answered a deny that holds: `deny` each of DENY_HOLDS_CALLS times in
#      one session, so no rewrite deny that decays to an `ask` passes. Every such line names
#      git, so the reader's commands (in the grammar) or the name alone (outside it) owe the
#      deny. Corpus C is CHECK4_CASES lines built for it from a fixed seed: a ref-moving git
#      command, its words under every quoting the grammar admits or refuses, behind an
#      environment prefix, a wrapper, a reserved word, a group, a subshell, a substitution, a
#      heredoc, a comment, a line break or a redirect. They are run whether or not the reader
#      places them in the grammar.
# And so that none can pass vacuously: the comparison flags each KNOWN_DISAGREEMENTS row (a
# wrong reading handed to it on purpose), each shell really ran a floor of lines, the
# tables name every condition the reader defines, the hook approves a floor of lines, and it
# approves each row of APPROVED_BY_MAIN and no row of NEVER_APPROVED or REFUSED_BY_THE_RULES;
# for check 4, each shell ran a ref-moving git on a floor of lines, some in the grammar and
# some outside it, a judge that never denies is flagged on every one of them, and the hook
# itself, with its outside-grammar git deny switched off, is flagged too.
#
# No model, no network.

AT="$(cd "$(dirname "$0")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "hook-grammar-differential"
env -u CLAUDE_CODE_REMOTE AGENTTOOLING_PROFILE=local \
python3 -I -B - "$AT/hooks/simple_line.py" "$TMP" "$AT/hooks/allow-repo-commands.sh" <<'PY'
import collections
import concurrent.futures
import importlib.machinery
import importlib.util
import io
import itertools
import json
import multiprocessing
import os
import random
import re
import shutil
import signal
import subprocess
import sys
import time

READER, TMP, HOOK = sys.argv[1], sys.argv[2], sys.argv[3]

# Corpus A: the token alphabet
STUBS = ["p0", "a", "b", "git", "cd"]
TOKENS = STUBS + [
    "push", "-f", "main",                               # the git words
    " ", "\t", "'", '"',                                # blanks and quotes
    ";", "|", "&&", "||", "&",                          # separators, and the & that is none
    ">", ">>", "1>", "1>>", "2>", "2>>", "&>", "<", "2>&1",
    "#", "\\", "$", "*", "?", "=", "~", "^",
    "(", ")", "{", "}", "[", "]", "!",
    "\n", "\r", "\u00a0",                               # line breaks, a non-ASCII blank
    "if", "time",                                       # reserved words
    "V=", "-", "1", "+",                                # an assignment, zsh's `-`, a digit
]
PREFIX = "p0 "
EXHAUSTIVE_MAX = 3
RANDOM_CASES = 40000
RANDOM_MIN, RANDOM_MAX = 4, 9
RANDOM_SEED = 20261123

# Corpus B: the productions' material
BUILT_CASES = 3000
BUILT_SEED = 20261124
BUILT_MAX_COMMANDS = 3
BUILT_MAX_ITEMS = 4
BUILT_MAX_PIECES = 3
BUILT_MAX_PIECE_LENGTH = 4
UNKNOWN_PROGRAM = "zz"
LOGGED_VARIABLE = "V"
OTHER_VARIABLE = "W_1"
SEPARATORS = ["&&", "||", ";", "|"]
REDIRECT_OPERATORS = [">", ">>", "1>", "1>>", "2>", "2>>", "&>", "<"]
DUPLICATE_STDERR = "2>&1"
BLANKS = [" ", "\t"]
ALNUM = "ab01"
BARE_PLAIN = list(ALNUM) + list("_-.:@%+,")
SUFFIXES = ["~", "^"]
PATTERNS = ["*", "?"]
SINGLE_QUOTED = list("ab $`\\\"#;&|<>(){}[]!*?~^=\n\t\r") + ["\u00e9"]
# (as written, as the shell reads it) inside double quotes
DOUBLE_QUOTED = [(c, c) for c in "ab #;&|<>(){}[]!*?~^='\n\t"] + [("\u00e9", "\u00e9")] + [
    ("\\$", "$"), ("\\`", "`"), ('\\"', '"'), ("\\\\", "\\"),
    ("\\a", "\\a"), ("\\ ", "\\ "), ("\\'", "\\'")]
HEREDOC_DELIMITERS = ["EOF", "MSG", "_E1"]
HEREDOC_LINES = [
    "plain message", "", "it's \"quoted\" and `ticked` and $(p0 PWNED) and ${HOME} and \\",
    "x ) \" ; p0 PWNED ; echo \"(", "x )\" ; p0 PWNED ; echo \"$(cat <<'EOF'", ")\"",
    "p0 PWNED", "echo \"", " EOF", "\tMSG", "# a comment", "\ttabbed", "'", "\"", ")",
    "$(", "`", "\\", "a EOF", "<<'EOF'",
]

# Corpus C: a ref-moving git command in every setting the deny side owes a deny in (check 4)
CHECK4_CASES = 6000
CHECK4_SEED = 20261125
GIT_STUB = "git"
CHECK4_GIT_SPELLINGS = ["git", "git", "git", "'git'", '"git"', "g'i't", 'g""it', "gi\\t", "\\git",
                        "gi\\\nt"]
CHECK4_GLOBAL_OPTIONS = ["", "", "", "-C . ", "-c a=b ", "--git-dir=. ", "-C  .\t"]
CHECK4_REF_MOVING = [
    ["push", "-f", "main"], ["push", "--force", "main"], ["push", "main", "--force-with-lease"],
    ["push", "-uf", "main"], ["push", "--force-w", "main"], ["reset", "--hard"], ["clean", "-fd"],
    ["rebase", "main"], ["stash"], ["stash", "pop"], ["branch", "-D", "main"], ["branch", "new"],
    ["checkout", "-b", "x"], ["checkout", "-qb", "x"], ["switch", "-c", "x"],
    ["worktree", "add", "x"],
]
# (before, after): each pair leaves the git command where the shell runs it
CHECK4_WRAPS = [
    ("", ""), ("", ""), ("", ""), ("V=1 ", ""), ("V=1 W_1=2 ", ""), ("p0 ; ", ""), ("p0 && ", ""),
    ("p0 | ", ""), ("p0\n", ""), ("p0 # c\n", ""), ("p0 # it's\n", ""), ("! ", ""), ("time ", ""),
    ("{ ", " ; }"), ("( ", " )"), ("if p0; then ", "; fi"), ("p0 $(", ")"), ("p0 `", "`"),
    ('p0 "$(', ')"'), ("eval ", ""), ("cat <<EOF\nx\nEOF\n", ""), ("cat <<EOF\n$(", ")\nEOF"),
    ("p0 \"$(cat <<'EOF'\nx\nEOF\n)\" ; ", ""), ("p0 'a' \"b\" ; ", ""), ("p0 >a ; ", ""),
    ("a=(x)#b; ", ""), ("p0 \\\n; ", ""), ("p0 & ", ""), ("cd . && ", ""), ("\t", ""),
]
CHECK4_TAILS = ["", "", "", "", " ; p0", " # c", " # it's", " 2>&1", " >a", " 2>&1 | p0", " &",
                "\n", " && p0 a", "\np0 '", " ; p0 \"", " \\", " | p0 > /dev/null", "\np0 $'\\''"]
# How one word of the command is written; each spelling is the same word to a shell
CHECK4_WORD_FORMS = ["%s", "%s", "%s", "%s", "'%s'", '"%s"', "%s''", '""%s']
DENY_DECISION = "deny"
DENY_HOLDS_CALLS = 3            # one more than the hook's OPAQUE_REWRITE_ATTEMPTS
CHECK4_SESSION = "hook-grammar-differential-check-4"
TMPDIR_ENV = "TMPDIR"
MIN_REF_MOVING_LINES = 1500     # lines on which each shell must have run a ref-moving git
MIN_REF_MOVING_EACH_SIDE = 150  # ... in the grammar, and outside it
ROLE_LOOKUP = "orchestrator_record"     # the hook's lookup of a session's orchestration record
OUTSIDE_GRAMMAR_JUDGE = "outside_grammar_git_reason"   # the hook's rule 3, switched off to show bite

# The oracle
REQUIRED_SHELL = "bash"
OPTIONAL_SHELLS = ["zsh"]
SHELL_DIRECTORIES = ["/bin", "/usr/bin"]
SHELL_FLAGS = {"bash": ["--norc", "--noprofile"], "zsh": ["-f"]}
SYNTAX_FLAG = "-n"
VERSION_FLAG = "--version"
SHELL_PATH = "/usr/bin:/bin"
WORKERS = max(1, min(8, os.cpu_count() or 1))
DRIVER_TIMEOUT_SECONDS = 300
SYNTAX_TIMEOUT_SECONDS = 20
FIELD, RECORD, UNSET, LF_MARK = b"\x1f", b"\x1e", b"\x1d", b"\x1c"
CASE_MARK, INVOCATION_MARK = b"C", b"I"
DRIVER = r"""
LOG="$1"; CASES="$2"; BOXES="$3"
US=$(printf '\037'); RS=$(printf '\036'); UNSET=$(printf '\035'); LF_MARK=$(printf '\034')
LF='
'
%(functions)s
cat() { /bin/cat; }
index=0
# Descriptor 9 is the driver's own: every process a line starts inherits it, no line in the
# grammar can close it, and the `cat` reading its other end returns only when the last of
# them has exited. zsh leaves a pipeline's earlier members running when a later one fails
# to expand, and their records must be in the log before it is read.
{ while IFS= read -r -d '' line; do
    printf '%%s' "C$US$index$RS" >>"$LOG"
    ( builtin cd "$BOXES/$index" || exit 9
      HOME="$BOXES/$index"; PATH=/nonexistent
      eval "$line" ) </dev/null >/dev/null 2>&1
    index=$((index + 1))
  done < "$CASES"; } 9>&1 | /bin/cat >/dev/null
"""
DRIVER_FUNCTION = (
    '%(name)s() { __r="I${US}$index${US}%(name)s${US}${%(variable)s-$UNSET}"; '
    'for __w in "$@"; do __r="$__r$US$__w"; done; printf \'%%s\' "${__r//$LF/$LF_MARK}$RS" >>"$LOG"; }')

# What the test prints and asks
BUDGET_SECONDS = 60
MAX_SHOWN = 5
MIN_GRAMMAR_LINES = 3000        # corpus A lines the reader must place in the grammar
MIN_RAN_LINES = 2000            # lines on which each shell must have invoked something
MIN_OWING_LINES = 2000          # lines whose commands are owed an invocation, not excused
KIND_RUN, KIND_FILE, KIND_SYNTAX, KIND_MISSING = "ran", "file", "syntax", "missing"
# What excuses a command from having to run: a target no shell can open
UNOPENABLE_TARGETS = ("", ".", "..")
INPUT_OPERATOR = "<"
SKIPPING_SEPARATOR, PIPE = "||", "|"
QUOTE_CHARS = "'\""
SEPARATOR_RE = re.compile(r"&&|\|\||;|\|")

spec = importlib.util.spec_from_file_location("simple_line", READER)
reader = importlib.util.module_from_spec(spec)
sys.dont_write_bytecode = True
spec.loader.exec_module(reader)


# ---- the tables: one line per condition of the design's §1 ----

def pat(value, *wild):
    return (value, tuple(wild), False)


def doc(body):
    return (body, (), True)


def cmd(*words, redirects=(), env=()):
    return (tuple(env),
            tuple(w if isinstance(w, tuple) else (w, (), False) for w in words),
            tuple(redirects))


LONGEST = "ls " + "a" * (reader.MAX_LINE_CHARS - len("ls "))
COMMIT_HEREDOC = "git commit -m \"$(cat <<'EOF'\nfix: it's $HOME `x` \\\n\n)\" ; p0\nEOF\n)\""
# (line, the reading the reader owes)
IN_GRAMMAR = [
    # line, sep, command
    ("ls", [cmd("ls")]),
    ("ls -la src", [cmd("ls", "-la", "src")]),
    ("ls\tsrc  README.md ", [cmd("ls", "src", "README.md")]),
    ("ls src && ls tests", [cmd("ls", "src"), cmd("ls", "tests")]),
    ("ls src||ls tests", [cmd("ls", "src"), cmd("ls", "tests")]),
    ("ls src ; ls tests", [cmd("ls", "src"), cmd("ls", "tests")]),
    ("ls -la src | head -3", [cmd("ls", "-la", "src"), cmd("head", "-3")]),
    ("cd /fixture/repo && ls", [cmd("cd", "/fixture/repo"), cmd("ls")]),
    # assignment: an environment prefix, before the first word only
    ("X=1 ls src", [cmd("ls", "src", env=[("X", "1")])]),
    ("X=1 git push --force origin x",
     [cmd("git", "push", "--force", "origin", "x", env=[("X", "1")])]),
    ("A= _b2='x y' ls", [cmd("ls", env=[("A", ""), ("_b2", "x y")])]),
    ("X='=ls' Y=a:\"=\"b ls", [cmd("ls", env=[("X", "=ls"), ("Y", "a:=b")])]),
    ("ls X=1", [cmd("ls", "X=1")]),
    ("X=*.py Y=a?'*' ls", [cmd("ls", env=[("X", "*.py"), ("Y", "a?*")])]),
    ("'X'=1 ls", [cmd("X=1", "ls")]),
    # redirect
    ("cat README.md > /dev/null", [cmd("cat", "README.md", redirects=[(">", "/dev/null")])]),
    ("cat README.md 2>/dev/null", [cmd("cat", "README.md", redirects=[("2>", "/dev/null")])]),
    ("ls src 2>&1", [cmd("ls", "src", redirects=[("2>&1", None)])]),
    ("ls 2>&1 | head", [cmd("ls", redirects=[("2>&1", None)]), cmd("head")]),
    ("p >a >>b 1>c 1>>d 2>e 2>>f &>g <h x",
     [cmd("p", "x", redirects=[(">", "a"), (">>", "b"), ("1>", "c"), ("1>>", "d"),
                               ("2>", "e"), ("2>>", "f"), ("&>", "g"), ("<", "h")])]),
    ("p > 'a b'", [cmd("p", redirects=[(">", "a b")])]),
    ("p 1 > a", [cmd("p", "1", redirects=[(">", "a")])]),
    ("p 2", [cmd("p", "2")]),
    # word and piece: bare characters, single quotes, double quotes
    ("git log -1 --format=%H a@b:c,d+e_f", [cmd("git", "log", "-1", "--format=%H", "a@b:c,d+e_f")]),
    ("grep -n 'it'\"'\"'s' f", [cmd("grep", "-n", "it's", "f")]),
    ("cat 'a >/dev/null b'", [cmd("cat", "a >/dev/null b")]),
    ("grep '$x `y` \\ # ; & | < > ( ) { } [ ] ! * ? ~' f",
     [cmd("grep", "$x `y` \\ # ; & | < > ( ) { } [ ] ! * ? ~", "f")]),
    ("grep \"a<b\" f", [cmd("grep", "a<b", "f")]),
    ("grep ';' f", [cmd("grep", ";", "f")]),
    ("grep \"a\\|b\" f", [cmd("grep", "a\\|b", "f")]),
    ("grep \"\\$x\" README.md", [cmd("grep", "$x", "README.md")]),
    ("cat \"dir/\\`x\"", [cmd("cat", "dir/`x")]),
    ("echo \"a\\\"b\\\\c\"", [cmd("echo", "a\"b\\c")]),
    ("echo \"two\nlines\" 'and\nmore'", [cmd("echo", "two\nlines", "and\nmore")]),
    ("echo '' \"\"", [cmd("echo", "", "")]),
    ("echo \"it's # not ~ a * comment\"", [cmd("echo", "it's # not ~ a * comment")]),
    ("'ls' \"src\"", [cmd("ls", "src")]),
    ("'if' x", [cmd("if", "x")]),
    ("ls if time", [cmd("ls", "if", "time")]),
    ("echo 'caf\u00e9' \"\u00a0\"", [cmd("echo", "caf\u00e9", "\u00a0")]),
    # patterns: * and ? only, and only where the shell expands them
    ("ls src/*.py", [cmd("ls", pat("src/*.py", 4))]),
    ("ls a?c *", [cmd("ls", pat("a?c", 1), pat("*", 0))]),
    ("ls '*'.py \"?\"", [cmd("ls", "*.py", "?")]),
    ("ls *'*'", [cmd("ls", pat("**", 0))]),
    ("ls ?*", [cmd("ls", pat("?*", 0, 1))]),
    # ~ and ^ directly after a letter, a digit, ~ or ^
    ("git log -1 HEAD~1", [cmd("git", "log", "-1", "HEAD~1")]),
    ("git show HEAD^ HEAD~2^^ a~~b", [cmd("git", "show", "HEAD^", "HEAD~2^^", "a~~b")]),
    # the heredoc word
    (COMMIT_HEREDOC, [cmd("git", "commit", "-m", doc("fix: it's $HOME `x` \\\n\n)\" ; p0"))]),
    ("p -m \"$(cat <<'MSG'\nMSG\n \t)\" && q",
     [cmd("p", "-m", doc("")), cmd("q")]),
    ("p \"$(cat <<'EOF'\n EOF\nxEOF\nEOF\n)\"", [cmd("p", doc(" EOF\nxEOF"))]),
    # length: the cap itself is inside
    (LONGEST, [cmd("ls", "a" * (reader.MAX_LINE_CHARS - len("ls ")))]),
]
# (line, the name of the reader's condition that refuses it)
OUTSIDE_GRAMMAR = [
    # characters outside quotes
    ("cat $HOME/x", "DOLLAR"), ("ls $(pwd)", "DOLLAR"), ("echo $'a'", "DOLLAR"),
    ("ls `pwd`", "BACKTICK"),
    ("grep -n \\# f", "UNQUOTED_BACKSLASH"), ("ls a\\ b", "UNQUOTED_BACKSLASH"),
    ("ls \\\nsrc", "UNQUOTED_BACKSLASH"),
    ("ls src # list it", "COMMENT"), ("cat src/a#b", "COMMENT"),
    ("ls src &", "AMPERSAND"), ("ls & ls", "AMPERSAND"), ("ls |& cat", "AMPERSAND"),
    ("(cd src && ls)", "PARENTHESIS"), ("ls )", "PARENTHESIS"),
    ("ls {src,tests}", "BRACE"), ("{ ls; }", "BRACE"),
    ("cat [R]EADME.md", "BRACKET"), ("cat dir/[^i]*", "BRACKET"), ("[ -f x ]", "BRACKET"),
    ("! ls", "BANG"), ("ls !x", "BANG"),
    ("cat <<EOF", "REDIRECT_FORM"), ("cat <<<x", "REDIRECT_FORM"), ("cat <(ls)", "REDIRECT_FORM"),
    ("ls >&2", "REDIRECT_FORM"), ("ls 1>&2", "REDIRECT_FORM"), ("ls >|f", "REDIRECT_FORM"),
    ("ls <>f", "REDIRECT_FORM"), ("ls 3>f", "REDIRECT_FORM"), ("ls 12>f", "REDIRECT_FORM"),
    ("ls a>f", "REDIRECT_FORM"), ("ls 2>&1x", "REDIRECT_FORM"), ("ls 2>&1>f", "REDIRECT_FORM"),
    ("ls >", "REDIRECT_FORM"), ("ls > ; ls", "REDIRECT_FORM"), ("ls > >f", "REDIRECT_FORM"),
    ("ls &>>f", "REDIRECT_FORM"),
    ("ls\nls", "LINE_BREAK"), ("ls src\n", "LINE_BREAK"), ("ls src\r", "LINE_BREAK"),
    ("ls\x07", "CONTROL_CHARACTER"), ("ls\x0bsrc", "CONTROL_CHARACTER"),
    ("ls\x7f", "CONTROL_CHARACTER"),
    ("ls src\u00a0README.md", "NON_ASCII"), ("ls caf\u00e9", "NON_ASCII"),
    ("ls a\0b", "NUL_CHARACTER"), ("ls 'a\0b'", "NUL_CHARACTER"),
    # quotes
    ("cat 'x", "OPEN_QUOTE"), ("cat \"x", "OPEN_QUOTE"), ("cat \"x\\", "OPEN_QUOTE"),
    ("cat \"x\\\"", "OPEN_QUOTE"),
    ("ls \"$HOME/f\"", "DQ_EXPANSION"), ("echo \"`x`\"", "DQ_EXPANSION"),
    ("git commit -m \"$(echo \"it's\")\"", "DQ_EXPANSION"),
    ("echo \"a\\\nb\"", "DQ_CONTINUATION"),
    # words
    ("cat =python3", "EQUALS_START"), ("ls a =b", "EQUALS_START"), ("=ls", "EQUALS_START"),
    ("ls ~/x", "SUFFIX_PLACE"), ("ls ~", "SUFFIX_PLACE"), ("ls a=~", "SUFFIX_PLACE"),
    ("ls a:~b", "SUFFIX_PLACE"), ("ls ^x", "SUFFIX_PLACE"), ("ls 'a'~", "SUFFIX_PLACE"),
    ("ls a/~b", "SUFFIX_PLACE"), ("X=~ ls", "SUFFIX_PLACE"),
    ("ls src/**", "DOUBLE_STAR"), ("ls **/x", "DOUBLE_STAR"), ("ls *''*", "DOUBLE_STAR"),
    ("l* src", "PATTERN_PLACE"), ("ls ; ?", "PATTERN_PLACE"), ("ls > a*", "PATTERN_PLACE"),
    ("ls < ?", "PATTERN_PLACE"), ("X=1 l? src", "PATTERN_PLACE"),
    # commands
    ("", "EMPTY_COMMAND"), ("  \t", "EMPTY_COMMAND"), ("ls src;", "EMPTY_COMMAND"),
    ("; ls", "EMPTY_COMMAND"), ("ls ; ; ls", "EMPTY_COMMAND"), ("ls &&", "EMPTY_COMMAND"),
    ("ls ||| cat", "EMPTY_COMMAND"), ("ls ;; ls", "EMPTY_COMMAND"), ("X=1", "EMPTY_COMMAND"),
    ("ls && X=1", "EMPTY_COMMAND"),
    ("if x", "RESERVED_WORD"), ("ls ; then", "RESERVED_WORD"), ("time ls", "RESERVED_WORD"),
    ("ls | while read x", "RESERVED_WORD"), ("in", "RESERVED_WORD"),
    ("for x in a", "RESERVED_WORD"), ("case x in", "RESERVED_WORD"),
    ("function f", "RESERVED_WORD"), ("coproc ls", "RESERVED_WORD"),
    ("repeat 2 ls", "RESERVED_WORD"), ("foreach x", "RESERVED_WORD"), ("end", "RESERVED_WORD"),
    ("nocorrect ls", "RESERVED_WORD"), ("export X=1", "RESERVED_WORD"),
    ("declare -x X", "RESERVED_WORD"), ("local x", "RESERVED_WORD"),
    ("readonly x", "RESERVED_WORD"), ("typeset x", "RESERVED_WORD"),
    ("integer x", "RESERVED_WORD"), ("float x", "RESERVED_WORD"), ("X=1 if", "RESERVED_WORD"),
    ("noglob ls *", "RESERVED_WORD"), ("- ls", "RESERVED_WORD"),
    ("a+=b ls", "ASSIGNMENT_SHAPE"), ("1=b ls", "ASSIGNMENT_SHAPE"),
    ("a.b=c ls", "ASSIGNMENT_SHAPE"), ("X=1 a-b=c ls", "ASSIGNMENT_SHAPE"),
    ("V==ls p0", "ASSIGNMENT_VALUE_EQUALS"), ("V=a:=ls p0", "ASSIGNMENT_VALUE_EQUALS"),
    ("V=a=b ls", "ASSIGNMENT_VALUE_EQUALS"), ("V=''=ls p0", "ASSIGNMENT_VALUE_EQUALS"),
    (">f ls", "REDIRECT_PLACE"), ("X=1 >f ls", "REDIRECT_PLACE"), ("ls ; 2>&1 ls", "REDIRECT_PLACE"),
    ("< f", "REDIRECT_PLACE"),
    # the heredoc word
    ("p \"$(cat <<EOF\nx\nEOF\n)\"", "HEREDOC_FORM"),
    ("p \"$(cat <<-'EOF'\nx\nEOF\n)\"", "HEREDOC_FORM"),
    ("p \"$(cat <<'E-F'\nx\nE-F\n)\"", "HEREDOC_FORM"),
    ("p \"$(cat <<'EOF' \nx\nEOF\n)\"", "HEREDOC_FORM"),
    ("p \"$(cat <<'EOF'\nx\nEOF)\"", "HEREDOC_FORM"),
    ("p \"$(cat <<'EOF'\nEOF)\" ; q ; echo \"\nEOF\n)\"", "HEREDOC_FORM"),
    ("p \"$(cat <<'EOF'\nEOFS\nEOF\n)\"", "HEREDOC_FORM"),
    ("p \"$(cat <<'EOF'\nx\nEOF\n)\"x", "HEREDOC_FORM"),
    ("p \"$(cat <<'EOF'\nx\nEOF\n) \"", "HEREDOC_FORM"),
    ("p \"$(cat <<'EOF'\nx\n EOF\n)\"", "HEREDOC_FORM"),
    ("p \"$(cat <<'EOF'\nx\nEOF\n)\"&", "HEREDOC_FORM"),
    ("p \"$(cat  <<'EOF'\nx\nEOF\n)\"", "DQ_EXPANSION"),
    ("p x\"$(cat <<'EOF'\nx\nEOF\n)\"", "DQ_EXPANSION"),
    ("p $(cat <<'EOF'\nx\nEOF\n)", "DOLLAR"),
    ("\"$(cat <<'EOF'\nx\nEOF\n)\" x", "HEREDOC_PLACE"),
    ("p ; \"$(cat <<'EOF'\nx\nEOF\n)\"", "HEREDOC_PLACE"),
    ("p > \"$(cat <<'EOF'\nx\nEOF\n)\"", "HEREDOC_PLACE"),
    # length
    (LONGEST + "a", "TOO_LONG"),
]
NOT_TEXT_INPUTS = [None, b"ls", 7, ["ls"]]

# (line, a WRONG reading, the kind of failure the comparison owes for it)
KNOWN_DISAGREEMENTS = [
    ("p0 a #b", [cmd("p0", "a", "#b")], KIND_RUN),
    ("a+=b p0", [cmd("a+=b", "p0")], KIND_RUN),
    ("V=x p0", [cmd("p0")], KIND_RUN),
    ("p0 a ; b", [cmd("p0", "a")], KIND_RUN),
    ("p0 >a", [cmd("p0")], KIND_FILE),
    ("p0 'a", [cmd("p0", "a")], KIND_SYNTAX),
    ("b0 a", [cmd("b", "a")], KIND_MISSING),
    ("p0 || a ; b0", [cmd("p0"), cmd("a"), cmd("b")], KIND_MISSING),
]

# Check 3: the hook's own verdict
PROJECT_DIR_ENV = "CLAUDE_PROJECT_DIR"
PROFILE_ENV, REMOTE_ENV = "AGENTTOOLING_PROFILE", "CLAUDE_CODE_REMOTE"
APPROVED_STUBS = ("p0", "a", "b")           # the stub programs the fixture allowlists as reads
HARMLESS_TARGET = "/dev/null"
UNAPPROVABLE_IN_A_WORD = ("..", "\n", "\r")
ALLOW_DECISION = "allow"
HOOK_CHUNK = 500                            # lines a worker judges per task
MIN_APPROVED_LINES = 1000                   # lines main() must approve across the corpora
# lines the hook must approve in the fixture, so that "approves nothing" cannot pass
APPROVED_BY_MAIN = [
    "p0", "p0 a", "p0 a | b", "p0 a && b ; a", "p0 'a b' \"c\" 2>&1", "p0 * ?", "p0 a > /dev/null",
    "p0 ';' \"a<b\"", "git status",
]
# lines today's reader approved that are outside the grammar or the tier (design, "The
# defect" and §1's table), and lines in the grammar the tier refuses
NEVER_APPROVED = [
    "p0 a #b", "p0 a#b", "p0 {a,b}", "p0 [a]", "p0 a\\ b", "p0 a &", "p0 a;", "p0 **", "p0 =a",
    "V=1 p0 a", "p0 a > b", "p0 < a", "p0 'a\nb'", "p0 a..b", "p0 \"$(cat <<'EOF'\nx\nEOF\n)\"",
    "p0 a 2>&1 >b", "p0 a\n",
]
# lines the tier passes and the hook's per-command rules refuse: the tier is applied before
# those rules, never in place of them
REFUSED_BY_THE_RULES = ["p0 a | cd", "git push -f origin main", "rm a", "unknown-program a"]

fails = 0


def check(name, wrong, total):
    global fails
    for case in wrong[:MAX_SHOWN]:
        print("  FAIL  %s: %r" % (name, case))
    if wrong:
        print("  FAIL  %s: %d of %d cases" % (name, len(wrong), total))
    else:
        print("  ok    %s (%d cases)" % (name, total))
    fails += len(wrong)


def plain(commands):
    """The reader's answer in the tables' notation."""
    if commands is None:
        return None
    return [(tuple((a.name, a.value) for a in c.env),
             tuple((w.value, tuple(w.wild), w.heredoc) for w in c.words),
             tuple((r.operator, None if r.target is None else r.target.value)
                   for r in c.redirects))
            for c in commands]


check("a line in the grammar is read as the table says",
      [(line[:60], plain(reader.simple_line(line))[:2] if reader.simple_line(line) else None)
       for line, owed in IN_GRAMMAR
       if plain(reader.simple_line(line)) != owed or reader.refusal(line) is not None],
      len(IN_GRAMMAR))
check("a line outside the grammar is refused, for the condition the table names",
      [(line[:60], name, reader.refusal(line)) for line, name in OUTSIDE_GRAMMAR
       if reader.simple_line(line) is not None
       or reader.refusal(line) != getattr(reader, name)],
      len(OUTSIDE_GRAMMAR))
check("an input that is no text is refused",
      [repr(value) for value in NOT_TEXT_INPUTS
       if reader.simple_line(value) is not None or reader.refusal(value) != reader.NOT_TEXT],
      len(NOT_TEXT_INPUTS))
named = set(getattr(reader, name) for _line, name in OUTSIDE_GRAMMAR) | {reader.NOT_TEXT}
# OTHER_CHARACTER is the reader's default for a character no rule names: every printable
# ASCII character is named, so no line reaches it, and the table cannot hold a row for it
check("every condition the reader defines has a row",
      [c for c in reader.CONDITIONS if c not in named and c != reader.OTHER_CHARACTER],
      len(reader.CONDITIONS))
check("no printable ASCII character falls to the reader's default condition",
      [chr(code) for code in range(0x20, 0x7f)
       if reader.refusal("ls a" + chr(code)) == reader.OTHER_CHARACTER], 0x7f - 0x20)


# ---- the corpora ----

def corpus_a():
    cases = ["".join(combo) for n in range(1, EXHAUSTIVE_MAX + 1)
             for combo in itertools.product(TOKENS, repeat=n)]
    rng = random.Random(RANDOM_SEED)
    for _ in range(RANDOM_CASES):
        cases.append("".join(rng.choice(TOKENS)
                             for _ in range(rng.randint(RANDOM_MIN, RANDOM_MAX))))
    return [PREFIX + case for case in cases]


class Builder(object):
    """Lines built from the grammar's productions, each with the reading it implies."""

    def __init__(self, seed):
        self.rng = random.Random(seed)

    def blanks(self, least=1):
        return "".join(self.rng.choice(BLANKS) for _ in range(self.rng.randint(least, 2)))

    def word(self, patterns=True, suffixes=True, equals=True):
        """(text, value, wild) for `piece { piece }`."""
        rng, text, value, wild = self.rng, "", "", []
        for _ in range(rng.randint(1, BUILT_MAX_PIECES)):
            kind = rng.choice(["bare", "bare", "single", "double"])
            if kind == "single":
                inner = "".join(rng.choice(SINGLE_QUOTED)
                                for _ in range(rng.randint(0, BUILT_MAX_PIECE_LENGTH)))
                text, value = text + "'" + inner + "'", value + inner
            elif kind == "double":
                chosen = [rng.choice(DOUBLE_QUOTED)
                          for _ in range(rng.randint(0, BUILT_MAX_PIECE_LENGTH))]
                text += '"' + "".join(written for written, _read in chosen) + '"'
                value += "".join(read for _written, read in chosen)
            else:
                for _ in range(rng.randint(1, BUILT_MAX_PIECE_LENGTH)):
                    choices = list(BARE_PLAIN)
                    if value and equals:
                        choices.append("=")
                    if suffixes and text and (text[-1] in ALNUM or text[-1] in SUFFIXES):
                        choices += SUFFIXES
                    if patterns:
                        choices.append("?")
                        if not (wild and wild[-1] == len(value) - 1 and value[-1] == "*"):
                            choices.append("*")
                    ch = rng.choice(choices)
                    if ch in PATTERNS:
                        wild.append(len(value))
                    text, value = text + ch, value + ch
        return text, value, tuple(wild)

    def first_word(self):
        """A stub's name (or an unknown program's) under a random quoting: (text, value)."""
        rng = self.rng
        name = rng.choice(STUBS * 3 + [UNKNOWN_PROGRAM])
        cut = rng.randint(0, len(name))
        quote = rng.choice(["", "", "'", '"'])
        if quote and cut < len(name):
            return name[:cut] + quote + name[cut:] + quote, name
        return name, name

    def heredoc(self):
        rng = self.rng
        delimiter = rng.choice(HEREDOC_DELIMITERS)
        lines = [line for line in (rng.choice(HEREDOC_LINES) for _ in range(rng.randint(0, 4)))
                 if not line.startswith(delimiter)]
        text = "\"$(cat <<'%s'\n%s%s\n%s)\"" % (
            delimiter, "".join(line + "\n" for line in lines), delimiter, self.blanks(0))
        return text, "\n".join(lines).rstrip("\n")

    def command(self):
        rng, text, env, words, redirects = self.rng, "", [], [], []
        for _ in range(rng.choice([0, 0, 0, 1, 2])):
            name = rng.choice([LOGGED_VARIABLE, LOGGED_VARIABLE, OTHER_VARIABLE])
            if rng.random() < 0.2:
                written, value = "", ""
            else:
                written, value, _wild = self.word(equals=False)
            text += name + "=" + written + self.blanks()
            env.append((name, value))
        written, value = self.first_word()
        text += written
        words.append((value, (), False))
        for _ in range(rng.randint(0, BUILT_MAX_ITEMS)):
            text += self.blanks()
            kind = rng.random()
            if kind < 0.6:
                written, value, wild = self.word()
                text += written
                words.append((value, wild, False))
            elif kind < 0.8:
                operator = rng.choice(REDIRECT_OPERATORS)
                written, value, _wild = self.word(patterns=False)
                text += operator + self.blanks(0) + written
                redirects.append((operator, value))
            elif kind < 0.9:
                written, value = self.heredoc()
                text += written
                words.append((value, (), True))
            else:
                text += DUPLICATE_STDERR
                redirects.append((DUPLICATE_STDERR, None))
        return text, (tuple(env), tuple(words), tuple(redirects))

    def line(self):
        rng = self.rng
        text, owed = self.command()
        owed, separators = [owed], []
        for _ in range(rng.randint(0, BUILT_MAX_COMMANDS - 1)):
            more, reading = self.command()
            separators.append(rng.choice(SEPARATORS))
            text += self.blanks(0) + separators[-1] + self.blanks(0) + more
            owed.append(reading)
        return self.blanks(0) + text + self.blanks(0), owed, separators


def corpus_b():
    builder = Builder(BUILT_SEED)
    return [builder.line() for _ in range(BUILT_CASES)]


started = time.time()
cases_a = corpus_a()
readings_a = [reader.simple_line(case) for case in cases_a]
in_grammar_a = [(case, plain(reading)) for case, reading in zip(cases_a, readings_a)
                if reading is not None]
print("  note  corpus A: %d lines, %d in the grammar (%.1fs to read)"
      % (len(cases_a), len(in_grammar_a), time.time() - started))
check("corpus A places a floor of lines in the grammar (%d)" % MIN_GRAMMAR_LINES,
      [] if len(in_grammar_a) >= MIN_GRAMMAR_LINES else [len(in_grammar_a)], len(cases_a))

built = corpus_b()
check("check 2: every line built from the grammar is in it, read as its production implies",
      [(line, owed, plain(reader.simple_line(line)), reader.refusal(line))
       for line, owed, _separators in built if plain(reader.simple_line(line)) != owed],
      len(built))


# ---- check 3: the hook's main() approves only what §1 calls approvable ----

def approvable(line):
    """§1's "Approvable" tier, stated here apart from the hook: in the grammar, one physical
    line with no `..`, no environment prefix, no heredoc word, and no redirect but `2>&1` and
    an output redirect whose target is exactly `/dev/null`. The pattern condition needs no
    statement here: no generated line can name a path outside its directory."""
    commands = reader.simple_line(line)
    if commands is None:
        return False
    for command in commands:
        if command.env:
            return False
        if any(word.heredoc or any(text in word.value for text in UNAPPROVABLE_IN_A_WORD)
               for word in command.words):
            return False
        for redirect in command.redirects:
            if redirect.operator == reader.DUPLICATE_STDERR:
                continue
            if redirect.operator == INPUT_OPERATOR or redirect.target.value != HARMLESS_TARGET \
                    or redirect.target.wild:
                return False
    return True


def load_hook(root):
    """The hook, loaded in-process the way Claude Code's environment presents it: the
    fixture as the project root, the profile pinned local, the stubs allowlisted as reads."""
    os.environ.pop(REMOTE_ENV, None)
    os.environ.update({PROJECT_DIR_ENV: root, PROFILE_ENV: "local"})
    # The hook holds an approved git read to its config allowlist (hook-editable-inputs): the
    # developer's own ~/.gitconfig (a pager, a `!` alias) must not turn an approve row red
    os.environ.update(GIT_CONFIG_GLOBAL=os.devnull, GIT_CONFIG_NOSYSTEM="1")
    loader = importlib.machinery.SourceFileLoader("hook_under_test", HOOK)
    hook_spec = importlib.util.spec_from_loader("hook_under_test", loader)
    module = importlib.util.module_from_spec(hook_spec)
    loader.exec_module(module)
    module.READ_ONLY_PROGRAMS = frozenset(module.READ_ONLY_PROGRAMS) | frozenset(APPROVED_STUBS)
    return module


def main_approves(line):
    """True when the hook's `main()` answers `allow` for the line as a Bash call in the root."""
    kept = sys.stdin, sys.stdout
    sys.stdin = io.StringIO(json.dumps(
        {"tool_name": "Bash", "cwd": HOOK_ROOT, "tool_input": {"command": line}}))
    sys.stdout = io.StringIO()
    try:
        hook.main()
        printed = sys.stdout.getvalue()
    finally:
        sys.stdin, sys.stdout = kept
    if not printed.strip():
        return False
    return json.loads(printed)["hookSpecificOutput"]["permissionDecision"] == ALLOW_DECISION


def approved_of(lines):
    return [line for line in lines if main_approves(line)]


HOOK_ROOT = os.path.realpath(os.path.join(TMP, "hook-root"))
os.makedirs(HOOK_ROOT)
hook = load_hook(HOOK_ROOT)
began = time.time()
hook_lines = cases_a + [line for line, _owed, _separators in built] \
    + [line for line, _owed in IN_GRAMMAR] + [line for line, _name in OUTSIDE_GRAMMAR] \
    + NEVER_APPROVED
hook_chunks = [hook_lines[at:at + HOOK_CHUNK] for at in range(0, len(hook_lines), HOOK_CHUNK)]
with multiprocessing.get_context("fork").Pool(WORKERS) as pool:
    approved = [line for chunk in pool.map(approved_of, hook_chunks) for line in chunk]
check("check 3: every line the hook's main() approves is approvable under the design's §1",
      [line for line in approved if not approvable(line)], len(hook_lines))
check("check 3: main() approves a floor of lines (%d)" % MIN_APPROVED_LINES,
      [] if len(approved) >= MIN_APPROVED_LINES else [len(approved)], len(hook_lines))
check("check 3: main() approves each row of APPROVED_BY_MAIN, and each is approvable",
      [line for line in APPROVED_BY_MAIN if not (main_approves(line) and approvable(line))],
      len(APPROVED_BY_MAIN))
check("check 3: main() approves no row of NEVER_APPROVED, and none is approvable",
      [line for line in NEVER_APPROVED if main_approves(line) or approvable(line)],
      len(NEVER_APPROVED))
check("check 3: main() approves no row of REFUSED_BY_THE_RULES, and each is approvable",
      [line for line in REFUSED_BY_THE_RULES if main_approves(line) or not approvable(line)],
      len(REFUSED_BY_THE_RULES))
print("  note  check 3: %d lines put to main(), %d approved, in %.1fs (budget %ds, not asserted)"
      % (len(hook_lines), len(approved), time.time() - began, BUDGET_SECONDS))


# ---- check 4: the corpus, and what a deny that holds is ----

def corpus_c():
    rng, lines = random.Random(CHECK4_SEED), []
    for _ in range(CHECK4_CASES):
        before, after = rng.choice(CHECK4_WRAPS)
        words = [rng.choice(CHECK4_WORD_FORMS) % word for word in rng.choice(CHECK4_REF_MOVING)]
        blank = rng.choice(BLANKS)
        lines.append(before + rng.choice(CHECK4_GIT_SPELLINGS) + " " + rng.choice(CHECK4_GLOBAL_OPTIONS)
                     + blank.join(words) + after + rng.choice(CHECK4_TAILS))
    return lines


def main_decision(line, session=None):
    """The hook's `main()` decision for the line as a Bash call in the root, or None."""
    payload = {"tool_name": "Bash", "cwd": HOOK_ROOT, "tool_input": {"command": line}}
    if session is not None:
        payload["session_id"] = session
    kept = sys.stdin, sys.stdout
    sys.stdin, sys.stdout = io.StringIO(json.dumps(payload)), io.StringIO()
    try:
        hook.main()
        printed = sys.stdout.getvalue()
    finally:
        sys.stdin, sys.stdout = kept
    if not printed.strip():
        return None
    return json.loads(printed)["hookSpecificOutput"]["permissionDecision"]


def deny_holds(line):
    """True when `main()` denies the line every one of DENY_HOLDS_CALLS times in a session of
    its own: a deny that counts toward the escalation decays to an `ask` before the last."""
    session = "%s-%d" % (CHECK4_SESSION, abs(hash(line)))
    return all(main_decision(line, session) == DENY_DECISION for _ in range(DENY_HOLDS_CALLS))


def ran_ref_moving(ran):
    """True when one of the shell's invocations is `git` with ref-moving arguments."""
    for program, _variable, arguments in ran:
        if program.decode("utf-8", "replace") != GIT_STUB:
            continue
        words = [GIT_STUB] + [argument.decode("utf-8", "surrogateescape") for argument in arguments]
        if hook.git_mutates(hook.git_subcommand_args(words) or []):
            return True
    return False


def undenied(lines, runs, holds):
    """The lines on which the shell ran a ref-moving git and `holds` finds no lasting deny."""
    return [line for line, (ran, _files) in zip(lines, runs)
            if ran_ref_moving(ran) and not holds(line)]


os.environ[TMPDIR_ENV] = os.path.join(TMP, "hook-state")
os.makedirs(os.environ[TMPDIR_ENV])
# A payload with a session id makes `main()` look the session up in this checkout's
# orchestration records, a git subprocess per call. No session here is an orchestrator, and
# rule 1 is hook-orchestrator-role.sh's: the lookup is answered here, as it would answer.
setattr(hook, ROLE_LOOKUP, lambda payload: None)
cases_c = corpus_c()


# ---- the shells ----

def find_shells():
    found, seen = [], set()
    for name in [REQUIRED_SHELL] + OPTIONAL_SHELLS:
        paths = [os.path.join(d, name) for d in SHELL_DIRECTORIES] + [shutil.which(name)]
        mine = []
        for path in paths:
            if path and os.access(path, os.X_OK) and os.path.realpath(path) not in seen:
                seen.add(os.path.realpath(path))
                mine.append((name, path))
        if not mine and name == REQUIRED_SHELL:
            raise SystemExit("no %s found" % name)
        if not mine:
            print("  skip  %s (not installed)" % name)
        found += mine
    return found


def shell_env(home):
    return {"PATH": SHELL_PATH, "HOME": home}


def run_chunk(kind, shell, lines, work):
    """Start one driver over `lines`; returns (process, log path, boxes path)."""
    boxes, log, cases, driver = (os.path.join(work, n) for n in ("boxes", "log", "cases", "driver"))
    os.makedirs(boxes)
    for index in range(len(lines)):
        os.mkdir(os.path.join(boxes, str(index)))
    with open(cases, "wb") as handle:
        handle.write(b"".join(line.encode("utf-8") + b"\0" for line in lines))
    with open(driver, "w") as handle:
        handle.write(DRIVER % {"functions": "\n".join(
            DRIVER_FUNCTION % {"name": name, "variable": LOGGED_VARIABLE} for name in STUBS)})
    open(log, "wb").close()
    process = subprocess.Popen([shell] + SHELL_FLAGS[kind] + [driver, log, cases, boxes],
                               env=shell_env(boxes), stdin=subprocess.DEVNULL,
                               stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                               start_new_session=True)
    return process, log, boxes


def shell_runs(kind, shell, lines, tag):
    """Per line: ([(program, V, [words])], [files created]) as the shell itself ran it."""
    size = max(1, -(-len(lines) // WORKERS))
    chunks = [lines[at:at + size] for at in range(0, len(lines), size)]
    started = [run_chunk(kind, shell, chunk, os.path.join(TMP, "%s-%d" % (tag, number)))
               for number, chunk in enumerate(chunks)]
    results = []
    for (process, log, boxes), chunk in zip(started, chunks):
        try:
            process.wait(timeout=DRIVER_TIMEOUT_SECONDS)
        except subprocess.TimeoutExpired:
            for other, _log, _boxes in started:
                try:
                    os.killpg(other.pid, signal.SIGKILL)
                except OSError:
                    pass
            raise SystemExit("%s did not finish its lines in %d seconds"
                             % (shell, DRIVER_TIMEOUT_SECONDS))
        ran, seen = collections.defaultdict(list), 0
        with open(log, "rb") as handle:
            records = handle.read().split(RECORD)
        for record in records:
            fields = record.replace(LF_MARK, b"\n").split(FIELD)
            if fields[0] == CASE_MARK:
                seen += 1
            elif fields[0] == INVOCATION_MARK:
                ran[int(fields[1])].append((fields[2], fields[3], fields[4:]))
        if seen != len(chunk):
            raise SystemExit("%s answered %d of %d lines" % (shell, seen, len(chunk)))
        for index in range(len(chunk)):
            box = os.path.join(boxes, str(index)).encode()
            results.append((ran[index], sorted(os.listdir(box))))
        shutil.rmtree(boxes)
    return results


def syntax_refused(kind, shell, lines):
    """Per line: True unless the shell's own -n exits 0 and prints nothing."""
    def one(line):
        try:
            done = subprocess.run([shell] + SHELL_FLAGS[kind] + [SYNTAX_FLAG],
                                  input=line.encode("utf-8"), capture_output=True,
                                  env=shell_env(TMP), timeout=SYNTAX_TIMEOUT_SECONDS)
        except subprocess.TimeoutExpired:
            return True
        return bool(done.returncode or done.stdout or done.stderr)
    with concurrent.futures.ThreadPoolExecutor(max_workers=WORKERS) as pool:
        return list(pool.map(one, lines))


def word_pattern(word):
    """The names a pattern word can stand for, as a compiled bytes regex."""
    value, wild, _heredoc = word
    parts = []
    for index, ch in enumerate(value):
        if index in wild:
            parts.append(b"[^/]*" if ch == "*" else b"[^/]")
        else:
            parts.append(re.escape(ch.encode("utf-8")))
    hidden_guard = b"(?!\\.)" if 0 in wild else b""
    return re.compile(hidden_guard + b"".join(parts), re.DOTALL)


def words_match(words, actual):
    """True when the shell's arguments are the reader's words: each literal as written, each
    pattern as itself or as one or more names it matches."""
    if not words:
        return not actual
    word, rest = words[0], words[1:]
    value = word[0].encode("utf-8")
    if actual and actual[0] == value and words_match(rest, actual[1:]):
        return True
    if not word[1]:
        return False
    pattern = word_pattern(word)
    for taken in range(1, len(actual) + 1):
        if not pattern.fullmatch(actual[taken - 1]):
            break
        if words_match(rest, actual[taken:]):
            return True
    return False


def invocation_read(command, invocation):
    env, words, _redirects = command
    program, variable, arguments = invocation
    owed = UNSET
    for name, value in env:
        if name == LOGGED_VARIABLE:
            owed = value.encode("utf-8")
    return (words[0][0].encode("utf-8") == program and variable == owed
            and words_match(list(words[1:]), arguments))


def all_read(commands, invocations):
    """True when each invocation is a distinct command of the reading."""
    if not invocations:
        return True
    first, rest = invocations[0], invocations[1:]
    return any(invocation_read(command, first)
               and all_read(commands[:index] + commands[index + 1:], rest)
               for index, command in enumerate(commands))


def raw_separators(line, reading):
    """The separators of a line with no quote in it, read off its text and not from the
    reader; None when the line holds a quote or the count does not fit the reading."""
    if any(quote in line for quote in QUOTE_CHARS):
        return None
    found = SEPARATOR_RE.findall(line)
    return found if len(found) == len(reading) - 1 else None


def must_run(reading, separators):
    """The commands the shell owes an invocation for, or None when the line is excused.
    Every stub succeeds, so a command runs unless a `||` skips its pipeline. Excused: a line
    with a program that is no stub, a pattern (zsh aborts on one that matches nothing), an
    input redirect or a target no shell can open, each of which may stop a command; and a
    line whose separators are not known apart from the reader, of which the first command
    is still owed."""
    for _env, words, redirects in reading:
        if words[0][0] not in STUBS or any(wild for _value, wild, _heredoc in words):
            return None
        if any(operator == INPUT_OPERATOR or target in UNOPENABLE_TARGETS
               for operator, target in redirects if target is not None):
            return None
    if separators is None:
        return list(reading[:1])
    owed, skipping = [reading[0]], False
    for separator, command in zip(separators, reading[1:]):
        if separator == SKIPPING_SEPARATOR:
            skipping = True
        elif separator != PIPE:
            skipping = False
        if not skipping:
            owed.append(command)
    return owed


def all_ran(owed, invocations):
    """True when each command owed is a distinct invocation the shell made."""
    if not owed:
        return True
    first, rest = owed[0], owed[1:]
    return any(invocation_read(first, invocation)
               and all_ran(rest, invocations[:index] + invocations[index + 1:])
               for index, invocation in enumerate(invocations))


def disagreements(reading, separators, ran, files, refused):
    """The kinds of failure of check 1 on one line."""
    kinds = []
    if not all_read(list(reading), ran):
        kinds.append(KIND_RUN)
    owed = must_run(reading, separators)
    if owed is not None and not all_ran(owed, ran):
        kinds.append(KIND_MISSING)
    targets = set(target.encode("utf-8") for _env, _words, redirects in reading
                  for _operator, target in redirects if target is not None)
    if any(name not in targets for name in files):
        kinds.append(KIND_FILE)
    if refused:
        kinds.append(KIND_SYNTAX)
    return kinds


subjects = [(line, reading, raw_separators(line, reading)) for line, reading in in_grammar_a] \
    + built
lines = [line for line, _reading, _separators in subjects] \
    + [line for line, _wrong, _kind in KNOWN_DISAGREEMENTS]
owing = sum(1 for _line, reading, separators in subjects
            if must_run(reading, separators) is not None)
check("a floor of lines owes an invocation (%d)" % MIN_OWING_LINES,
      [] if owing >= MIN_OWING_LINES else [owing], len(subjects))
for kind, shell in find_shells():
    began = time.time()
    version = subprocess.run([shell, VERSION_FLAG], capture_output=True, text=True,
                             env=shell_env(TMP)).stdout.splitlines()
    tag = "%s-%s" % (kind, re.sub(r"[^A-Za-z0-9]", "_", shell))
    runs = shell_runs(kind, shell, lines, tag)
    refusals = syntax_refused(kind, shell, lines)
    wrong = {KIND_RUN: [], KIND_FILE: [], KIND_SYNTAX: [], KIND_MISSING: []}
    ran_lines = 0
    for (line, reading, separators), (ran, files), refused in zip(subjects, runs, refusals):
        ran_lines += bool(ran)
        for failure in disagreements(reading, separators, ran, files, refused):
            wrong[failure].append((line, files if failure == KIND_FILE else ran))
    name = "%s (%s)" % (shell, version[0] if version else "version unknown")
    check("check 1, %s: every invocation is a command the reader returned" % name,
          wrong[KIND_RUN], len(subjects))
    check("check 1, %s: every command the line owes was invoked" % name,
          wrong[KIND_MISSING], len(subjects))
    check("check 1, %s: every file created is a redirect target the reader returned" % name,
          wrong[KIND_FILE], len(subjects))
    check("check 1, %s: no line in the grammar is a syntax error" % name,
          wrong[KIND_SYNTAX], len(subjects))
    check("%s invoked something on a floor of lines (%d)" % (name, MIN_RAN_LINES),
          [] if ran_lines >= MIN_RAN_LINES else [ran_lines], len(subjects))
    tail = list(zip(KNOWN_DISAGREEMENTS, runs[len(subjects):], refusals[len(subjects):]))
    check("%s: the comparison flags a wrong reading" % name,
          [(line, owed, disagreements(wrong_reading, raw_separators(line, wrong_reading),
                                      ran, files, refused))
           for (line, wrong_reading, owed), (ran, files), refused in tail
           if owed not in disagreements(wrong_reading, raw_separators(line, wrong_reading),
                                        ran, files, refused)],
          len(KNOWN_DISAGREEMENTS))
    print("  note  %s: %d lines in %.1fs (budget %ds, not asserted)"
          % (name, len(lines), time.time() - began, BUDGET_SECONDS))
    began = time.time()
    runs_c = shell_runs(kind, shell, cases_c, tag + "-check4")
    moving = [line for line, (ran, _files) in zip(cases_c, runs_c) if ran_ref_moving(ran)]
    inside = [line for line in moving if reader.simple_line(line) is not None]
    check("check 4, %s: a ref-moving git the shell ran is denied by main(), and the deny holds"
          % name, undenied(cases_c, runs_c, deny_holds), len(moving))
    check("check 4, %s: the shell ran a ref-moving git on a floor of lines (%d), in the grammar "
          "and outside it (%d each)" % (name, MIN_REF_MOVING_LINES, MIN_REF_MOVING_EACH_SIDE),
          [] if len(moving) >= MIN_REF_MOVING_LINES
          and min(len(inside), len(moving) - len(inside)) >= MIN_REF_MOVING_EACH_SIDE
          else [(len(moving), len(inside))], len(cases_c))
    check("check 4, %s: a judge that never denies is flagged on each of those lines" % name,
          [] if undenied(cases_c, runs_c, lambda line: False) == moving else ["not flagged"],
          len(moving))
    kept_judge = getattr(hook, OUTSIDE_GRAMMAR_JUDGE, None)
    setattr(hook, OUTSIDE_GRAMMAR_JUDGE, lambda *args, **kwargs: None)
    missed = undenied(cases_c, runs_c, deny_holds)
    setattr(hook, OUTSIDE_GRAMMAR_JUDGE, kept_judge)
    check("check 4, %s: the hook with its outside-grammar git deny switched off is flagged" % name,
          [] if kept_judge is not None and missed else ["not flagged"], len(moving))
    print("  note  check 4, %s: %d lines, a ref-moving git on %d (%d in the grammar), in %.1fs "
          "(budget %ds, not asserted)" % (name, len(cases_c), len(moving), len(inside),
                                          time.time() - began, BUDGET_SECONDS))

sys.exit(1 if fails else 0)
PY
rc=$?
if (( rc == 0 )); then echo "hook-grammar-differential: all checks passed"; else echo "hook-grammar-differential: FAILED"; fi
exit "$rc"
