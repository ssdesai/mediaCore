#!/usr/bin/env python3
"""Name a coordinator whose own cost no record claims; say whether the start may pin one.

    python3 -B agentTooling/analysis/coordinator_check.py <session-id> <checkout-dir> [--self]
    python3 -B agentTooling/analysis/coordinator_check.py --pinnable <session-id> <checkout-dir>

`--pinnable` is the cloud start's question (feature-start.sh; self/features/start-light-path):
exit 0 when the session's transcript is found, begins in this checkout and no orchestration
record names it — the session that ran the start is then this feature's coordinator, and the
start pins it in `sessions` so it is priced even when every transcript line it wrote carries
`gitBranch: HEAD`; exit 1 otherwise, and on any error (`pinnable`). "Begins" is judged on
every copy of the session merged, earliest first (`routing.load_session_lines`): a session
whose working directory later moved — a cloud container restarted, and came back in
`/home/user` — still began here (self/features/cloud-claim-moved-cwd).

`--self` (feature-start.sh passes it for a `--self` start) makes the advisory's command
`orchestration-start.sh --self <slug> …`, agentTooling's own record — in agentTooling's own
checkout only: from a copy vendored in a consuming repo that start is refused
(`roots.self_record_write_allowed`; self/features/consumer-record-guard/), so there, as
without `--self`, the command names no flag, the consuming repo's.

`feature-start.sh` runs this under the cloud profile, where every session that runs a start
is taken to be the feature's coordinator, claimed by the feature's branch. That holds for a
session working IN the checkout. It does not hold for a session coordinating several
features from somewhere else — a Claude Code cloud session with several repositories starts
in their parent directory, outside every checkout — whose delegates run the starts: they
share its session id (`$CLAUDE_CODE_SESSION_ID`), so the start names it, but its transcript
records that other directory's branch (`HEAD` outside any repository), which no feature
selects. Its delegates are claimed by their brief headers; its own transcript is claimed by
nothing (self/features/coordinator-cost-records/).

Prints one `warn` line, without the `  warn      ` prefix the caller adds, when ALL hold:

  * a transcript for the session is found, every copy merged (`routing.load_session_lines`);
  * the first `cwd` it records lies outside the checkout `<checkout-dir>` sits in
    (`roots.checkout_of`, compared resolved);
  * no orchestration record of either kind names the session (`self/orchestrations/*/
    README.md` or the consuming repo's `plans/orchestrations/*/README.md`, the last
    fence's `session`).

and a second line when that `cwd` lies in no git checkout at all: no repository's
`.claude/settings.json` loaded there, so the session ran under no repository's hooks.
Prints nothing otherwise, and exits 0 always — an advisory, never a refusal: a missing
transcript, an unreadable record and any error are each silence.
"""

import re
import sys
from pathlib import Path

from roots import all_orchestrations_roots, checkout_of, self_record_write_allowed, shared_rules
from routing import load_session_lines, parse_manifest

OK = 0
CLI_MIN_ARGS = 2
# The start's question (feature-start.sh, under the cloud profile): may it pin this session
# in the feature's `sessions`? Exit OK for yes, PINNABLE_NO for no (pinnable)
PINNABLE_ARG = "--pinnable"
PINNABLE_NO = 1
# The session ids it will pin: a Claude Code session id's shape (hex and hyphens, a UUID),
# letters and digits allowed — never a glob character, a slash or a dot
PINNABLE_SESSION_ID_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9-]*$")
CWD_KEY = "cwd"
SESSION_KEY = shared_rules.SESSION_KEY
RECORD_NAME = shared_rules.RECORD_NAME
UNCLAIMED_TEMPLATE = (
    "session {session} works from {cwd}, outside this checkout, so this feature's branch "
    "does not claim its own transcript and no record does: if it coordinates several "
    "features, record its cost on a line of its own with orchestration-start.sh {flag}<slug> "
    "--coordinator --session {session} (ORCHESTRATION.md → \"Coordinator shapes\")"
)
# The flag the advisory's command carries: `--self ` for a `--self` start (agentTooling's own
# record), none otherwise. feature-start.sh hands the mode over as a third argument.
SELF_ARG = "--self"
SELF_FLAG_WORDING = SELF_ARG + " "
NO_FLAG_WORDING = ""
NO_CHECKOUT_TEMPLATE = (
    "{cwd} is in no git checkout, so that session runs under no repository's hooks "
    "(allow-repo-commands.sh, session-start.sh) and records branch HEAD: start a "
    "coordinator inside a repository checkout"
)


def first_cwd(lines):
    """The first `cwd` among a session's lines, or None when no line carries one."""
    for line in lines:
        cwd = line.get(CWD_KEY) if isinstance(line, dict) else None
        if isinstance(cwd, str) and cwd:
            return cwd
    return None


def session_first_cwd(session_id):
    """Where the session began: the first `cwd` of its lines with EVERY copy merged,
    earliest copy first (`routing.load_session_lines`) — never one copy a glob happened to
    list first. A cloud container that restarts mid-session brings the session back in
    `/home/user`, whose copy (`-home-user/`) sorts before the checkout's
    (`-home-user-<repo>/`); judged by that copy, the implementer that ran the start in the
    checkout looked like a coordinator working from elsewhere, and was not pinned
    (self/features/cloud-claim-moved-cwd). None when no copy exists or none records a cwd."""
    return first_cwd(load_session_lines(session_id))


def recorded(session_id):
    """True when any orchestration record — orchestrator's or coordinator's, in either
    root — names the session as its `session`."""
    for root in all_orchestrations_roots():
        if not root.is_dir():
            continue
        for readme in sorted(root.glob("*/" + RECORD_NAME)):
            try:
                if parse_manifest(readme).get(SESSION_KEY) == session_id:
                    return True
            except Exception:  # an unreadable record names nobody
                continue
    return False


def same_checkout(a, b):
    return a is not None and b is not None and Path(a).resolve() == Path(b).resolve()


def warnings_for(session_id, checkout_dir, self_mode=False):
    """The lines to print, as a list (empty for none). `self_mode` is the start's `--self`:
    the advisory's `orchestration-start.sh` command then carries it, where that start may
    write (not from a vendored copy)."""
    # A plain id token only, as `pinnable` asks: the copies are found through a glob
    if not isinstance(session_id, str) or not PINNABLE_SESSION_ID_RE.match(session_id):
        return []
    cwd = session_first_cwd(session_id)
    if cwd is None:
        return []
    session_checkout = checkout_of(cwd)
    if same_checkout(session_checkout, checkout_of(checkout_dir)):
        return []
    if recorded(session_id):
        return []
    # `--self` only where the start would write it: from a vendored copy it is refused
    # (roots.self_record_write_allowed; self/features/consumer-record-guard/)
    flag = SELF_FLAG_WORDING if self_mode and self_record_write_allowed() else NO_FLAG_WORDING
    lines = [UNCLAIMED_TEMPLATE.format(session=session_id, cwd=cwd, flag=flag)]
    if session_checkout is None:
        lines.append(NO_CHECKOUT_TEMPLATE.format(cwd=cwd))
    return lines


def pinnable(session_id, checkout_dir):
    """True when the start may pin `session_id` in the feature's `sessions`: its transcript
    is found, the first `cwd` it records lies in the checkout `<checkout-dir>` sits in, and
    no orchestration record names it. The exact complement of the advisory above, minus its
    silences: a session with no readable transcript, or no `cwd`, is NOT pinnable — the
    start pins only what it can show works here (self/features/start-light-path/NOTES.md,
    item 1). A session working from outside the checkout coordinates from elsewhere and an
    orchestrator routes, so neither is ever pinned: one owner per session."""
    # A plain id token only: the copies are looked up through a glob, so `in*` or
    # `../x` would judge ANOTHER session's transcript and pin the literal string (security
    # audit 01 of self/features/start-light-path, q15/q16)
    if not isinstance(session_id, str) or not PINNABLE_SESSION_ID_RE.match(session_id):
        return False
    # Every copy, earliest first: a later copy under another project directory (the
    # working directory moved) does not change where the session began
    cwd = session_first_cwd(session_id)
    if cwd is None:
        return False
    if not same_checkout(checkout_of(cwd), checkout_of(checkout_dir)):
        return False
    return not recorded(session_id)


def main(argv):
    # `--pinnable <session-id> <checkout-dir>`: exit 0 when the start may pin the session,
    # PINNABLE_NO otherwise — and on any error, so a failure pins nothing.
    if argv[:1] == [PINNABLE_ARG]:
        try:
            return OK if len(argv) > CLI_MIN_ARGS and pinnable(argv[1], argv[2]) else PINNABLE_NO
        except Exception:
            return PINNABLE_NO
    if len(argv) < CLI_MIN_ARGS:
        return OK
    try:
        self_mode = SELF_ARG in argv[CLI_MIN_ARGS:]
        for line in warnings_for(argv[0], argv[1], self_mode):
            print(line)
    except Exception:  # advisory: never a failure
        pass
    return OK


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
