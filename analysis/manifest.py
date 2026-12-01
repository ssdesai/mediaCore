#!/usr/bin/env python3
"""Read and write a feature manifest's machine-readable fence, and read what its
planning.json claimed — the JSON edits the lifecycle scripts need, kept out of bash.

    python3 agentTooling/analysis/manifest.py [--self] <slug> init --method M --branch B \\
        --base BASE --from TS [--profile local|cloud] [--gate green|skipped] [--session ID]...
        [--plan STEM]...
    python3 agentTooling/analysis/manifest.py [--self] <slug> session-start ID
    python3 agentTooling/analysis/manifest.py [--self] <slug> get <key>
    python3 agentTooling/analysis/manifest.py [--self] <slug> check-prose
    python3 agentTooling/analysis/manifest.py [--self] <slug> set-plans <stem>...
    python3 agentTooling/analysis/manifest.py [--self] <slug> set-window-to [TS] [--tighten|--replace]
    python3 agentTooling/analysis/manifest.py [--self] <slug> set-window-from TS --session ID
    python3 agentTooling/analysis/manifest.py [--self] <slug> pin-session ID
    python3 agentTooling/analysis/manifest.py [--self] <slug> pin-subagent AGENT_ID
    python3 agentTooling/analysis/manifest.py [--self] <slug> unpin-session ID
    python3 agentTooling/analysis/manifest.py [--self] <slug> unpin-subagent AGENT_ID
    python3 agentTooling/analysis/manifest.py [--self] <slug> unexclude-subagent AGENT_ID
    python3 agentTooling/analysis/manifest.py [--self] <slug> allow-unclaimed REASON
    python3 agentTooling/analysis/manifest.py [--self] <slug> claimed
    python3 agentTooling/analysis/manifest.py [--self] --orchestration <slug> get <key>
    python3 agentTooling/analysis/manifest.py [--self] --orchestration <slug> add-feature repo=R slug=S [session=ID]
        [branch=B] [pr=URL] [report=PATH]
    python3 agentTooling/analysis/manifest.py [--self] --orchestration <slug> set-feature repo=R slug=S key=value...
    python3 agentTooling/analysis/manifest.py [--self] --orchestration <slug> set-window-to INSTANT|now

`--orchestration <slug>` is a scope of its own: it edits `plans/orchestrations/<slug>/README.md`
(`--self`: `self/orchestrations/<slug>/README.md`; `roots.orchestrations_root`), not a feature
manifest. A slug found only at the old vendored `agentTooling/self/orchestrations/<slug>/`
is refused with the `git mv` that moves it. `add-feature` replaces an entry with
the same repo and slug; `set-feature` changes fields of one (`null` clears a field). On a
coordinator record both refuse a non-null `session=` or `branch=` — the orchestrator's
shape, which hooks/orchestrator_role.py reads as a role whatever `kind` says.

`init` writes `<features>/<slug>/README.md` from `templates/plans/features/TEMPLATE.md`
with the template's fence replaced by a filled one, and refuses if the file exists —
`feature-start.sh` runs it, once, in the new worktree; `--profile` records where (local or
cloud), `--gate` whether its base gate ran green (`green`) or not at all (`skipped`), and a
fence without either — every manifest started before the key — reads as "not recorded". `session-start` prints one session's first transcript instant truncated to the
millisecond (`2026-10-05T22:05:29.123Z`), or nothing and exit 1 — the `from` the start
stamps for a coordinator, read-only and run before `init`, and an instant
`set-window-from … --session <same id>` accepts exactly. `check-prose` prints one `unfilled` line per section of the README's prose that is still the
template's own text or carries one of its `<placeholders>`, and exits 1 — what
`feature-close.sh` refuses on before a PR (a deleted level section is filled enough). `get` prints one scalar (or a
JSON array) from the LAST ```json fence, the one `capture_planning.py` reads. `set-window-to`
replaces a `null` `to` bound with TS (default: now, UTC, `Z`) and touches nothing else in
the file; a bound already set is left alone and reported, since a second stamp would move
a boundary another manifest may chain to. There are two exceptions, one per side of the
merge. `--replace`, before it: the bound on a feature's branch is provisional, so a bound
already set is replaced in either direction, printing `old -> new` — what
`feature-capture.sh` runs on the branch, where a re-run after more work moves `to` later.
`--tighten`, after it, and only ever inwards: it replaces a bound already set with an
EARLIER instant, printing `old -> new`, treats the same instant as a no-op, and refuses a
later one — a widened `to` re-admits sessions the neighbouring feature's window may
already have chained onto, and the share split then pays this feature for work it did not
do. It is what `feature-capture.sh --recapture` runs to repair a merged feature's `to`.
Both refuse a bound at or before the fence's `from`: an EMPTY window owns nothing and is
dropped from every other feature's split.
`set-window-from` is the head's remedy, and the only thing here that moves `from`: it
moves that bound BACK, over an opening stretch `capture_planning.py` has disclosed as
unclaimed, and prints `old -> new`. Three refusals, each a plain 1 — an instant earlier
than the named session's own first timestamped instant (a `from` before the work it is
meant to cover is a claim on somebody else's), a *later* instant (widening the claim
backwards is this command's job, narrowing is nobody's — see `cmd_set_window_from`), and
a fence whose `from` is null or unparseable. On a feature already captured it applies and
then says the figure will not move until `--recapture`.
`set-plans` replaces `plans[]` with the stems given, in that order — how the
architect records the batch after `feature-start.sh` wrote the fence with only the review
stub in it — and refuses a stem that is not `NN-name-MODEL` (a sentinel is never a plan).
`pin-session` appends one session id to `sessions[]`, idempotently, and refuses an empty
one — the remedy `feature-close.sh` names when the feature's router worked in its
worktree unpinned (self/features/router-built-pin). The manifest is a cost record, so the
change it leaves passes the close's dirty-files check and rides the capture's commit.
`pin-subagent` is its twin for `subagents[]`, and the only sanctioned writer of that list:
it appends one agent id idempotently and refuses an empty one, one still carrying the
`agent-` filename prefix, and anything else not shaped like an agent id (`AGENT_ID_RE`) —
how a coordinator launched outside the worktree claims a delegate it spawned for the
feature, and the remedy `feature-capture.sh` names when a delegate briefed for the feature
is claimed by no route.
`unpin-session`, `unpin-subagent` and `unexclude-subagent` are the removers, each the exact
inverse of a writer: one id out of `sessions[]`, `subagents[]` or `exclude_subagents[]`
(the last has no writer — it was only ever hand-written), echoed in the pin's shape, an
absent id a no-op, an empty one refused, the agent-id ones validated as `pin-subagent`
validates. Only that one list value is rewritten, in place, so a hand-written fence keeps
every other byte. Like `set-window-from` they print the frozen-record note on a feature
already captured (self/features/unpin-and-yield).
`claimed` prints the sessions and subagents
`planning.json` holds, each with how it was selected and where it was launched, and the
total — what `feature-capture.sh` shows the human before the number is quoted.

Formatting is preserved: the fence is written one key per line with compact values,
the shape every hand-written manifest in both corpora already has, so a diff after
`init` or `set-window-to` shows the change and nothing else.

Exit codes: 0 success, a no-op included; 3 the widen refusal ALONE (`WIDEN_REFUSED_EXIT`
— `feature-capture.sh` continues past that one and stops on every other); 1 any other
refusal; 2 argparse's usage error.
"""

import argparse
import json
import re
import sys
from datetime import datetime, timezone
from pathlib import Path

from roots import (
    AGENT_TOOLING_DIR, ORCH_KIND_COORDINATOR, add_self_flag, features_root,
    orchestration_kind, orchestrations_root, record_refusal, record_write_refusal, shared_rules,
)
# One way, and the direction is the point: `routing` imports `pricing`, `roots` and
# `transcript` and nothing else — never this module and never `capture_planning` — so
# importing it here cannot close a cycle. The other candidate would have:
# `capture_planning` is the module that reads this fence on every capture, and a
# `manifest` -> `capture_planning` import would make the reader import its writer.
# What is needed is the transcript lookup, and `routing.load_session_lines` is the one
# copy of it that is not behind a capture (it globs `~/.claude/projects/*/<id>.jsonl`,
# as `recover_attempts.py` does, because session ids are unique, and merges every copy).
from routing import load_session_lines

TEMPLATE_PATH = AGENT_TOOLING_DIR / "templates" / "plans" / "features" / "TEMPLATE.md"
FENCE_RE = re.compile(r"```json\n(.*?)\n```", re.DOTALL)
# `check-prose`: the heading that ends the prose (the fence and its notes follow it), the
# shape of a template placeholder (it may wrap lines), and how long one must be to count —
# so a feature's own mention of `<name>` is not mistaken for the template's.
PROSE_END_HEADING = "\n## Machine-readable"
PLACEHOLDER_RE = re.compile(r"<[^<>]+>")
PLACEHOLDER_MIN_LEN = 8
# The order the fence is written in, so every manifest reads the same way top to bottom.
FENCE_KEY_ORDER = (
    "slug", "method", "plans", "branches", "base", "profile", "gate", "orchestration",
    "session_window", "exclude_sessions", "exclude_subagents", "sessions", "subagents",
    "allow_unclaimed",
)
# Why a close was let through with its build unclaimed: `feature-close.sh --allow-unclaimed
# "<reason>"` writes it with `allow-unclaimed`, and the capture copies it into planning.json
# (capture_planning.py's ALLOW_UNCLAIMED_KEY, the same name).
ALLOW_UNCLAIMED_KEY = "allow_unclaimed"
# A feature's optional link to the orchestration record that spawned it (`init
# --orchestration`, read back with `get orchestration`); the slug pattern is the lifecycle's.
ORCHESTRATION_KEY = "orchestration"
SLUG_RE = shared_rules.SLUG_RE
# The orchestration record's fence (`--orchestration <slug>` scope, `orchestration-start.sh`):
# top-level keys in the order it is written, and the keys of one `features[]` entry.
# `kind` is present only on a coordinator record (`"coordinator"`, orchestration-start.sh
# --coordinator; the role rule in hooks/orchestrator_role.py skips it as a role).
ORCH_KEY_ORDER = ("slug", shared_rules.KIND_KEY, shared_rules.SESSION_KEY, "agent_tooling",
                  "session_window", shared_rules.FEATURES_KEY)
ORCH_FEATURE_KEYS = shared_rules.ORCH_FEATURE_KEYS
# The feature keys a COORDINATOR record never carries: a non-null `session` or `branch` in
# a features[] entry is the orchestrator's shape, and hooks/orchestrator_role.py reads a
# coordinator record holding one as a role (self/features/hook-role-hardening/). Refused here
# so a genuine record cannot drift into it.
COORDINATOR_REFUSED_FEATURE_KEYS = shared_rules.ORCHESTRATOR_FEATURE_KEYS
ORCH_FEATURE_IDENTITY = ("repo", "slug")
ORCH_NOW = "now"
ORCH_NULL_WORD = "null"
KNOWN_METHODS = ("plans", "direct", "hand")
# Where a feature was started (self/DESIGN-2026-10-05-cloud-execution.md §1): the values
# env-profile.sh decides between, written by `init --profile` and absent from every
# manifest started before the key existed — which every reader treats as "not recorded".
PROFILE_KEY = "profile"
KNOWN_PROFILES = ("local", "cloud")
# Whether the start's base gate ran green (design §7): `green`, or `skipped` under
# `feature-start.sh --no-gate` or with no gate script — a feature started on an unverified
# base says so. Written by `init --gate` beside `profile`; absent from every manifest
# started before the key, which readers treat as "not recorded".
GATE_KEY = "gate"
KNOWN_GATE_RECORDS = ("green", "skipped")
# How `session-start` prints an instant: UTC, `Z`, TRUNCATED (never rounded) to the
# millisecond — the precision transcripts carry, so the printed bound is never later than
# the session's first line and `set-window-from` accepts it exactly (issue #82; it was
# floored to the whole second, which is earlier than nearly every session and refused).
# `isoformat(timespec=…)` truncates excess precision and always writes the three digits,
# `.000` included: `2026-10-05T22:05:29.123Z`.
FENCE_INSTANT_TIMESPEC = "milliseconds"
FENCE_INSTANT_UTC_SUFFIX = "Z"
# The fence key `pin-session` appends to: the sessions claimed outright, regardless of
# branch, window or cwd.
SESSIONS_KEY = "sessions"
# The fence key `pin-subagent` appends to: delegates claimed outright, whatever branch
# their parent session was on.
SUBAGENTS_KEY = "subagents"
# The fence key `unexclude-subagent` removes from: delegates of a selected session this
# feature disowns. Read by the capture, written by no command — legacy since the yield rule.
EXCLUDE_SUBAGENTS_KEY = "exclude_subagents"
# A fence value is written compact, one key per line: `["a", "b"]`, `{"from": …}`.
FENCE_VALUE_SEPARATORS = (", ", ": ")
# One flat JSON list as a fence value — what a remover rewrites in place, and nothing past
# its closing bracket. A list of ids holds no bracket of its own; one that did is refused
# by the parse-back check in `remove_from_fence` rather than guessed at.
FENCE_LIST_VALUE_RE = r"\[[^\[\]]*\]"
# An agent id as Claude Code writes it — the `<id>` of `<session>/subagents/agent-<id>.jsonl`
# and the `agentId` on that transcript's lines, which is what `capture_planning.py
# --list-subagents` reads (`agent_id_of`) and prints. Every one on record is 17 lowercase
# hex characters (`abdc44b0d582d0b92`). The shape is checked so the plausible pastes are
# refused rather than pinned as ids that match nothing: the `agent-<id>` form `claimed`
# prints, a column cut short, a session UUID, the template's `<agent-id>` placeholder.
AGENT_ID_RE = re.compile(r"^[0-9a-f]{17}$")
# The filename prefix a pasted id may still carry; named in the refusal, never stripped.
AGENT_FILE_PREFIX = "agent-"
# A plan stem: number, kebab name, model — the filename without `.md`. `NN-gate` is a
# sentinel, not a plan, and never belongs in `plans[]`; the model alternation excludes it.
PLAN_STEM_RE = re.compile(r"^[0-9]+-[a-z0-9-]+-(haiku|sonnet|opus|fable)$")
# The exit code `set-window-to --tighten` gives the WIDEN refusal and nothing else, so
# that `feature-capture.sh --recapture` can continue past that one refusal — the bound it
# declined to widen is the one already published — and stop on every other. Deliberately
# not 2: argparse exits 2 on a usage error, and a capture that read a malformed invocation
# as a declined widen would stamp nothing, warn about a cause that did not happen, and then
# capture a merged feature with a permanently open window. Every other refusal in this
# module is a plain 1.
WIDEN_REFUSED_EXIT = 3
# `set-window-to --replace`: the pre-merge rule. `feature-capture.sh` runs on the feature's
# branch before the merge, and a re-run after more work must move the bound LATER — the
# record on the branch is provisional, and the merge is what freezes it. So a bound
# already set is replaced in either direction; the empty-window refusal still holds, since
# a `to` at or before `from` owns nothing whichever way it moved. `--tighten` stays the
# post-merge rule, and the two are refused together.
REPLACE_HELP = (
    "replace a bound already set in EITHER direction — the pre-merge rule "
    "feature-capture.sh uses on the feature's branch, where the bound is provisional "
    "until the merge freezes it. One at or before `from` is still refused (exit 1)"
)


def now_z():
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def last_fence(text):
    """(match, parsed object) for the last ```json fence, or a ValueError."""
    matches = list(FENCE_RE.finditer(text))
    if not matches:
        raise ValueError("no ```json fence found")
    match = matches[-1]
    return match, json.loads(match.group(1))


def render_fence(obj):
    """One key per line, compact values — the hand-written shape."""
    keys = [k for k in FENCE_KEY_ORDER if k in obj] + [k for k in obj if k not in FENCE_KEY_ORDER]
    lines = [f'  "{key}": {json.dumps(obj[key], separators=FENCE_VALUE_SEPARATORS)}' for key in keys]
    return "{\n" + ",\n".join(lines) + "\n}"


def manifest_path(args):
    return features_root(args.self_mode) / args.slug / "README.md"


def cmd_init(args):
    path = manifest_path(args)
    if path.exists():
        print(f"refusing: {path} already exists", file=sys.stderr)
        return 1
    if args.method not in KNOWN_METHODS:
        print(f"refusing: --method must be one of {', '.join(KNOWN_METHODS)}", file=sys.stderr)
        return 1
    if args.profile is not None and args.profile not in KNOWN_PROFILES:
        print(f"refusing: --profile must be one of {', '.join(KNOWN_PROFILES)}", file=sys.stderr)
        return 1
    if args.gate is not None and args.gate not in KNOWN_GATE_RECORDS:
        print(f"refusing: --gate must be one of {', '.join(KNOWN_GATE_RECORDS)}", file=sys.stderr)
        return 1
    if not TEMPLATE_PATH.exists():
        print(f"refusing: no template at {TEMPLATE_PATH}", file=sys.stderr)
        return 1
    text = TEMPLATE_PATH.read_text()
    match, _ = last_fence(text)
    fence = {
        "slug": args.slug,
        "method": args.method,
        "plans": list(args.plan or []),
        "branches": [args.branch],
        "base": args.base,
        "session_window": {"from": args.window_from, "to": None},
        "exclude_sessions": [],
        "exclude_subagents": [],
        "sessions": list(args.session or []),
        "subagents": [],
    }
    if args.profile is not None:
        fence[PROFILE_KEY] = args.profile
    if args.gate is not None:
        fence[GATE_KEY] = args.gate
    if args.orchestration is not None:
        if not SLUG_RE.match(args.orchestration):
            print(
                f"refusing: --orchestration {args.orchestration!r} must match "
                f"{SLUG_RE.pattern} — kebab-case, no slash",
                file=sys.stderr,
            )
            return 1
        fence[ORCHESTRATION_KEY] = args.orchestration
    new_text = text[: match.start(1)] + render_fence(fence) + text[match.end(1):]
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(new_text)
    print(path)
    return 0


def prose_sections(text):
    """The manifest's prose above the machine-readable heading, as {heading: body}.

    The key `""` is everything before the first `## ` heading — the title and the opening
    paragraph. Bodies are whitespace-normalized so a re-wrapped section still compares.
    """
    prose = text.split(PROSE_END_HEADING, 1)[0]
    sections, heading, lines = {}, "", []
    for line in prose.splitlines():
        if line.startswith("## "):
            sections[heading] = " ".join(" ".join(lines).split())
            heading, lines = line[3:].strip(), []
        else:
            lines.append(line)
    sections[heading] = " ".join(" ".join(lines).split())
    return sections


def prose_problems(text, template_text):
    """The sections of a feature README still matching the template, as sentences.

    A section is unfilled when it is word for word the template's and the template's
    version is a fill-in (carries some `<…>`), or when it still carries a `<placeholder>`
    the template's prose carries — the opening paragraph's, a table cell's, the
    exclusions bullet's. Placeholders shorter than
    `PLACEHOLDER_MIN_LEN` (`<1>`, `<name>`) are only caught by the identical-section rule,
    so prose that mentions `<name>` is not refused for it. A section the template has and
    the feature deleted is filled enough — the template says to delete the level sections.
    """
    mine, theirs = prose_sections(text), prose_sections(template_text)
    template_prose = template_text.split(PROSE_END_HEADING, 1)[0]
    placeholders = {
        " ".join(token.split())
        for token in PLACEHOLDER_RE.findall(template_prose)
        if len(token) >= PLACEHOLDER_MIN_LEN
    }
    problems = []
    for heading, body in mine.items():
        label = "the title and opening paragraph" if heading == "" else f"section '{heading}'"
        if heading in theirs and body == theirs[heading] and PLACEHOLDER_RE.search(body):
            problems.append(f"{label} is still the template's own text")
            continue
        left = sorted(p for p in placeholders if p in body)
        if left:
            problems.append(f"{label} still carries the placeholder {left[0]}")
    return problems


def cmd_check_prose(args):
    path = manifest_path(args)
    if not path.exists():
        print(f"refusing: no manifest at {path}", file=sys.stderr)
        return 1
    if not TEMPLATE_PATH.exists():
        print(f"refusing: no template at {TEMPLATE_PATH}", file=sys.stderr)
        return 1
    problems = prose_problems(path.read_text(), TEMPLATE_PATH.read_text())
    for problem in problems:
        print(f"  unfilled  {problem}")
    return 1 if problems else 0


def cmd_get(args):
    path = manifest_path(args)
    _, obj = last_fence(path.read_text())
    value = obj
    for part in args.key.split("."):
        if not isinstance(value, dict) or part not in value:
            return 0  # absent: print nothing, exit 0 — a caller treats empty as unset
        value = value[part]
    if value is None:
        return 0
    print(value if isinstance(value, str) else json.dumps(value))
    return 0


def to_instant(value):
    """One `session_window` bound as an aware UTC instant, or None when it does not parse.

    The same reading `analysis/transcript.to_utc` gives it — `Z` normalized to `+00:00`,
    an offset-less value read as UTC — spelled out here because this module imports
    nothing from `transcript`, and because comparing two bounds as STRINGS is exactly the
    bug `analysis/README.md` -> "Every instant is UTC" exists to prevent: a `to` of
    `2026-07-17T18:00:00-04:00` sorts below `2026-07-17T22:00:00Z` and is the same
    instant.
    """
    if not isinstance(value, str) or not value.strip():
        return None
    try:
        moment = datetime.fromisoformat(value.strip().replace("Z", "+00:00"))
    except ValueError:
        return None
    return moment if moment.tzinfo else moment.replace(tzinfo=timezone.utc)


def cmd_set_window_to(args):
    path = manifest_path(args)
    text = path.read_text()
    match, obj = last_fence(text)
    current = (obj.get("session_window") or {}).get("to")
    stamp = args.timestamp or now_z()
    replacing = "null"
    if args.tighten and args.replace:
        print("refusing: --tighten and --replace are two different rules; give one", file=sys.stderr)
        return 1
    if current is not None:
        # A bound already set is left alone by default: a second stamp would move a
        # boundary another manifest may chain onto, and `in_window` is half-open so that
        # they can. `--tighten` is one exception, and only ever inwards; `--replace` is
        # the other, and only before the merge (see REPLACE_HELP).
        if not (args.tighten or args.replace):
            print(f"session_window.to already set to {current}; left alone")
            return 0
        old, new = to_instant(current), to_instant(stamp)
        if old is None or new is None:
            print(
                f"refusing: cannot compare session_window.to {current!r} with {stamp!r} — "
                "one of them is not an ISO 8601 instant",
                file=sys.stderr,
            )
            return 1
        if args.tighten and new > old:
            # Never outwards, by any path. A widened bound re-admits sessions the
            # neighbouring feature's window may already have chained onto, and the share
            # split then pays this feature for work it did not do. Its own exit code, and
            # the ONLY one `feature-capture.sh` continues past: see WIDEN_REFUSED_EXIT.
            print(
                f"refusing: session_window.to is {current} and {stamp} is later — a bound "
                "is only ever tightened, never widened; leave it as it is, or edit the "
                "manifest by hand if the recorded bound is genuinely wrong",
                file=sys.stderr,
            )
            return WIDEN_REFUSED_EXIT
        if new == old:
            print(f"session_window.to is already {current}; left alone")
            return 0
        # Inwards has an end: a `to` at or before `from` is an EMPTY window, which
        # `capture_planning.is_empty_window` drops from every other feature's claim set
        # outright — the feature would then own nothing at all, and only a WARN at its next
        # capture would say so. Compared as instants, the same reading the widen check
        # above uses; a fence with no `from` (or one that will not parse) is left unchecked
        # rather than guessed at. A plain 1, not the widen code: the capture must stop on it.
        # Unreachable from evidence — a branch-selected session starts at or after `from`,
        # so a bound one second past its last instant is strictly later than `from` — which
        # makes this a guard on the hand invocation the repair path invites.
        frm = to_instant((obj.get("session_window") or {}).get("from"))
        if frm is not None and new <= frm:
            print(
                f"refusing: session_window.from is {(obj.get('session_window') or {}).get('from')} "
                f"and {stamp} is not after it — a `to` at or before `from` is an empty "
                "window, which owns nothing and is dropped from every other feature's "
                "split; tighten to an instant inside the window, or fix `from` by hand",
                file=sys.stderr,
            )
            return 1
        replacing = '"[^"]*"'
    fence_text = match.group(1)
    new_fence, n = re.subn(
        r'("to"\s*:\s*)' + replacing, lambda m: m.group(1) + json.dumps(stamp), fence_text, count=1
    )
    if n != 1:
        print("refusing: could not find a `to` bound in the fence", file=sys.stderr)
        return 1
    path.write_text(text[: match.start(1)] + new_fence + text[match.end(1):])
    if current is None:
        print(f"session_window.to = {stamp}")
    elif args.replace:
        print(f"session_window.to replaced: {current} -> {stamp}")
    else:
        print(f"session_window.to tightened: {current} -> {stamp}")
    return 0


def session_first_instant(session_id):
    """The earliest timestamped instant of one top-level session's transcript, or None
    when no transcript carries that id or none of its lines is timestamped.

    The transcript is found the way `routing.find_transcript` finds a router's — a glob
    over every project directory rather than a lookup by launch directory — because the
    session a head belongs to is by definition one this feature did not launch, and the
    directory it ran in is exactly what cannot be reconstructed from here.

    Every copy is read (`routing.load_session_lines`), not the first the glob lists: a
    session whose working directory moved goes on in a second copy under another project
    directory, which may sort first and holds only what came after the move — read alone,
    it put `from` at the move and cut the session's head off a pinned capture
    (self/features/cloud-claim-moved-cwd)."""
    moments = [
        moment
        for moment in (to_instant(line.get("timestamp")) for line in load_session_lines(session_id))
        if moment is not None
    ]
    return min(moments) if moments else None


def fence_instant(moment):
    """An aware instant as a fence bound: UTC, truncated to the millisecond, `Z`."""
    naive_utc = moment.astimezone(timezone.utc).replace(tzinfo=None)
    return naive_utc.isoformat(timespec=FENCE_INSTANT_TIMESPEC) + FENCE_INSTANT_UTC_SUFFIX


def cmd_session_start(args):
    """Print one session's first transcript instant, truncated to the millisecond, as a
    fence bound (`fence_instant`) — or nothing, exit 1, when no transcript carries that
    id or none of its lines is timestamped.

    What `feature-start.sh` stamps `session_window.from` with when the session running it
    is the feature's COORDINATOR — launched on the feature's branch, as every cloud
    session is (self/features/execution-profiles, the start-instant ruling). The branch
    route selects a session by its START, and a coordinator began before the start ran; a
    `from` at the start's own clock would leave it unselected, which `set-window-from` then
    had to repair by hand. Truncated, never rounded: `from` must not pass the session's
    start. And no coarser than the transcript: the same output is what `set-window-from
    … --session <id>` is handed, and that refuses an instant earlier than the session's
    first line, so a bound floored to the second was refused for nearly every session
    (issue #82; self/features/session-start-precision, superseding execution-profiles
    ruling 18's floor). Reads no manifest — the slug is only argparse's shape — so it runs
    before `init` writes one."""
    first = session_first_instant(args.session_id)
    if first is None:
        print(
            f"no transcript for session {args.session_id!r} under ~/.claude/projects/, or "
            "none of its lines is timestamped",
            file=sys.stderr,
        )
        return 1
    print(fence_instant(first))
    return 0


def captured_at_of(args):
    """The feature's frozen `captured_at`, or None when nothing has captured it yet.

    Read straight off `planning.json` rather than through `capture_planning.prior_capture`:
    this module must not import that one (see the import block above), and the question —
    "is there a frozen figure this edit will not move?" — is one field deep."""
    planning = features_root(args.self_mode) / args.slug / "planning.json"
    try:
        record = json.loads(planning.read_text())
    except (OSError, json.JSONDecodeError):
        return None
    captured_at = record.get("captured_at") if isinstance(record, dict) else None
    return captured_at if isinstance(captured_at, str) and captured_at.strip() else None


def cmd_set_window_from(args):
    """Move `session_window.from` BACK over a disclosed head, and print `old -> new`.

    The head is the stretch of a shared session that lies before every claimant's `from`
    and further back than the earliest claimant's own window is long: nobody owns it, and
    `capture_planning.py` names it in the unclaimed warning with both remedies. One of
    them has always had a tool (pin the session into the feature the work belongs to) and
    the other was "move the earliest claimant's `from` back by hand" — the one edit every
    manifest tells the author not to make. This is that tool.

    Three refusals, all plain 1s (there is no `feature-capture.sh` reading these codes,
    as there is for `set-window-to --tighten`'s widen refusal, so no code is reserved):

      - **earlier than the session's own first instant.** A `from` before the session it
        is meant to cover does not claim more of that session — it is already claiming
        all of it — and it does reach back over whatever else ran in that window. The
        session names itself in the warning, so the check costs one transcript read.
      - **later than the current `from`.** This command widens a claim backwards; nothing
        here narrows one. `set-window-to` moves `to`, and only inwards after the merge —
        there is no `from` equivalent and deliberately so: narrowing `from` un-claims work
        that is already frozen into a record, which `--recapture` would then have to
        rebuild from transcripts that may be gone. Edit the fence by hand if a `from` is
        genuinely wrong, and say so in the feature's notes.
      - **a `from` that is null or will not parse.** An unbounded `from` claims from the
        beginning of time already; there is no head in front of it to move over.

    A bound already equal to the one asked for is a no-op, exit 0, like `set-window-to`'s.
    On a feature already captured the edit is applied and the output says a `--recapture`
    is what moves the figure: the fence is the input to the next capture, never to the one
    that is already frozen."""
    path = manifest_path(args)
    text = path.read_text()
    match, obj = last_fence(text)
    window = obj.get("session_window") or {}
    current = window.get("from")
    stamp = args.timestamp
    new = to_instant(stamp)
    old = to_instant(current)
    if new is None:
        print(f"refusing: {stamp!r} is not an ISO 8601 instant", file=sys.stderr)
        return 1
    if old is None:
        print(
            f"refusing: session_window.from is {json.dumps(current)} — there is no bound "
            "to move back (an unbounded `from` already claims everything before `to`); "
            "write a real `from` first",
            file=sys.stderr,
        )
        return 1
    if new == old:
        print(f"session_window.from is already {current}; left alone")
        return 0
    if new > old:
        print(
            f"refusing: session_window.from is {current} and {stamp} is later — this "
            "command only ever moves `from` BACK, over a head no feature claims. Nothing "
            "narrows a `from`: `set-window-to` moves `to` (inwards only, after the merge), "
            "and narrowing `from` would un-claim work a frozen record already counts. Edit "
            "the fence by hand if the recorded `from` is genuinely wrong",
            file=sys.stderr,
        )
        return 1
    first = session_first_instant(args.session)
    if first is None:
        print(
            f"refusing: no transcript for session {args.session!r} under "
            "~/.claude/projects/ — the id is wrong, or it has aged out, and the new "
            "`from` cannot be checked against the session it is meant to cover",
            file=sys.stderr,
        )
        return 1
    if new < first:
        print(
            f"refusing: session {args.session} starts at "
            f"{first.isoformat().replace('+00:00', 'Z')} and {stamp} is earlier — a `from` "
            "before the session it is meant to cover claims no more of it and reaches back "
            "over whatever else ran then; move `from` to the session's own first instant "
            "or later",
            file=sys.stderr,
        )
        return 1
    fence_text = match.group(1)
    new_fence, n = re.subn(
        r'("from"\s*:\s*)"[^"]*"', lambda m: m.group(1) + json.dumps(stamp), fence_text, count=1
    )
    if n != 1:
        print("refusing: could not find a `from` bound in the fence", file=sys.stderr)
        return 1
    path.write_text(text[: match.start(1)] + new_fence + text[match.end(1):])
    print(f"session_window.from moved back: {current} -> {stamp}")
    print_frozen_note(args)
    return 0


def print_frozen_note(args):
    """After a fence edit: on a feature that already has a `planning.json`, say that the
    frozen figure did not move. The fence is input to the NEXT capture, never to the one
    already frozen — on the branch that is `feature-capture.sh`, after the merge
    `--recapture`. One sentence for every writer that can leave a captured feature's fence
    ahead of its record (`set-window-from` and the three removers), so they cannot drift."""
    captured_at = captured_at_of(args)
    if captured_at:
        print(
            f"note: {args.slug} was captured {captured_at}; the fence is input to the next "
            "capture, and the frozen figure does not move until one runs (on the branch: "
            "feature-capture.sh; after the merge: feature-capture.sh --recapture, which "
            "runs capture_planning.py --recapture)"
        )


def cmd_set_plans(args):
    path = manifest_path(args)
    text = path.read_text()
    match, obj = last_fence(text)
    bad = [stem for stem in args.stems if not PLAN_STEM_RE.match(stem)]
    if bad:
        print(f"refusing: not a plan stem (NN-name-MODEL, no .md): {' '.join(bad)}", file=sys.stderr)
        return 1
    obj["plans"] = list(args.stems)
    path.write_text(text[: match.start(1)] + render_fence(obj) + text[match.end(1):])
    print(f"plans = {json.dumps(obj['plans'])}")
    return 0


def agent_id_refusal(agent_id, verb):
    """The `refusing: …` line for an agent id `pin-subagent` would not accept, or None.
    ONE check for every command that takes an agent id — `pin-subagent`, `unpin-subagent`,
    `unexclude-subagent` — so a remover refuses exactly what its twin refuses, by the same
    `AGENT_ID_RE` and the same words. `verb` only fills the empty-id sentence ("an empty
    agent id pins nothing")."""
    if not agent_id:
        return f"refusing: an empty agent id {verb} nothing"
    if agent_id.startswith(AGENT_FILE_PREFIX):
        return (
            f"refusing: {agent_id!r} is a transcript name — give the id without the "
            f"`{AGENT_FILE_PREFIX}` prefix: {agent_id[len(AGENT_FILE_PREFIX):]}"
        )
    if not AGENT_ID_RE.match(agent_id):
        return (
            f"refusing: {agent_id!r} is not an agent id — 17 lowercase hex characters, "
            "as `capture_planning.py --list-subagents` prints them (a session id belongs "
            "in `sessions`: pin-session)"
        )
    return None


def remove_from_fence(args, key, value):
    """Take one id out of the fence's list `key` — the shared body of the three removers.

    An id the list does not hold (or a fence with no such key) is a no-op: exit 0, nothing
    written, a line saying so. Otherwise ONLY that key's value is rewritten, in place, as a
    one-line compact list (`FENCE_LIST_VALUE_RE`) — not the whole fence through
    `render_fence`, as the pins do. On a fence in `manifest.py`'s own shape the two are the
    same bytes, so pin-then-unpin is the identity; on a HAND-WRITTEN fence — and every
    `exclude_subagents` list is hand-written, there being no writer — re-rendering would
    move every other key's spacing and order, while this moves nothing but the one value.
    The rewritten fence is parsed back and must equal the old one less the id, or nothing
    is written."""
    path = manifest_path(args)
    text = path.read_text()
    match, obj = last_fence(text)
    current = obj.get(key)
    if not isinstance(current, list) or value not in current:
        print(f"{key} does not hold {value}")
        return 0
    remaining = [item for item in current if item != value]
    fence_text = match.group(1)
    pattern = re.compile(r'("' + re.escape(key) + r'"\s*:\s*)' + FENCE_LIST_VALUE_RE)
    new_fence, n = pattern.subn(
        lambda m: m.group(1) + json.dumps(remaining, separators=FENCE_VALUE_SEPARATORS),
        fence_text, count=1,
    )
    try:
        reparsed = json.loads(new_fence) if n == 1 else None
    except json.JSONDecodeError:
        reparsed = None
    if reparsed != {**obj, key: remaining}:
        print(
            f"refusing: could not rewrite `{key}` in place without moving anything else "
            "in the fence; nothing was written",
            file=sys.stderr,
        )
        return 1
    path.write_text(text[: match.start(1)] + new_fence + text[match.end(1):])
    print(f"{key} = {json.dumps(remaining)}")
    print_frozen_note(args)
    return 0


def cmd_unpin_session(args):
    """Take one session id out of `sessions[]` — `pin-session`'s inverse. An absent id is a
    no-op; an empty one is refused (exit 1), as the pin refuses it."""
    session_id = args.session_id.strip()
    if not session_id:
        print("refusing: an empty session id removes nothing", file=sys.stderr)
        return 1
    return remove_from_fence(args, SESSIONS_KEY, session_id)


def cmd_unpin_subagent(args):
    """Take one agent id out of `subagents[]` — `pin-subagent`'s inverse, with its id
    validation (`agent_id_refusal`)."""
    agent_id = args.agent_id.strip()
    refusal = agent_id_refusal(agent_id, "removes")
    if refusal:
        print(refusal, file=sys.stderr)
        return 1
    return remove_from_fence(args, SUBAGENTS_KEY, agent_id)


def cmd_unexclude_subagent(args):
    """Take one agent id out of `exclude_subagents[]`. The list has no writer — it was only
    ever hand-written, and the yield rule (`capture_planning.py`: a parent-selected
    delegate another feature pins is left to it) makes new entries unnecessary — so this
    remover is how the legacy entries come out without a hand edit of the fence. Same id
    validation as `pin-subagent`."""
    agent_id = args.agent_id.strip()
    refusal = agent_id_refusal(agent_id, "removes")
    if refusal:
        print(refusal, file=sys.stderr)
        return 1
    return remove_from_fence(args, EXCLUDE_SUBAGENTS_KEY, agent_id)


def cmd_pin_session(args):
    """Add one session id to the fence's `sessions[]`, idempotently — the remedy
    `feature-close.sh` names when the feature's router built it unpinned
    (self/features/router-built-pin). Nothing else in the file moves."""
    session_id = args.session_id.strip()
    if not session_id:
        print("refusing: an empty session id pins nothing", file=sys.stderr)
        return 1
    path = manifest_path(args)
    text = path.read_text()
    match, obj = last_fence(text)
    sessions = list(obj.get(SESSIONS_KEY) or [])
    if session_id in sessions:
        print(f"{SESSIONS_KEY} already pins {session_id}")
        return 0
    sessions.append(session_id)
    obj[SESSIONS_KEY] = sessions
    path.write_text(text[: match.start(1)] + render_fence(obj) + text[match.end(1):])
    print(f"{SESSIONS_KEY} = {json.dumps(sessions)}")
    return 0


def cmd_pin_subagent(args):
    """Add one agent id to the fence's `subagents[]`, idempotently — how a coordinator
    launched outside the feature's worktree claims a delegate it spawned for it
    (LIFECYCLE.md rule 1). The only sanctioned writer of that list; nothing else in the
    file moves.

    Whether another feature already pins the id is NOT checked here: the capture is where
    a double claim is judged (it warns on two manifests pinning one id and refuses a
    delegate the claims ledger already holds for another feature, across every repo on
    this machine), and this module reads no other manifest. See
    self/features/manifest-pin-subagent/NOTES.md."""
    agent_id = args.agent_id.strip()
    refusal = agent_id_refusal(agent_id, "pins")
    if refusal:
        print(refusal, file=sys.stderr)
        return 1
    path = manifest_path(args)
    text = path.read_text()
    match, obj = last_fence(text)
    subagents = list(obj.get(SUBAGENTS_KEY) or [])
    if agent_id in subagents:
        print(f"{SUBAGENTS_KEY} already pins {agent_id}")
        return 0
    subagents.append(agent_id)
    obj[SUBAGENTS_KEY] = subagents
    path.write_text(text[: match.start(1)] + render_fence(obj) + text[match.end(1):])
    print(f"{SUBAGENTS_KEY} = {json.dumps(subagents)}")
    return 0


def cmd_allow_unclaimed(args):
    """Record in the fence why this feature's close went ahead with no session or delegate
    claimed for its build — `feature-close.sh --allow-unclaimed "<reason>"` is the caller
    (self/features/delegate-cost-claims). The capture copies the reason into planning.json
    and report.py prints it, so the record says why its build is unclaimed. Replaces a
    reason already there; an empty one is refused (exit 1) — a reason is the point."""
    reason = " ".join(args.reason.split())
    if not reason:
        print("refusing: an empty reason records nothing", file=sys.stderr)
        return 1
    path = manifest_path(args)
    text = path.read_text()
    match, obj = last_fence(text)
    obj[ALLOW_UNCLAIMED_KEY] = reason
    path.write_text(text[: match.start(1)] + render_fence(obj) + text[match.end(1):])
    print(f"{ALLOW_UNCLAIMED_KEY} = {json.dumps(reason)}")
    print_frozen_note(args)
    return 0


def cmd_claimed(args):
    planning = features_root(args.self_mode) / args.slug / "planning.json"
    if not planning.exists():
        print(f"no planning.json at {planning}", file=sys.stderr)
        return 1
    data = json.loads(planning.read_text())
    cost_by_session = {}
    cost_by_agent = {}
    for entry in data.get("priced", []):
        cost = entry.get("cost_usd") or 0.0
        if entry.get("agent_id"):
            cost_by_agent[entry["agent_id"]] = cost_by_agent.get(entry["agent_id"], 0.0) + cost
        else:
            cost_by_session[entry["session_id"]] = cost_by_session.get(entry["session_id"], 0.0) + cost
    print("sessions claimed:")
    for s in data.get("sessions", []):
        print(
            f"  {s['session_id']}  {s.get('selected_by', 'branch'):<7}  "
            f"{s.get('git_branch', ''):<24}  {s.get('started_at', '')[:19]}  "
            f"${cost_by_session.get(s['session_id'], 0.0):8.2f}  launched in {s.get('cwd') or '?'}"
        )
    if not data.get("sessions"):
        print("  (none)")
    print("subagents claimed:")
    for a in data.get("subagents", []):
        print(
            f"  agent-{a['agent_id']}  {a.get('selected_by', ''):<7}  parent {a.get('parent_session_id', '')[:8]}  "
            f"{a.get('started_at', '')[:19]}  ${cost_by_agent.get(a['agent_id'], 0.0):8.2f}"
        )
    if not data.get("subagents"):
        print("  (none)")
    total = data.get("cost_usd", {}).get("total", 0.0)
    partial = " (partial)" if data.get("cost_usd", {}).get("total_is_partial") else ""
    print(f"total ${total:.4f}{partial}")
    return 0


def orchestration_path(self_mode, slug):
    return orchestrations_root(self_mode) / slug / "README.md"


def render_orchestration_fence(obj):
    """The record's fence: one top-level key per line in `ORCH_KEY_ORDER`, compact
    values, except `features`, one entry per line so a diff shows the entry that moved."""
    keys = [k for k in ORCH_KEY_ORDER if k in obj] + [k for k in obj if k not in ORCH_KEY_ORDER]
    lines = []
    for key in keys:
        value = obj[key]
        if key == "features" and value:
            entries = ",\n".join(
                "    " + json.dumps(entry, separators=FENCE_VALUE_SEPARATORS) for entry in value
            )
            lines.append(f'  "features": [\n{entries}\n  ]')
        else:
            lines.append(f'  "{key}": {json.dumps(value, separators=FENCE_VALUE_SEPARATORS)}')
    return "{\n" + ",\n".join(lines) + "\n}"


def write_orchestration(path, text, match, obj):
    path.write_text(text[: match.start(1)] + render_orchestration_fence(obj) + text[match.end(1):])


def load_orchestration(args, write=False):
    """(path, text, match, obj) of the record, or None after printing the refusal. A
    subcommand that will write the record passes `write=True`, which also refuses a `--self`
    write into a vendored copy (`roots.record_write_refusal`); `get` reads with `write` off."""
    check = record_write_refusal if write else record_refusal
    refusal = check(args.self_mode, args.slug)
    if refusal:
        print(f"refusing: {refusal}", file=sys.stderr)
        return None
    path = orchestration_path(args.self_mode, args.slug)
    if not path.is_file():
        print(f"refusing: no orchestration record at {path}", file=sys.stderr)
        return None
    text = path.read_text()
    try:
        match, obj = last_fence(text)
    except ValueError as err:
        print(f"refusing: {path}: {err}", file=sys.stderr)
        return None
    return path, text, match, obj


def feature_pairs(pairs):
    """`key=value` words as a dict, or (None, message). `null` is None; a key outside
    `ORCH_FEATURE_KEYS` is refused."""
    result = {}
    for pair in pairs:
        key, sep, value = pair.partition("=")
        if not sep or key not in ORCH_FEATURE_KEYS:
            return None, f"{pair!r} is not key=value with key one of {', '.join(ORCH_FEATURE_KEYS)}"
        result[key] = None if value == ORCH_NULL_WORD or value == "" else value
    return result, None


def coordinator_feature_problem(obj, fields):
    """The refusal for setting `session`/`branch` on a coordinator record's feature, or
    None. Clearing one (`null`) is allowed: that only moves the record back to its shape."""
    if orchestration_kind(obj) != ORCH_KIND_COORDINATOR:
        return None
    named = [key for key in COORDINATOR_REFUSED_FEATURE_KEYS if fields.get(key) is not None]
    if not named:
        return None
    return (f"a coordinator record's features carry no {' or '.join(named)} — that is an "
            "orchestrator's shape, and hooks/orchestrator_role.py would read the record as a "
            "role; record the feature's pr= and report= instead")


def cmd_orch_get(args):
    loaded = load_orchestration(args)
    if loaded is None:
        return 1
    value = loaded[3]
    for part in args.key.split("."):
        if not isinstance(value, dict) or part not in value:
            return 0
        value = value[part]
    if value is None:
        return 0
    print(value if isinstance(value, str) else json.dumps(value))
    return 0


def cmd_orch_add_feature(args):
    """Add a `features[]` entry, replacing the one with the same repo and slug."""
    loaded = load_orchestration(args, write=True)
    if loaded is None:
        return 1
    path, text, match, obj = loaded
    fields, problem = feature_pairs(args.pairs)
    problem = problem or coordinator_feature_problem(obj, fields)
    if problem:
        print(f"refusing: {problem}", file=sys.stderr)
        return 1
    if not args.repo or not SLUG_RE.match(args.slug_of_feature):
        print("refusing: a feature needs a repo and a kebab-case slug", file=sys.stderr)
        return 1
    entry = {key: None for key in ORCH_FEATURE_KEYS}
    entry.update(fields)
    entry["repo"], entry["slug"] = args.repo, args.slug_of_feature
    # Replaced in place, so the order the features were added in survives a re-add.
    features = list(obj.get("features") or [])
    identity = (entry["repo"], entry["slug"])
    at = next((i for i, f in enumerate(features) if (f.get("repo"), f.get("slug")) == identity), None)
    replaced = at is not None
    if replaced:
        features[at] = entry
    else:
        features.append(entry)
    obj["features"] = features
    write_orchestration(path, text, match, obj)
    print(f"{'replaced' if replaced else 'added'} {entry['repo']}/{entry['slug']}; "
          f"{len(features)} feature(s)")
    return 0


def cmd_orch_set_feature(args):
    loaded = load_orchestration(args, write=True)
    if loaded is None:
        return 1
    path, text, match, obj = loaded
    fields, problem = feature_pairs(args.pairs)
    problem = problem or (coordinator_feature_problem(obj, fields) if fields else None)
    if problem or not fields:
        print(f"refusing: {problem or 'nothing to set'}", file=sys.stderr)
        return 1
    for entry in obj.get("features") or []:
        if (entry.get("repo"), entry.get("slug")) == (args.repo, args.slug_of_feature):
            entry.update(fields)
            write_orchestration(path, text, match, obj)
            print(f"set {args.repo}/{args.slug_of_feature}: {', '.join(sorted(fields))}")
            return 0
    print(f"refusing: no feature {args.repo}/{args.slug_of_feature} in the record", file=sys.stderr)
    return 1


def cmd_orch_set_window_to(args):
    loaded = load_orchestration(args, write=True)
    if loaded is None:
        return 1
    path, text, match, obj = loaded
    stamp = now_z() if args.timestamp == ORCH_NOW else args.timestamp
    new = to_instant(stamp)
    if new is None:
        print(f"refusing: {stamp!r} is not an ISO 8601 instant", file=sys.stderr)
        return 1
    window = obj.setdefault("session_window", {"from": None, "to": None})
    frm = to_instant(window.get("from"))
    if frm is not None and new <= frm:
        print(f"refusing: {stamp} is not after session_window.from {window.get('from')}",
              file=sys.stderr)
        return 1
    window["to"] = stamp
    write_orchestration(path, text, match, obj)
    print(f"session_window.to = {stamp}")
    return 0


def orchestration_main(argv):
    """`manifest.py --orchestration <slug> get|add-feature|set-feature|set-window-to`: the
    orchestration record's fence, a different file from a feature manifest, so a scope of
    its own and the existing subcommands untouched."""
    # allow_abbrev=False on every parser the hook approves a form of: an abbreviation is a
    # second spelling the hook's exact shapes never see (self/features/python-entry-exact/)
    parser = argparse.ArgumentParser(prog="manifest.py --orchestration", allow_abbrev=False)
    add_self_flag(parser)
    parser.add_argument("--orchestration", dest="slug", required=True, metavar="SLUG")
    sub = parser.add_subparsers(dest="command", required=True)
    p_get = sub.add_parser("get", help="print one field of the record's fence (dotted path)")
    p_get.add_argument("key")
    p_get.set_defaults(func=cmd_orch_get)
    p_add = sub.add_parser("add-feature", help="add (or replace) a features[] entry")
    p_add.add_argument("pairs", nargs="+", metavar="key=value",
                       help="repo=<r> slug=<s> [session=<id>] [branch=<b>] [pr=<url>] [report=<path>]")
    p_add.set_defaults(func=cmd_orch_add_feature)
    p_set = sub.add_parser("set-feature", help="set fields of a features[] entry")
    p_set.add_argument("pairs", nargs="+", metavar="key=value",
                       help="repo=<r> slug=<s> key=value…")
    p_set.set_defaults(func=cmd_orch_set_feature)
    p_to = sub.add_parser("set-window-to", help="stamp session_window.to")
    p_to.add_argument("timestamp", metavar="INSTANT|now")
    p_to.set_defaults(func=cmd_orch_set_window_to)
    args = parser.parse_args(argv)
    if not SLUG_RE.match(args.slug):
        print(f"refusing: slug {args.slug!r} must match {SLUG_RE.pattern}", file=sys.stderr)
        return 1
    if args.command in ("add-feature", "set-feature"):
        ident, problem = feature_pairs(args.pairs)
        if problem:
            print(f"refusing: {problem}", file=sys.stderr)
            return 1
        args.repo, args.slug_of_feature = ident.get("repo"), ident.get("slug")
        if not args.repo or not args.slug_of_feature:
            print("refusing: repo=<r> and slug=<s> are required", file=sys.stderr)
            return 1
        # The identity words are consumed here; the rest are the fields to write.
        args.pairs = [p for p in args.pairs if p.partition("=")[0] not in ORCH_FEATURE_IDENTITY]
    return args.func(args)


def main():
    # The scope is the FIRST word (after an optional `--self`): `init --orchestration <slug>`
    # is a feature manifest's flag.
    if sys.argv[1:2] == ["--orchestration"] or sys.argv[1:3] == ["--self", "--orchestration"]:
        return orchestration_main(sys.argv[1:])
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    add_self_flag(parser)
    parser.add_argument("slug")
    sub = parser.add_subparsers(dest="command", required=True)

    p_init = sub.add_parser("init", help="write the manifest from the template")
    p_init.add_argument("--method", required=True)
    p_init.add_argument("--branch", required=True)
    p_init.add_argument("--base", required=True)
    p_init.add_argument("--from", dest="window_from", required=True, metavar="TS")
    p_init.add_argument("--session", action="append", metavar="ID")
    p_init.add_argument("--plan", action="append", metavar="STEM")
    p_init.add_argument(
        "--profile",
        metavar="PROFILE",
        help="where the start ran: local or cloud (env-profile.sh); omitted, the fence "
        "carries no profile key",
    )
    p_init.add_argument(
        "--gate",
        metavar="GATE",
        help="the start's base gate: green, or skipped (--no-gate, or no gate script); "
        "omitted, the fence carries no gate key",
    )
    p_init.add_argument(
        "--orchestration",
        metavar="SLUG",
        help="the orchestration record this feature belongs to; omitted, the fence "
        "carries no orchestration key",
    )
    p_init.set_defaults(func=cmd_init)

    p_start = sub.add_parser(
        "session-start",
        help="print a session's first transcript instant, UTC, truncated to the millisecond "
        "— the `from` feature-start.sh stamps for a coordinator, and one "
        "`set-window-from … --session ID` accepts exactly",
    )
    p_start.add_argument("session_id", metavar="ID")
    p_start.set_defaults(func=cmd_session_start)

    p_check = sub.add_parser(
        "check-prose",
        help="exit 1, naming each section, while the README's prose still matches the template",
    )
    p_check.set_defaults(func=cmd_check_prose)

    p_get = sub.add_parser("get", help="print one field of the fence (dotted path)")
    p_get.add_argument("key")
    p_get.set_defaults(func=cmd_get)

    p_to = sub.add_parser("set-window-to", help="stamp a null `to` bound")
    p_to.add_argument("timestamp", nargs="?")
    p_to.add_argument(
        "--tighten",
        action="store_true",
        help="also replace a bound already set, but only with an EARLIER instant — the "
        "post-merge repair path for a `to` stamped too late. A later one is refused (exit "
        f"{WIDEN_REFUSED_EXIT}); one at or before `from` is refused too, as an empty "
        "window (exit 1); the same one is a no-op",
    )
    p_to.add_argument("--replace", action="store_true", help=REPLACE_HELP)
    p_to.set_defaults(func=cmd_set_window_to)

    p_from = sub.add_parser(
        "set-window-from",
        help="move `from` BACK over a head no feature claims (the only command that "
        "moves `from`; nothing narrows one)",
    )
    p_from.add_argument("timestamp", metavar="TS")
    p_from.add_argument(
        "--session",
        required=True,
        metavar="ID",
        help="the session whose unclaimed head this `from` is being moved over — the id "
        "capture_planning.py's unclaimed warning names. Its transcript's first instant is "
        "the earliest bound this command will accept",
    )
    p_from.set_defaults(func=cmd_set_window_from)

    p_plans = sub.add_parser("set-plans", help="replace plans[] with these stems, in order")
    p_plans.add_argument("stems", nargs="+", metavar="STEM")
    p_plans.set_defaults(func=cmd_set_plans)

    p_pin = sub.add_parser(
        "pin-session",
        help="add a session id to the fence's sessions[] — the remedy feature-close.sh "
        "names when the feature's router built it unpinned",
    )
    p_pin.add_argument("session_id", metavar="ID")
    p_pin.set_defaults(func=cmd_pin_session)

    p_pin_sub = sub.add_parser(
        "pin-subagent",
        help="add an agent id to the fence's subagents[] — how a coordinator outside the "
        "worktree claims a delegate it spawned for this feature",
    )
    p_pin_sub.add_argument("agent_id", metavar="AGENT_ID")
    p_pin_sub.set_defaults(func=cmd_pin_subagent)

    p_allow = sub.add_parser(
        "allow-unclaimed",
        help="record in the fence why the close went ahead with no session or delegate "
        "claimed for the build — feature-close.sh --allow-unclaimed writes it",
    )
    p_allow.add_argument("reason", metavar="REASON")
    p_allow.set_defaults(func=cmd_allow_unclaimed)

    p_unpin = sub.add_parser(
        "unpin-session",
        help="remove a session id from the fence's sessions[] — pin-session's inverse",
    )
    p_unpin.add_argument("session_id", metavar="ID")
    p_unpin.set_defaults(func=cmd_unpin_session)

    p_unpin_sub = sub.add_parser(
        "unpin-subagent",
        help="remove an agent id from the fence's subagents[] — pin-subagent's inverse",
    )
    p_unpin_sub.add_argument("agent_id", metavar="AGENT_ID")
    p_unpin_sub.set_defaults(func=cmd_unpin_subagent)

    p_unexclude = sub.add_parser(
        "unexclude-subagent",
        help="remove an agent id from the fence's exclude_subagents[] — the hand-written "
        "legacy list, which a pinned delegate's yield has made unnecessary",
    )
    p_unexclude.add_argument("agent_id", metavar="AGENT_ID")
    p_unexclude.set_defaults(func=cmd_unexclude_subagent)

    p_claimed = sub.add_parser("claimed", help="what planning.json claims, and the total")
    p_claimed.set_defaults(func=cmd_claimed)

    args = parser.parse_args()
    return args.func(args)


if __name__ == "__main__":
    sys.exit(main())
