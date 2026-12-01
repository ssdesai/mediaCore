"""The simple line: the one small shell language the hook is to read.

`simple_line(text)` returns the line's commands, or None when the line is outside the
grammar of self/DESIGN-2026-11-19-hook-allowlist.md §1. A line in the grammar means the same
to every shell the Bash tool runs in (bash and zsh, default options); a line outside it is
not read at all. The reader admits characters instead of refusing them: whatever no rule
below names puts the line outside.

    line      = command { sep command }
    sep       = "&&" | "||" | ";" | "|"                    blanks around it optional
    command   = { assignment blank } word { blank ( word | redirect ) }
    redirect  = "2>&1"
              | ( ">" | ">>" | "1>" | "1>>" | "2>" | "2>>" | "&>" | "<" ) [ blank ] word
    word      = piece { piece }  |  heredoc
    piece     = bare { bare }  |  "'" { any character but ' }  "'"
              |  '"' { any character but " $ ` \\  |  "\\" any character but LF } '"'
    bare      = letter | digit | one of  _ - . / : @ % + , =  |  "*"  |  "?"  |  "~"  |  "^"
    heredoc   = '"$(cat <<' "'" NAME "'" LF { body-line LF } NAME LF { blank } ')"'
    blank     = space | tab

Each condition of §1 is one of the CONDITIONS below, and `refusal(text)` names the one that
put a line outside (None for a line in the grammar); `refusal_at(text)` names it with the
index the reader had reached, which for a character the grammar does not admit is that
character's own.

What it returns, for the hook and its tests to read:

    Command     { env, words, redirects }   one per command, in line order
    Assignment  { name, value }             an environment prefix `NAME=value`, value a literal
    Word        { value, wild, heredoc, raw, end }
                                            value the literal the shell passes; wild the
                                            indexes into value of each unquoted `*` and `?`
                                            (the only patterns); heredoc True for the
                                            canonical heredoc word, whose value is its body;
                                            raw the word as written, quotes kept, for a rule
                                            that turns on how a word was quoted; end the
                                            index in the text just past the word
    Redirect    { operator, target, end }   target a Word, or None for `2>&1`; end the index
                                            in the text just past the redirect (its
                                            target's end, or the `2>&1`'s own)

Stdlib only, imports nothing of the hook's, and reads no file and no environment: the same
text gives the same answer everywhere. `command_allowed` in allow-repo-commands.sh approves
from what this returns (design §8, feature 2), its denies and the orchestrator allowlist
judge the same commands (feature 3, `read_line`), and
`self/tests/hook-grammar-differential.sh` holds it against the shells themselves.
"""
import collections
import re

# The length cap (the hook's ORCHESTRATOR_MAX_LINE_CHARS is this value, read from here)
MAX_LINE_CHARS = 20000

# Characters
BLANKS = " \t"
BARE_CHARS = frozenset(
    "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-./:@%+,=")
PATTERN_CHARS = frozenset("*?")
SUFFIX_CHARS = frozenset("~^")          # only directly after a letter, a digit or one of the two
SUFFIX_AFTER_CHARS = frozenset(
    "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789") | SUFFIX_CHARS
EQUALS = "="
SINGLE_QUOTE, DOUBLE_QUOTE, BACKSLASH = "'", '"', "\\"
LINE_FEED, NUL = "\n", "\0"
LINE_BREAK_CHARS = frozenset("\n\r")
DQ_REFUSED = frozenset("$`")            # bare inside double quotes
DQ_ESCAPABLE = frozenset("$`\"\\")      # what a backslash escapes there; else it is a literal
REDIRECT_CHARS = frozenset("<>")
LAST_ASCII = "\x7f"

# Operators
SEPARATORS = ("&&", "||", ";", "|")     # two-character ones first: the scan takes the first hit
DUPLICATE_STDERR = "2>&1"
REDIRECT_RE = re.compile(r"(2>&1)|(&>|[12]?>>|[12]?>|<)")
REDIRECT_GLUED_REFUSED = frozenset("<>&|(")     # directly after an operator: another form

# Words that are not a command's first word, written bare
BASH_RESERVED = ("if then else elif fi for while until do done case esac select function time "
                 "coproc in").split()
ZSH_RESERVED = "repeat foreach end nocorrect".split()
# zsh parses these as reserved words, and both shells read an assignment-shaped argument of
# one differently from an ordinary word
DECLARATION_COMMANDS = "declare export float integer local readonly typeset".split()
# zsh's other precommand modifiers that bash runs as programs: `noglob` turns patterns off
# and `-` runs the command that follows it
ZSH_PRECOMMAND_MODIFIERS = ("noglob", "-")
NOT_FIRST_WORDS = frozenset(BASH_RESERVED + ZSH_RESERVED + DECLARATION_COMMANDS) \
    | frozenset(ZSH_PRECOMMAND_MODIFIERS)

# The environment prefix, read off a word's raw text
ASSIGNMENT_RE = re.compile(r"[A-Za-z_][A-Za-z0-9_]*=")

# The heredoc word: the one canonical commit-message form
HEREDOC_OPEN = "\"$(cat <<"
HEREDOC_HEAD_RE = re.compile(r"\"\$\(cat <<'([A-Za-z_][A-Za-z0-9_]*)'\n")
HEREDOC_TAIL_RE = re.compile(r"[ \t]*\)\"")

# The conditions of §1: what `refusal` answers. Characters outside quotes first.
NOT_TEXT = "not a text"
TOO_LONG = "longer than the cap"
NUL_CHARACTER = "a NUL"
DOLLAR = "an unquoted $"
BACKTICK = "an unquoted backtick"
UNQUOTED_BACKSLASH = "an unquoted backslash"
COMMENT = "an unquoted #"
AMPERSAND = "an & that is no && and no redirect"
PARENTHESIS = "a parenthesis"
BRACE = "a brace"
BRACKET = "a bracket"
BANG = "a !"
REDIRECT_FORM = "a < or > in a form the grammar does not hold"
LINE_BREAK = "a line break outside quotes"
CONTROL_CHARACTER = "a control character outside quotes"
NON_ASCII = "a non-ASCII character outside quotes"
OTHER_CHARACTER = "a character the grammar does not admit"
# Quotes
OPEN_QUOTE = "a quote left open"
DQ_EXPANSION = "a bare $ or backtick inside double quotes"
DQ_CONTINUATION = "a backslash before a line break inside double quotes"
# Words
EQUALS_START = "a word starting with ="
SUFFIX_PLACE = "a ~ or ^ not directly after a letter, a digit, ~ or ^"
DOUBLE_STAR = "a **"
PATTERN_PLACE = "a pattern in a command's first word or a redirect's target"
# Commands
EMPTY_COMMAND = "an empty command"
RESERVED_WORD = "a reserved word as a command's first word"
ASSIGNMENT_SHAPE = "a first word with = that is no NAME= assignment"
REDIRECT_PLACE = "a redirect before the command's first word"
ASSIGNMENT_VALUE_EQUALS = "an unquoted = in an assignment's value"
# The heredoc word
HEREDOC_FORM = "a heredoc substitution that is not the canonical word"
HEREDOC_PLACE = "the heredoc word as a first word, an assignment or a redirect's target"

CONDITIONS = (
    NOT_TEXT, TOO_LONG, NUL_CHARACTER, DOLLAR, BACKTICK, UNQUOTED_BACKSLASH, COMMENT,
    AMPERSAND, PARENTHESIS, BRACE, BRACKET, BANG, REDIRECT_FORM, LINE_BREAK,
    CONTROL_CHARACTER, NON_ASCII, OTHER_CHARACTER, OPEN_QUOTE, DQ_EXPANSION,
    DQ_CONTINUATION, EQUALS_START, SUFFIX_PLACE, DOUBLE_STAR, PATTERN_PLACE, EMPTY_COMMAND,
    RESERVED_WORD, ASSIGNMENT_SHAPE, REDIRECT_PLACE, ASSIGNMENT_VALUE_EQUALS, HEREDOC_FORM,
    HEREDOC_PLACE,
)
CHARACTER_CONDITIONS = {
    "$": DOLLAR, "`": BACKTICK, BACKSLASH: UNQUOTED_BACKSLASH, "#": COMMENT, "&": AMPERSAND,
    "(": PARENTHESIS, ")": PARENTHESIS, "{": BRACE, "}": BRACE, "[": BRACKET, "]": BRACKET,
    "!": BANG, "<": REDIRECT_FORM, ">": REDIRECT_FORM, "\n": LINE_BREAK, "\r": LINE_BREAK,
}

Command = collections.namedtuple("Command", "env words redirects")
Assignment = collections.namedtuple("Assignment", "name value")
Word = collections.namedtuple("Word", "value wild heredoc raw end")
Redirect = collections.namedtuple("Redirect", "operator target end")


class Outside(Exception):
    """The line is outside the grammar; `condition` is the one of CONDITIONS that put it
    there, and `at` the index the reader had reached in the text (`read` sets it)."""

    def __init__(self, condition):
        Exception.__init__(self, condition)
        self.condition = condition
        self.at = 0


def character_condition(ch):
    """The condition an unquoted character outside the grammar meets."""
    if ch in CHARACTER_CONDITIONS:
        return CHARACTER_CONDITIONS[ch]
    if ch > LAST_ASCII:
        return NON_ASCII
    if not ch.isprintable():
        return CONTROL_CHARACTER
    return OTHER_CHARACTER


def separator_at(text, at):
    """The separator that starts at `at`, or None."""
    return next((sep for sep in SEPARATORS if text.startswith(sep, at)), None)


def ends_word(text, at):
    """True where a word may end: the end of the line, a blank or a separator."""
    return at >= len(text) or text[at] in BLANKS or separator_at(text, at) is not None


def heredoc_word(text, at):
    """(body, end) for the canonical heredoc word starting at `at`; Outside when the text
    there opens one and is not the whole form."""
    head = HEREDOC_HEAD_RE.match(text, at)
    if not head:
        raise Outside(HEREDOC_FORM)
    delimiter, index, body = head.group(1), head.end(), []
    while True:
        end = text.find(LINE_FEED, index)
        if end < 0:
            raise Outside(HEREDOC_FORM)
        body_line = text[index:end]
        if body_line == delimiter:
            break
        if body_line.startswith(delimiter):
            # no run-on line for a shell to end the substitution at
            raise Outside(HEREDOC_FORM)
        body.append(body_line)
        index = end + 1
    tail = HEREDOC_TAIL_RE.match(text, end + 1)
    if not tail or not ends_word(text, tail.end()):
        raise Outside(HEREDOC_FORM)
    # `$(…)` removes the trailing line breaks
    return LINE_FEED.join(body).rstrip(LINE_FEED), tail.end()


def double_quoted(text, at):
    """(literal, end) for the double-quoted piece whose opening quote is at `at`."""
    pieces, index = [], at + 1
    while True:
        ch = text[index:index + 1]
        if ch == "":
            raise Outside(OPEN_QUOTE)
        if ch == DOUBLE_QUOTE:
            return "".join(pieces), index + 1
        if ch in DQ_REFUSED:
            raise Outside(DQ_EXPANSION)
        if ch == BACKSLASH:
            following = text[index + 1:index + 2]
            if following == "":
                raise Outside(OPEN_QUOTE)
            if following == LINE_FEED:
                raise Outside(DQ_CONTINUATION)
            if following in DQ_ESCAPABLE:
                pieces.append(following)
                index += 2
                continue
        pieces.append(ch)
        index += 1


def read(text):
    """The commands of a line in the grammar; Outside for any other."""
    if not isinstance(text, str):
        raise Outside(NOT_TEXT)
    if len(text) > MAX_LINE_CHARS:
        raise Outside(TOO_LONG)
    if NUL in text:
        raise Outside(NUL_CHARACTER)

    commands, env, words, redirects = [], [], [], []
    # the item being read: a word's literal so far (None between items), where its raw
    # text starts, its pattern indexes, where its unquoted `=` stand in the text, whether it
    # is the heredoc word, and the redirect operator waiting for it as a target
    value, raw_start, wild, bare_equals, is_heredoc, operator = None, 0, [], [], False, None
    i, n = 0, len(text)

    def end_item():
        nonlocal value, wild, bare_equals, is_heredoc, operator
        if value is None:
            return
        raw = text[raw_start:i]
        word, equals = Word(value, tuple(wild), is_heredoc, raw, i), bare_equals
        value, wild, bare_equals, is_heredoc = None, [], [], False
        if operator is not None:
            if word.heredoc:
                raise Outside(HEREDOC_PLACE)
            if word.wild:
                raise Outside(PATTERN_PLACE)
            redirects.append(Redirect(operator, word, word.end))
            operator = None
            return
        if words:
            words.append(word)
            return
        # a command's first word, or an assignment before it
        if word.heredoc:
            raise Outside(HEREDOC_PLACE)
        assignment = ASSIGNMENT_RE.match(raw)
        if assignment:
            if len(equals) > 1:
                # zsh expands `=name` at the value's start and after each `:` in it
                # (`V==ls`, `V=a:=ls`); no unquoted `=` in the value is the plain rule
                raise Outside(ASSIGNMENT_VALUE_EQUALS)
            # no shell expands a pattern in an assignment: the value is the literal
            name_length = assignment.end() - len(EQUALS)
            env.append(Assignment(raw[:name_length], word.value[assignment.end():]))
            return
        if word.wild:
            raise Outside(PATTERN_PLACE)
        bare_head = re.split("['\"]", raw, maxsplit=1)[0]
        if EQUALS in bare_head:
            # `a+=b`, `1=b`: an assignment to one shell or the other, and never NAME=
            raise Outside(ASSIGNMENT_SHAPE)
        if raw in NOT_FIRST_WORDS:
            raise Outside(RESERVED_WORD)
        words.append(word)

    def end_command():
        nonlocal env, words, redirects
        if operator is not None:
            raise Outside(REDIRECT_FORM)
        if not words:
            raise Outside(EMPTY_COMMAND)
        commands.append(Command(tuple(env), tuple(words), tuple(redirects)))
        env, words, redirects = [], [], []

    try:
        while i < n:
            ch = text[i]
            if ch in BLANKS:
                end_item()
                i += 1
                continue
            separator = separator_at(text, i)
            if separator:
                end_item()
                end_command()
                i += len(separator)
                continue
            if is_heredoc:
                raise Outside(HEREDOC_FORM)     # unreachable: heredoc_word checked the word ends
            if value is None:
                raw_start = i
                redirect = REDIRECT_RE.match(text, i)
                if redirect:
                    if operator is not None:
                        raise Outside(REDIRECT_FORM)
                    if not words:
                        raise Outside(REDIRECT_PLACE)
                    if redirect.group(1):
                        if not ends_word(text, redirect.end()):
                            raise Outside(REDIRECT_FORM)
                        redirects.append(Redirect(DUPLICATE_STDERR, None, redirect.end()))
                    else:
                        if text[redirect.end():redirect.end() + 1] in REDIRECT_GLUED_REFUSED \
                                and redirect.end() < n:
                            raise Outside(REDIRECT_FORM)
                        operator = redirect.group(2)
                    i = redirect.end()
                    continue
                if text.startswith(HEREDOC_OPEN, i):
                    value, i = heredoc_word(text, i)
                    is_heredoc = True
                    continue
            if ch == SINGLE_QUOTE:
                close = text.find(SINGLE_QUOTE, i + 1)
                if close < 0:
                    raise Outside(OPEN_QUOTE)
                value = (value or "") + text[i + 1:close]
                i = close + 1
                continue
            if ch == DOUBLE_QUOTE:
                literal, i = double_quoted(text, i)
                value = (value or "") + literal
                continue
            if ch in PATTERN_CHARS:
                position = len(value or "")
                if ch == "*" and wild and wild[-1] == position - 1 and value[-1] == "*":
                    raise Outside(DOUBLE_STAR)
                wild.append(position)
            elif ch in SUFFIX_CHARS:
                if value is None or text[i - 1] not in SUFFIX_AFTER_CHARS:
                    raise Outside(SUFFIX_PLACE)
            elif ch == EQUALS:
                if not value:
                    raise Outside(EQUALS_START)
                bare_equals.append(i)
            elif ch not in BARE_CHARS:
                raise Outside(character_condition(ch))
            value = (value or "") + ch
            i += 1
        end_item()
        end_command()
    except Outside as outside:
        outside.at = i
        raise
    return commands


def simple_line(text):
    """The line's commands (a list of Command), or None when it is outside the grammar."""
    try:
        return read(text)
    except Outside:
        return None


def refusal_at(text):
    """(condition, index) for a line outside the grammar, or None: the condition as `refusal`
    names it, and where the reader stopped — the character itself for one the grammar does
    not admit (a `#`, a backslash, a brace, a bracket, a lone `&`, the second `*` of `**`, an
    `=` that opens a word), the separator an empty command stands before or the end of the
    text for a trailing one, and the start of the piece for a quote or heredoc word that
    does not close."""
    try:
        read(text)
    except Outside as outside:
        return outside.condition, outside.at
    return None


def refusal(text):
    """The condition (one of CONDITIONS) that puts the line outside the grammar, or None."""
    refused = refusal_at(text)
    return None if refused is None else refused[0]
