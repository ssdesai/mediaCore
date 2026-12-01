"""Freeze a feature's planning-phase session-transcript cost into `planning.json`.

Mines the interactive session transcripts under `~/.claude/projects/` for a
feature's branches (scoped by the manifest's optional `session_window`, since one
branch can host several features in sequence), excludes runner-spawned sessions,
and writes token counts plus priced dollars to `plans/features/<slug>/planning.json`.

CRITICAL DESIGN POINT: cost is computed once, here, and written as dollars into
`planning.json` alongside the token counts, `rates_applied`, and `rates_source`.
`report.py` (plan 56) must never recompute — it only reads and sums the dollar
figures this script already produced. Rates change (Sonnet 5's price dropped on
2026-08-22; `rates_history.json` gains a dated entry at every change), so recomputing
at report time with a different history would silently reprice a completed feature's
planning cost and destroy cross-feature comparison.

Design decision: cost is priced per (session, model, is_sidechain), using that
session's own start date, then the resulting dollars are summed — raw tokens are
never summed across sessions first and priced once. A feature whose planning phase
straddles a price change (Sonnet 5's on 2026-08-22) would otherwise have every token priced
at whichever rate wins after aggregation, silently mispricing part of the feature.

Subagent transcripts — `<session-id>/subagents/agent-<id>.jsonl` beside the parent's
file — are priced too. They carry the *parent's* `gitBranch` and `cwd`, not their own
(a plan author spawned from a coordinator on `main` says `main` even when its whole
job was one feature branch), so they cannot be selected by branch. Two routes in:
a subagent whose parent session is selected is priced when its own start falls in
the `session_window`; and a manifest may pin `"subagents": ["<agent-id>"]` (written by
`manifest.py <slug> pin-subagent <agent-id>`, never by hand) to claim
one whose parent is not selected at all — the coordinator-on-main case. Pinned
subagents bypass the branch and window filters: the pin is the human's word.
`--list-subagents [--since DATE]` prints every subagent this repo's transcripts
hold, with its cost and opening prompt, which is how to find an id to pin.

Populates only what is not yet populated. A feature whose `planning.json` already
carries a `captured_at` is not re-derived — nothing rewrites a frozen record's figures
without being asked, and the transcript scan is skipped entirely, so a corpus-wide run
costs almost nothing. Such a record does get one thing refreshed in place: its
`sessions[].also_claimed_by`, from the claims ledger, which opens no transcript and
changes no dollar, duration or `captured_at` (`annotate_frozen_record`). That run
reports the feature as `annotated` rather than `skipped`, and is how a feature closed
before another feature claimed its coordinator session ever comes to say so.
`--recapture` rebuilds from transcripts anyway; `--all` walks every feature, skipping any
whose `session_window.to` is still null — in flight, and `feature-capture.sh`'s to capture.

A rebuild MERGES into the committed record rather than replacing it. Every row this scan
can reach is re-priced from its transcript; every priced row it cannot reach — the
previous round's container in a Claude Code cloud feature, an expired transcript on a
laptop — is kept from the committed `planning.json`, marked `carried_from` with the
`captured_at` of the capture that originally priced it (a row carried twice keeps its
first stamp), and one WARN names them. A session deselected on purpose — a narrowed
`session_window`, a corrected `branches` — is still reachable and is still dropped, and
one a usage.json has since reclassified as runner cost is dropped too: the merge keeps
only what cannot be seen. `--force` throws the record away and rebuilds from what this
scan reaches alone. (`--carry-lost` is the deprecated spelling of the default.)
`--annotate-frozen` is that refresh on its own, over the whole corpus, printing the slug
of each record it changed: what `feature-capture.sh` runs after its own capture, so the
annotation is a step of the capture rather than of a weekly sweep.

Usage: python3 agentTooling/analysis/capture_planning.py <slug>
       python3 agentTooling/analysis/capture_planning.py --all [--recapture]
       python3 agentTooling/analysis/capture_planning.py --annotate-frozen [--except <slug>]
       python3 agentTooling/analysis/capture_planning.py --list-subagents [--since YYYY-MM-DD]
       python3 agentTooling/analysis/capture_planning.py --list-subagents --unclaimed --for <repo>/<slug>
       python3 agentTooling/analysis/capture_planning.py --last-branch-instant <slug> [--ignore-to]
       python3 agentTooling/analysis/capture_planning.py --claim-check <slug> [--own-session <id> <checkout>]

A capture pins, through `manifest.py pin-subagent`, every unclaimed delegate whose brief's
first line is `feature: <repo>/<slug>` naming the feature it captures (`auto_claim_briefed`;
the header is `hooks/brief_header.py`'s). `--claim-check <slug>` is the close's read-only
question before its PR: would the capture claim anything for the build, and if not, what
did it meet (`claim_check`).
"""

from __future__ import annotations

import argparse
import contextlib
import io
import json
import re
import subprocess
import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path

from pricing import (
    HISTORY_FILENAME,
    RATES_VERIFIED,
    compute_cost,
    is_live,
    is_rates_stale,
    live_price_warning,
)
from roots import (
    SELF_CORPUS_IDENTITY, add_arm_root_flag, add_self_flag, all_features_roots,
    apply_arm_root, checkout_of,
    collapse_feature_mentions, feature_mention_key, features_root, session_root,
    shared_rules, worktree_primary,
)
# One-way, and it has to stay that way: `routing` imports nothing from here (it locates a
# transcript by globbing the project directories, as `recover_attempts.py` does), so the
# router predicate can live beside the record it explains. The feature worktree layout
# lives there too (`WORKTREES_DIR_NAME`, `feature_worktree_path`), so the claim roots here
# and the unpinned-builder check the close runs derive a worktree the same way. So does
# the one manifest reader, `parse_manifest` (the LAST ```json fence of a feature README):
# imported, not copied, so this module and report.py cannot read a fence two ways. It is
# bound here as a module global, which is what self/tests/session-claims.sh patches
# (`capture_planning.parse_manifest = counting`) to count the claimant scan's parses.
from routing import (
    MANIFEST_NAME, WORKTREES_DIR_NAME, feature_worktree_path, is_router_lines, parse_manifest,
)
from transcript import add_usage, iter_billable_messages, iter_billable_messages_at, to_utc

# The brief header's one definition (`hooks/brief_header.py`, `README.md` → "The brief
# header"). The PreToolUse hook reads it too and may not import `analysis/`, so it lives on
# the hook's side and is reached here by path — appended, so nothing in `hooks/` can shadow
# a module of this directory. Unguarded on purpose: every copy of agentTooling ships both
# directories, and a missing definition is an ImportError rather than every brief silently
# read another way.
HOOKS_DIR = Path(__file__).resolve().parent.parent / "hooks"
if str(HOOKS_DIR) not in sys.path:
    sys.path.append(str(HOOKS_DIR))
import brief_header  # noqa: E402

# Claude Code's project-directory naming: every one of these characters in the launch cwd
# becomes `TRANSCRIPT_DIR_MANGLE_TO`, which is why `<R>/.worktrees/<slug>` is filed under
# `…-<R>--worktrees-<slug>`.
TRANSCRIPT_DIR_MANGLED_CHARS = "/."
TRANSCRIPT_DIR_MANGLE_TO = "-"

# The one writer of a manifest's `subagents[]`, as `--list-subagents` advises it: the fence
# is never hand-edited (LIFECYCLE.md rule 3). `{slug}` is filled per advice line.
PIN_SUBAGENT_COMMAND = "manifest.py [--self] {slug} pin-subagent <agent-id>"


def transcript_dir_name(repo_dir):
    """cwd path -> its transcript directory name under ~/.claude/projects/,
    e.g. /Users/x/dev/vinylCatalogue -> -Users-x-dev-vinylCatalogue, and a feature
    worktree /Users/x/dev/vinylCatalogue/.worktrees/foo -> …-vinylCatalogue--worktrees-foo.
    Claude Code turns every character in `TRANSCRIPT_DIR_MANGLED_CHARS` into `-`; mangling
    only `/`, as this did before, left a `.` anywhere in the primary's own path in the
    fragment, which then matched no project directory at all.

    For matching ~/.claude/projects/ directory *names* only. The mangled form is
    not a valid prefix or substring test against a real filesystem path (a `cwd`
    value) — see the repo_match fallback in main(), which uses the unmangled
    session root for that instead."""
    return "".join(
        TRANSCRIPT_DIR_MANGLE_TO if char in TRANSCRIPT_DIR_MANGLED_CHARS else char
        for char in str(repo_dir)
    )


def normalize_window(manifest):
    """Missing key, null value, and {"from": null, "to": null} are all "no
    window" — open-ended on both sides.

    Both bounds are parsed to aware UTC datetimes here, once, so every later
    comparison is between instants rather than between strings. A bound that fails to
    parse becomes None — an unbounded side — which is the safe direction: it captures
    too much and shows up as a session the author must exclude, where the alternative
    (treating it as a bound at an arbitrary instant) would drop sessions silently.
    """
    window = manifest.get("session_window") or {}
    return {"from": to_utc(window.get("from")), "to": to_utc(window.get("to"))}


# A bound states its zone when it ends in Z or an explicit +-HH:MM / +-HHMM offset.
# Anchored at the end, past the date's own hyphens, so "2026-07-17" cannot read as one.
EXPLICIT_ZONE_RE = re.compile(r"(?:[Zz]|[+-]\d{2}:?\d{2})$")


def check_naive_bounds(manifest):
    """Warn for each `session_window` bound that does not state its timezone.

    A bound is typed by a human, and the natural way to find one is `git log`, which
    prints LOCAL time. Such a value is read as UTC (see `transcript.to_utc`), so a bound
    meaning 18:00 EDT silently filters at 18:00 UTC - four hours of sessions attributed
    to the wrong feature, with nothing in the output to say so. The string is not
    self-describing, so this is the only place that ambiguity can be surfaced.

    Warns rather than fails, for the reason everything else here does: the committed
    corpora were written naive against exactly this reading, and failing would break
    every one of them at once. The warning states which reading it took, so an author
    who meant local can correct it and one who meant UTC can silence it with the `Z`.

    Only the captured feature's own manifest. `check_branch_overlap` reads every other
    manifest in both corpora, and warning about those would bury the actionable line
    under noise about files this author is not editing.
    """
    warnings = []
    window = manifest.get("session_window") or {}
    for field in ("from", "to"):
        value = window.get(field)
        if not isinstance(value, str) or not value.strip():
            continue
        if EXPLICIT_ZONE_RE.search(value.strip()):
            continue
        warnings.append(
            f"session_window.{field} {value!r} has no timezone offset and is being "
            "read as UTC. Append 'Z' if that is what you meant; if you copied a local "
            "time (git log prints local), write the offset explicitly, e.g. "
            f"'{value}-04:00'"
        )
    return warnings


def is_empty_window(window):
    """Whether a normalized window is proven to match nothing: `from >= to`.

    The rule lives here once because two callers need the same answer and would drift
    apart if each spelled it out. `check_empty_window` turns it into the warning a
    malformed manifest deserves; `share_owners` uses it to keep such a claim out of the
    head-stretch fallback, which is the one place a window that matches nothing could
    still be handed time. Both bounds must be present — an open-ended window is
    unbounded, not empty.
    """
    frm, to = window.get("from"), window.get("to")
    return frm is not None and to is not None and frm >= to


def check_empty_window(window):
    """Warn when a normalized `session_window` cannot match anything: `from >= to`.

    The window is half-open (see `in_window`), so `from == to` selects nothing at all
    and `from > to` is the same emptiness written backwards. Either way every session
    on the branch is dropped and the feature freezes at $0.00 — the same silent wrong
    answer `check_unmatched_branches` exists to catch, arriving by a different route
    and, until this check, with nothing in the output to distinguish it from a feature
    that genuinely had no planning.

    Unlike the overlap warning this is not an over-approximation: an empty interval is
    *proven* to match nothing, from the manifest alone, without walking a transcript.
    There is no legitimate reason to write one, so the message says the feature will
    capture as zero rather than hedging about what might happen.

    Takes the normalized window rather than the raw manifest — the emptiness is a fact
    about the two instants, and comparing the raw strings would miss `19:00:00-04:00`
    against `23:00:00Z`, which are the same instant written two ways.

    Warns rather than refuses to stay consistent with the other manifest checks, which
    run on the already-captured skip path too: a corpus can hold a frozen feature whose
    window is empty, and that is worth hearing about on every pass, not only on the run
    that would rewrite it.
    """
    if not is_empty_window(window):
        return []
    frm, to = window.get("from"), window.get("to")
    relation = "equals" if frm == to else "is later than"
    return [
        f"session_window is empty — `from` ({frm.isoformat()}) {relation} `to` "
        f"({to.isoformat()}), and the window is half-open, so it matches no session "
        "at all and this feature will capture as $0.00 regardless of what is on its "
        "branch. A session named in `sessions` is pinned by id and admitted without "
        "consulting the window, so those are still captured — in full while no other "
        "feature claims one, and at $0.00 as soon as one does, since an empty window "
        "can own no share of a session it is split against. Widen the window to cover "
        "the sessions you mean; to chain onto a neighbouring feature, give this one a "
        "`from` at the neighbour's `to`"
    ]


def in_window(moment, window):
    """Half-open bound check — `from` inclusive, `to` exclusive — between aware UTC
    datetimes, as produced by `normalize_window` and `transcript.to_utc`.

    Instants, not strings. Lexicographic comparison happens to be right for two
    same-shape UTC strings and is wrong the moment one carries an offset: a `to` bound
    of "2026-07-17T18:00:00-04:00" sorts *below* a session at "2026-07-17T22:00:00Z"
    despite being the same instant. Parsing costs nothing here and removes the whole
    class.

    `to` is exclusive so that consecutive features can chain windows end to end
    (`{"to": T}` followed by `{"from": T}`) and be genuinely disjoint rather than
    both claiming a session that starts exactly at `T`. That is already how this
    corpus is written — `plan-analytics` ends where `agenttooling-self-host`
    begins — and under an inclusive `to` every such handoff is a latent
    double-count that `check_branch_overlap` then has to warn about forever.
    """
    frm = window.get("from")
    to = window.get("to")
    if moment is None:
        return False
    if frm is not None and moment < frm:
        return False
    if to is not None and moment >= to:
        return False
    return True


def collect_excluded_session_ids(features_dirs, manifest):
    """Runner-spawned sessions (every session_id recorded in a usage.json sidecar,
    across every feature and queue) union the manifest's own exclude_sessions.

    Reads `attempts[]`, not just the top-level `session_id`. Resuming a plan is a
    fresh `claude -p` with a fresh session id (RUNNER.md, "How resume works"), and
    the top-level field names only the last one — so a plan that was resumed twice
    has two runner sessions that no sidecar field but `attempts[]` mentions. Missing
    them does not merely lose their cost: they are interactive-looking sessions on
    the feature's own branch, so they get priced here as planning cost.

    Takes *both* corpora (roots.all_features_roots()), never just the one being
    captured. Two trees share one branch namespace, so scoping this to the feature's
    own tree reintroduces exactly the bug the paragraph above describes.
    """
    excluded = set(manifest.get("exclude_sessions", []) or [])
    excluded.update(runner_session_sidecars(features_dirs))
    return excluded


def runner_session_sidecars(features_dirs):
    """`{session_id: ["<corpus-relative path of a usage.json naming it>", …]}` — the runner
    sessions of `collect_excluded_session_ids`, each with the sidecars that name it, which
    is what the collision warning has to point at (design 2026-10-05 §4). Same walk, same
    two fields (`session_id` and every `attempts[].session_id`); paths are relative to the
    corpus's repo root (`<root>/self/features/…` → `self/features/…`) and sorted."""
    sidecars = {}
    for features_dir in features_dirs:
        features_dir = Path(features_dir)
        for usage_path in sorted(features_dir.rglob("*.usage.json")):
            try:
                data = json.loads(usage_path.read_text())
            except (OSError, json.JSONDecodeError):
                continue
            ids = {data.get("session_id")}
            ids.update(attempt.get("session_id") for attempt in data.get("attempts") or [])
            try:
                label = str(usage_path.relative_to(features_dir.parents[1]))
            except (ValueError, IndexError):
                label = str(usage_path)
            for session_id in ids:
                if session_id:
                    sidecars.setdefault(session_id, []).append(label)
    return sidecars


def find_transcript_dirs(repo_dir):
    """Every directory under ~/.claude/projects/ whose name contains this repo's
    transcript-dir-name as a substring — not just the canonical one. A session
    whose cwd moved into a scratchpad gets its own project directory, named for
    the scratchpad path, which still embeds the encoded repo name."""
    projects_root = Path.home() / ".claude" / "projects"
    if not projects_root.exists():
        return []
    fragment = transcript_dir_name(repo_dir)
    return sorted(
        d for d in projects_root.iterdir() if d.is_dir() and fragment in d.name
    )


def load_transcript_lines(path):
    """Parse each non-blank line as JSON, skipping (not raising on) a line that
    fails to parse."""
    lines = []
    with open(path, "r") as f:
        for raw_line in f:
            raw_line = raw_line.strip()
            if not raw_line:
                continue
            try:
                lines.append(json.loads(raw_line))
            except json.JSONDecodeError:
                continue
    return lines


def subagent_transcript_paths(transcript_dir, session_id):
    """The subagent transcripts of one session: `<transcript_dir>/<session_id>/subagents/
    agent-*.jsonl`. Sorted, so a capture is deterministic. Empty when the session spawned
    none, which is every runner session and most interactive ones."""
    subagents_dir = transcript_dir / session_id / "subagents"
    if not subagents_dir.is_dir():
        return []
    return sorted(subagents_dir.glob("agent-*.jsonl"))


def legacy_worktree_path(primary, slug):
    """The sibling `<primary>-<slug>` `feature-start.sh` created before worktrees moved
    inside the primary. A feature started then keeps it until it closes, and it stays
    claimable for good: a `--recapture` of such a feature that could not claim it would
    drop every session launched there and shrink the frozen cost."""
    return f"{primary}-{slug}"


def harness_tree_path(primary, branch):
    """The experiment harness's own tree for `branch`, `<primary>-<branch>` (camelCase, as
    `harness_worktree_path` in harness/lib.sh builds it). Every `claude` session the
    harness runs for a feature — the implementer, the review, the rework — has it as its
    cwd, and the review and rework manifests carry the same feature branch."""
    return f"{primary}-{branch}"


def claim_roots(primary, slug, branches=()):
    """`(roots, fences)` for `cwd_under_any`, for feature `slug` whose manifest names
    `branches`. The roots are where a session it may claim was launched: the primary
    checkout, this feature's worktree, its legacy sibling and the harness's tree for each
    of its branches (`harness_tree_path`; none when `branches` is empty). The fence is the
    one directory under a root that is NOT claimable, `<primary>/.worktrees`, which holds
    every other feature's worktree — under the primary, so the primary root alone would
    hand every feature's sessions to every other feature."""
    roots = (
        primary,
        feature_worktree_path(primary, slug),
        legacy_worktree_path(primary, slug),
        *(harness_tree_path(primary, branch) for branch in sorted(set(branches))),
    )
    fences = (f"{primary}/{WORKTREES_DIR_NAME}",)
    return roots, fences


def path_at_or_under(path, base):
    """Whether `path` is `base` or a path beneath it — a component test, so `<R>-x` is not
    under `<R>`."""
    return path == base or path.startswith(base + "/")


def cwd_claimable(cwd, roots, fences=()):
    """Whether a launch directory is claimable: the most specific — longest — of `roots`
    and `fences` that `cwd` is at or under must be a root. So `<R>/.worktrees/<other>`
    falls to the fence `<R>/.worktrees` although it is also under the root `<R>`, while
    `<R>/.worktrees/<slug>` is claimed by its own, longer root. A cwd under neither is not
    claimable."""
    best_len = -1
    best_is_root = False
    for base, is_root in [(root, True) for root in roots] + [(fence, False) for fence in fences]:
        if path_at_or_under(cwd, base) and len(base) > best_len:
            best_len, best_is_root = len(base), is_root
    return best_is_root


def cwd_under_any(lines, roots, fences=()):
    """Whether any line's cwd is claimable from `roots` past `fences` (`cwd_claimable`;
    `claim_roots` builds both for a feature). A prefix test on the primary alone once
    dropped every session launched in a sibling worktree — the bug the triage under self/
    measured — and, with worktrees nested inside the primary, would now claim every other
    feature's; the fence is what stops the second."""
    for line in lines:
        cwd = line.get("cwd")
        if not isinstance(cwd, str):
            continue
        if cwd_claimable(cwd, roots, fences):
            return True
    return False


def session_transcript_copies(session_id, projects_root=None):
    """Every `<session id>.jsonl` under every project directory of `projects_root` (default
    `~/.claude/projects`), sorted. Claude Code files a session's transcript under the
    directory derived from its working directory; when that directory moves, the session
    goes on in a second file with the same id under the other project directory. What the
    second file holds is not fixed: a whole copy of the session from its first line (a
    superset of the first, which stops growing), or only what came after the move (the
    two split the session between them) — `merge_session_copies` prices either once."""
    root = Path(projects_root) if projects_root is not None else Path.home() / ".claude" / "projects"
    if not root.is_dir():
        return []
    return [
        candidate
        for candidate in (project_dir / f"{session_id}.jsonl" for project_dir in sorted(root.iterdir()))
        if candidate.parent.is_dir() and candidate.is_file()
    ]


def transcript_line_key(line):
    """What makes two transcript lines the same line in two copies of one session: its
    `uuid`, which Claude Code writes on every line it records, or — for a line without
    one — the line itself, canonically serialized."""
    uuid = line.get("uuid")
    if isinstance(uuid, str) and uuid:
        return ("uuid", uuid)
    return ("line", json.dumps(line, sort_keys=True))


def first_instant(lines):
    """The earliest parseable timestamp in a transcript's lines, or None."""
    moments = [m for m in (to_utc(line.get("timestamp")) for line in lines) if m is not None]
    return min(moments) if moments else None


class UnreadableCopyWarning(str):
    """A warning string that also carries the `path` it names: what `unreadable_paths`
    picks out of a capture's `warnings` for the claim check (`claim_check`,
    self/features/capture-unreadable-transcripts). Prints, joins and serializes as the
    plain string it is."""

    def __new__(cls, message, path):
        warning = super().__new__(cls, message)
        warning.path = Path(path)
        return warning


def unreadable_copy_warning(path, error):
    """The warning for a transcript file that could not be read: it is skipped, and the
    capture goes on with every other copy (self/features/gate-speed/, item 3)."""
    return UnreadableCopyWarning(
        f"transcript {path} could not be read ({type(error).__name__}: {error}); skipped", path
    )


def unreadable_paths(warnings):
    """`[(path, warning)]`, one per distinct file, for every unreadable-transcript warning
    in `warnings` (`unreadable_copy_warning`), sorted by path: a file met twice in one
    capture (the walk, then a session's other copies) is named once."""
    found = {}
    for warning in warnings:
        if isinstance(warning, UnreadableCopyWarning):
            found.setdefault(str(warning.path), warning)
    return sorted(found.items())


def read_transcript_copy(path, warnings=None, loaded=None):
    """`load_transcript_lines(path)`, or None with a warning naming the file when it cannot
    be read (a permission, a directory where a file was, bytes that are not UTF-8): one
    unreadable copy is skipped rather than stopping the capture. `loaded` maps a path the
    caller has already parsed to its lines, which are used as they are — a file is parsed
    once per capture. The warning goes to `warnings` when given, else to stderr."""
    if loaded is not None and path in loaded:
        return loaded[path]
    try:
        return load_transcript_lines(path)
    except (OSError, UnicodeDecodeError) as error:
        message = unreadable_copy_warning(path, error)
        if warnings is not None:
            warnings.append(message)
        else:
            print(f"WARN: {message}", file=sys.stderr)
        return None


def merge_session_copies(copies, warnings=None, loaded=None):
    """`(lines, per_copy, shared)` for one session filed in several transcript files: every
    distinct line of every copy once, the copies taken in order of their earliest instant
    (then path, so a capture is deterministic; a copy with no timestamp last), each copy's
    lines in their own order. `per_copy` is `[(path, line count)]` in that order and
    `shared` counts the lines met again in a later copy and dropped. A copy that cannot be
    read is left out of all three, with a warning (`read_transcript_copy`, which `warnings`
    and `loaded` are passed to).

    So a session split across two files (the working directory moved, and the second file
    holds only what came after) is priced as their sum, and two overlapping copies (the
    second holds the whole session again) are priced once. Billing dedup by message id
    (`iter_billable_messages_at`) runs over the merged lines as well, so a response
    written into both copies under different line uuids is still billed once."""
    loaded = [(path, lines) for path in copies
              for lines in [read_transcript_copy(path, warnings, loaded)] if lines is not None]
    no_instant = datetime.max.replace(tzinfo=timezone.utc)
    loaded.sort(key=lambda item: (first_instant(item[1]) or no_instant, str(item[0])))
    seen, merged, shared = set(), [], 0
    for _path, copy_lines in loaded:
        for line in copy_lines:
            key = transcript_line_key(line)
            if key in seen:
                shared += 1
                continue
            seen.add(key)
            merged.append(line)
    return merged, [(path, len(copy_lines)) for path, copy_lines in loaded], shared


def load_session(session_id, skip_dirs=(), projects_root=None, warnings=None, loaded=None):
    """`(lines, copies, merge)`: one session's transcript, every copy of it outside
    `skip_dirs` read and merged (`merge_session_copies`), the copies found, and the merge's
    `(per_copy, shared)` for `warn_multiple_copies` — None when there was one copy, which is
    read as it is. `(None, [], None)` when there is no copy. THE one way a capture reads a
    session by id: the feature capture's walk, its pinned-session fallback,
    `last_branch_instant` and `price_session_in_window` all call it.

    `loaded` maps a copy the caller has already parsed (the walk's own file) to its lines,
    so that copy is not parsed a second time; a copy that cannot be read is skipped with a
    warning to `warnings` (`read_transcript_copy`), and `copies` holds only those read.
    With every copy unreadable it is `(None, [], None)`, as for no copy."""
    found = [
        p for p in session_transcript_copies(session_id, projects_root) if p.parent not in skip_dirs
    ]
    if len(found) == 1:
        lines = read_transcript_copy(found[0], warnings, loaded)
        return (None, [], None) if lines is None else (lines, found, None)
    lines, per_copy, shared = merge_session_copies(found, warnings, loaded)
    copies = [path for path, _count in per_copy]
    if not copies:
        return None, [], None
    if len(copies) == 1:
        return lines, sorted(copies), None
    return lines, sorted(copies), (per_copy, shared)


def session_subagents(copy_dirs, session_id, warnings=None):
    """`[(path, lines)]`: each subagent transcript of one session once, across every
    project directory in `copy_dirs` that holds a copy of the session — a subagent whose
    transcript is filed under two of them (its session's working directory moved while it
    ran) is the copies of that one file merged as a session's are (`merge_session_copies`),
    so a split is priced as its sum and an overlap once. `path` is the first copy in
    directory order, which names the agent (`agent_id_of`). Sorted by file name; an
    unreadable copy is skipped with a warning, and an agent none of whose copies could be
    read is left out."""
    by_name = {}
    for copy_dir in sorted(copy_dirs):
        for agent_path in subagent_transcript_paths(copy_dir, session_id):
            by_name.setdefault(agent_path.name, []).append(agent_path)
    found = []
    for _name, paths in sorted(by_name.items()):
        if len(paths) == 1:
            lines = read_transcript_copy(paths[0], warnings)
        else:
            lines, per_copy, _shared = merge_session_copies(paths, warnings)
            lines = lines if per_copy else None
        if lines is not None:
            found.append((paths[0], lines))
    return found


def warn_multiple_copies(warnings, session_id, merge):
    """The warning for a session filed under more than one project directory, saying what
    was priced: every copy, with its line count, and how many lines more than one copy held
    and were counted once. Nothing when `merge` is None (one copy)."""
    if merge is None:
        return
    per_copy, shared = merge
    files = ", ".join(f"{path} ({count} lines)" for path, count in per_copy)
    warnings.append(
        f"session {session_id} has transcripts in {len(per_copy)} project directories; "
        f"priced as one session, every copy merged: {files}; "
        f"{shared} line(s) held by more than one copy counted once"
    )


def find_pinned_elsewhere(agent_id, skip_dirs):
    """The transcript of a pinned subagent under *any* project directory but the ones
    already scanned. A delegate's transcript lives beside its parent's, under the
    parent's cwd — so an architect a coordinator in repo A spawned to work on repo B
    is filed under A. B's manifest pins it by id, and an id is unambiguous, so the pin
    is honoured wherever the file is."""
    projects_root = Path.home() / ".claude" / "projects"
    if not projects_root.exists():
        return None
    for project_dir in sorted(projects_root.iterdir()):
        if not project_dir.is_dir() or project_dir in skip_dirs:
            continue
        hits = sorted(project_dir.glob(f"*/subagents/agent-{agent_id}.jsonl"))
        if hits:
            return hits[0]
    return None


def find_pinned_anywhere(agent_id, runner_ids):
    """`(path, parent_collision)` for a pinned subagent's transcript under ANY project
    directory, this repo's included — what the capture looks for once its own walk has not
    reached a pin (design 2026-10-05 §4, rule 3) — or None. Each hit's parent is judged
    from its own transcript by `fallback_parent_collision`, never from what the main walk
    happened to record: a hit under a runner-only session, whose sidecar already holds its
    delegates' cost, is passed over, so such a pin stays unmatched exactly as it was.
    `parent_collision` is that judgement for the hit returned. Project directories in
    sorted order, as `find_pinned_elsewhere` walks them."""
    projects_root = Path.home() / ".claude" / "projects"
    if not projects_root.exists():
        return None
    for project_dir in sorted(projects_root.iterdir()):
        if not project_dir.is_dir():
            continue
        for hit in sorted(project_dir.glob(f"*/subagents/agent-{agent_id}.jsonl")):
            parent_collision = fallback_parent_collision(hit, runner_ids)
            if parent_collision is RUNNER_ONLY_PARENT:
                continue
            return hit, parent_collision
    return None


def price_subagent(totals, session_id, agent_id, agent_lines):
    """Add every billable message of one subagent transcript to `totals` under
    (session_id, agent_id, model, True, ()). Every line of a subagent transcript says
    `isSidechain: true`, so the flag is pinned here rather than read — a subagent is
    sidechain cost by definition, whatever an individual line says. The trailing `()`
    is the same empty refs tuple an unshared session's key carries: a subagent belongs
    to exactly one feature by the claims-ledger refusal, so it is never split."""
    for model, usage, _ in iter_billable_messages(agent_lines):
        add_usage(totals, (session_id, agent_id, model, True, ()), usage)


def agent_start_of(agent_lines):
    """Earliest timestamp in a transcript, or None when it carries none."""
    moments = [
        moment
        for moment in (to_utc(line.get("timestamp")) for line in agent_lines)
        if moment is not None
    ]
    return min(moments) if moments else None


def agent_end_of(agent_lines):
    """Latest timestamp in a transcript, or None when it carries none."""
    moments = [
        moment
        for moment in (to_utc(line.get("timestamp")) for line in agent_lines)
        if moment is not None
    ]
    return max(moments) if moments else None


def duration_seconds(start, end):
    """Whole seconds from `start` to `end`, or None when either is missing. A span,
    not an activity measure: a subagent runs start to finish with no idle in between,
    so its span is its working time, but an interactive session's span includes every
    minute the human was away, and a coordinator's every minute it waited on a batch.
    report.py keeps the two apart for that reason."""
    if start is None or end is None:
        return None
    return int((end - start).total_seconds())


def agent_id_of(path, lines):
    """A subagent's id: the `agentId` its lines carry, else the filename minus `agent-`.
    The two agree on every transcript seen so far; the fallback is for a file whose
    first lines are attachments without the field."""
    for line in lines:
        agent_id = line.get("agentId")
        if isinstance(agent_id, str) and agent_id:
            return agent_id
    return path.stem[len("agent-"):] if path.stem.startswith("agent-") else path.stem


# ── A runner child's conversation inside its parent's transcript (design 2026-10-05 §4) ──
# A `claude -p` that inherited its parent's CLAUDE_CODE_SESSION_ID reported that id as its
# own and appended its lines to the PARENT's `<id>.jsonl`, as a separate conversation tree
# rooted at a `user` line with `parentUuid: null`. The runner then wrote that id into a
# usage.json, and the capture excluded the coordinator whole. plan-runner-lib.sh no longer
# lets the id through, but transcripts written that way stay on disk for weeks, so an id a
# usage.json names is judged by its lines: a tree whose OPENING PROMPT carries this
# sentence is the runner's (headless), any other tree is interactive. The sentence is in
# every runner's prompt — run-plans.sh, run-verify.sh's verify and escalation prompts,
# run-review.sh — and self/tests/stream-capture.sh 11i-11m assert that it stays there, so
# the two cannot drift. Not `entrypoint` (inherited from the parent) and not `promptSource`
# (`"sdk"` on this CLI version, but a field the CLI is free to rename): the marker is the
# one thing the harness itself writes into every runner conversation.
HEADLESS_PROMPT_MARKER = "A progress log is maintained automatically by the harness"
# A compaction writes a `system` line with this subtype and `parentUuid: null`; its
# `logicalParentUuid` is what continues the tree it compacted, so it is not a new root.
COMPACT_BOUNDARY_SUBTYPE = "compact_boundary"
# Beside each delegate's transcript Claude Code writes `agent-<id>.meta.json`, whose
# `toolUseId` is the parent's tool call that spawned it — how a delegate of a collided
# session is attributed to the tree that spawned it.
SUBAGENT_META_SUFFIX = ".meta.json"
SUBAGENT_META_TOOL_USE_KEY = "toolUseId"


def prompt_text(line):
    """The text a `user` line was prompted with — a string `content`, or its `text` blocks
    joined — or None when the line is no prompt (a tool result, an attachment, any other
    type). Tool results are excluded on purpose: they carry file contents, and a
    coordinator reading this very module would otherwise quote the marker into its own
    tree."""
    if line.get("type") != "user":
        return None
    content = (line.get("message") or {}).get("content")
    if isinstance(content, str):
        return content
    if isinstance(content, list):
        texts = [
            block.get("text", "") for block in content
            if isinstance(block, dict) and block.get("type") == "text"
        ]
        return "\n".join(texts) if texts else None
    return None


def tree_flags(lines):
    """Per line: True when it belongs to a headless (runner) conversation tree, False when
    to an interactive one, None when its tree cannot be told.

    Trees are the `uuid` → `parentUuid` links, with a compaction boundary's
    `logicalParentUuid` standing in for its null `parentUuid`. A tree's kind is decided by
    its opening prompt — the first `prompt_text` in file order among its lines — carrying
    `HEADLESS_PROMPT_MARKER`. None for a line with no `uuid` (a queue operation, a title,
    every fixture written before trees mattered), for one whose chain leads to a uuid the
    file does not hold, and for a tree with no prompt at all: unknown is never evidence
    either way, and is never dropped."""
    link = {}
    for line in lines:
        uuid = line.get("uuid")
        if not isinstance(uuid, str):
            continue
        parent = line.get("parentUuid")
        if parent is None and line.get("subtype") == COMPACT_BOUNDARY_SUBTYPE:
            parent = line.get("logicalParentUuid")
        link[uuid] = parent if isinstance(parent, str) else None
    root_of = {}

    def resolve(uuid):
        chain = []
        current = uuid
        while current is not None and current not in root_of:
            if current not in link or current in chain:
                root = None
                break
            chain.append(current)
            current = link[current]
        else:
            root = root_of[current] if current is not None else chain[-1]
        for member in chain:
            root_of[member] = root
        return root

    roots = [resolve(line["uuid"]) if isinstance(line.get("uuid"), str) else None for line in lines]
    opening = {}
    for line, root in zip(lines, roots):
        if root is None or root in opening:
            continue
        text = prompt_text(line)
        if text is not None:
            opening[root] = HEADLESS_PROMPT_MARKER in text
    return [opening.get(root) if root is not None else None for root in roots]


def runner_collision(lines):
    """`(kept_lines, flags)` when a transcript holds BOTH a headless tree and interactive
    lines — a runner child that collided with its parent's id — else None. `kept_lines` is
    every line not positively headless, in order; `flags` is `tree_flags(lines)` over the
    whole file, for `spawning_tree`. None covers both a runner-only transcript (nothing
    interactive) and one with no recognisable headless tree at all — a runner predating
    the marker — so either way the id is excluded exactly as it always was."""
    flags = tree_flags(lines)
    if True not in flags or False not in flags:
        return None
    return [line for line, flag in zip(lines, flags) if flag is not True], flags


def collision_warning(session_id, sidecars, dropped):
    """The one warning a collided session earns: which session, which sidecar(s) name it,
    and what was done about it — so the reader can find the runner's own record and see
    that nothing was counted twice."""
    return (
        f"session {session_id} is named as a runner session by {', '.join(sidecars)}, but its "
        "transcript also holds interactive lines — a runner child that inherited this "
        "session's id and wrote into its transcript (design 2026-10-05 §4): its "
        f"interactive lines are priced here as any session's, and the {dropped} line(s) of "
        "the runner's own conversation are left to that usage.json, which already holds "
        "their cost"
    )


def spawning_tree(agent_path, agent_id, lines, flags):
    """Which tree of a collided session spawned one of its delegates: True headless, False
    interactive, None when it cannot be told. Read from the delegate's
    `agent-<id>.meta.json` `toolUseId` — the parent line holding that `tool_use` (or its
    `tool_result`) — and failing that, from a parent line whose `toolUseResult.agentId` is
    this delegate's. No meta file and no such line (an older CLI) is None."""
    tool_use_id = None
    meta_path = agent_path.with_name(agent_path.name[:-len(".jsonl")] + SUBAGENT_META_SUFFIX)
    try:
        meta = json.loads(meta_path.read_text())
        if isinstance(meta, dict):
            tool_use_id = meta.get(SUBAGENT_META_TOOL_USE_KEY)
    except (OSError, json.JSONDecodeError):
        pass
    for line, flag in zip(lines, flags):
        if flag is None:
            continue
        content = (line.get("message") or {}).get("content")
        if tool_use_id and isinstance(content, list):
            for block in content:
                if isinstance(block, dict) and tool_use_id in (block.get("id"), block.get("tool_use_id")):
                    return flag
        result = line.get("toolUseResult")
        if isinstance(result, dict) and result.get("agentId") == agent_id:
            return flag
    return None


def runner_spawned_pin_warning(agent_id, session_id):
    """The warning for a pinned delegate `spawning_tree` attributes to the runner's tree —
    the main walk and the pinned-delegate fallback say it the same way."""
    return (
        f"pinned subagent {agent_id!r} was spawned by the runner's conversation inside "
        f"session {session_id}, whose cost a usage.json already holds — the pin is ignored"
    )


def untold_spawner_warning(agent_id, session_id):
    """The warning for a delegate of a collided session whose spawning tree cannot be told,
    priced as the coordinator's — from the main walk and the pinned-delegate fallback."""
    return (
        f"subagent {agent_id!r} of collided session {session_id} cannot be told apart: no "
        "meta.json or parent line names the call that spawned it, so it is priced here as "
        "the coordinator's — if the runner spawned it, its cost is also in that runner's "
        "usage.json"
    )


# `fallback_parent_collision`'s answer for a parent that is a runner session and nothing
# else: its sidecar holds the delegate's cost, so the pinned-delegate fallback passes over it.
RUNNER_ONLY_PARENT = "runner-only"


def fallback_parent_collision(agent_path, runner_ids):
    """How the pinned-delegate fallback treats a hit's parent session, judged from the
    parent's OWN transcript (`<project dir>/<parent id>.jsonl`, beside the delegate's
    directory) by the main walk's rule. Not from the walk's `collided_ids`: a coordinator
    filed outside this repo's directories is found collided only by the pinned-session
    fallback, and one in them under an unclaimable cwd never has its delegates walked —
    round 1's review of cost-capture-collisions. None when the parent is no runner id (an
    ordinary parent); `RUNNER_ONLY_PARENT` when it is one whose transcript holds no
    collision, or is not on disk (excluded as always); else `(all_lines, flags)` from
    `runner_collision`, which `spawning_tree` needs to say which tree spawned the
    delegate."""
    parent_id = agent_path.parent.parent.name
    if parent_id not in runner_ids:
        return None
    parent_path = agent_path.parents[2] / f"{parent_id}.jsonl"
    # An unreadable parent transcript reads as none on disk (excluded as always), warned
    # about on stderr (`read_transcript_copy`), never a crash.
    lines = (read_transcript_copy(parent_path) or []) if parent_path.is_file() else []
    collision = runner_collision(lines) if lines else None
    if collision is None:
        return RUNNER_ONLY_PARENT
    return lines, collision[1]


# The claims ledger: every subagent transcript and every top-level session this tool has
# ever priced, with the feature that claimed it. It lives beside the transcripts (under
# ~/.claude) and is scoped like them — local to this machine, meaningless once they
# expire — so it needs no knowledge of where the other repos are checked out. There is no
# override for its path other than $HOME itself, deliberately: `Path.home()` resolves the
# transcript glob too, so a test that redirects $HOME moves both together and one that
# moved only the ledger would still read the machine's own transcripts.
CLAIMS_LEDGER_NAME = "subagent-claims.json"
# Its two sections. Kept apart because the two kinds of claim have different arities: a
# subagent transcript belongs to exactly one feature and a second claim is refused, while
# a coordinator SESSION legitimately spans features — so a subagent id maps to one claim
# and a session id to a LIST of them. A file carrying neither key is the original flat
# `{<agent-id>: {…}}` shape, read as the subagents section (see `load_ledger`); an agent
# id is a hex token and can never collide with either key.
LEDGER_SUBAGENTS_KEY = "subagents"
LEDGER_SESSIONS_KEY = "sessions"
# A session claim records the window it was claimed with, so a capture in another repo
# can split the session against it. A claim written before this field exists is read as
# unbounded, which reproduces the old "counts the whole transcript" behaviour as an even
# split rather than silently dropping the claimant.
LEDGER_CLAIM_WINDOW_KEY = "window"
# Provenance: which repos and which of their features this ledger has ever had claims
# from, so that a feature's ABSENCE from the claims can be read for what it is (design
# 2026-10-05 §6). The ledger is local to one machine, and a fresh one — a new container,
# a wiped home — holds nothing: read as "no longer a claimant", that emptiness deleted
# `also_claimed_by` from 11 frozen sibling records at cloud-close's close. So an absence
# means "no claim" only for a feature the ledger has SEEN, and "unknown" otherwise.
#   "seen": { <normalized repo identity>: {
#       "repo": <identity as last written>, "repo_name": <display name>,
#       "registered_at": <instant this corpus's frozen records were first registered> | null,
#       "features": { <slug>: <instant its claims were first written or registered> } } }
# Written by a capture (its own feature) and by `register_frozen_claims` (every frozen
# record it registers, and `registered_at` for the corpus). First-seen instants, never
# refreshed: what matters is THAT it was seen, and a second run over an unchanged corpus
# must write nothing — the ledger file included. A ledger written before this key has no
# section, which reads as "nothing seen" — so it removes nothing, which is safe.
LEDGER_SEEN_KEY = "seen"
SEEN_REPO_KEY = "repo"
SEEN_REPO_NAME_KEY = "repo_name"
SEEN_REGISTERED_AT_KEY = "registered_at"
SEEN_FEATURES_KEY = "features"
# Repo identity normalised FOR COMPARISON ONLY — `host/owner/repo`, lowercase, with the
# scheme, any `user@`, a port and a trailing `.git` dropped — so the cloud's
# `https://github.com/o/r` and a laptop's `git@github.com:o/R.git` are one repo. Nothing
# stored or written changes: the ledger keeps the identity it was given, and the display
# names in `also_claimed_by`/`share_basis` (`agentTooling/<slug>`) are never derived from
# this, so no frozen record moves without a recapture.
URL_SCHEME_RE = re.compile(r"^[a-z][a-z0-9+.-]*://", re.IGNORECASE)
SCP_LIKE_REMOTE_RE = re.compile(r"^(?:[^@/]+@)?([^:/]+):(?!//)(.+)$")
GIT_REMOTE_SUFFIX = ".git"
# How a subagent was claimed — a claim's `selected_by`, in `subagents[]` and the ledger.
# Only a PIN outranks a parent selection (the yield rule, `other_feature_pins`); two parent
# selections of one delegate are the double-claim refusal's business, never a yield.
SELECTED_BY_PINNED = "pinned"
SELECTED_BY_PARENT = "parent"
# What a refusal names for re-running another feature's capture (`check_claims`).
FEATURE_CAPTURE_SCRIPT = "./feature-capture.sh"
# The first line of a delegate's brief names the feature it is for — `feature: <repo>/<slug>`
# or `feature: none — <reason>` — read through `brief_header`, the one definition.
# The same `<repo>/<slug>` as an argument rather than a brief line: what `--for` takes.
FEATURE_REF_RE = re.compile(r"^([\w.-]+)/([\w.-]+)$")
# The capture's auto-claim of a delegate whose brief names the feature being captured
# (`auto_claim_briefed`), and the label its lines carry.
AUTO_CLAIM_LABEL = "auto-claim"
# `--claim-check <slug>`, the close's question before its PR (`claim_check`): its label, and
# the exit code that means "nothing is claimed for the build, and something was met".
# Not 1 (a crash or any other refusal) and not 2 (argparse's usage error): the close reads
# this one code as the stop and refuses on every other non-zero one as a check that could
# not run.
CLAIM_CHECK_LABEL = "claim-check"
CLAIM_CHECK_UNCLAIMED_EXIT = 5
# `--claim-check <slug> --own-session <id>` (the cloud close; self/features/
# cloud-claim-moved-cwd): the exit code that means "the session asking is this feature's
# implementer — it began in this checkout and no orchestration record names it
# (`coordinator_check.pinnable`) — and the capture would claim no copy of its transcript".
# Checked before the rest, since another claimed session does not price this one.
CLAIM_CHECK_OWN_UNCLAIMED_EXIT = 6
# ... and the one that means "a copy of the asking session's own transcript cannot be read":
# what is in it can be neither judged (it may be where the session began) nor priced, so
# it never passes as claimed (self/features/cloud-claim-moved-cwd, round 2).
CLAIM_CHECK_OWN_UNREADABLE_EXIT = 7
# ... and the one that means "a transcript the capture would read cannot be read" — any
# file, any session's, in a directory it claims from (self/features/
# capture-unreadable-transcripts): skipped, it could be this build's cost or a claimed
# session's second copy, so it is never passed in silence, cloud close or not.
CLAIM_CHECK_UNREADABLE_EXIT = 8
# How `claimable_unreadable` tells an unreadable file's owner from its path alone, since it
# cannot be read: a session's transcript is `<id>.jsonl`, its delegates' are
# `<id>/subagents/agent-<agent id>.jsonl` (`subagent_transcript_paths`).
TRANSCRIPT_SUFFIX = ".jsonl"
SUBAGENTS_DIR_NAME = "subagents"
AGENT_FILE_PREFIX = "agent-"
# What `lossy_brief_feature` decodes an unreadable delegate transcript as, bad bytes replaced.
TRANSCRIPT_ENCODING = "utf-8"
# The exact pin command the check prints for each id it met: `manifest.py` beside this file,
# by absolute path, `--self` for agentTooling's own corpus.
MANIFEST_SCRIPT = Path(__file__).resolve().with_name("manifest.py")
MANIFEST_COMMAND = "python3 {manifest} {self_flag}{slug} {verb} {id}"
SELF_FLAG_WORD = "--self "
PIN_SUBAGENT_VERB = "pin-subagent"
PIN_SESSION_VERB = "pin-session"
# The manifest key `feature-close.sh --allow-unclaimed "<reason>"` writes (through
# `manifest.py allow-unclaimed`), copied into `planning.json` under the same name.
ALLOW_UNCLAIMED_KEY = "allow_unclaimed"


def claims_ledger_path():
    return Path.home() / ".claude" / CLAIMS_LEDGER_NAME


def load_ledger():
    """The whole ledger as `{"subagents": {…}, "sessions": {…}}`.

    **An old ledger file loads unchanged.** Every one on disk today is the flat
    `{<agent-id>: {repo, slug, …}}` map this started as, with no section keys at all;
    such a file is read as the subagents section entire, nothing is migrated on read, and
    the two-section shape is written by the next capture. A file that is missing,
    unparseable, or not an object yields two empty sections rather than raising — the
    ledger is a cache of what other captures did, and a corrupt one must not stop this
    run from writing its own record.

    The third section, `seen` (`LEDGER_SEEN_KEY`), is absent from every ledger written
    before provenance existed and from a legacy flat one; either way it loads as `{}` —
    nothing seen, so nothing a later annotation reads as absent is removed."""
    path = claims_ledger_path()
    empty = {LEDGER_SUBAGENTS_KEY: {}, LEDGER_SESSIONS_KEY: {}, LEDGER_SEEN_KEY: {}}
    if not path.exists():
        return empty
    try:
        ledger = json.loads(path.read_text())
    except json.JSONDecodeError:
        return empty
    if not isinstance(ledger, dict):
        return empty
    if any(key in ledger for key in (LEDGER_SUBAGENTS_KEY, LEDGER_SESSIONS_KEY, LEDGER_SEEN_KEY)):
        seen = ledger.get(LEDGER_SEEN_KEY)
        return {
            LEDGER_SUBAGENTS_KEY: ledger.get(LEDGER_SUBAGENTS_KEY) or {},
            LEDGER_SESSIONS_KEY: ledger.get(LEDGER_SESSIONS_KEY) or {},
            LEDGER_SEEN_KEY: seen if isinstance(seen, dict) else {},
        }
    return {LEDGER_SUBAGENTS_KEY: ledger, LEDGER_SESSIONS_KEY: {}, LEDGER_SEEN_KEY: {}}


def load_claims():
    """The subagents section alone — what every caller that predates session claims
    wants, and what `check_claims`, `record_claims` and `unclaimed_under` take."""
    return load_ledger()[LEDGER_SUBAGENTS_KEY]


def save_ledger(claims, session_claims, seen=None):
    """Write every section. Always all of them: they share one file, so writing one alone
    would drop the others — which is why a caller with no `seen` of its own to write gets
    the one on disk carried over rather than erased."""
    if seen is None:
        seen = load_ledger()[LEDGER_SEEN_KEY]
    path = claims_ledger_path()
    path.parent.mkdir(parents=True, exist_ok=True)
    ledger = {
        LEDGER_SUBAGENTS_KEY: dict(sorted(claims.items())),
        LEDGER_SESSIONS_KEY: dict(sorted(session_claims.items())),
        LEDGER_SEEN_KEY: dict(sorted(seen.items())),
    }
    path.write_text(json.dumps(ledger, indent=2) + "\n")


def normalize_repo_identity(identity):
    """`host/owner/repo`, lowercase, for comparing two repo identities — never for writing
    one (`URL_SCHEME_RE`'s comment). Drops a URL scheme and any `user@` and port after it,
    turns an scp-style `[user@]host:owner/repo` into `host/owner/repo`, and drops a trailing
    `/` and `.git`. An identity that is no URL at all — the directory name `repo_identity`
    falls back to — is only lowercased."""
    text = str(identity or "").strip()
    if URL_SCHEME_RE.match(text):
        rest = URL_SCHEME_RE.sub("", text)
        host, _, path = rest.partition("/")
        host = host.rsplit("@", 1)[-1].split(":", 1)[0]
        text = f"{host}/{path}"
    else:
        scp = SCP_LIKE_REMOTE_RE.match(text)
        if scp:
            text = f"{scp.group(1)}/{scp.group(2)}"
    text = text.rstrip("/")
    if text.lower().endswith(GIT_REMOTE_SUFFIX):
        text = text[:-len(GIT_REMOTE_SUFFIX)]
    return text.lower()


def claim_key(repo, slug):
    """The `(repo, slug)` pair two claims are compared by, the repo half normalised —
    every "is this the same feature" question about the ledger goes through here, so two
    spellings of one origin never count as two claimants."""
    return normalize_repo_identity(repo), slug


def mark_seen(seen, repo, repo_name, slugs, registered=False):
    """Record in `seen` that this ledger now holds what `repo`'s features `slugs` claim —
    each one's claims were just written by a capture, or its frozen record just registered.
    `registered` also stamps the corpus's `registered_at`: `register_frozen_claims` walked
    the whole corpus. Returns True when anything changed, so an unchanged run writes
    nothing. The instants are when this machine first saw it, not when the feature ran."""
    now = datetime.now(timezone.utc).isoformat(timespec="seconds")
    key = normalize_repo_identity(repo)
    entry = seen.get(key)
    changed = False
    if not isinstance(entry, dict):
        entry = {SEEN_REPO_KEY: repo, SEEN_REPO_NAME_KEY: repo_name,
                 SEEN_REGISTERED_AT_KEY: None, SEEN_FEATURES_KEY: {}}
        seen[key] = entry
        changed = True
    features = entry.setdefault(SEEN_FEATURES_KEY, {})
    for slug in slugs:
        if slug not in features:
            features[slug] = now
            changed = True
    if registered and entry.get(SEEN_REGISTERED_AT_KEY) is None:
        entry[SEEN_REGISTERED_AT_KEY] = now
        changed = True
    return changed


def claimant_seen(seen, mention):
    """Whether the ledger has seen the claimant an `also_claimed_by` mention names. A mention
    is a display name, `<repo_name>/<slug>` — the record never stored the identity — so the
    repo half is matched against each seen repo's display name, case-insensitively, and the
    slug against that repo's seen features. Two repos sharing a display name would both
    match; the cost of that is a stale mention removed, never a figure moved."""
    repo_name, _, slug = mention.rpartition("/")
    if not repo_name or not slug:
        return False
    for key, entry in seen.items():
        if not isinstance(entry, dict):
            continue
        names = {
            str(entry.get(SEEN_REPO_NAME_KEY) or "").lower(),
            repo_display_name(entry.get(SEEN_REPO_KEY) or key).lower(),
        }
        if repo_name.lower() in names and slug in (entry.get(SEEN_FEATURES_KEY) or {}):
            return True
    return False


def repo_identity(checkout_dir):
    """What makes two captures 'the same repo' in the ledger: the origin URL, which
    survives worktrees and scratch clones; the directory name when there is none.

    Asked of a *checkout* — "which repo is this directory in" — which is why the
    parameter is named for one. A corpus's identity goes through `corpus_identity`
    instead, which declares the self corpus's rather than deriving it; a vendored
    `agentTooling/` has no `.git` and this would walk up out of it and answer with the
    consumer's origin. `corpus_identity` is this function's only caller."""
    try:
        url = subprocess.run(
            ["git", "-C", str(checkout_dir), "remote", "get-url", "origin"],
            capture_output=True, text=True, timeout=10,
        )
        if url.returncode == 0 and url.stdout.strip():
            return url.stdout.strip()
    except (OSError, subprocess.SubprocessError):
        pass
    return Path(checkout_dir).name


def repo_display_name(identity):
    """The name a brief's `feature: <repo>/<slug>` line uses — the last path segment of
    the origin URL without `.git`, so a scratch worktree named `wt-musicMap` is still
    `musicMap`; the identity itself when it is already a bare directory name. The rule is
    `shared_rules.repo_display_name`, the one the record classifier normalizes
    `features[].repo` by (self/features/orchestration-classifier-gaps/)."""
    return shared_rules.repo_display_name(identity)


def corpus_identity(features_dir):
    """Which repo the corpus under `features_dir` belongs to — the `repo` half of the
    `(repo, slug)` key the claims ledger records and the session share split dedupes on.
    ONE rule, so that a feature cannot enter the ledger under one identity and be looked
    for under another.

    Declared for agentTooling's own corpus (`roots.SELF_CORPUS_IDENTITY`), derived from
    the enclosing checkout's origin for every other. The self corpus cannot be derived:
    `<consumer>/agentTooling/self/features` has `<consumer>/agentTooling` two levels up
    and that directory has no `.git`, so `repo_identity` walks out of the vendored copy
    and answers with the CONSUMER's origin. Every self-corpus manifest then entered the
    consumer's claim set as `(<consumer origin>, <slug>)` while the ledger — written by
    the standalone checkout's own `--self` runs — held the same feature as
    `(https://github.com/ssdesai/agentTooling.git, <slug>)`. Two keys for one feature,
    both surviving the dedupe: the feature counted twice and `share_basis` naming a
    `<consumer>/<slug>` that exists nowhere. Measured on session `ed088063`, 13 intervals
    for 11 real claimants.

    Compared against `features_root(True)` rather than tested for a `self/features` tail,
    because that is the same object every caller here is handed — `main` passes
    `features_root(args.self_mode)` and the claimant index walks `all_features_roots()`,
    both from `roots`, both already resolved.

    Two questions, and only one of them is this: which corpus a FEATURE belongs to.
    Which repo a *checkout* is — the origin of a directory on disk — is the other, and
    it is `repo_identity`, called from here and nowhere else, on `features_dir.parents[1]`.
    They are not interchangeable and cannot be collapsed into one answer: transcripts are
    filed under the enclosing repo's project directory, so a `--self` session in a
    vendored checkout really did run in the consumer's repo while the feature it was
    building belongs to agentTooling.
    """
    features_dir = Path(features_dir)
    if features_dir == features_root(True):
        return SELF_CORPUS_IDENTITY
    return repo_identity(features_dir.parents[1])


def brief_header_of(lines):
    """The header on the first non-empty line of a delegate's brief —
    `("feature", repo, slug)`, `("none", reason)` or None (`brief_header.parse`)."""
    return brief_header.parse(first_user_text(lines, limit=None))


def brief_feature_of(lines):
    """`(repo, slug)` from the `feature: <repo>/<slug>` header on the FIRST non-empty line
    of a delegate's brief, or None when that line is no such header (`brief_header`): a
    header further down, or one with a remark after the slug, names nothing."""
    return brief_header.feature_of(first_user_text(lines, limit=None))


def brief_is_ambiguous(lines):
    """Whether a delegate's brief carries header lines naming more than one feature — the
    opening one and another further down, compared by `feature_mention_key` (the repo half
    case-insensitively). Such a brief is no claim on any of them."""
    named = brief_header.feature_lines(first_user_text(lines, limit=None))
    return len({feature_mention_key(f"{repo}/{slug}") for repo, slug in named}) > 1


def parse_feature_ref(text):
    """`(repo, slug)` from a `<repo>/<slug>` argument — the inverse of the header
    `brief_feature_of` reads, so `--for` can compare the two as the same structured
    pair. None when the argument is not that shape."""
    match = FEATURE_REF_RE.match(text.strip())
    return (match.group(1), match.group(2)) if match else None


def same_feature_ref(left, right):
    """Whether two `(repo, slug)` pairs — a brief header's, a `--for` argument's, a
    manifest's — name the same feature: the repo half compared case-insensitively, the
    slug exactly (`roots.feature_mention_key`). A lowercase cloud clone briefs
    `musicmap/<slug>` for the feature a laptop calls `musicMap/<slug>`, and an agentTooling
    container `agenttooling/<slug>` for the self corpus's `agentTooling/<slug>`; neither is a
    different feature. None never matches."""
    if not left or not right:
        return False
    return (
        feature_mention_key(f"{left[0]}/{left[1]}")
        == feature_mention_key(f"{right[0]}/{right[1]}")
    )


def check_brief_headers(agent_briefs, repo_name, slug):
    """Warn for each pinned subagent whose brief names a different feature than the
    manifest pinning it — the pin is the human's word, the brief is the coordinator's,
    and when they disagree one of them is wrong. Compared by `same_feature_ref`, so a
    brief whose repo half differs only in case is not a disagreement."""
    warnings = []
    for agent_id in sorted(agent_briefs):
        named = agent_briefs[agent_id]
        if named and not same_feature_ref(named, (repo_name, slug)):
            warnings.append(
                f"pinned subagent {agent_id!r} was briefed for feature "
                f"'{named[0]}/{named[1]}', not '{repo_name}/{slug}' — one of the pin "
                "and the brief is wrong"
            )
    return warnings


def check_claims(agent_ids, repo, slug, claims):
    """Every priced subagent already claimed by a *different* (repo, slug). A capture
    that would double-count is refused outright: two features cannot both own one
    transcript's cost, and neither manifest can see the other repo to warn.

    Returns `(agent_id, other_repo_name, other_slug, other_repo, other_selected_by)` per
    conflict — the last two so the refusal can tell the pin-over-parent case apart
    (`pin_over_parent_advice`)."""
    conflicts = []
    for agent_id in sorted(agent_ids):
        claim = claims.get(agent_id)
        if claim and claim_key(claim.get("repo"), claim.get("slug")) != claim_key(repo, slug):
            conflicts.append((
                agent_id, claim.get("repo_name", claim.get("repo")), claim.get("slug"),
                claim.get("repo"), claim.get("selected_by"),
            ))
    return conflicts


def pin_over_parent_advice(other_repo, other_repo_name, other_slug, repo):
    """The extra line a `check_claims` refusal prints when THIS capture pins a delegate the
    ledger holds as `"parent"` for another feature — the ordering hole the yield rule
    leaves: that feature captured before this pin existed. The refusal stands (its record
    is not rewritten behind its owner's back), but the remedy is now mechanical: a pin
    outranks a parent selection, so the other feature's recapture yields the delegate, and
    then this capture goes through. `--self` is named when the other feature is in the
    self corpus. Across repos the other capture sees this pin only through a `"pinned"`
    ledger claim, which this refused capture has not written — said, not hidden
    (self/BACKLOG.md)."""
    self_flag = (
        " --self"
        if normalize_repo_identity(other_repo) == normalize_repo_identity(SELF_CORPUS_IDENTITY)
        else ""
    )
    command = f"{FEATURE_CAPTURE_SCRIPT}{self_flag} {other_slug}"
    advice = (
        f"      this feature pins it, and a pin outranks a parent selection: "
        f"{other_repo_name}/{other_slug}'s recapture will now yield the delegate — "
        f"`{command} --recapture` from its primary checkout if it has merged, `{command}` "
        "in its worktree if not — then run this capture again"
    )
    if normalize_repo_identity(other_repo) != normalize_repo_identity(repo):
        advice += (
            f" (from another repo it sees this pin only through the claims ledger, which "
            f"this refused capture has not written: see self/BACKLOG.md, "
            f"\"cross-repo pin over a parent claim\")"
        )
    return advice


def record_claims(claims, agent_ids, agent_costs, agent_selected_by, repo, repo_name, slug):
    """Replace this (repo, slug)'s ledger entries with the subagents CAPTURED now — an
    id no longer pinned or selected drops out and shows up as unclaimed again.

    **The ledger records claims, not prices** (design §3). `agent_ids` is every entry in
    the capture's `subagents[]`, and its `cost_usd` is `agent_costs.get(id, 0.0)` — 0
    when nothing in that transcript was billable. Written from the priced rows alone, a
    pinned delegate whose transcript holds no `assistant` line reached no `priced[]` row,
    so it never entered the ledger and `--list-subagents --unclaimed` listed it forever,
    telling the human to write a pin that was already written. A pin is a claim whether or
    not it cost anything, and the claim is what the ledger is for: the double-claim
    refusal (`check_claims`) has always read the whole selected set for the same reason."""
    for agent_id in [
        aid for aid, claim in claims.items()
        if claim_key(claim.get("repo"), claim.get("slug")) == claim_key(repo, slug)
    ]:
        del claims[agent_id]
    now = datetime.now(timezone.utc).isoformat(timespec="seconds")
    for agent_id in agent_ids:
        cost = agent_costs.get(agent_id, 0.0)
        claims[agent_id] = {
            "repo": repo,
            "repo_name": repo_name,
            "slug": slug,
            "selected_by": agent_selected_by[agent_id],
            "cost_usd": cost,
            "claimed_at": now,
        }


def other_session_claimants(session_claims, session_id, repo, slug):
    """`["<repo_name>/<slug>", …]` for every OTHER feature the ledger records as counting
    this session, or `[]`. Not a refusal, unlike `check_claims`: a coordinator session
    that ran seven features is claimed by all seven and priced in full by each, because
    the transcript cannot say which feature a message served and a split by count would
    be a number nobody measured. What it can say is that the figure is not this feature's
    alone, which is what this annotation is for.

    Collapsed by `roots.collapse_feature_mentions`: two claims of one feature whose
    `repo_name`s differ only in case (a cloud capture's `musicmap`, a laptop's `musicMap`)
    are one mention, never two."""
    others = []
    for claim in session_claims.get(session_id) or []:
        if claim_key(claim.get("repo"), claim.get("slug")) == claim_key(repo, slug):
            continue
        name = claim.get("repo_name") or claim.get("repo")
        others.append(f"{name}/{claim.get('slug')}")
    return collapse_feature_mentions(set(others))


def _iso_or_none(moment):
    """An aware UTC datetime as an ISO 8601 string with a `Z` suffix rather than the
    `+00:00` `datetime.isoformat()` writes for it, or None. Every instant here already
    went through `to_utc`, so this is always a lossless round trip of it — and it is
    what lets a bound serialized this way (a ledger claim's `window`, a `share_basis`
    entry's `from`/`to`) compare equal to the `Z`-suffixed string a manifest wrote it
    with, when the two name the same instant."""
    return moment.isoformat().replace("+00:00", "Z") if moment is not None else None


def _window_iso(window):
    """A normalized `{"from", "to"}` window as ISO strings (or None) — the shape a
    ledger claim's `window` key carries, so another repo's capture reads the instant
    this claim was made with rather than re-parsing whatever zone format the pinning
    manifest happened to use."""
    return {"from": _iso_or_none(window["from"]), "to": _iso_or_none(window["to"])}


def record_session_claims(session_claims, session_costs, session_selected_by, repo, repo_name, slug, window):
    """Replace this (repo, slug)'s session claims with the sessions priced now, keeping
    every other feature's. A session id maps to a LIST of claims — the difference from
    `record_claims`, and the whole of item 3: two features may both legitimately count one
    coordinator, so the ledger records both and neither is refused.

    `window` is this feature's own normalized `session_window`, written into every claim
    under `LEDGER_CLAIM_WINDOW_KEY` as ISO strings — the normalized instants, not the
    manifest's raw ones, so a bound written in local time reaches another repo's capture
    as the instant it is."""
    for session_id in list(session_claims):
        remaining = [
            claim for claim in session_claims[session_id]
            if claim_key(claim.get("repo"), claim.get("slug")) != claim_key(repo, slug)
        ]
        if remaining:
            session_claims[session_id] = remaining
        else:
            del session_claims[session_id]
    now = datetime.now(timezone.utc).isoformat(timespec="seconds")
    window_iso = _window_iso(window)
    for session_id, cost in session_costs.items():
        session_claims.setdefault(session_id, []).append({
            "repo": repo,
            "repo_name": repo_name,
            "slug": slug,
            "selected_by": session_selected_by.get(session_id, "branch"),
            "cost_usd": cost,
            "claimed_at": now,
            LEDGER_CLAIM_WINDOW_KEY: window_iso,
        })


def add_session_claims(session_claims, session_costs, session_selected_by, repo, repo_name, slug, window):
    """Add this (repo, slug)'s session claims where the ledger does not already hold them,
    and change nothing it does. Returns True when it added any.

    The difference from `record_session_claims`, which REPLACES this feature's claims
    wholesale: that one is written by a capture that has just re-derived every figure
    from transcripts, this one by the annotate-only path over a record it must not touch.
    So an existing claim keeps its own `claimed_at` and its own dollars, and a second run
    over an unchanged corpus writes nothing at all — the ledger file included.

    `window` is this feature's own normalized `session_window`, read from its manifest
    since this path runs no transcript scan of its own; see `record_session_claims` for
    why it is written normalized rather than raw."""
    now = datetime.now(timezone.utc).isoformat(timespec="seconds")
    window_iso = _window_iso(window)
    added = False
    for session_id, cost in session_costs.items():
        claims = session_claims.get(session_id) or []
        if any(claim_key(claim.get("repo"), claim.get("slug")) == claim_key(repo, slug) for claim in claims):
            continue
        claims.append({
            "repo": repo,
            "repo_name": repo_name,
            "slug": slug,
            "selected_by": session_selected_by.get(session_id, "branch"),
            "cost_usd": cost,
            "claimed_at": now,
            LEDGER_CLAIM_WINDOW_KEY: window_iso,
        })
        session_claims[session_id] = claims
        added = True
    return added


def load_frozen_record(output_path):
    """A frozen `planning.json` as a dict, or None when there is nothing to annotate — no
    file, unreadable, not an object, or no `captured_at`. The same bar `prior_capture`
    applies to the same file, for the same reason: a record that cannot be read holds
    nothing worth keeping and nothing worth annotating."""
    try:
        record = json.loads(output_path.read_text())
    except (OSError, json.JSONDecodeError):
        return None
    if not isinstance(record, dict):
        return None
    captured_at = record.get("captured_at")
    if not isinstance(captured_at, str) or not captured_at.strip():
        return None
    return record


def frozen_session_costs(record):
    """`({session_id: own dollars}, {session_id: selected_by})` read out of a frozen
    record's own `sessions[]` and `priced[]`. No manifest, no transcript — the record
    already says which sessions it counted and what it paid for them, which is the whole
    of what the ledger records.

    A session's OWN priced rows, its delegates' excluded, exactly as the capture computes
    them: a subagent belongs to exactly one feature by the ledger's refusal, so rolling
    its cost in here would report money that is not in fact counted twice."""
    costs = {}
    selected_by = {}
    for entry in record.get("sessions") or []:
        session_id = entry.get("session_id")
        if not session_id:
            continue
        costs[session_id] = 0.0
        selected_by[session_id] = entry.get("selected_by") or "branch"
    for row in record.get("priced") or []:
        session_id = row.get("session_id")
        if row.get("agent_id") or session_id not in costs:
            continue
        costs[session_id] += row.get("cost_usd") or 0.0
    return costs, selected_by


def annotate_frozen_record(output_path, record, session_claims, repo, slug, seen=None, unchecked=None):
    """Refresh a frozen record's `sessions[].also_claimed_by` from the claims ledger,
    writing `planning.json` only when something changed. Returns
    `(annotated_session_ids, changed)`.

    **Two values, never folded into one.** "Which sessions are annotated" and "did this
    run write" are different questions, and returning `annotated or None` answered only
    the second: the caller's `predates the share rule` WARN sat in the `else` of `if
    annotated is None`, so it fired on the first `--all` that converged the annotation and
    never again, while the stale full-count figure was still sitting there — the warning
    was seen once per corpus and then never. The annotation converges
    on the first pass by design (`register_frozen_claims`), which makes "changed" exactly
    the wrong condition to key a standing repair request off — `check_empty_window` states
    the same doctrine a few hundred lines up this file: worth hearing about on every pass,
    not only on the run that would rewrite it.

    **It opens no transcript and changes no figure.** Every dollar, every duration,
    `captured_at`, `rates_source`, `warnings`, every session and subagent entry is left
    byte-identical; only this one key moves. That is the point rather than an
    optimisation: the seven features closed on 2026-09-07 are frozen precisely because
    their transcripts are expiring, and re-deriving their money to add an annotation is
    the risk the freeze exists to prevent (`--recapture` is the path that accepts it).

    `cost.shared_sessions[]` needs no separate write here. It is not a `planning.json`
    field: `report.py`'s `compute_shared_sessions` derives it from exactly these entries,
    so refreshing them is what puts the array and its footnote in the next report.

    A refresh, not an append: a claimant that has left the ledger — its feature
    re-captured without the pin — loses its mention, and an entry whose list would be
    empty loses the key entirely, so an unshared feature's record stays identical to one
    written before this path existed.

    **But only a claimant the ledger has seen** (`seen`, `claimant_seen`; design
    2026-10-05 §6). Absence from a ledger that never held that feature's claims says
    nothing about whether it still claims the session — a fresh container's empty ledger
    read that way deleted 11 sibling mentions at one close. So a mention whose claimant is
    unseen is KEPT, and `(slug, session_id, mention)` is appended to `unchecked` (when a
    list is passed) for the caller to say so on stderr. `seen` of None reads as nothing
    seen, which is the safe default.

    **One mention per feature, whatever the case of its repo half**
    (`roots.collapse_feature_mentions`, self/features/cloud-pull-fixes/). A kept mention is
    compared with the ledger's by `feature_mention_key`, and the union is collapsed, so a
    record already holding `musicMap/x` and `musicmap/x` comes out with one — the
    mixed-case spelling — and the next refresh over it writes nothing."""
    seen = seen or {}
    changed = False
    annotated = []
    for entry in record.get("sessions") or []:
        session_id = entry.get("session_id")
        others = (
            other_session_claimants(session_claims, session_id, repo, slug)
            if session_id else []
        )
        other_keys = {feature_mention_key(mention) for mention in others}
        kept = sorted(
            mention for mention in (entry.get("also_claimed_by") or [])
            if feature_mention_key(mention) not in other_keys and not claimant_seen(seen, mention)
        )
        if unchecked is not None:
            unchecked.extend((slug, session_id, mention) for mention in kept)
        # A spelling the record already holds competes with the ledger's for the same
        # feature, so a mixed-case laptop spelling survives a lowercase cloud claim.
        held = {
            mention for mention in (entry.get("also_claimed_by") or [])
            if feature_mention_key(mention) in other_keys
        }
        others = collapse_feature_mentions(set(others) | set(kept) | held)
        if others:
            annotated.append(session_id)
            if entry.get("also_claimed_by") != others:
                entry["also_claimed_by"] = others
                changed = True
        elif "also_claimed_by" in entry:
            del entry["also_claimed_by"]
            changed = True
    if changed:
        with open(output_path, "w") as f:
            json.dump(record, f, indent=2)
    return annotated, changed


def frozen_provisional_claims(record):
    """`[(session_id, feature, provisional_to)]` for every `share_basis` claim this record
    froze while that claimant was still open — the bounds this capture derived rather
    than read (`build_claimant_index`). Empty for every record written before open
    co-claimants were bounded, and for every record no open claimant touched."""
    out = []
    for entry in record.get("sessions") or []:
        for basis in entry.get("share_basis") or []:
            if basis.get("open") and basis.get("provisional_to"):
                out.append((entry.get("session_id"), basis.get("feature"), basis["provisional_to"]))
    return out


def check_provisional_drift(slug, record, claimant_windows):
    """WARN lines for each claimant this record bounded provisionally whose manifest now
    carries a DIFFERENT `to` — the case where that feature kept working after this
    capture, so the share this record froze is no longer the share the same arithmetic
    would produce.

    Compared as instants, not strings, for the reason `in_window` is: the stamped bound
    and the derived one are written by different hands. A claimant still open has nothing
    stamped to disagree with and is passed over; so is one whose manifest neither corpus
    holds, since a bound that cannot be read cannot be shown to have moved.

    One line per (record, claimant), naming `--recapture` — the only thing that moves a
    frozen figure. A warning, never a refusal: the record is right about what it saw."""
    lines = []
    said = set()
    for session_id, feature, provisional_to in frozen_provisional_claims(record):
        claimant = claimant_windows.get(feature_mention_key(feature))
        if claimant is None or claimant["open"]:
            continue
        stamped = claimant["window"]["to"]
        if stamped is None or stamped == to_utc(provisional_to):
            continue
        if (feature, provisional_to) in said:
            continue
        said.add((feature, provisional_to))
        lines.append(
            f"WARN: {slug}: planning.json bounded {feature} at {provisional_to} while it "
            f"was still open, and its manifest now stamps {_iso_or_none(stamped)} — the "
            f"share frozen for session {session_id} was computed against the older bound; "
            "--recapture rebuilds it while the transcripts still exist"
        )
    return lines


def annotate_corpus(features_dir, except_slug=None):
    """Refresh `sessions[].also_claimed_by` on every already-captured record in this
    corpus from the claims ledger, and return the slugs whose record changed.

    **What `feature-capture.sh` runs at the end of a capture** (`--annotate-frozen`), in
    place of the weekly `--all` sweep that used to be the only path to it
    (`../self/DESIGN-2026-09-16-lifecycle-restructure.md` §3.5). A capture has just
    recorded this feature's claims in the ledger, and the features that froze their
    records *before* it cannot say so about themselves — `killed-attempt-cost-recovery`
    and its six siblings, closed on one day, each frozen before any of the others had
    claimed the coordinator they shared.

    **It reads the ledger and the manifests, and nothing else.** No transcript is opened,
    no dollar, duration, `captured_at` or `share_basis` moves; only this one key on one
    record, and only where the ledger disagrees with it (`annotate_frozen_record`). That
    is what makes it safe to run on every capture over a corpus whose transcripts are
    expiring, and why the caller's cost commit can carry another feature's
    `planning.json` without the record being re-derived.

    The manifests are read for the other half of the pass, which writes nothing at all:
    a record that bounded an open co-claimant provisionally is compared against the bound
    that claimant's own close has since stamped, and a disagreement is one WARN on stderr
    naming the record and `--recapture` (`check_provisional_drift`). It belongs here
    because this is what every capture already runs over the corpus, and the drift only
    becomes visible once the other feature closes.

    Scoped to the corpus this checkout can see — on a feature branch, the records merged
    into it. Convergence is unchanged and is stated where the cadence is
    (`../analysis/README.md`): a record names the claimants already in the ledger, so a
    feature captured later is named on the next capture that looks, and cross-repo it
    takes the other repo's next capture.

    `except_slug` is the feature whose capture is running: its own record was written by
    that capture moments ago, already carrying the same annotation from the same ledger,
    and re-opening it here would say a record changed that this run itself had just
    written.

    **It registers this corpus first** (`register_frozen_claims`, design 2026-10-05 §6):
    every frozen record here enters the ledger, and is marked seen, before any is
    annotated — so a ledger that has never held this corpus (a fresh container) reads its
    siblings' claims from their own records rather than reading their absence as "no
    longer a claimant". A mention of a claimant the ledger has still never seen — another
    repo this machine never captured — is kept, and named on stderr as not re-checked."""
    features_dir = Path(features_dir)
    repo = corpus_identity(features_dir)
    register_frozen_claims(
        feature_slugs(features_dir), features_dir, skip_in_flight=True, whole_corpus=True
    )
    ledger = load_ledger()
    session_claims = ledger[LEDGER_SESSIONS_KEY]
    seen = ledger[LEDGER_SEEN_KEY]
    unchecked = []
    # The windows as the manifests stand NOW, across both corpora — no `sessions_dir`, so
    # nothing is bounded and no transcript is opened: this is the "what has been stamped
    # since" half of the drift check, and the frozen record is the other.
    # Keyed by `feature_mention_key`, so a `share_basis` frozen on a laptop as `musicMap/x`
    # finds the claimant this checkout names `musicmap/x`.
    claimant_windows = {
        feature_mention_key(f"{entry['repo_name']}/{entry['slug']}"): entry
        for entry in build_claimant_index(all_features_roots())
    }
    changed_slugs = []
    for slug in feature_slugs(features_dir):
        if slug == except_slug:
            continue
        output_path = Path(features_dir, slug, "planning.json")
        record = load_frozen_record(output_path)
        if record is None:
            continue
        # stderr, not stdout: `feature-capture.sh` reads this function's stdout as a list
        # of slugs, one per line, and a WARN among them would be read as a feature.
        for line in check_provisional_drift(slug, record, claimant_windows):
            print(line, file=sys.stderr)
        _, changed = annotate_frozen_record(
            output_path, record, session_claims, repo, slug, seen, unchecked
        )
        if changed:
            changed_slugs.append(slug)
    for line in unchecked_mention_lines(unchecked):
        print(line, file=sys.stderr)
    return changed_slugs


def unchecked_mention_lines(unchecked):
    """One stderr line per mention `annotate_frozen_record` kept because its claimant was
    never seen by this ledger — `(slug, session_id, mention)` triples, deduplicated. Never
    stdout: `feature-capture.sh` reads `--annotate-frozen`'s stdout as slugs."""
    lines = []
    for slug, session_id, mention in sorted(set(unchecked)):
        lines.append(
            f"note: {slug}: also_claimed_by {mention} on session {session_id} not re-checked "
            "— this machine's claims ledger has never seen that feature's claims, so its "
            "absence there is not evidence it no longer claims the session; kept as written"
        )
    return lines


def register_frozen_claims(slugs, features_dir, skip_in_flight, whole_corpus=False):
    """Phase one of the annotate-only path: every frozen record this run will annotate
    registers its own session claims in the ledger BEFORE any of them is annotated.

    The two phases are the whole of the convergence rule, and the reason this is not
    folded into `capture_feature`. The ledger is the only seam between features and
    `capture_feature` annotates one at a time, so registering and annotating in the same
    step would leave the first of N frozen features sharing one coordinator naming none
    of the others and the last naming all of them — an artefact of the order the corpus
    happened to be walked in rather than a fact about it. Registering all N first makes a
    single `--all` converge, which is what item 3's motivating case needs: seven features
    closed on the same day, each frozen before any of the others had claimed the session.

    Convergence ACROSS repos still takes two corpus-wide runs and cannot take fewer: each
    repo walks its own corpus and writes the one shared ledger, so a record can only name
    the claimants whose repos have already registered. Run it once in every repo and the
    ledger is complete; the second run over each is the one whose annotations are final.
    This is stated in `analysis/README.md` under the repair tools.

    Reads `planning.json`, and the manifest only for the in-flight test `--all` applies
    below — never a transcript. `skip_in_flight` mirrors that loop exactly: a feature
    whose window is still open is not annotated there, so its claims are not registered
    here either, and a premature record does not put a premature claim in the ledger."""
    repo = corpus_identity(features_dir)
    repo_name = repo_display_name(repo)
    ledger = load_ledger()
    session_claims = ledger[LEDGER_SESSIONS_KEY]
    seen = ledger[LEDGER_SEEN_KEY]
    added = False
    registered = []
    for slug in slugs:
        record = load_frozen_record(Path(features_dir, slug, "planning.json"))
        if record is None:
            continue
        if skip_in_flight:
            try:
                if window_is_open(features_dir, slug):
                    continue
            except (ValueError, OSError, json.JSONDecodeError):
                # An unreadable manifest is counted and reported by the capture loop;
                # here it only means this record is not registered, and one bad manifest
                # must not end a corpus-wide run before it starts.
                continue
        try:
            window = normalize_window(parse_manifest(Path(features_dir, slug, "README.md")))
        except (ValueError, OSError, json.JSONDecodeError):
            # Same reasoning as the skip_in_flight guard above: this path has no
            # transcript scan to fall back on, so an unreadable manifest here just
            # means this record is not registered on this run.
            continue
        costs, selected_by = frozen_session_costs(record)
        added |= add_session_claims(
            session_claims, costs, selected_by, repo, repo_name, slug, window
        )
        registered.append(slug)
    # Provenance (design 2026-10-05 §6): every record registered here is now SEEN, whether
    # or not it added a claim — a frozen record that lists no session is as much a statement
    # of what that feature claims as one that lists five.
    # `registered_at` only when the whole corpus was walked: a single-slug run registered
    # one record, which says nothing about the rest of the corpus.
    if registered or whole_corpus:
        added |= mark_seen(seen, repo, repo_name, registered, registered=whole_corpus)
    if added:
        save_ledger(ledger[LEDGER_SUBAGENTS_KEY], session_claims, seen)


def manifest_pinned_subagents(features_dirs, slug, preferred_dir=None):
    """The agent ids `<slug>`'s own manifest already pins. A delegate a feature pins is
    claimed by that feature — the pin is what claims it — so `--unclaimed --for` must not
    list it as unclaimed and tell the human to write the pin that is already there. The
    ledger cannot answer this on its own: it is written by the capture, and the close
    that asks the question runs BEFORE the capture, which is exactly when every one of
    2026-09-07's seven closes printed the advice.

    Looked up by slug rather than by the `<repo>/<slug>` pair. Not for want of an
    identity to compare against — `corpus_identity` now declares the self corpus's, so a
    `--self` feature's `repo` is `agentTooling` on both sides of the comparison wherever
    this runs. It is the OTHER half that cannot be trusted: `only_feature` is the pair a
    human typed after `--for`, matched against the one a coordinator wrote into a brief's
    `feature:` line, and both are free text. A brief that names the slug and gets the repo
    half wrong — a consuming repo's name in front of a `--self` slug, the shape every
    vendored coordinator wrote before the identity was declared — would drop the pin in
    precisely the case that matters, and the pin is the claim. The pair is never compared
    here, and this does not change that.

    What it does do is try the corpus the query is FOR first. `preferred_dir` is
    `self/features` under `--self` and `plans/features` otherwise; when that tree holds a
    manifest for the slug it is the only one read. Two features may share a slug across
    the two corpora, and reading both would let the OTHER corpus's pin suppress a
    genuinely unpinned delegate from `--unclaimed --for` — which silences
    `feature-capture.sh`'s unclaimed-delegate warning, whose entire job is to name exactly
    that delegate, and loses its cost with nothing said. Low likelihood, and the failure
    is silent.

    When the preferred corpus holds no manifest for the slug the lookup falls back to
    the slug alone across both corpora, which is the vendored-subtree case above and the
    reason the fallback exists rather than a refusal. A slug that names no manifest in
    either corpus yields no pins, which is the pre-existing behaviour."""
    if preferred_dir is not None and Path(preferred_dir, slug, "README.md").is_file():
        features_dirs = [preferred_dir]
    pinned = set()
    for features_dir in features_dirs:
        readme_path = Path(features_dir) / slug / "README.md"
        if not readme_path.is_file():
            continue
        try:
            manifest = parse_manifest(readme_path)
        except (OSError, ValueError):
            continue
        pinned.update(manifest.get("subagents") or [])
    return pinned


def unclaimed_under(transcript_dirs, claims):
    """Agent ids of every subagent transcript under `transcript_dirs` with no ledger
    entry — delegates whose cost no feature has claimed."""
    unclaimed = []
    for transcript_dir in transcript_dirs:
        for session_dir in sorted(p for p in transcript_dir.iterdir() if p.is_dir()):
            for agent_path in subagent_transcript_paths(transcript_dir, session_dir.name):
                agent_id = agent_path.name[len("agent-"):-len(".jsonl")]
                if agent_id not in claims:
                    unclaimed.append(agent_id)
    return unclaimed


def first_user_text(lines, limit=80):
    """The opening prompt of a transcript, truncated — what `--list-subagents` shows so
    a human can tell a plan author from a reviewer from a reconnaissance one-shot.
    `limit=None` returns it whole."""
    for line in lines:
        if line.get("type") != "user":
            continue
        content = (line.get("message") or {}).get("content")
        if isinstance(content, list):
            content = " ".join(
                block.get("text", "") for block in content if isinstance(block, dict)
            )
        if isinstance(content, str) and content.strip():
            if limit is None:
                return content
            return " ".join(content.split())[:limit]
    return ""


def check_unmatched_subagents(pinned, reachable_agent_ids):
    """Warn for each pinned subagent id no reachable transcript carries. Same shape as
    `check_unmatched_branches`, same two indistinguishable causes: a mistyped id, or a
    transcript that has aged out — and the same consequence, a feature quietly short by
    exactly the cost it meant to claim."""
    warnings = []
    for agent_id in sorted(pinned):
        if agent_id not in reachable_agent_ids:
            warnings.append(
                f"pinned subagent {agent_id!r} matches no transcript under any project "
                "directory — a mistyped id, or its parent session has aged out (run "
                "--list-subagents --everywhere to see what is still on disk)"
            )
    return warnings


def check_subagent_overlap(features_dirs, slug, manifest):
    """Warn when another manifest in either corpus pins one of this feature's subagent
    ids. A pin bypasses the window filter, so nothing else keeps two features from
    both claiming the same architect — this is the whole overlap check for pins."""
    pinned = set(manifest.get("subagents", []) or [])
    if not pinned:
        return []
    warnings = []
    readmes = sorted(
        path for features_dir in features_dirs for path in features_dir.glob("*/README.md")
    )
    for readme in readmes:
        other_slug = readme.parent.name
        if other_slug == slug:
            continue
        try:
            other = parse_manifest(readme)
        except ValueError:
            continue
        shared = pinned & set(other.get("subagents", []) or [])
        for agent_id in sorted(shared):
            warnings.append(
                f"subagent {agent_id!r} is also pinned by feature {other_slug!r} — "
                "its cost is being counted twice"
            )
    return warnings


def corpus_copies(features_dir):
    """Every copy of THIS corpus reachable from this repo: the one at `features_dir`, the
    primary checkout's, and each feature worktree's under `<primary>/.worktrees/*/` — the
    same corpus-relative path in each (`self/features` under `--self`, `plans/features`
    otherwise, `agentTooling/self/features` when vendored), so the other corpus is never
    read. A wave's pins sit on unmerged branches in sibling worktrees, which the primary's
    copy alone would miss.

    The primary is `roots`' own resolution — `checkout_of` the corpus, then
    `worktree_primary` when that checkout is a linked worktree — so a worktree's copy of
    this script scans what the primary's copy would. A corpus in no checkout is its own
    and only copy. Ordered primary first, then the worktrees by name, then `features_dir`
    if it is none of those (a legacy sibling `<primary>-<slug>`); duplicates dropped."""
    features_dir = Path(features_dir)
    checkout = checkout_of(features_dir)
    if checkout is None:
        return [features_dir]
    primary = worktree_primary(checkout) or checkout
    rel = features_dir.relative_to(checkout)
    candidates = [primary / rel]
    worktrees_dir = primary / WORKTREES_DIR_NAME
    if worktrees_dir.is_dir():
        candidates += [wt / rel for wt in sorted(worktrees_dir.iterdir()) if wt.is_dir()]
    candidates.append(features_dir)
    copies, seen = [], set()
    for candidate in candidates:
        key = candidate.resolve()
        if key in seen or not candidate.is_dir():
            continue
        seen.add(key)
        copies.append(candidate)
    return copies


def other_feature_pins(features_dir, slug, repo, repo_name, claims):
    """`{agent_id: "<repo_name>/<slug>"}` for every delegate ANOTHER feature pins — what a
    parent-selected delegate yields to (spec: self/features/unpin-and-yield §2). The union
    of two sources, so the rule does not depend on which feature captures first:

      1. the `subagents` pins of every manifest in this corpus's copies (`corpus_copies`)
         but this slug's own — a manifest that does not parse is skipped, as
         `check_subagent_overlap` skips one;
      2. the claims ledger: a claim by a different (repo, slug) whose `selected_by` is
         `"pinned"` — the cross-repo case, where no manifest is reachable. A `"parent"`
         claim is NOT a pin and yields nothing (two parent selections are refused by
         `check_claims` instead).

    The first source found names the feature — manifests before the ledger, copies in
    `corpus_copies`' order. Read once per capture, before the walk."""
    pins = {}
    for copy in corpus_copies(features_dir):
        for readme in sorted(copy.glob(f"*/{MANIFEST_NAME}")):
            other_slug = readme.parent.name
            if other_slug == slug:
                continue
            try:
                other = parse_manifest(readme)
            except (OSError, ValueError):
                continue
            for agent_id in other.get("subagents") or []:
                pins.setdefault(agent_id, f"{repo_name}/{other_slug}")
    for agent_id, claim in sorted(claims.items()):
        if not isinstance(claim, dict) or claim.get("selected_by") != SELECTED_BY_PINNED:
            continue
        if claim_key(claim.get("repo"), claim.get("slug")) == claim_key(repo, slug):
            continue
        pins.setdefault(
            agent_id, f"{claim.get('repo_name', claim.get('repo'))}/{claim.get('slug')}"
        )
    return pins


def claimed_session_ids(features_dirs):
    """Every top-level session some feature in either corpus already accounts for: the
    ones a planning.json lists as selected or excluded, the ones a manifest pins, and
    the runner sessions a usage.json holds. What `--list-sessions --unclaimed` subtracts."""
    claimed = collect_excluded_session_ids(features_dirs, {})
    for features_dir in features_dirs:
        for planning_path in features_dir.glob("*/planning.json"):
            try:
                data = json.loads(planning_path.read_text())
            except (OSError, json.JSONDecodeError):
                continue
            claimed.update(s.get("session_id") for s in data.get("sessions", []) if s.get("session_id"))
            claimed.update(data.get("excluded_session_ids", []) or [])
        for readme_path in features_dir.glob("*/README.md"):
            try:
                manifest = parse_manifest(readme_path)
            except (ValueError, OSError, json.JSONDecodeError):
                continue
            claimed.update(manifest.get("sessions", []) or [])
    return claimed


def session_rows(sessions_dir, since, unclaimed, features_dirs, warnings=None):
    """The rows `--list-sessions` prints, as dicts sorted by start date then id: `start`
    (UTC date), `started_at` (the first instant), `session_id`, `branch`, `cwd`, `model`,
    `cost`, `minutes`, `prompt`. Every top-level session launched in this repo's primary
    checkout or a legacy sibling; `unclaimed` keeps the ones nothing accounts for, routers
    excluded. What `list_sessions` prints and `claim_check` filters to a window.

    A transcript that cannot be read is skipped with a warning naming it
    (`read_transcript_copy`: to `warnings` when given, else to stderr), never a crash: the
    readable sessions are listed as before (self/features/capture-unreadable-transcripts)."""
    session_dir_str = str(sessions_dir)
    claimed = claimed_session_ids(features_dirs) if unclaimed else set()
    rows = []
    seen = set()
    for transcript_dir in find_transcript_dirs(sessions_dir):
        for jsonl_path in sorted(transcript_dir.glob("*.jsonl")):
            lines = read_transcript_copy(jsonl_path, warnings)
            if not lines:
                continue
            session_id = next((line.get("sessionId") for line in lines if line.get("sessionId")), None)
            if session_id is None or session_id in seen or session_id in claimed:
                continue
            cwd = next((line.get("cwd") for line in lines if isinstance(line.get("cwd"), str)), "")
            if not (
                cwd == session_dir_str
                or cwd.startswith(session_dir_str + "/")
                or cwd.startswith(session_dir_str + "-")
            ):
                continue
            # A ROUTER is not unclaimed, it is a category of its own: its spend is
            # routing overhead, reported per repo by `report.py --all` from the routing
            # records `feature-start.sh` commits, and no manifest will ever pin it
            # (`routing.py`; design 2026-09-16 §3.4). Listing it under "cost that belongs
            # to somebody and is counted by nobody" would ask for a pin the rule forbids.
            # Only under `--unclaimed`: a plain listing is discovery and hides nothing.
            if unclaimed and is_router_lines(lines, sessions_dir):
                continue
            timestamps = [
                moment for moment in (to_utc(line.get("timestamp")) for line in lines)
                if moment is not None
            ]
            if not timestamps:
                continue
            start = min(timestamps).date().isoformat()
            if since and start < since:
                continue
            seen.add(session_id)
            minutes = (max(timestamps) - min(timestamps)).total_seconds() / 60
            branch = next((line.get("gitBranch") for line in lines if line.get("gitBranch")), "")
            totals = {}
            for model, usage, _ in iter_billable_messages(lines):
                add_usage(totals, model, usage)
            cost = 0.0
            models = []
            for model in sorted(totals):
                priced, _ = compute_cost(model, totals[model], as_of=start)
                cost += priced or 0.0
                models.append(model)
            rows.append({
                "start": start, "started_at": min(timestamps), "session_id": session_id,
                "branch": branch, "cwd": cwd, "model": "/".join(models), "cost": cost,
                "minutes": minutes, "prompt": first_user_text(lines),
            })
    rows.sort(key=lambda row: (row["start"], row["session_id"]))
    return rows


def list_sessions(sessions_dir, since, unclaimed, features_dirs):
    """Print every top-level session launched in this repo's primary checkout — which
    holds every feature worktree, under `<primary>/.worktrees/` — or in a legacy sibling
    worktree (`<primary>-*`): date, id, branch, cwd, model, cost, minutes and opening
    prompt. Every feature's, not one feature's: this is discovery, so no fence applies. The twin of `--list-subagents`, and the close step's question:
    `unclaimed` keeps only the sessions no planning.json lists, no manifest pins and no
    usage.json holds — cost that belongs to somebody and is counted by nobody."""
    rows = [
        (r["start"], r["session_id"], r["branch"], r["cwd"], r["model"], r["cost"],
         r["minutes"], r["prompt"])
        for r in session_rows(sessions_dir, since, unclaimed, features_dirs)
    ]
    if not rows:
        print("no unclaimed sessions" if unclaimed else "no sessions found under this repo's project directories")
        return
    print(
        "date        session-id                            branch            "
        "launched in                  model             cost   mins  opening prompt"
    )
    for start, session_id, branch, cwd, model, cost, minutes, prompt in rows:
        print(
            f"{start}  {session_id:<36}  {branch[:16]:<16}  {cwd[-27:]:<27}  "
            f"{model[:16]:<16} ${cost:8.2f} {minutes:5.0f}  {prompt}"
        )
    if unclaimed:
        print(
            f"{len(rows)} unclaimed session(s), ${sum(r[5] for r in rows):.2f} no feature counts. "
            "Pin one with \"sessions\": [\"<session-id>\"] in the manifest it belongs to."
        )
    else:
        print(f"{len(rows)} session(s).")


def subagent_rows(
    sessions_dir, since, everywhere=False, unclaimed=False, only_feature=None,
    features_dirs=(), preferred_features_dir=None, warnings=None,
):
    """The rows `--list-subagents` prints, as dicts sorted by start date then id — every
    filter `list_subagents` documents applied here, once, so the listing, the capture's
    auto-claim (`briefed_delegates`) and the close's claim check (`claim_check`) select by
    the same code. Keys: `start` (UTC date), `started_at` (first instant), `agent_id`,
    `parent`, `branch`, `model`, `cost`, `minutes`, `cwd_name`, `header` (`brief_header_of`),
    `named` (`brief_feature_of`), `named_text` (`<repo>/<slug>`, `none` or `-`),
    `ambiguous` (`brief_is_ambiguous`) and `prompt`. A transcript that cannot be read is
    skipped with a warning naming it, as in `session_rows`."""
    everywhere = everywhere or unclaimed
    claims = load_claims() if unclaimed else {}
    pinned_already = (
        manifest_pinned_subagents(features_dirs, only_feature[1], preferred_features_dir)
        if only_feature else set()
    )
    session_dir_str = str(sessions_dir)
    projects_root = Path.home() / ".claude" / "projects"
    transcript_dirs = (
        sorted(d for d in projects_root.iterdir() if d.is_dir())
        if everywhere and projects_root.exists()
        else find_transcript_dirs(sessions_dir)
    )
    rows = []
    listed = set()
    for transcript_dir in transcript_dirs:
        for session_dir in sorted(p for p in transcript_dir.iterdir() if p.is_dir()):
            for agent_path in subagent_transcript_paths(transcript_dir, session_dir.name):
                lines = read_transcript_copy(agent_path, warnings)
                if not lines:
                    continue
                agent_id = agent_id_of(agent_path, lines)
                if (
                    agent_id in listed
                    or (unclaimed and agent_id in claims)
                    or agent_id in pinned_already
                ):
                    continue
                listed.add(agent_id)
                if not everywhere and not any(
                    line.get("cwd") == session_dir_str
                    or (
                        isinstance(line.get("cwd"), str)
                        and line["cwd"].startswith(session_dir_str + "/")
                    )
                    for line in lines
                ):
                    continue
                timestamps = [
                    moment
                    for moment in (to_utc(line.get("timestamp")) for line in lines)
                    if moment is not None
                ]
                if not timestamps:
                    continue
                start = min(timestamps).date().isoformat()
                if since and start < since:
                    continue
                minutes = (max(timestamps) - min(timestamps)).total_seconds() / 60
                branch = next(
                    (line.get("gitBranch") for line in lines if line.get("gitBranch")), ""
                )
                totals = {}
                for model, usage, _ in iter_billable_messages(lines):
                    add_usage(totals, model, usage)
                cost = 0.0
                models = []
                for model in sorted(totals):
                    priced, _ = compute_cost(model, totals[model], as_of=start)
                    cost += priced or 0.0
                    models.append(model)
                cwd = next((line.get("cwd") for line in lines if line.get("cwd")), "")
                named = brief_feature_of(lines)
                if only_feature is not None and not same_feature_ref(named, only_feature):
                    continue
                header = brief_header_of(lines)
                if named:
                    named_text = f"{named[0]}/{named[1]}"
                elif header:
                    named_text = brief_header.KIND_NONE
                else:
                    named_text = "-"
                rows.append({
                    "start": start,
                    "started_at": min(timestamps),
                    "agent_id": agent_id_of(agent_path, lines),
                    "parent": session_dir.name,
                    "branch": branch,
                    "model": "/".join(models),
                    "cost": cost,
                    "minutes": minutes,
                    "cwd_name": Path(cwd).name if cwd else "",
                    "header": header,
                    "named": named,
                    "named_text": named_text,
                    "ambiguous": brief_is_ambiguous(lines),
                    "prompt": first_user_text(lines),
                })
    rows.sort(key=lambda row: (row["start"], row["agent_id"]))
    return rows


def list_subagents(
    sessions_dir, since, everywhere=False, unclaimed=False, only_feature=None,
    features_dirs=(), preferred_features_dir=None,
):
    """Print every subagent transcript reachable from this repo's project directories:
    start date, agent id, parent session, the parent's branch, the model, its priced
    cost and its opening prompt. `since` (a UTC date string) drops older ones. This is
    the discovery step for a manifest's `subagents` pin — the ids are not written
    anywhere a human would otherwise read. `everywhere` widens the scan to every
    project directory and adds the parent's cwd, for the delegate a coordinator in
    another repo spawned to work on this one. `unclaimed` (implies `everywhere`)
    keeps only the ones no feature has claimed in the ledger, and shows the feature
    each one's brief names — the pin to write.

    `only_feature`, a `(repo, slug)` pair (`--for`, which the caller pairs with
    `unclaimed`), keeps only the rows whose brief names exactly that feature, compared
    as the pair `brief_feature_of` returns by `same_feature_ref` (the repo half
    case-insensitively). It exists because `feature-capture.sh`'s
    unclaimed-delegate warning reads this list: matching text in the printed table instead
    both over-fired on `<slug>-two` and under-fired on a `<repo>/<slug>` too long for
    the pin column. For the same caller, the agent-id column is never truncated. A
    delegate that feature's own manifest already pins is not unclaimed and is dropped
    from the list (`manifest_pinned_subagents`, read from `features_dirs`, preferring
    `preferred_features_dir` — the corpus this run is for — when a same-slug feature
    exists in both), so the advice line below — and `feature-capture.sh`'s warning,
    which reads these rows — speak only about pins still to write. The rows are
    `subagent_rows`', which the capture's auto-claim and the close's claim check read too."""
    rows = subagent_rows(
        sessions_dir, since, everywhere, unclaimed, only_feature, features_dirs,
        preferred_features_dir,
    )
    everywhere = everywhere or unclaimed
    rows = [
        (r["start"], r["agent_id"], r["parent"], r["branch"], r["model"], r["cost"],
         r["minutes"], r["cwd_name"], r["named_text"], r["prompt"])
        for r in rows
    ]
    feature_ref = f"{only_feature[0]}/{only_feature[1]}" if only_feature else ""
    if not rows:
        # An empty scan has two very different causes and the message must not read like
        # the first: there really are no subagents, or this was run from a directory the
        # repo's project directories are not under (session_root is the nearest ancestor
        # holding .git, so from above the repo it resolves somewhere else entirely) and
        # the narrow scan reached nothing. `unclaimed` implies `everywhere`, so only the
        # narrow scan can be wrong about it.
        if only_feature:
            print(f"no unclaimed subagent transcripts briefed for {feature_ref}")
        elif unclaimed:
            print("no unclaimed subagent transcripts")
        elif everywhere:
            print("no subagent transcripts found")
        else:
            print(
                "no subagent transcripts found; scanned "
                f"{sessions_dir} only; run from the repo, or pass --everywhere"
            )
        return
    cwd_header = "parent cwd        " if everywhere else ""
    pin_header = "brief names (pin here)      " if unclaimed else ""
    print(
        "date        agent-id           parent    branch            model             "
        f"cost   mins  {cwd_header}{pin_header}opening prompt"
    )
    for start, agent_id, parent, branch, model, cost, minutes, cwd, named, prompt in rows:
        cwd_col = f"{cwd[:16]:<16}  " if everywhere else ""
        pin_col = f"{named[:26]:<26}  " if unclaimed else ""
        print(
            f"{start}  {agent_id:<18} {parent[:8]}  {branch[:16]:<16}  "
            f"{model[:16]:<16} ${cost:8.2f} {minutes:5.0f}  {cwd_col}{pin_col}{prompt}"
        )
    if only_feature:
        print(
            f"{len(rows)} unclaimed subagent(s) briefed for {feature_ref}, "
            f"${sum(r[5] for r in rows):.2f} no feature counts. Pin each in "
            f"{feature_ref}'s manifest (its \"subagents\") with "
            f"{PIN_SUBAGENT_COMMAND.format(slug=only_feature[1])}."
        )
        return
    if unclaimed:
        print(
            f"{len(rows)} unclaimed subagent(s), ${sum(r[5] for r in rows):.2f} no feature "
            "counts. Pin each in the manifest its brief names with "
            f"{PIN_SUBAGENT_COMMAND.format(slug='<slug>')}; a '-' brief predates the "
            "`feature:` header — read the prompt."
        )
        return
    print(
        f"{len(rows)} subagent(s). Pin one to a feature (its manifest's \"subagents\") with "
        f"{PIN_SUBAGENT_COMMAND.format(slug='<slug>')}; it is then priced regardless of "
        "its parent's branch or the session_window."
    )


def self_flag_word(features_dir):
    """`--self ` for agentTooling's own corpus, "" for a consuming repo's — the flag a
    printed `manifest.py` command needs to edit the manifest under `features_dir`."""
    return SELF_FLAG_WORD if Path(features_dir) == features_root(True) else ""


def manifest_command(features_dir, slug, verb, item_id):
    """The exact `manifest.py` command a human runs to pin `item_id` to `<slug>`."""
    return MANIFEST_COMMAND.format(
        manifest=MANIFEST_SCRIPT, self_flag=self_flag_word(features_dir), slug=slug,
        verb=verb, id=item_id,
    )


def briefed_delegates(features_dir, sessions_dir, slug, manifest, runner_ids=(), warnings=None):
    """`(to_claim, left)` for `<slug>`'s auto-claim: the unclaimed delegates whose brief
    names this feature, split into the ids the capture may pin and `(id, why)` for the ones
    it leaves alone. `capture_feature` drops from `to_claim`, after its walk, any delegate a
    parent it selected already priced (`auto_claim_briefed`'s `priced_by_parent`).

    **The listing's rules, by the listing's code.** The candidates are exactly the rows
    `--list-subagents --unclaimed --for <repo>/<slug> --since <from-date>` prints — what
    `feature-capture.sh`'s unclaimed-delegate warning reads (`subagent_rows`): every
    project directory, no claims-ledger entry, not already pinned by this manifest, the
    brief's FIRST line naming this feature by `same_feature_ref`, started on or after the
    window's `from` date. A partial match is no match there — `<slug>-two`, or a remark
    after the slug, which `brief_header` does not read as a header — and so none here.
    Three more refusals, each a claim this capture cannot make on the brief's word alone:

      * another feature pins it — a manifest in this corpus's copies or a ledger pin
        (`other_feature_pins`): a pin is a human's word and outranks a brief;
      * this feature lists it in `exclude_subagents`: the manifest disowned it;
      * the brief is ambiguous — a second header line further down names a different
        feature (`brief_is_ambiguous`).

    And one that is not a refusal but a claim already made: a delegate whose parent is a
    runner session (`runner_ids`, `runner_session_sidecars`) is in that runner's
    `usage.json` already, and the capture never prices a runner-only session's delegate,
    so a pin on it would only ever read back as "matches no transcript".

    A delegate transcript that cannot be read is skipped with a warning to `warnings` (the
    capture's own list, so the claim check sees it; `subagent_rows`)."""
    runner_ids = set(runner_ids)
    repo = corpus_identity(features_dir)
    repo_name = repo_display_name(repo)
    window_from = normalize_window(manifest)["from"]
    since = window_from.date().isoformat() if window_from else None
    rows = subagent_rows(
        sessions_dir, since, unclaimed=True, only_feature=(repo_name, slug),
        features_dirs=all_features_roots(), preferred_features_dir=features_dir,
        warnings=warnings,
    )
    other_pins = other_feature_pins(features_dir, slug, repo, repo_name, load_claims())
    excluded = set(manifest.get("exclude_subagents") or [])
    to_claim, left = [], []
    for row in rows:
        agent_id = row["agent_id"]
        if row["parent"] in runner_ids:
            left.append((
                agent_id,
                f"its parent {row['parent']} is a runner session, whose usage.json holds "
                "its cost already",
            ))
        elif agent_id in other_pins:
            left.append((agent_id, f"{other_pins[agent_id]} pins it"))
        elif agent_id in excluded:
            left.append((agent_id, "this manifest's exclude_subagents names it"))
        elif row["ambiguous"]:
            left.append((agent_id, "ambiguous — its brief names more than one feature"))
        else:
            to_claim.append(agent_id)
    return to_claim, left


def auto_claim_briefed(
    features_dir, sessions_dir, slug, manifest, dry_run=False, runner_ids=(),
    priced_by_parent=None, warnings=None,
):
    """Pin every delegate `briefed_delegates` says this capture may claim, and say so,
    one line per delegate, naming the ones it left and why. Returns the ids pinned — or,
    under `dry_run`, the ids it WOULD pin, with nothing written: `--claim-check` counts
    them as claimed and leaves the write to the capture, whose commit carries cost records.

    Called after the capture's walk: `runner_ids` are the runner-only sessions (a
    collided id is not one), and `priced_by_parent` maps each delegate the walk already
    priced through a parent it selected to that parent. Such a delegate is claimed by the
    parent route and is not pinned — a pin would duplicate a claim the record states.

    The pin is written by `manifest.py`'s own `pin-subagent` (`cmd_pin_subagent`, called
    in-process with the arguments its CLI parses — the same id check, the same fence
    rendering, the process-wide `--arm-root` honoured), never by editing the fence here:
    `manifest.py` is the fence's one writer (LIFECYCLE.md rule 3). Imported where it is
    used: a sandbox that copies `analysis/` without it fails only when there is a delegate
    to pin, and says so rather than ending the capture."""
    to_claim, left = briefed_delegates(
        features_dir, sessions_dir, slug, manifest, runner_ids=runner_ids, warnings=warnings
    )
    priced_by_parent = priced_by_parent or {}
    for agent_id in [a for a in to_claim if a in priced_by_parent]:
        to_claim.remove(agent_id)
        left.append((
            agent_id,
            f"its parent {priced_by_parent[agent_id]} is selected by this capture, which "
            "claims it already",
        ))
    named = f"{repo_display_name(corpus_identity(features_dir))}/{slug}"
    for agent_id, why in left:
        print(f"{slug}: {AUTO_CLAIM_LABEL} left delegate {agent_id} unpinned — {why}")
    claimed = []
    for agent_id in to_claim:
        command = manifest_command(features_dir, slug, PIN_SUBAGENT_VERB, agent_id)
        if dry_run:
            print(
                f"{slug}: {AUTO_CLAIM_LABEL} would pin delegate {agent_id}, whose brief "
                f"names {named} — the capture runs {command}"
            )
            claimed.append(agent_id)
            continue
        try:
            import manifest as manifest_writer
        except ImportError as exc:
            print(f"{slug}: {AUTO_CLAIM_LABEL} could not pin delegate {agent_id} — {exc}")
            continue
        said = io.StringIO()
        with contextlib.redirect_stdout(said), contextlib.redirect_stderr(said):
            rc = manifest_writer.cmd_pin_subagent(argparse.Namespace(
                self_mode=Path(features_dir) == features_root(True), slug=slug,
                agent_id=agent_id,
            ))
        said = " ".join(said.getvalue().split())
        if rc != 0:
            print(f"{slug}: {AUTO_CLAIM_LABEL} could not pin delegate {agent_id} — {said}")
            continue
        print(
            f"{slug}: {AUTO_CLAIM_LABEL} pinned delegate {agent_id}, whose brief names "
            f"{named} ({command}): {said}"
        )
        claimed.append(agent_id)
    return claimed


def claimable_unreadable(path, repo_dirs, claimed_sessions, claimed_subagents):
    """Whether an unreadable transcript at `path` is one this feature's capture could claim,
    so the claim check stops on it (`CLAIM_CHECK_UNREADABLE_EXIT`) rather than only warning:
    a file under one of this repo's own project directories (`repo_dirs`,
    `find_transcript_dirs`), a copy of a session this feature claims or pins
    (`<id>.jsonl`, `claimed_sessions`) or one of that session's delegates
    (`<id>/subagents/agent-*.jsonl`), or the transcript of a delegate it claims or pins
    (`agent-<id>.jsonl`, `claimed_subagents`). Any other — another repo's session or
    delegate, met by the auto-claim's scan of every project directory — is judged by its
    brief header, read lossily, in `split_unreadable` (self/features/
    capture-unreadable-transcripts, rounds 2 and 3)."""
    path = Path(path)
    if any(path.is_relative_to(repo_dir) for repo_dir in repo_dirs):
        return True
    if path.suffix == TRANSCRIPT_SUFFIX and path.stem in claimed_sessions:
        return True
    if path.parent.name == SUBAGENTS_DIR_NAME and path.parent.parent.name in claimed_sessions:
        return True
    return path.stem.startswith(AGENT_FILE_PREFIX) and (
        path.stem[len(AGENT_FILE_PREFIX):] in claimed_subagents
    )


def lossy_brief_feature(path):
    """`(repo, slug)` from the brief header of a delegate transcript `read_transcript_copy`
    could not read, decoded with every bad byte replaced (`errors="replace"`) and each line
    that still parses as JSON kept (`brief_feature_of`): a file holding one bad byte past its
    first record still names the feature it was briefed for. None when the file cannot be
    opened at all (a directory, a permission) or names no feature — whose it is is then
    undecidable (self/features/capture-unreadable-transcripts, round 3)."""
    try:
        text = Path(path).read_bytes().decode(TRANSCRIPT_ENCODING, errors="replace")
    except OSError:
        return None
    lines = []
    for raw_line in text.splitlines():
        raw_line = raw_line.strip()
        if not raw_line:
            continue
        try:
            line = json.loads(raw_line)
        except json.JSONDecodeError:
            continue
        if isinstance(line, dict):
            lines.append(line)
    return brief_feature_of(lines)


def split_unreadable(unreadable, repo_dirs, claimed_sessions, claimed_subagents, own=None):
    """`(blocking, elsewhere)`: `unreadable` (`unreadable_paths`) split by
    `claimable_unreadable` — and, for a delegate transcript it would leave elsewhere, by
    its brief header: one whose header, read lossily (`lossy_brief_feature`), names `own`
    (`(repo name, slug)`, compared by `same_feature_ref` as `subagent_rows` compares) is
    this feature's delegate, and blocks."""
    blocking, elsewhere = [], []
    for entry in unreadable:
        path = Path(entry[0])
        claimable = claimable_unreadable(path, repo_dirs, claimed_sessions, claimed_subagents)
        if not claimable and own is not None and path.name.startswith(AGENT_FILE_PREFIX):
            claimable = same_feature_ref(lossy_brief_feature(path), own)
        (blocking if claimable else elsewhere).append(entry)
    return blocking, elsewhere


def warn_unreadable_elsewhere(slug, elsewhere):
    """One named `WARN:` line per unreadable transcript this feature could not claim
    (`split_unreadable`'s second list): said, and the check goes on."""
    for _path, message in elsewhere:
        print(
            f"WARN: {CLAIM_CHECK_LABEL}  {slug}: {message} — not in this repo's project "
            "directories nor any session or delegate this feature claims, and no brief "
            "header left readable in it names this feature, so not this feature's to "
            "refuse on"
        )


def refuse_unreadable(slug, unreadable):
    """Print every unreadable transcript `unreadable` (`unreadable_paths`) names, with the
    two remedies, and return `CLAIM_CHECK_UNREADABLE_EXIT` — the claim check's stop for a
    file the capture would skip (self/features/capture-unreadable-transcripts)."""
    print(
        f"{CLAIM_CHECK_LABEL}  {slug}: {len(unreadable)} transcript(s) the capture would read "
        "cannot be read — skipped, what they hold (this build, or a copy of a claimed "
        "session) would be priced by nobody. Make each readable, or move it out of "
        "~/.claude/projects/ and lose its cost knowingly:"
    )
    for _path, message in unreadable:
        print(f"  unreadable  {message}")
    return CLAIM_CHECK_UNREADABLE_EXIT


def claim_check(slug, features_dir, sessions_dir, both_corpora, own_session=None):
    """The close's question, asked before its PR: will this feature's capture claim any
    session or subagent for its build — and if not, what did it meet that might be the
    build? Returns the exit code: 0 when something is claimed (a delegate the capture
    would auto-claim counts, and so does a runner session on the branch — the capture
    writes that zero as evidenced, its cost being in a `usage.json`) or nothing was met at
    all — the capture's own zero refusal then speaks for the feature — and
    `CLAIM_CHECK_UNCLAIMED_EXIT` when nothing is claimed but something was met. Writes
    nothing — no manifest, no ledger, no `planning.json`.

    **The selection is the capture's own**, `capture_feature(..., dry_run=True)`, read the
    way the on-branch capture reads it: `to` ignored up to a later feature chained on the
    same branch name, as `last_branch_instant(..., ignore_to=True)` reads it, since the
    capture re-stamps `to` from that evidence first. What it met is three lists:

      * excluded sessions on this feature's branch, from a directory it can claim from —
        the set behind the capture's "the zero is evidenced" note (`excluded_on_branch`).
        Only manual `exclude_sessions` entries reach this list (a runner session among
        them returned 0 above); each gets its pin, which wins over the exclusion;
      * unclaimed sessions under this repo's directories that started in the window —
        `--list-sessions --unclaimed`'s rows (`session_rows`), routers excluded;
      * unclaimed delegates that started in the window whose brief names this feature or
        nothing — `--list-subagents --unclaimed`'s rows (`subagent_rows`). A brief naming
        another feature, or `feature: none — …`, is not this build, and offering its pin
        here would invite the mis-pin the header exists to prevent.

    **`own_session`**, `(session id, checkout dir)` (the cloud close passes its own
    `$CLAUDE_CODE_SESSION_ID` and the feature's checkout; self/features/
    cloud-claim-moved-cwd), is asked first: when that session is this feature's
    implementer — it began in that checkout and no orchestration record names it, the
    start's own pin test (`coordinator_check.pinnable`, every copy of it merged) — and the
    selection above claims none of it, the check prints its pin command and returns
    `CLAIM_CHECK_OWN_UNCLAIMED_EXIT`, whatever else is claimed. A session that began
    elsewhere (a coordinator, an orchestrator) is not asked about: one owner per session.
    Before that, any copy of the asking session's own transcript that cannot be read
    (`read_transcript_copy`) is printed and the check returns
    `CLAIM_CHECK_OWN_UNREADABLE_EXIT`, claimed or not: skipped, it would price the session
    short, and could hide where it began.

    **Any other unreadable transcript** the capture met (`result["unreadable"]`: the walk
    over this repo's directories, a walked or pinned session's copies elsewhere, its
    delegates, the auto-claim's scan of every project directory), or the listings below
    met, is printed, naming each file. Where this feature could claim it
    (`claimable_unreadable`: this repo's project directories, a copy of a session it claims
    or pins or one of that session's delegates, a delegate it claims or pins; and, by
    `split_unreadable`, a delegate whose brief header, read lossily, names it) the check
    returns `CLAIM_CHECK_UNREADABLE_EXIT` — claimed or not, with or without
    `own_session`, after the own-copy check and before everything else; any other is a
    `WARN:` line and the check goes on. So a claimed session whose second copy cannot be
    read stops the close the same way in both profiles, and one bad transcript in another
    repo stops no close (self/features/capture-unreadable-transcripts)."""
    result = capture_feature(
        slug, features_dir, sessions_dir, both_corpora, recapture=True, force=False,
        dry_run=True, ignore_to=True,
    )
    own_id, own_checkout = own_session if own_session else (None, None)
    if own_id:
        # Imported here, not at the top, and only when asked: only this question needs them
        from coordinator_check import PINNABLE_SESSION_ID_RE, pinnable
    # An unreadable copy of the asking session's own transcript stops the check first,
    # claimed or not: the capture would skip it with a warning (`read_transcript_copy`),
    # pricing the session short, and if it is the copy the session began in, the pin test
    # below would judge the session from a later copy. Only for a plain id, as `pinnable`.
    if own_id and PINNABLE_SESSION_ID_RE.match(own_id):
        unreadable = []
        for path in session_transcript_copies(own_id):
            said = []
            if read_transcript_copy(path, said) is None:
                unreadable.extend(said)
        if unreadable:
            print(
                f"{CLAIM_CHECK_LABEL}  {slug}: session {own_id} runs this check, and "
                f"{len(unreadable)} copy(ies) of its own transcript cannot be read — what they "
                "hold can be neither judged nor priced:"
            )
            for message in unreadable:
                print(f"  unreadable  {message}")
            return CLAIM_CHECK_OWN_UNREADABLE_EXIT
    # Any other transcript the capture met and could not read, where this feature could
    # claim it, stops the check next, claimed or not, cloud or not: skipped, it may be this
    # build or a claimed session's second copy, and the capture would price around it in
    # silence. One the feature could not claim (another repo's, met by the auto-claim's scan
    # of every project directory) is a named warning only.
    repo_dirs = find_transcript_dirs(sessions_dir)
    claimed_sessions = set(result["sessions"]) | set(result["pinned_sessions"])
    claimed_subagents = set(result["subagents"]) | set(result["pinned_subagents"])
    own_feature = (result["repo_name"], slug)
    blocking, elsewhere = split_unreadable(
        result["unreadable"], repo_dirs, claimed_sessions, claimed_subagents, own=own_feature
    )
    warn_unreadable_elsewhere(slug, elsewhere)
    if blocking:
        return refuse_unreadable(slug, blocking)
    if own_id and own_id not in result["sessions"]:
        if pinnable(own_id, own_checkout):
            print(
                f"{CLAIM_CHECK_LABEL}  {slug}: session {own_id} runs this check and "
                "began in this checkout, so it is this feature's implementer, but the capture "
                "would claim no copy of its transcript — closed now, its cost is recorded "
                "nowhere. Pin it: "
                + manifest_command(features_dir, slug, PIN_SESSION_VERB, own_id)
            )
            return CLAIM_CHECK_OWN_UNCLAIMED_EXIT
    if result["sessions"] or result["subagents"]:
        print(
            f"{CLAIM_CHECK_LABEL}  {slug}: the build is claimed — "
            f"{len(result['sessions'])} session(s), {len(result['subagents'])} subagent(s)"
        )
        return 0
    # A runner session on this branch IS the build, its cost already in a usage.json: the
    # capture writes this zero as evidenced and accepts it, and so does the check — a
    # feature built entirely by `run-batch.sh` is claimed, not unclaimed.
    runners = [s for s in result["excluded_on_branch"] if s in result["runner_ids"]]
    if runners:
        print(
            f"{CLAIM_CHECK_LABEL}  {slug}: the build is claimed — {len(runners)} runner "
            "session(s) on its branch, whose cost is in a usage.json"
        )
        return 0
    window = result["window"]
    since = window["from"].date().isoformat() if window["from"] else None
    own = (result["repo_name"], slug)
    # The listings below read the same directories as the capture; a file they could not
    # read that the capture never met still stops the check, the same way.
    listed_warnings = []
    met = []
    for session_id in result["excluded_on_branch"]:
        met.append(
            f"  excluded  {session_id}  in exclude_sessions — if it built this feature "
            "(a pin wins over the exclusion): "
            + manifest_command(features_dir, slug, PIN_SESSION_VERB, session_id)
        )
    for row in session_rows(sessions_dir, since, True, both_corpora, warnings=listed_warnings):
        if not in_window(row["started_at"], window):
            continue
        met.append(
            f"  session   {row['session_id']}  {row['start']} {row['branch'] or '-'} "
            f"{row['cwd']} ${row['cost']:.2f} — if it built this feature: "
            + manifest_command(features_dir, slug, PIN_SESSION_VERB, row["session_id"])
        )
    for row in subagent_rows(
        sessions_dir, since, unclaimed=True, features_dirs=both_corpora,
        preferred_features_dir=features_dir, warnings=listed_warnings,
    ):
        if not in_window(row["started_at"], window):
            continue
        if row["header"] is not None and not same_feature_ref(row["named"], own):
            continue
        met.append(
            f"  delegate  {row['agent_id']}  {row['start']} ${row['cost']:.2f} brief "
            f"{row['named_text']}: {row['prompt']!r} — if it built this feature: "
            + manifest_command(features_dir, slug, PIN_SUBAGENT_VERB, row["agent_id"])
        )
    already_said = {path for path, _message in result["unreadable"]}
    listed_blocking, listed_elsewhere = split_unreadable(
        [entry for entry in unreadable_paths(listed_warnings) if entry[0] not in already_said],
        repo_dirs, claimed_sessions, claimed_subagents, own=own_feature,
    )
    warn_unreadable_elsewhere(slug, listed_elsewhere)
    if listed_blocking:
        return refuse_unreadable(slug, listed_blocking)
    if not met:
        print(
            f"{CLAIM_CHECK_LABEL}  {slug}: nothing is claimed and nothing was met in its "
            "window — the capture's own refusal speaks for it"
        )
        return 0
    print(
        f"{CLAIM_CHECK_LABEL}  {slug}: no session and no subagent is claimed for this "
        f"feature's build, and {len(met)} were met in its window — closing now would "
        "record the build at $0:"
    )
    for line in met:
        print(line)
    return CLAIM_CHECK_UNCLAIMED_EXIT


def windows_overlap(a, b):
    """Whether two normalized session_windows can both claim the same session.

    A session is matched atomically on its *start* (`min(timestamps)`, see main()),
    so two features double-count a session exactly when that one instant falls in
    both windows — i.e. when the two intervals intersect. `None` is unbounded on
    that side. ISO 8601 sorts lexicographically, so the comparisons need no parsing,
    the same reason `in_window` compares strings.

    Half-open to match `in_window` exactly, which is what makes a chained handoff
    (`{"to": T}` then `{"from": T}`) report no overlap: no session can be in both,
    so there is nothing to warn about. The two must agree — a guard that is stricter
    than the matcher warns about safe manifests, and one that is looser stays silent
    through a real double-count.

    Two absent windows normalize to unbounded-on-both-sides and so overlap, which is
    why this subsumes the "neither declares a window" case it replaced rather than
    sitting beside it.

    Operates on the aware UTC datetimes `normalize_window` produces, for the reason
    `in_window` does: the two must agree exactly, and a string comparison disagrees
    with an instant comparison as soon as one manifest writes a bound with an offset
    and its neighbour writes the same instant with a `Z`. That pair chains perfectly
    and would have been reported as overlapping.
    """
    a_from, a_to = a.get("from"), a.get("to")
    b_from, b_to = b.get("from"), b.get("to")
    if a_to is not None and b_from is not None and b_from >= a_to:
        return False
    if b_to is not None and a_from is not None and a_from >= b_to:
        return False
    return True


def describe_window(window):
    """A window rendered for a warning message: "open-ended" when both bounds are
    absent, otherwise `from..to` with `*` for an absent bound.

    Renders the normalized UTC instants, not the manifest's raw strings, so two
    manifests written in different zones are legible against each other in the one
    warning that compares them."""
    frm, to = window.get("from"), window.get("to")
    if frm is None and to is None:
        return "open-ended"
    render = lambda bound: bound.isoformat() if bound is not None else "*"  # noqa: E731
    return f"{render(frm)}..{render(to)}"


def check_branch_overlap(features_dirs, slug, manifest):
    """Warn when this feature's branches overlap another manifest's *and* the two
    session_windows also overlap — that is the shape of the double-counting bug this
    whole module exists to avoid, and it is cheap to detect by reading every
    other feature README's manifest fence.

    The test is on whether the windows *intersect*, not on whether they *exist*. An
    earlier version warned only when neither manifest declared a window, which meant
    declaring one on both silenced the only check there was — and two open-ended
    windows (`{"from": ..., "to": null}`) on a shared branch, the natural thing to
    write while a feature is still in progress, double-counted every shared session
    in silence. That is not hypothetical: it is how the first two features on
    `discogs-provenance-and-packaging` came to claim the same five sessions and the
    same $37.14 apiece.

    Overlapping windows are a *possible* double-count, not a proven one — the
    sessions themselves may fall outside one of them. This is deliberately the
    over-approximation: it is computed from two manifests without walking any
    transcript, and a false warning costs a `to` boundary while a missed one costs a
    silently wrong number.

    Scans both corpora for the same reason collect_excluded_session_ids does: the
    overlapping feature is at least as likely to be in the other tree as in this one.
    """
    warnings = []
    own_branches = set(manifest.get("branches", []))
    own_window = normalize_window(manifest)

    readme_paths = sorted(
        path for features_dir in features_dirs for path in features_dir.glob("*/README.md")
    )
    for readme_path in readme_paths:
        other_slug = readme_path.parent.name
        if other_slug == slug:
            continue
        try:
            other_manifest = parse_manifest(readme_path)
        except (ValueError, OSError, json.JSONDecodeError):
            continue

        other_branches = set(other_manifest.get("branches", []))
        shared = own_branches & other_branches
        if not shared:
            continue

        other_window = normalize_window(other_manifest)
        if windows_overlap(own_window, other_window):
            warnings.append(
                f"branches {sorted(shared)} overlap with feature {other_slug!r} and "
                f"the session_windows overlap too "
                f"(this {describe_window(own_window)}, {other_slug} "
                f"{describe_window(other_window)}); any session in both is priced "
                "as planning cost twice — give the finished feature a 'to' bound"
            )

    return warnings


def check_unmatched_branches(branches, branches_seen, feature_worktree=""):
    """Warn for each declared branch that no transcript in this repo carries.

    A branch name in `branches` that matches nothing is indistinguishable, in the
    output, from a feature that simply had no planning sessions: both report $0.00.
    So a typo, or a name written with a prefix the branch never actually had
    (`ssdesai/foo` for a branch named `foo`), silently drops every session on it and
    reads as "planning was free".

    `branches_seen` is every `gitBranch` value observed while walking this repo's
    transcript directories, regardless of window, exclusion or repo_match — the question
    here is only whether the *name* exists, so the widest evidence is the right evidence.

    Two causes produce this, and the message names both because they cannot be told
    apart from here: a wrong name, or transcripts that have aged out. On a mature corpus
    the second is common and the warning is then just true rather than actionable — it
    is worded so a reader is not sent to check a name that was always correct.
    """
    unmatched = sorted(set(branches) - branches_seen)
    where = f" ({feature_worktree})" if feature_worktree else ""
    return [
        f"branch {name!r} matched no session in any transcript for this repo, so any "
        "planning on it is uncounted. One of three things is true: the name is wrong — "
        "check it against `git branch --list` and record it exactly as git shows it, with "
        "no added prefix; or its sessions were launched somewhere other than the primary "
        "checkout (other features' worktrees under it excluded) and this feature's "
        f"worktree{where} — launch the coordinator inside the "
        "worktree, or pin each session id in `sessions`; or the transcripts have aged out "
        "of ~/.claude/projects/, in which case the name is fine and the cost is unrecoverable"
        for name in unmatched
    ]


def check_frozen_cost(output_path, reachable_session_ids, excluded_ids, reachable_agent_ids=()):
    """Sessions and subagents the prior capture priced that this scan cannot reach — the
    rows the merge below keeps from the committed record (`carry_lost_entries`).

    `planning.json` is a committed record, and the transcripts it was derived from are
    on a retention clock — or, in a Claude Code cloud container, gone with the container
    that captured them. Once they are out of reach, the file is the *only* surviving
    account of that part of a feature's planning cost — so a re-run that finds nothing
    and writes what it found does not merely fail to improve the number, it destroys it.
    That is not hypothetical: one documented cadence run over humanNetworkMap zeroed 11
    features at once, $151.58 -> $0.00 on add-component-tests among them, because the
    cadence in analysis/README.md says to run this per feature and nothing distinguished
    "no planning happened" from "the evidence expired".

    This used to be a guard: a non-empty list refused the write unless `--carry-lost`
    kept the rows or `--force` discarded them. Keeping them is now the default
    (`self/features/capture-merges-committed-record/`): the committed record is the
    baseline every capture merges into, and a merge can never lower the figure to zero,
    so there is nothing left to refuse over. The refusal was right on a laptop, where
    every round runs on one machine and an unreachable transcript meant it had aged out
    or the capture was running from the wrong checkout; in a cloud container it fired
    at every multi-round close, because each round runs in a new container and the
    previous round's transcript survives only as the rows this capture committed.

    A prior session is treated as lost when both hold:

      - it is not in `excluded_ids` — a session now claimed by some usage.json is
        reclassified as runner cost, not lost, and its dollars still exist there; and
      - it is not in `reachable_session_ids`, the sessions THIS scan could see.

    Reachability, not file existence. The first version of this guard asked whether a
    file named `<session_id>.jsonl` existed anywhere under `~/.claude/projects/`, which
    is a strictly wider question than the one that matters and let the exact bug through
    that it was written to stop: planning that ran from a git worktree (`…/musicMap-levels`)
    leaves its transcripts in that worktree's own project directory. The scan walks that
    directory — its name contains the repo's fragment — but every line's `cwd` is the
    worktree, so `repo_match` fails and the session can never be selected from this
    checkout again. The glob found the file and vouched for it, and two features were
    re-zeroed with exit 0 and no `--force`.

    `reachable_session_ids` is collected at the point the scan proves it can use a
    transcript at all, so "lost" is by construction "this scan cannot reach it" rather
    than a second, looser guess at the same thing. A session deselected by a manifest
    edit — narrowing a `session_window`, correcting `branches` — stays reachable and is
    dropped, not carried: the merge keeps only what cannot be seen, which is what lets a
    deliberate deselection still take effect.

    Subagents are listed the same way: a prior `subagents[]` entry whose transcript this
    scan could not reach (`reachable_agent_ids`, collected at the same point of proof as
    the session set) is lost, and is reported as `agent-<id>` so the two kinds read apart.

    Returns (lost_ids, prior_total). An empty list means nothing is carried.
    """
    if not output_path.exists():
        return [], 0.0
    try:
        prior = json.loads(output_path.read_text())
    except (OSError, json.JSONDecodeError):
        # An unreadable prior capture holds nothing recoverable, so there is nothing
        # to protect and no reason to block the write that would replace it.
        return [], 0.0

    prior_total = (prior.get("cost_usd") or {}).get("total") or 0.0
    if prior_total <= 0:
        return [], prior_total

    lost = sorted(
        entry["session_id"]
        for entry in prior.get("sessions") or []
        if entry.get("session_id")
        and entry["session_id"] not in reachable_session_ids
        and entry["session_id"] not in excluded_ids
    )
    lost += sorted(
        f"agent-{entry['agent_id']}"
        for entry in prior.get("subagents") or []
        if entry.get("agent_id") and entry["agent_id"] not in reachable_agent_ids
    )
    return lost, prior_total


def carry_lost_entries(output_path, lost):
    """The committed record's rows for the ids `check_frozen_cost` reports lost, each
    marked `carried_from` with the timestamp of the capture that ORIGINALLY priced it —
    so a capture adds what it reaches now (the next round's container, a pin on a
    feature whose own sessions have expired) without destroying the only surviving
    account of what it cannot.

    A row that already carries `carried_from` keeps it: the stamp is provenance — when
    the figure was measured — and re-stamping it with each later capture's `captured_at`
    (what this did before `capture-merges-committed-record`) lost that at the second
    merge. A row carried for the first time is stamped with the prior record's
    `captured_at`, the capture that could still reach its transcript.

    Returns (carried_from, sessions, subagents, priced): `carried_from` is the EARLIEST
    stamp among the carried session and subagent rows — the date the oldest part of the
    figure was measured, what the record's top-level `carried_from` holds — and None
    when nothing was carried."""
    prior = json.loads(output_path.read_text())
    stamp = prior.get("captured_at")
    lost_sessions = {i for i in lost if not i.startswith("agent-")}
    lost_agents = {i[len("agent-"):] for i in lost if i.startswith("agent-")}

    def mark(entry):
        entry = dict(entry)
        # Rows written before subagent capture existed carry no agent_id at all.
        entry.setdefault("agent_id", None)
        if not entry.get("carried_from"):
            entry["carried_from"] = stamp
        return entry

    sessions = [mark(e) for e in prior.get("sessions") or [] if e.get("session_id") in lost_sessions]
    subagents = [mark(e) for e in prior.get("subagents") or [] if e.get("agent_id") in lost_agents]
    priced = [
        mark(e) for e in prior.get("priced") or []
        if (e.get("agent_id") in lost_agents)
        or (not e.get("agent_id") and e.get("session_id") in lost_sessions)
    ]
    stamps = sorted(
        e["carried_from"] for e in [*sessions, *subagents] if e.get("carried_from")
    )
    return (stamps[0] if stamps else None), sessions, subagents, priced


def carried_stamps(entries):
    """The distinct `carried_from` stamps among `entries`, sorted — what the WARN line
    names so a reader can see which captures the merged figure chains together."""
    return sorted({e["carried_from"] for e in entries if e.get("carried_from")})


def prior_cross_repo_ids(output_path):
    """Agent ids the last capture priced from another repo's project directory."""
    if not output_path.exists():
        return set()
    try:
        prior = json.loads(output_path.read_text())
    except (json.JSONDecodeError, OSError):
        return set()
    return {
        entry["agent_id"]
        for entry in prior.get("subagents", []) or []
        if entry.get("cross_repo") and entry.get("agent_id")
    }


def prior_capture(output_path):
    """`(captured_at, total)` of an existing planning.json, or `(None, 0.0)` if there is
    no usable prior capture — no file, unreadable, or no timestamp in it.

    `captured_at` is what "already populated" means, and it is deliberately the file's own
    self-reported capture time rather than a mtime: `planning.json` is committed, so a
    fresh checkout gives every file the same mtime and a rebase gives them all a new one,
    while `captured_at` travels with the record it describes.

    None for an unreadable file, for the same reason `check_frozen_cost` returns "nothing
    to protect" there: a capture that cannot be read holds nothing worth keeping, and
    refusing to replace it would leave a corpus permanently stuck on a corrupt file.

    The total comes back with it so the skip line can state what is already recorded. A
    frozen $0.00 is the one case worth acting on — it means the last capture found
    nothing, which a corrected `branches` entry or a run from the right checkout might
    now find — and after a skip nothing else says so: `check_unmatched_branches`, the
    warning that usually explains a zero, needs the scan that the skip is avoiding.
    """
    if not output_path.exists():
        return None, 0.0
    try:
        prior = json.loads(output_path.read_text())
    except (OSError, json.JSONDecodeError):
        return None, 0.0
    captured_at = prior.get("captured_at")
    if not isinstance(captured_at, str) or not captured_at.strip():
        return None, 0.0
    return captured_at, (prior.get("cost_usd") or {}).get("total") or 0.0


def manifest_window_is_open(manifest):
    """True when this manifest's `session_window` exists and its `to` is null — the shape
    `feature-start.sh` writes and `feature-capture.sh` stamps, so the feature is still in
    flight. A manifest with no `session_window` at all is a legacy one, unbounded on both
    sides rather than in flight, and `normalize_window` cannot tell the two apart: it
    reads a missing key and an explicit null alike as `None`. This is the one place the
    distinction is made, so `window_is_open` and `build_claimant_index` cannot drift."""
    window = manifest.get("session_window")
    return isinstance(window, dict) and "to" in window and window["to"] is None


def window_is_open(features_dir, slug):
    """`manifest_window_is_open` for a slug's manifest on disk — what `--all` skips on."""
    return manifest_window_is_open(parse_manifest(Path(features_dir, slug, "README.md")))


def feature_slugs(features_dir):
    """Every feature in a corpus, in name order: a directory holding the README.md whose
    last ```json fence is its manifest.

    The same shape `check_branch_overlap` scans for, so `--all` walks exactly the set
    that participates in overlap detection — a directory that is not a feature by one
    test is not a feature by the other either.
    """
    return sorted(path.parent.name for path in features_dir.glob("*/README.md"))


# An open co-claimant with no branch session of its own has nothing to bound it by, so
# its claim is written as an EMPTY window and dropped by the empty-claim rule in
# `session_claim_intervals`. Emptiness is `from >= to` with BOTH bounds present
# (`is_empty_window`), so a claimant whose manifest carries no `from` either needs an
# instant to write both with: this is the earliest one there is, which makes the window
# empty however it is compared and can never be mistaken for a real bound.
NO_EVIDENCE_INSTANT = datetime.min.replace(tzinfo=timezone.utc)


def build_claimant_index(features_dirs, sessions_dir=None, capturing=None):
    """Every manifest under `features_dirs` — both corpora, in practice — reduced to the
    facts a claim decision needs: `{features_dir, repo, repo_name, slug, window, pins,
    branches, excluded, open, provisional_to}`, in the order
    `sorted(glob("*/README.md"))` yields them per directory.

    **An open co-claimant is bounded by its own evidence** (design §2). A feature that
    has not been captured yet carries `to: null`, and read as written that is a claim
    running to the end of every transcript: on a shared coordinator the in-flight feature
    took an equal share of every response from its `from` onwards, for as long as the
    coordinator kept running. So every claimant other than the one being captured
    (`capturing`, the `(features_dir, slug)` pair) whose window is open is bounded
    provisionally by `last_branch_instant(slug, ITS OWN features_dir, sessions_dir)` —
    the identical function its own close will call, so the two figures agree whenever
    the transcripts do, which is the objection that kept this derivation out of here.
    The entry keeps `open: True` and the `provisional_to` it was bounded with, so
    `share_basis` can say the bound was derived here rather than stamped, and
    `annotate_corpus` can compare it against the bound that feature's close eventually
    writes.

    When there is no evidence — no branch session yet, the shape of a feature started an
    hour ago — the claim's window is made empty and the empty-claim rule drops it with a
    warning naming it as open with no evidence. That is the conservative answer: a
    claimant that cannot show it was working on the branch owns none of another feature's
    coordinator.

    The capturing feature is exempt because its own claim is `intervals[0]` by contract
    and its `to` is stamped from this same evidence by `feature-capture.sh` moments
    before the capture — bounding it here would be deriving the same bound twice and
    would silently overrule a `to` the author stamped by hand.

    `sessions_dir` is what the bounding needs; without it (the manifest-only lookups —
    `annotate_corpus`, and any reader that wants the windows as written) the index is the
    pure manifest reduction it has always been and no transcript is opened.

    Built ONCE per capture, where `share_ctx` is (`capture_feature`), because
    `session_claim_intervals` is called once per selected session and used to re-glob and
    re-parse every README under both features roots on each of those calls — and to run
    `corpus_identity`, which for a consuming repo's corpus is a `git remote get-url`
    subprocess, twice per call. On a 40-feature corpus with 30 selected sessions that is
    roughly 1200 manifest parses and 60 subprocesses for one capture, all of them
    answering the same question. `corpus_identity` is computed once per features dir here
    for the same reason — and under `--self` it answers from the declared constant and
    runs no subprocess at all. The provisional bound is derived here for the same reason:
    one transcript walk per open co-claimant per capture, not one per selected session.

    A README whose fence will not parse is skipped rather than raising: a broken manifest
    somewhere else in either corpus must not end this capture. That is the same tolerance
    the per-call scan had, moved.

    Read-only, and — apart from the provisional bound above — derived from the manifests
    alone. The session-specific tests (`pins`, `branches`, `excluded`, `window`) are
    applied by `session_claim_intervals` in memory.
    """
    index = []
    for features_dir in features_dirs:
        repo = corpus_identity(features_dir)
        repo_name = repo_display_name(repo)
        for readme_path in sorted(features_dir.glob("*/README.md")):
            try:
                manifest = parse_manifest(readme_path)
            except (ValueError, OSError, json.JSONDecodeError):
                continue
            slug = readme_path.parent.name
            window = normalize_window(manifest)
            is_open = manifest_window_is_open(manifest)
            provisional_to = None
            if is_open and sessions_dir is not None and (features_dir, slug) != capturing:
                provisional_to = last_branch_instant(slug, features_dir, sessions_dir)
                if provisional_to is not None:
                    window["to"] = provisional_to
                else:
                    mark = window["from"] if window["from"] is not None else NO_EVIDENCE_INSTANT
                    window = {"from": mark, "to": mark}
            index.append({
                "features_dir": features_dir,
                "repo": repo,
                "repo_name": repo_name,
                "slug": slug,
                "window": window,
                "pins": set(manifest.get("sessions") or []),
                "branches": set(manifest.get("branches") or []),
                "excluded": set(manifest.get("exclude_sessions") or []),
                # Open as the manifest stands, whether or not it was bounded here: a
                # reader that passes no `sessions_dir` still needs to know which
                # claimants have no stamped `to` (`annotate_corpus`).
                "open": is_open,
                "provisional_to": provisional_to,
            })
    return index


# `session_window.to` is EXCLUSIVE (`in_window`) and the share split is half-open on it
# too, so a bound taken at the last instant itself would drop the very response it was
# derived from — a single-line session would capture as nothing at all. One second past
# it is the smallest bound that keeps it, and it is what makes consecutive features chain
# rather than nest.
EVIDENCE_OFFSET_SECONDS = 1


def chained_successor_from(slug, features_dir, branches, own_from):
    """The earliest `session_window.from` of another feature in `features_dir` that shares
    one of `branches` and starts strictly after `own_from` (any `from` at all when
    `own_from` is None) — the feature chained on after this one on the same branch name —
    or None when there is none.

    Only the open-ended evidence (`last_branch_instant(..., ignore_to=True)`) needs it: a
    cloud container's `claude/…` branch reused for the next feature after a merge makes a
    re-run of this feature's capture on that branch the on-branch path, and with no upper
    bound its evidence would run on over the next feature's sessions. Locally the branch
    is the slug and is never shared, so this finds nothing. A manifest that will not parse
    is skipped, the claim index's tolerance."""
    successor = None
    for readme_path in sorted(Path(features_dir).glob("*/README.md")):
        other_slug = readme_path.parent.name
        if other_slug == slug:
            continue
        try:
            other = parse_manifest(readme_path)
        except (ValueError, OSError, json.JSONDecodeError):
            continue
        if not (set(other.get("branches") or []) & branches):
            continue
        other_from = normalize_window(other)["from"]
        if other_from is None or (own_from is not None and other_from <= own_from):
            continue
        successor = other_from if successor is None else min(successor, other_from)
    return successor


def last_branch_instant(slug, features_dir, sessions_dir, ignore_to=False):
    """The bound `feature-capture.sh` stamps as `session_window.to`: one second past the
    last instant of every session this feature's `branches` + `session_window` select and
    of those sessions' own subagents. None when the feature has no branch-selected
    session, which is the caller's cue to fall back to its own clock and say so.

    **`ignore_to` — the on-branch reading.** Before the merge the `to` in the fence is the
    provisional bound an EARLIER capture stamped from this same evidence, and read as
    written it fences the evidence it is about to be re-derived from: every session that
    begins after it — the next round's review runner, a rework implementer's parent, a new
    coordinator — would be left out, so a feature once captured on its branch could never
    have its `to` moved later. `feature-capture.sh`'s on-branch path passes
    `ignore_to=True` (`--ignore-to`): sessions and delegates are admitted on `from`,
    branch, cwd and exclusions exactly as otherwise, with no upper bound — except the
    `from` of a later feature chained on the same branch name
    (`chained_successor_from`), which is where the chain already says this feature ends.
    Every other caller keeps the default: the post-merge `--recapture` path, which only
    ever tightens and reads the window as written, and the claim index's
    `provisional_to`, which only runs for a window whose `to` is null — where the two
    readings agree.

    **Selection is the capture's, by the branch route.** Every term is the shared one —
    `normalize_window`, `in_window`, `cwd_under_any`, `find_transcript_dirs`,
    `subagent_transcript_paths` — so the evidence cannot drift from what
    `capture_feature` will count a moment later. What is deliberately NOT consulted is the
    pin route: a manifest's `sessions` entry claims a session "regardless of branch,
    window or cwd", and the session `feature-start.sh` pins is the coordinator that
    started N features and outlives every one of them, so its last instant is evidence
    about the coordinator and not about this feature. A pinned session that the branch
    route would select anyway IS evidence — it is on the branch and in the window, and the
    pin is redundant there.

    **One term differs from `capture_feature`'s, on purpose: a runner session counts
    here.** The capture drops every session id a `usage.json` already holds, because its
    dollars are recorded there and pricing it again would double-count it. That is a rule
    about what this record PRICES; this function answers when work on the branch STOPPED,
    and a `claude -p` executor draining a plan in the feature's own worktree is the
    plainest evidence there is. Excluding it measures nothing in practice: over
    agentTooling's own 16 features, the branch route without runner sessions finds
    evidence for one, and with them for nine — each bound one to eleven hours tighter than
    the `to` the close had stamped, which is the whole of what this feature is for. The
    manifest's own `exclude_sessions` IS honoured: a session the author disowned is not
    this feature's work by the author's own word.

    Truncated to whole seconds before the offset is added, so the bound is written at the
    resolution every other bound in both corpora has and is still strictly after the
    instant it came from (a last instant of `…:56.700` yields `…:57`, not `…:57.700`).

    Reads timestamps only: no ledger is opened, nothing is written, and no git command is
    run — `--recapture` may be the caller, and by then the branch is usually deleted.
    """
    manifest = parse_manifest(Path(features_dir, slug, "README.md"))
    branches = set(manifest.get("branches") or [])
    window = normalize_window(manifest)
    if ignore_to:
        window["to"] = chained_successor_from(slug, features_dir, branches, window["from"])
    excluded_ids = set(manifest.get("exclude_sessions") or [])
    excluded_agent_ids = set(manifest.get("exclude_subagents") or [])

    # The same claimable directories the capture uses (`claim_roots`), so a session in
    # another feature's worktree can no more bound this window than be priced in it.
    claimable_roots, claim_fences = claim_roots(str(sessions_dir), slug, branches)

    latest = None
    # Same dedupe as `capture_feature`'s walk: a session id filed under several project
    # directories is read once, every copy merged (`load_session`), with its subagents
    # looked for beside every copy.
    walked_session_ids = set()
    for transcript_dir in find_transcript_dirs(sessions_dir):
        for jsonl_path in sorted(transcript_dir.glob("*.jsonl")):
            lines = read_transcript_copy(jsonl_path)
            if not lines:
                continue
            session_id = next(
                (line.get("sessionId") for line in lines if line.get("sessionId")), None
            )
            if session_id is None or session_id in excluded_ids:
                continue
            if session_id in walked_session_ids:
                continue
            walked_session_ids.add(session_id)
            merged_lines, session_copies, merge = load_session(
                session_id, loaded={jsonl_path: lines})
            if merge is not None and merged_lines:
                lines = merged_lines
            copy_dirs = {copy.parent for copy in session_copies} | {transcript_dir}
            branches_seen = {line.get("gitBranch") for line in lines if line.get("gitBranch")}
            if not (branches_seen & branches):
                continue
            if not cwd_under_any(lines, claimable_roots, claim_fences):
                continue
            timestamps = [
                moment
                for moment in (to_utc(line.get("timestamp")) for line in lines)
                if moment is not None
            ]
            if not timestamps or not in_window(min(timestamps), window):
                continue
            end_ts = max(timestamps)
            latest = end_ts if latest is None else max(latest, end_ts)
            # A delegate's transcript is part of the work: an implementer that ran for
            # four hours under a coordinator whose own last line came first would
            # otherwise bound the feature at the coordinator's instant. A delegate filed
            # under two of the session's directories is read as one (`session_subagents`).
            for agent_path, agent_lines in session_subagents(copy_dirs, session_id):
                if not agent_lines:
                    continue
                if agent_id_of(agent_path, agent_lines) in excluded_agent_ids:
                    continue
                agent_start_ts = agent_start_of(agent_lines)
                agent_end_ts = agent_end_of(agent_lines)
                if agent_start_ts is None or not in_window(agent_start_ts, window):
                    continue
                if agent_end_ts is not None:
                    latest = agent_end_ts if latest is None else max(latest, agent_end_ts)

    if latest is None:
        return None
    return latest.replace(microsecond=0) + timedelta(seconds=EVIDENCE_OFFSET_SECONDS)


def session_claim_intervals(session_id, session_start, session_branches, share_ctx, warnings):
    """The claims on one session: `{"feature": "<repo>/<slug>", "from": dt|None,
    "to": dt|None, "source": "self"|"manifest"|"ledger"}` for each, shaped to be passed
    straight to `in_window`. This capturing feature's own claim is always first (built
    from `share_ctx["window"]`, its own normalized `session_window`); the rest are sorted
    by `(from or datetime.min, feature)`.

    Three sources, in precedence order, de-duplicated by `(repo, slug)`:
      - **self** — always present.
      - **manifest** — every entry in `share_ctx["claimants"]` (the index
        `build_claimant_index` built once for this capture, over every feature README
        under any directory in `share_ctx["features_dirs"]`), other than this capture's
        own `(features_dir, slug)`, which either pins `session_id`, or shares a branch
        with `session_branches` and whose normalized window contains `session_start`;
        and which does not list `session_id` in `exclude_sessions`. Such a claim carries
        `open: True` and `provisional_to` when that feature's own `to` is still null:
        the window it is matched and split by is then the one the index derived from its
        branch evidence, not the unbounded one the manifest states.
      - **ledger** — every entry in `share_ctx["session_claims"].get(session_id)` whose
        `(repo, slug)` is not already contributed above, read from its `window` key.
        This is the only route that reaches a repo neither corpus holds a manifest for.
        A claim with no `window` at all predates recorded windows: it is read as
        unbounded (`from`/`to` both None), splitting evenly with the other claimants,
        and warned about by name.

    Nothing here reads the filesystem: the manifests were read once into the index, and
    this is the per-session filter over it.
    """
    repo = share_ctx["repo"]
    repo_name = share_ctx["repo_name"]
    slug = share_ctx["slug"]
    features_dir = share_ctx["features_dir"]
    own_window = share_ctx["window"]

    own_feature = f"{repo_name}/{slug}"
    claims = [
        {"feature": own_feature, "from": own_window["from"], "to": own_window["to"], "source": "self"}
    ]
    # Deduplicated on `claim_key`, the repo half normalised: two spellings of one origin
    # are one feature, never two claimants splitting a session with themselves.
    seen = {claim_key(repo, slug)}

    for other in share_ctx["claimants"]:
        other_slug = other["slug"]
        if other["features_dir"] == features_dir and other_slug == slug:
            continue
        if claim_key(other["repo"], other_slug) in seen:
            continue
        if session_id in other["excluded"]:
            continue
        other_window = other["window"]
        pins = session_id in other["pins"]
        shares_branch = bool(other["branches"] & session_branches)
        if not (pins or (shares_branch and in_window(session_start, other_window))):
            continue
        seen.add(claim_key(other["repo"], other_slug))
        claim = {
            "feature": f"{other['repo_name']}/{other_slug}",
            "from": other_window["from"], "to": other_window["to"],
            "source": "manifest",
        }
        # A claimant whose own `to` is still null was bounded provisionally by
        # `build_claimant_index` from its own branch evidence, or has none and is about
        # to be dropped below. Either way the record must say the bound was derived here
        # rather than stamped by that feature's close, so a reader — and
        # `annotate_corpus` — can tell the two apart later.
        if other["open"]:
            claim["open"] = True
            claim["provisional_to"] = other["provisional_to"]
        claims.append(claim)

    for claim in share_ctx["session_claims"].get(session_id) or []:
        key = claim_key(claim.get("repo"), claim.get("slug"))
        if key in seen:
            continue
        seen.add(key)
        feature = f"{claim.get('repo_name') or claim.get('repo')}/{claim.get('slug')}"
        raw_window = claim.get(LEDGER_CLAIM_WINDOW_KEY)
        if raw_window is None:
            warnings.append(
                f"session claim {feature!r} for session {session_id} carries no recorded "
                "window — it predates recorded windows, so it is read as covering the "
                "whole transcript and split evenly with the other claimants"
            )
            frm, to = None, None
        else:
            frm, to = to_utc(raw_window.get("from")), to_utc(raw_window.get("to"))
        claims.append({"feature": feature, "from": frm, "to": to, "source": "ledger"})

    # Another feature's empty window is not a claim at all, and must not be counted as
    # one. `share_owners` already refuses to pay it, but merely leaving it in the list
    # still changes the answer: `select_parent` branches on `len(intervals) <= 1`, so a
    # single malformed manifest anywhere in either corpus would flip a genuinely
    # single-claimant session onto the share path, and its one real owner would lose
    # everything past its own `to` to the unclaimed remainder. That is the silent
    # under-count the unshared path exists to avoid, arriving through a feature that
    # cannot own a second of the session. This feature's OWN claim is never dropped: it
    # is `intervals[0]` by contract, and `check_empty_window` has already warned about it
    # by the time this runs.
    kept = []
    for claim in claims[1:]:
        if is_empty_window(claim):
            if claim.get("open") and claim.get("provisional_to") is None:
                # The same drop, for the one cause that is not a malformed manifest: a
                # feature still in flight whose `branches` and `session_window` select no
                # session at all, so `last_branch_instant` found nothing to bound it by.
                # Advice about fixing `session_window` would be wrong here — the manifest
                # is exactly what `feature-start.sh` wrote.
                warnings.append(
                    f"claim {claim['feature']!r} on session {session_id} is still open "
                    "(`to` is null) and has no branch session of its own to bound it by — "
                    "open with no evidence, so it is not counted as a claimant here; it "
                    "will be once it has one, and its own capture stamps the same bound"
                )
            else:
                warnings.append(
                    f"claim {claim['feature']!r} on session {session_id} has an empty window "
                    f"(`from` {_iso_or_none(claim['from'])} is not before `to` "
                    f"{_iso_or_none(claim['to'])}) — it can own no part of any session, so it "
                    "is not counted as a claimant here; fix that feature's `session_window`"
                )
            continue
        kept.append(claim)

    rest = sorted(
        kept,
        key=lambda c: (c["from"] or datetime.min.replace(tzinfo=timezone.utc), c["feature"]),
    )
    return [claims[0]] + rest


def outside_window_cost(lines, to, as_of):
    """`(dollars, partial)` for the billable responses of one transcript dated at or
    after `to` — the part of a session that falls outside its own window.

    Priced exactly as the unclaimed remainder is: tokens summed per `(model,
    is_sidechain)` over `iter_billable_messages_at`, then `pricing.compute_cost` at the
    session's own `as_of` date. A response is dated by its FIRST line, the same instant
    the share walk owns it by, so the two answers cannot disagree about which side of the
    bound a response written across several lines fell on.

    `partial` is True when some model in that stretch has no rate, in which case the
    dollars exclude it and are a lower bound — the rule `pricing.py` states, reported
    rather than coerced to a silent zero. A response whose line carries no parseable
    timestamp is not counted as outside: an undated response cannot be shown to be past
    the bound.
    """
    tokens = {}
    for model, usage, is_sidechain, moment in iter_billable_messages_at(lines):
        if moment is None or moment < to:
            continue
        add_usage(tokens, (model, is_sidechain), usage)
    cost = 0.0
    partial = False
    for (model, _is_sidechain), bucket in tokens.items():
        priced, _rates = compute_cost(model, bucket, as_of=as_of)
        if priced is None:
            partial = True
            continue
        cost += priced
    return cost, partial


def latest_instant(lines):
    """The latest parseable timestamp in a transcript's lines, or None."""
    moments = [m for m in (to_utc(line.get("timestamp")) for line in lines) if m is not None]
    return max(moments) if moments else None


def price_session_in_window(session_id, window, projects_root=None, subagent_filter=None):
    """One session id, priced inside a window — what the orchestration capture
    (`orchestration_capture.py`) records, and the one pricing path for a session whose
    claim is a bare id and a window rather than a branch.

    Every `*/<session_id>.jsonl` under `projects_root` (default `~/.claude/projects`) is
    priced, whatever project directory it is filed under — a working directory that moves
    (or a restarted container) files the same id again — merged into one session by
    `load_session`: each distinct line once, so a session split across two files is
    priced as their sum and two overlapping copies are priced once; a warning names every
    copy merged. A response counts when its FIRST line's instant is
    inside `window` (`in_window`: half-open, `to` None meaning open) — the dating rule
    `outside_window_cost` and the share walk use. The session's own subagents
    (`<project>/<session_id>/subagents/agent-*.jsonl`, beside every copy; one agent id
    filed beside two copies is merged the same way) are priced the same way, as
    sidechain cost, and dated by their own first in-window response — unless
    `subagent_filter` is given, the coordinator capture's case
    (self/features/coordinator-cost-records/): `subagent_filter(agent_id, lines)` is called
    for each subagent with an in-window response, only those it returns True for are
    priced, and the extra key `subagents_not_priced` lists the agent ids of the rest, so the
    exclusion is visible rather than silent (a coordinator's feature delegates are claimed
    by the features they built).

    Returns a dict shaped like `planning.json`'s fields — `sessions[]`, `subagents[]`,
    `priced[]` (rows carry `session_id`, `agent_id`, `model`, `is_sidechain`, `date`,
    `tokens`, `cost_usd`, `rates_applied`), `cost_usd{main,sidechain,subagents,total,
    total_is_partial}`, `duration_s{sessions,subagents,entries_without_duration}`,
    `warnings[]` — or None when no transcript carries the id.
    """
    warnings = []
    lines, copies, merge = load_session(session_id, projects_root=projects_root,
                                        warnings=warnings)
    if not copies:
        return None
    warn_multiple_copies(warnings, session_id, merge)

    def price(entry_lines, pinned_sidechain):
        tokens, first, last = {}, None, None
        for model, usage, is_sidechain, moment in iter_billable_messages_at(entry_lines):
            if not in_window(moment, window):
                continue
            first = moment if first is None or moment < first else first
            last = moment if last is None or moment > last else last
            add_usage(tokens, (model, True if pinned_sidechain else is_sidechain), usage)
        return tokens, first, last

    rows = []
    partial = False

    def rows_of(tokens, first, agent_id):
        nonlocal partial
        as_of = first.date().isoformat()
        for (model, is_sidechain), bucket in sorted(tokens.items(), key=lambda kv: (kv[0][0], kv[0][1])):
            cost, rates_applied = compute_cost(model, bucket, as_of=as_of)
            if cost is None:
                warnings.append(f"no rate for model {model!r} ({agent_id or session_id}); excluded from cost total")
                partial = True
            rows.append({
                "session_id": session_id, "agent_id": agent_id, "model": model,
                "is_sidechain": is_sidechain, "date": as_of, "tokens": dict(bucket),
                "cost_usd": cost, "rates_applied": rates_applied,
            })

    tokens, first, last = price(lines, False)
    started = min((m for m in (to_utc(line.get("timestamp")) for line in lines) if m), default=None)
    ended = latest_instant(lines)
    first_line = lines[0] if lines else {}
    session = {
        "session_id": session_id,
        "git_branch": first_line.get("gitBranch"),
        "selected_by": "orchestration",
        "cwd": first_line.get("cwd"),
        "date": first.date().isoformat() if first else None,
        "started_at": started.isoformat() if started else None,
        "ended_at": ended.isoformat() if ended else None,
        "duration_s": duration_seconds(first, last),
    }
    if tokens:
        rows_of(tokens, first, None)
    subagents, entries_without_duration, not_priced = [], [], []
    for agent_path, agent_lines in session_subagents({copy.parent for copy in copies},
                                                     session_id, warnings):
        agent_tokens, a_first, a_last = price(agent_lines, True)
        if not agent_tokens:
            continue
        agent_id = agent_id_of(agent_path, agent_lines)
        if subagent_filter is not None and not subagent_filter(agent_id, agent_lines):
            not_priced.append(agent_id)
            continue
        rows_of(agent_tokens, a_first, agent_id)
        subagents.append({
            "agent_id": agent_id, "parent_session_id": session_id,
            "date": a_first.date().isoformat(), "started_at": a_first.isoformat(),
            "ended_at": a_last.isoformat(), "duration_s": duration_seconds(a_first, a_last),
            "selected_by": "orchestration", "cross_repo": False,
        })
    main_cost = sum(r["cost_usd"] or 0.0 for r in rows if not r["agent_id"] and not r["is_sidechain"])
    sidechain_cost = sum(r["cost_usd"] or 0.0 for r in rows if not r["agent_id"] and r["is_sidechain"])
    subagent_cost = sum(r["cost_usd"] or 0.0 for r in rows if r["agent_id"])
    if session["duration_s"] is None:
        entries_without_duration.append(session_id)
    excluded = {} if subagent_filter is None else {"subagents_not_priced": sorted(not_priced)}
    return {
        **excluded,
        "sessions": [session],
        "subagents": subagents,
        "priced": rows,
        "cost_usd": {
            "main": main_cost, "sidechain": sidechain_cost, "subagents": subagent_cost,
            "total": main_cost + sidechain_cost + subagent_cost, "total_is_partial": partial,
        },
        "duration_s": {
            "sessions": session["duration_s"] or 0,
            "subagents": sum(a["duration_s"] or 0 for a in subagents),
            "entries_without_duration": entries_without_duration,
        },
        "warnings": warnings,
    }


# Below these two together, the stretch past `to` is not a quantity worth printing and the
# warning stays qualitative. The seconds are already truncated to whole ones, so a
# threshold of 1 means "the overrun is under a second"; the dollars are a sum of priced
# responses, so `<= 0` means no billable response is out there at all. Both, not either: an
# unbilled ten-minute tail is a real overrun with no money in it, and an under-a-second one
# that cost money is real money.
NO_OUTSIDE_COST_USD = 0.0
MIN_REPORTED_OUTSIDE_SECONDS = 1


def boundary_warning(session_id, window, lines, start_ts, end_ts, shared, cut=False):
    """The `may span the window boundary` warning for a SELECTED session whose last
    instant is at or after its window's `to`, saying how much lies outside and whether it
    was counted.

    Size is the half of that disclosure that was missing. `shared-session-share`
    deliberately leaves a session with one claimant priced over its whole transcript,
    however far it outran its `to` — slicing it removes no double-count and turns a
    disclosed over-count into a silent under-count on every consuming repo — so the
    warning is the whole remedy, and "this figure includes work done after the window
    closed" without a number is not a remedy anyone can act on. Both quantities are here:
    the dollars, priced as the unclaimed remainder is, and the seconds from `to` to the
    transcript's last instant.

    Whether they were counted differs by path, so the sentence does too. Unshared, they
    are in this feature's total. Shared, the split has already excluded them from THIS
    feature — `share_owners` cannot return a claim whose window ends before the instant —
    so the same stretch is reported as not counted here. Where it went is a second
    question the warning must not prejudge: the quantity above is measured from this
    feature's own `to`, and a claimant bounded later still owns the part of it its window
    covers. Only the stretch past EVERY claimant's `to` is the unclaimed remainder, and
    chained windows — what stamping `to` from evidence exists to produce — are exactly the
    case where the two are not the same stretch.

    When there is nothing out there to measure, the sentence goes back to the qualitative
    one it replaced. The warning fires on the session's last LINE being past `to`, while
    the quantity counts billable RESPONSES at or after it, and the two are routinely out of
    step: a trailing `user` line or a `<synthetic>` notice is what a real transcript ends
    with far more often than a response, and the seconds are truncated to whole ones. Both
    zero means the session outran its window by nothing anyone is billed for, and
    "$0.0000 and 0s of it fall at or after `to`, counted in full" asserts a measurement
    of nothing where the old sentence said something true. The disclosure is the point;
    a disclosure of zero is noise, so it says only that no billable response is out there.

    `cut` is the third path (self/features/cost-capture-collisions): a PINNED session this
    feature alone claims, cut to its window. Nothing past `to` is counted here either, and
    nobody else's window can reach it, so the sentence says it went to the unclaimed
    remainder without speaking of other claimants — and never `counted in full`.
    """
    to = window["to"]
    cost, partial = outside_window_cost(lines, to, start_ts.date().isoformat())
    seconds = int((end_ts - to).total_seconds())
    prefix = (
        f"session {session_id} may span the window boundary "
        f"(window {describe_window(window)} UTC, session ends {end_ts.isoformat()})"
    )
    if cost <= NO_OUTSIDE_COST_USD and seconds < MIN_REPORTED_OUTSIDE_SECONDS:
        return f"{prefix}; no billable response of it falls at or after `to`"
    at_least = "at least " if partial else ""
    if cut:
        counted = (
            "not counted here (the session is pinned and this feature is its only "
            "claimant, so it is cut to the window: what lies past `to` is the unclaimed "
            "remainder)"
        )
    elif shared:
        counted = (
            "not counted here (the split gives each response to the claimants whose window "
            "still covers it, and only what is past every claimant's `to` to nobody, as the "
            "unclaimed remainder)"
        )
    else:
        counted = (
            "counted in full (this feature is its only claimant and selected it by branch, "
            "so the session is priced over its whole transcript)"
        )
    return f"{prefix}; {at_least}${cost:.4f} and {seconds}s of it fall at or after `to`, {counted}"


def earliest_dated_claim(intervals):
    """The claim the opening-stretch fallback pays, or `None` when no claim is dated.

    The ranking pool is every claim with a `from` whose own window is not empty
    (`is_empty_window`), ordered on `(from, feature)` — the feature name breaking a tie so
    the answer does not depend on dict or filesystem order. Split out of `share_owners`
    because `head_bound` needs the same claim and the same pool, and two spellings of
    "earliest claimant" would drift the way `is_empty_window` exists to stop.

    A claim whose own window is empty is excluded here, not merely from the `in_window`
    test in `share_owners`. Emptiness is decided by the bounds alone, so
    `check_empty_window` already promises such a feature "will capture as $0.00" — but the
    ranking orders on `from` without consulting `to`, so a backwards window with an early
    `from` would sort first and win the whole head stretch it is proven to own none of.
    That is reachable in production: a feature that pins a session by id is admitted past
    window matching entirely, so its window is never required to select anything.

    The only empty claim that reaches here is the capturing feature's **own** —
    `session_claim_intervals` drops every other feature's, since one of those left in the
    list would also miscount `len(intervals)`. The own claim cannot be dropped (it is
    `intervals[0]` by contract), so this filter is what keeps it from being paid.
    """
    dated = [
        claim for claim in intervals
        if claim["from"] is not None and not is_empty_window(claim)
    ]
    if not dated:
        return None
    return min(dated, key=lambda claim: (claim["from"], claim["feature"]))


def head_bound(intervals):
    """The earliest instant the opening-stretch fallback may pay, or `None` when the
    fallback is unbounded or there is no dated claim to rank.

    The fallback hands every instant before the earliest `from` to the earliest claimant,
    on the reasoning in `share_owners` that a session's opening is the planning that led
    to the first feature it started. That is true of minutes and false of days: session
    `2d8b1236` ran 45 hours coordinating fifteen features in three other repos before the
    first of its three agentTooling claimants opened, and the earliest of those — ahead by
    49 seconds, with a 25-minute window — was paid $50.12 of that head. So the stretch is
    bounded by the earliest claimant's OWN window length: `from - (to - from)`, i.e. an
    instant is still that claimant's planning only when it lies no further before its
    `from` than its window is long. Earlier than that nobody owns it and it falls to the
    unclaimed remainder, exactly as the tail does, disclosed with the remedy named.

    Relative and not fixed, because the head is planning for the feature that follows and
    that scales with the feature: an hour of grace pays a two-minute feature an hour it
    did not plan for, and starves a three-day one.

    `None` — an unbounded head, today's behaviour — when the earliest claimant's `to` is
    still `null`. A window with no end has no length to bound by, and a feature in flight
    is the case where the opening stretch really is its own planning. `feature-capture.sh`
    stamps `to` on the branch and the capture that follows applies the bound.

    Returned rather than applied here so that `share_owners` and `partition_seconds` can
    each ask the same question once — the dollars and the seconds are split by one rule
    written in one place, the way `is_empty_window` is shared, and cannot disagree.
    """
    earliest = earliest_dated_claim(intervals)
    if earliest is None or earliest["to"] is None:
        return None
    return earliest["from"] - (earliest["to"] - earliest["from"])


def is_unpaid_head(moment, intervals, bound=None):
    """Whether an instant nobody owns lies in the opening stretch rather than in a gap
    between windows or in the tail past every `to`.

    Asked only of instants `share_owners` returned `[]` for, and answered by the bound
    alone: below `head_bound` the fallback refused to pay, at or above it the fallback
    would have paid, so an unowned instant at or above the bound is unowned for some other
    reason. `False` when the bound is `None` — an unbounded head pays everything before
    the earliest `from`, so nothing there can be unowned, and a session with no dated claim
    has no opening stretch to speak of.

    `bound` may be passed in by a caller that has it already, so a walk over a transcript
    does not recompute the same answer once per response — except when the bound is
    itself `None`, which is indistinguishable from "not supplied" and so is recomputed
    each call. That costs one `min` over the claims and cannot change the answer (a
    `None` bound makes the predicate `False` either way), which is why the sentinel is
    left conflated rather than replaced.
    """
    if bound is None:
        bound = head_bound(intervals)
    return bound is not None and moment is not None and moment < bound


def share_owners(moment, intervals):
    """Which claims own one instant. Every claim whose window contains it; failing that,
    the earliest claim alone when the instant precedes every `from` and lies no further
    before it than `head_bound` allows, because a session's opening stretch is the
    planning that led to the first feature it started — but only for as long as that
    feature's own window is, which is what `head_bound` decides. `[]` when the instant is
    past every `to`, and `[]` equally when it is further back than the bound: both are
    owned by nobody, reported rather than dropped, and repaired the same way.

    The ranking pool, and why an empty window is kept out of it, are
    `earliest_dated_claim`'s.
    """
    owners = [claim for claim in intervals if in_window(moment, claim)]
    if owners:
        return owners
    earliest = earliest_dated_claim(intervals)
    if earliest is None or moment is None or moment >= earliest["from"]:
        return []
    bound = head_bound(intervals)
    if bound is not None and moment < bound:
        return []
    return [earliest]


def partition_seconds(start, end, intervals):
    """Split `[start, end]` among the claims by the rule `share_owners` applies to one
    instant, returning `({feature: seconds}, unclaimed_seconds, unclaimed_head_seconds)`.

    Time is apportioned because the alternative is what the ledger holds today: three
    features that took an evening, eight minutes and an afternoon, each recording one
    coordinator's whole 22.8-hour span as its own duration. The cut points are every
    claim's bounds clamped into the span, so the parts are contiguous and sum to it.

    `head_bound` is one of those cut points, for the same reason every `from` and `to` is:
    a span is judged at its lower edge, so without that edge the whole `[start, min_from)`
    stretch is decided at `start` — unowned — and the part of the head the fallback still
    pays is lost from the claimant's `duration_s` while the seconds and the dollars
    disagree about where it went. That is the `is_empty_window` pattern: the rule is
    written once and both splits consult it.

    `unclaimed_head_seconds` is the part of `unclaimed_seconds` that lies before the
    bound — the opening stretch nobody owns, as against a gap between windows or the tail
    past every `to`. It is a subset of the second figure, not a fourth part of the span,
    and it exists so the disclosure can name the head apart from the rest: the remedies
    differ, since no `to` bound widened forwards can reach backwards."""
    if start is None or end is None or end <= start:
        return {}, 0.0, 0.0
    edges = {start, end}
    for claim in intervals:
        for bound in (claim["from"], claim["to"]):
            if bound is not None and start < bound < end:
                edges.add(bound)
    head_edge = head_bound(intervals)
    if head_edge is not None and start < head_edge < end:
        edges.add(head_edge)
    ordered = sorted(edges)
    per_feature = {}
    unclaimed = 0.0
    unclaimed_head = 0.0
    for lower, upper in zip(ordered, ordered[1:]):
        seconds = (upper - lower).total_seconds()
        owners = share_owners(lower, intervals)
        if not owners:
            unclaimed += seconds
            if is_unpaid_head(lower, intervals, head_edge):
                unclaimed_head += seconds
            continue
        for claim in owners:
            per_feature[claim["feature"]] = (
                per_feature.get(claim["feature"], 0.0) + seconds / len(owners)
            )
    return per_feature, unclaimed, unclaimed_head


def pin_is_cut(start, end, intervals):
    """Whether cutting a sole claimant's session to its own claim removes anything. One
    claim's coverage — its window, and before it the opening stretch `head_bound` allows —
    is a single contiguous interval, so the session `[start, end]` lies wholly inside it
    exactly when both its first and its last instant are owned (`share_owners`). An open
    `to` with an unbounded head covers everything, and an empty own window covers nothing."""
    return not share_owners(start, intervals) or not share_owners(end, intervals)


def select_parent(
    lines, session_id, window, warnings, matched_session_ids,
    session_start, session_end, session_branch, matching_branches, totals,
    share_ctx, share_detail, pinned=False,
):
    """Decide one branch-matched session's window membership and, if selected, price it.
    Returns whether it was selected. Split out of `capture_feature` so the subagent walk
    can run for a parent this function rejected.

    Once selected, pricing goes through `session_claim_intervals`: a session with one
    claimant (itself) is billed whole into `totals`, exactly as before — unless it is
    PINNED and outruns what its claim covers (`pin_is_cut`), when it is cut like a shared
    one; a session with more claimants, or a cut pin, is walked response by response and
    billed into `totals` only for the responses this feature owns, with
    `share_detail[session_id]` left for `capture_feature` to turn into `share_basis`,
    `session_cost_usd` and the apportioned `duration_s`."""
    # Ordered as instants, not as strings. A session's *start* is what window
    # membership is decided on below, and string ordering picks the wrong line
    # as soon as the transcript mixes formats: "2026-08-21T23:00:00-04:00"
    # sorts first but is an hour later than "2026-08-22T01:00:00Z".
    timestamps = [
        moment
        for moment in (to_utc(line.get("timestamp")) for line in lines)
        if moment is not None
    ]
    if not timestamps:
        return False
    start_ts = min(timestamps)
    end_ts = max(timestamps)

    # A pin is the human's word: it is claimed whatever the window says.
    selected = pinned or in_window(start_ts, window)

    if not selected:
        frm = window["from"]
        if frm is not None and start_ts < frm and end_ts >= frm:
            warnings.append(
                f"session {session_id} may span the window boundary "
                f"(window {describe_window(window)} UTC, "
                f"session starts {start_ts.isoformat()}, "
                f"ends {end_ts.isoformat()})"
            )
        return False

    matched_session_ids.add(session_id)
    session_start[session_id] = start_ts
    session_end[session_id] = end_ts
    session_branch[session_id] = (
        next(iter(matching_branches)) if matching_branches
        else next((line.get("gitBranch") for line in lines if line.get("gitBranch")), "")
    )

    # One API response is written to the transcript as several `assistant`
    # lines — one per content block (thinking, text, each tool_use) — and every
    # one of them repeats that response's `usage` verbatim, not a running total.
    # Summing per line therefore bills the same tokens once per content block:
    # measured 2.4x-2.8x over on real sessions, with individual responses
    # repeated up to 9 times. `iter_billable_messages` bills each response once,
    # keyed on its API id, and skips locally-generated `<synthetic>` notices.
    branches_seen = {line.get("gitBranch") for line in lines if line.get("gitBranch")}
    intervals = session_claim_intervals(session_id, start_ts, branches_seen, share_ctx, warnings)

    # The sole-claimant cut (self/features/cost-capture-collisions, "The sole-claimant cut:
    # decided"): a PINNED session goes through the split whatever the number of claimants,
    # with the claim set [this feature] when nobody else claims it. A pin claims a session
    # regardless of branch, window or cwd, and the sessions it exists for — a coordinator
    # launched on `main`, a design session moved to the branch half-way — did other work
    # too; the window is the one thing the manifest says about which part was this
    # feature's. Billed whole, cloud-self-gate carried a 9.7-hour design session for a
    # 14-minute feature. A BRANCH-selected sole claimant is still billed whole: its window
    # is stamped from that same session's evidence, so a cut would remove nothing at the
    # first capture and would change every consuming repo's ordinary path for no measured
    # case. Taken only when it removes something (`pin_is_cut`), so a pin wholly inside its
    # window keeps the unshared record byte for byte.
    cut = len(intervals) <= 1 and pinned and pin_is_cut(start_ts, end_ts, intervals)
    split = len(intervals) > 1 or cut

    # After the claim set, not before it: what lies past `to` is counted on the unshared
    # path and excluded on the split one, and the warning says which — so it cannot be
    # written until the claim set and the cut are known.
    if window["to"] is not None and end_ts > window["to"]:
        warnings.append(
            boundary_warning(
                session_id, window, lines, start_ts, end_ts, shared=split, cut=cut
            )
        )

    if not split:
        # A session nobody else claims, selected by branch or pinned wholly inside its
        # window, has no double-count to remove and nothing outside its window to cut —
        # this must be byte-identical in effect to a capture that predates sharing
        # altogether.
        for model, usage, is_sidechain in iter_billable_messages(lines):
            add_usage(totals, (session_id, None, model, is_sidechain, ()), usage)
        return True

    own_feature = intervals[0]["feature"]
    session_tokens = {}
    unclaimed_tokens = {}
    # The head is priced beside the rest of the remainder, not instead of it: it goes into
    # the same `unclaimed_usd` (there is no new `planning.json` field), and these tokens
    # are a SUBSET of `unclaimed_tokens` so the sum invariants are untouched. What it buys
    # is the disclosure — the head's remedies are not the tail's, and a single figure
    # cannot say which one to reach for. Computed once per session, not per response.
    unclaimed_head_tokens = {}
    bound = head_bound(intervals)
    for model, usage, is_sidechain, moment in iter_billable_messages_at(lines):
        add_usage(session_tokens, (model, is_sidechain), usage)
        owners = share_owners(moment, intervals)
        if not owners:
            add_usage(unclaimed_tokens, (model, is_sidechain), usage)
            if is_unpaid_head(moment, intervals, bound):
                add_usage(unclaimed_head_tokens, (model, is_sidechain), usage)
            continue
        owner_features = sorted(claim["feature"] for claim in owners)
        if own_feature not in owner_features:
            continue
        add_usage(totals, (session_id, None, model, is_sidechain, tuple(owner_features)), usage)

    share_detail[session_id] = {
        "intervals": intervals,
        "session_tokens": session_tokens,
        "unclaimed_tokens": unclaimed_tokens,
        "unclaimed_head_tokens": unclaimed_head_tokens,
    }
    return True


def capture_feature(
    slug, features_dir, sessions_dir, both_corpora, recapture, force,
    dry_run=False, ignore_to=False,
):
    """Capture one feature, printing its own result line. Returns one of "captured",
    "annotated", "skipped", "refused" or "conflict" — `main` counts these and picks the
    exit code from them. "annotated" is the frozen-record path below: the record was left
    alone except for its `sessions[].also_claimed_by`, which the claims ledger changed.

    Before the walk, an unclaimed delegate whose brief names this feature is pinned
    (`auto_claim_briefed`), so it is claimed below like any pin.

    `dry_run` (`claim_check`, with `recapture` and `ignore_to`) runs the same selection and
    returns, before any record, ledger or manifest is written, a dict: `sessions` and
    `subagents` (the ids this capture would claim — a delegate the auto-claim WOULD pin
    among them), `excluded_on_branch`, `runner_ids` (the runner sessions among them),
    `window`, `repo_name`, `unreadable` (`unreadable_paths`: every transcript the walk,
    a session's other copies, a pinned session's fallback or the auto-claim met and could
    not read), `pinned_sessions` and `pinned_subagents` (the manifest's pins, the
    auto-claim's would-be pins among the second). `ignore_to` reads the window with no `to`, up to the `from`
    of a later feature chained on the same branch name — the on-branch capture's reading,
    whose `to` is re-stamped from evidence before it runs.

    A whole feature per call, including its own transcript scan: `--all` is a loop over
    this, not a shared walk. The scan is the expensive part, and the skip above it means
    a corpus-wide run scans only the features it is actually going to write.
    """
    manifest_path = Path(features_dir, slug, "README.md")
    manifest = parse_manifest(manifest_path)
    branches = manifest.get("branches", [])
    pinned_agent_ids = set(manifest.get("subagents", []) or [])
    # Top-level sessions claimed by id — the twin of a subagent pin. How a planning
    # session that began on `main` before the branch existed is attributed without
    # `main` ever appearing in `branches`.
    pinned_session_ids = set(manifest.get("sessions", []) or [])
    # Subagents this manifest disowns: children of a selected session that another
    # feature pins — the coordinator case, where the coordinator's manifest owns the
    # coordinator's context and the arm's manifest owns the architect. The parent
    # route skips them; a pin on the same id is a contradiction and is warned about.
    excluded_agent_ids = set(manifest.get("exclude_subagents", []) or [])
    window = normalize_window(manifest)
    if ignore_to:
        window["to"] = chained_successor_from(slug, features_dir, set(branches), window["from"])

    warnings = check_naive_bounds(manifest)
    warnings += check_empty_window(window)
    warnings += check_branch_overlap(both_corpora, slug, manifest)
    warnings += check_subagent_overlap(both_corpora, slug, manifest)

    output_path = Path(features_dir, slug, "planning.json")

    # Before the scan, not after: the point of the skip is that an already-frozen record
    # is not rebuilt, and reading every transcript first to then throw the result away is
    # what made the documented cadence slow enough to be run rarely and in bulk.
    prior_at, prior_total = prior_capture(output_path)
    if prior_at and not recapture:
        # Not simply "skipped" any more. A frozen record still has its shared-session
        # annotation refreshed from the claims ledger — `annotate_frozen_record`, which
        # opens no transcript and changes no figure. Without it item 3's motivating case
        # is unreachable from here at all: a corpus-wide run carries no `--recapture`, so
        # the seven features closed on 2026-09-07 would never name each other's share, and
        # the only way to get it would be a `--recapture` that rebuilds their frozen
        # dollars from transcripts that are expiring. `--annotate-frozen` is the same
        # refresh on its own, which is what `feature-capture.sh` runs.
        #
        # `register_frozen_claims` (in `main`) has already put every frozen record in
        # this run into the ledger, so what is read here is the whole run's claims and
        # not just the ones swept before this feature.
        record = load_frozen_record(output_path)
        annotated, changed = [], False
        if record is not None:
            ledger = load_ledger()
            unchecked = []
            annotated, changed = annotate_frozen_record(
                output_path, record, ledger[LEDGER_SESSIONS_KEY],
                corpus_identity(features_dir), slug, ledger[LEDGER_SEEN_KEY], unchecked,
            )
            for line in unchecked_mention_lines(unchecked):
                print(line, file=sys.stderr)
        if not changed:
            print(
                f"{slug}: already captured {prior_at}, total ${prior_total:.4f} — skipping "
                "(--recapture to rebuild it from transcripts)"
            )
        else:
            note = (
                f"annotated {len(annotated)} shared session(s)"
                if annotated else "cleared a stale shared-session annotation"
            )
            print(
                f"{slug}: already captured {prior_at}, total ${prior_total:.4f} — {note} "
                "from the claims ledger; no transcript read and no figure changed"
            )
        # An annotated session carrying no `share_basis` was frozen before the share rule
        # existed: its figure still counts that session in full, not by concurrent share.
        # The annotation only says who else claims it now; it does not, and must not,
        # touch the number. Printed on EVERY run that finds the record in that state,
        # not only on the one that changed the annotation — the annotation converges on
        # the first `--all` and the stale figure does not, so keying this off `changed`
        # asked for the repair once and then went quiet for as long as the transcript had
        # left. The `skipping` line above still means "this run wrote nothing".
        entries_by_id = {e.get("session_id"): e for e in (record or {}).get("sessions") or []}
        for session_id in annotated:
            if "share_basis" not in (entries_by_id.get(session_id) or {}):
                print(
                    f"WARN: {slug}: session {session_id} predates the share rule and "
                    "was frozen counting it in full — --recapture would rebuild it "
                    "while its transcript still exists"
                )
        # The manifest checks still run and still print. They read READMEs, not
        # transcripts, so they cost nothing here, and they are the half of this script's
        # output that stays actionable after a feature is frozen — a `to` bound missing
        # from a finished feature is worth hearing about on every pass, not only on the
        # one run that captured it. `check_unmatched_branches` is the exception and is
        # absent by construction: its evidence is the scan that did not happen.
        for warning in warnings:
            print(f"WARN: {warning}")
        # "annotated" versus "skipped" is the write, not the warning: `main` counts these
        # into the summary line a corpus-wide run ends with, and a run that wrote nothing
        # must not read as one that did.
        return "annotated" if changed else "skipped"

    # Runner-spawned exclusions (a usage.json already holds that session's cost, its
    # subagents included) are never overridable. A manual `exclude_sessions` entry drops
    # only the session's own context cost: a pin on one of its subagents is an explicit
    # claim and still wins — the coordinator case, where the parent's cost belongs to
    # the coordinator's manifest and the architect's to the feature's.
    # The one exception to "never overridable" is a COLLISION (design 2026-10-05 §4): an id
    # a usage.json names whose transcript also holds interactive lines is a coordinator a
    # runner child borrowed the id of, and the walk below keeps those lines
    # (`runner_collision`) — the usage.json still holds, and is still the only record of,
    # the headless tree's cost.
    runner_sidecars = runner_session_sidecars(both_corpora)
    runner_excluded_ids = set(runner_sidecars)
    manual_excluded_ids = set(manifest.get("exclude_sessions", []) or [])
    excluded_ids = runner_excluded_ids | manual_excluded_ids
    # Runner ids whose transcript this scan found collided; every other runner id is
    # runner-only, and its delegates are never priced here, pinned or not.
    collided_ids = set()
    # Every excluded session whose transcript sits in this repo's directories. Serialized
    # as `excluded_session_ids` — deliberately wide, and NOT evidence about any branch.
    excluded_ids_encountered = set()
    # The subset that is evidence: excluded sessions that carry one of the manifest's
    # `branches` AND passed `repo_match`. Only this set lifts the zero refusal below.
    excluded_on_branch = set()
    excluded_agent_ids_encountered = set()

    session_dir_str = str(sessions_dir)
    dir_fragment = transcript_dir_name(sessions_dir)
    # LIFECYCLE.md: the feature's worktree is `<primary>/.worktrees/<slug>`, or the legacy
    # sibling `<primary>-<slug>` for a feature started before that layout. Both are
    # derived here rather than looked up — they still resolve after the worktree is
    # removed, and there is nothing to configure — and every other feature's worktree
    # under `<primary>/.worktrees` is fenced off (`claim_roots`).
    feature_worktree_str = feature_worktree_path(session_dir_str, slug)
    legacy_worktree_str = legacy_worktree_path(session_dir_str, slug)
    claimable_roots, claim_fences = claim_roots(session_dir_str, slug, branches)

    totals = {}
    session_start = {}
    session_end = {}
    session_branch = {}
    # Where each selected session was launched, and by which route it was claimed —
    # both written to its planning.json entry so a reader can see why it is there.
    session_cwd = {}
    session_selected_by = {}
    # Sessions carrying a declared branch that were launched somewhere this feature
    # cannot claim from: cwd -> the branches seen there. The warning names them.
    launched_elsewhere = {}
    matched_session_ids = set()
    # Session ids the walk has met, so a second transcript of one id is not walked again.
    walked_session_ids = set()
    # Every session this scan can actually use, selected or not — what check_frozen_cost
    # calls recoverable. Populated only past repo_match, because that is the point the
    # scan has proved it can reach the transcript at all.
    reachable_session_ids = set()
    # The subagents this scan can reach, selected or not — the same proof point as
    # `reachable_session_ids`, for the same guard.
    reachable_agent_ids = set()
    agent_start = {}
    agent_end = {}
    agent_parent = {}
    agent_selected_by = {}
    # Pinned ids whose transcript sits under another repo's project directory.
    agent_cross_repo = set()
    # What each pinned subagent's brief says it is for, for the header check.
    agent_briefs = {}
    # Every branch name seen anywhere in this repo's transcript dirs, for the
    # does-this-name-even-exist check. Deliberately wider than `reachable`: a name is
    # not a typo just because its sessions were filtered out.
    branches_seen_anywhere = set()

    # Read once, before the walk: the share needs every other feature's claims on a
    # session this scan is about to select, and both halves of the ledger are needed
    # before the record is written — the sessions section for the share and the
    # annotation below, the subagents section for the refusal further down.
    # Which repo this FEATURE belongs to, not which one the session ran in: it is the
    # `repo` half of every ledger claim written below — subagent and session alike — and
    # of `share_ctx`, so it has to be the identity `build_claimant_index` gives the same
    # corpus, or the feature deduplicates against nothing. `sessions_dir` still answers
    # where the transcripts are; it does not answer who owns them.
    repo = corpus_identity(features_dir)
    repo_name = repo_display_name(repo)
    ledger = load_ledger()
    claims = ledger[LEDGER_SUBAGENTS_KEY]
    session_claims = ledger[LEDGER_SESSIONS_KEY]
    # Delegates another feature pins, and the feature that pins each: a parent-selected one
    # in this set YIELDS rather than being claimed here (the parent arm below). Read once,
    # from this corpus's copies and the ledger — see `other_feature_pins`.
    other_pins = other_feature_pins(features_dir, slug, repo, repo_name, claims)
    # agent_id -> "<repo_name>/<slug>" of the feature it yielded to; `yielded_agent_ids`.
    yielded = {}
    share_ctx = {
        "repo": repo,
        "repo_name": repo_name,
        "slug": slug,
        "features_dir": features_dir,
        "features_dirs": both_corpora,
        "window": window,
        "session_claims": session_claims,
        # Both corpora's manifests, read once. `session_claim_intervals` filters this in
        # memory for every session `select_parent` selects; before the index it re-globbed
        # and re-parsed every README, and re-ran `corpus_identity`, on each of those calls.
        # `sessions_dir` is what bounds an open co-claimant by its own branch evidence,
        # and this feature is exempt from that: its own `to` was stamped from the same
        # evidence moments ago, by `feature-capture.sh`.
        "claimants": build_claimant_index(
            both_corpora, sessions_dir, capturing=(features_dir, slug)
        ),
    }
    # session_id -> {"intervals", "session_tokens", "unclaimed_tokens"} for every
    # multiply-claimed session `select_parent` selects, and every pinned sole-claimant one
    # it cuts to its window — absent for any other session with one claimant, which is
    # priced exactly as before.
    share_detail = {}

    for transcript_dir in find_transcript_dirs(sessions_dir):
        for jsonl_path in sorted(transcript_dir.glob("*.jsonl")):
            lines = read_transcript_copy(jsonl_path, warnings)
            if not lines:
                continue

            branches_seen ={line.get("gitBranch") for line in lines if line.get("gitBranch")}
            branches_seen_anywhere |= branches_seen

            session_id = next(
                (line.get("sessionId") for line in lines if line.get("sessionId")),
                None,
            )
            if session_id is None:
                continue

            # One session, one pricing: its id may have transcripts under several project
            # directories (a working directory that moved) — a split, each copy holding a
            # stretch, or an overlap, the later holding the whole again. The first copy met
            # stands for all of them: it is replaced by every copy merged, each distinct
            # line once (`load_session`), and the others are passed over.
            if session_id in walked_session_ids:
                continue
            walked_session_ids.add(session_id)
            merged_lines, session_copies, session_merge = load_session(
                session_id, warnings=warnings, loaded={jsonl_path: lines})
            if session_merge is not None and merged_lines:
                lines = merged_lines
                branches_seen = {line.get("gitBranch") for line in lines if line.get("gitBranch")}
                branches_seen_anywhere |= branches_seen
            copy_dirs = {copy.parent for copy in session_copies} | {transcript_dir}

            # A runner id whose transcript also holds interactive lines is a COLLISION: a
            # runner child that borrowed this session's id (design 2026-10-05 §4). From here
            # on the session is its interactive lines alone — selected, priced and timed as
            # any session would be — and `collision_flags` is kept to tell its delegates'
            # spawning trees apart below. A runner id that does not collide is excluded
            # exactly as before.
            collision_flags = None
            all_lines = lines
            if session_id in runner_excluded_ids:
                collision = runner_collision(lines)
                if collision is not None:
                    lines, collision_flags = collision
                    collided_ids.add(session_id)
                    warnings.append(collision_warning(
                        session_id, runner_sidecars[session_id], len(all_lines) - len(lines)
                    ))
                    branches_seen = {line.get("gitBranch") for line in lines if line.get("gitBranch")}

            session_pinned = session_id in pinned_session_ids
            pins_only = False
            # Hoisted above the exclusion branch so an excluded session can be judged on
            # the same two terms the selection path uses below.
            first_cwd = next(
                (line.get("cwd") for line in lines if isinstance(line.get("cwd"), str)), ""
            )
            repo_match = session_pinned or cwd_under_any(lines, claimable_roots, claim_fences)
            runner_only = session_id in runner_excluded_ids and session_id not in collided_ids
            if runner_only or session_id in manual_excluded_ids:
                excluded_ids_encountered.add(session_id)
                # The evidenced zero rests on this narrower set, not on the wide one: an
                # excluded session only confirms the branch name when it actually carries
                # one of the declared branches (the same `branches_seen & set(branches)`
                # test the selection path makes) and was launched somewhere this feature
                # can claim from. A session carrying the branch from a directory it cannot
                # claim is the `launched_elsewhere` cause the refusal already names, so
                # counting it as evidence would trade one silent zero for another.
                if repo_match and (branches_seen & set(branches)):
                    excluded_on_branch.add(session_id)
                if runner_only:
                    if session_pinned:
                        warnings.append(
                            f"session {session_id!r} is pinned in `sessions` but is a runner "
                            "session whose cost a usage.json already holds — the pin is ignored"
                        )
                    continue
                # A manual exclusion of a pinned session: the pin wins (warned about below,
                # from the manifest alone, so it fires wherever the transcript sits).
                if not session_pinned:
                    if not pinned_agent_ids:
                        continue
                    pins_only = True

            if not repo_match:
                # A declared branch seen from a directory this feature cannot claim from —
                # another feature's worktree, nested under `<primary>/.worktrees` or a
                # legacy sibling — is the case the naming rule exists for. Remembered so the warning can say where it was seen.
                seen_here = branches_seen & set(branches)
                if seen_here:
                    launched_elsewhere.setdefault(first_cwd, set()).update(seen_here)
                continue

            # A parent that is not selected — wrong branch, outside the window, manually
            # excluded — still has its subagents walked below, because a pinned subagent
            # is claimed on its own id and its parent's branch is usually `main`. So the
            # parent path sets a flag rather than `continue`-ing past the subagent walk.
            parent_selected = False
            matching_branches = branches_seen & set(branches)
            if pins_only:
                matching_branches = set()
            else:
                reachable_session_ids.add(session_id)
            if session_pinned or matching_branches:
                parent_selected = select_parent(
                    lines, session_id, window, warnings, matched_session_ids,
                    session_start, session_end, session_branch, matching_branches, totals,
                    share_ctx, share_detail, pinned=session_pinned,
                )
                if parent_selected:
                    session_selected_by[session_id] = "pinned" if session_pinned else "branch"
                    session_cwd[session_id] = first_cwd
                    warn_multiple_copies(warnings, session_id, session_merge)

            # Each delegate once across the session's directories: one filed under two of
            # them (the working directory moved while it ran) is its copies merged, so a
            # split is priced as its sum (`session_subagents`)
            for agent_path, agent_lines in session_subagents(copy_dirs, session_id, warnings):
                if not agent_lines:
                    continue
                agent_id = agent_id_of(agent_path, agent_lines)
                reachable_agent_ids.add(agent_id)
                # A resumed session re-files its subagents under the new session id, so
                # one transcript can sit under two parents. Price an id once.
                if agent_id in agent_start:
                    continue
                agent_start_ts = agent_start_of(agent_lines)
                if agent_start_ts is None:
                    continue
                # A delegate of a collided session belongs to the tree that spawned it: the
                # runner's is in the sidecar's `total_cost_usd` already and is never priced
                # here, pin or no pin; the coordinator's goes through the ordinary routes
                # below; and one whose spawning tree cannot be told is treated as the
                # coordinator's and said so — a disclosed possible double count, never a
                # silent loss.
                spawned_by = None
                if collision_flags is not None:
                    spawned_by = spawning_tree(agent_path, agent_id, all_lines, collision_flags)
                    if spawned_by is True:
                        if agent_id in pinned_agent_ids:
                            warnings.append(runner_spawned_pin_warning(agent_id, session_id))
                        continue
                if agent_id in pinned_agent_ids:
                    selected_by = SELECTED_BY_PINNED
                    agent_briefs[agent_id] = brief_feature_of(agent_lines)
                elif agent_id in excluded_agent_ids:
                    excluded_agent_ids_encountered.add(agent_id)
                    continue
                elif parent_selected and in_window(agent_start_ts, window):
                    # The yield rule: a delegate this feature would claim only through its
                    # parent, and that another feature PINS, is that feature's. Its own pin
                    # and `exclude_subagents` are judged first, above, and unchanged. It is
                    # already in `reachable_agent_ids`, so a recapture that newly yields a
                    # delegate the last capture priced is not "lost" to check_frozen_cost.
                    if agent_id in other_pins:
                        yielded[agent_id] = other_pins[agent_id]
                        continue
                    selected_by = SELECTED_BY_PARENT
                else:
                    continue
                if collision_flags is not None and spawned_by is None:
                    warnings.append(untold_spawner_warning(agent_id, session_id))
                agent_start[agent_id] = agent_start_ts
                agent_end[agent_id] = agent_end_of(agent_lines)
                agent_parent[agent_id] = session_id
                agent_selected_by[agent_id] = selected_by
                price_subagent(totals, session_id, agent_id, agent_lines)

    # A delegate whose brief names this feature and that nobody claims is pinned now, by
    # manifest.py's own writer, and then claimed by the pin fallback below like any other
    # pin — or, on a dry run, counted as if it were (self/features/delegate-cost-claims/).
    # After the walk, not before it: a delegate of a parent the walk selected is claimed
    # already, and one of a runner-only session is in that runner's usage.json, so
    # neither is pinned. The walk saw a newly pinned id unpinned, so it is taken out of
    # `reachable_agent_ids` for the fallback to find and price it.
    auto_claimed = set(auto_claim_briefed(
        features_dir, sessions_dir, slug, manifest, dry_run=dry_run,
        runner_ids=runner_excluded_ids - collided_ids,
        priced_by_parent={
            agent_id: agent_parent[agent_id] for agent_id in agent_start
            if agent_selected_by.get(agent_id) == SELECTED_BY_PARENT
        },
        warnings=warnings,
    ))
    pinned_agent_ids |= auto_claimed
    reachable_agent_ids -= auto_claimed

    # A pin the walk above did not reach is looked for EVERYWHERE, this repo's directories
    # included (design 2026-10-05 §4, rule 3): the transcript is filed under the *parent's*
    # cwd, and the parent was a coordinator in another repo — or sits in this repo's own
    # directories where the walk never reached its subagents (a cwd this feature cannot
    # claim from, another feature's worktree). Skipping this repo's directories here, as
    # this once did, lost such a pin outright. What is still never priced is a delegate of
    # a runner-only session: its sidecar's `total_cost_usd` includes it. Pins only —
    # nothing is parent-selected this way. A hit's parent is judged from its own transcript
    # (`fallback_parent_collision`), the main walk's collision rule and spawning-tree
    # attribution applied again here, so the order of the two fallbacks cannot matter.
    this_repo_dirs = set(find_transcript_dirs(sessions_dir))
    for agent_id in sorted(pinned_agent_ids - reachable_agent_ids):
        found = find_pinned_anywhere(agent_id, runner_excluded_ids)
        if found is None:
            continue
        agent_path, parent_collision = found
        # Unreadable, it is skipped with a warning (and the claim check stops on it: the
        # pin claims it) rather than crashing the capture.
        agent_lines = read_transcript_copy(agent_path, warnings)
        if agent_lines is None:
            continue
        agent_start_ts = agent_start_of(agent_lines)
        if agent_start_ts is None:
            continue
        parent_id = next(
            (line.get("sessionId") for line in agent_lines if line.get("sessionId")),
            agent_path.parent.parent.name,
        )
        reachable_agent_ids.add(agent_id)
        if parent_collision is not None:
            parent_lines, parent_flags = parent_collision
            spawned_by = spawning_tree(agent_path, agent_id, parent_lines, parent_flags)
            if spawned_by is True:
                warnings.append(runner_spawned_pin_warning(agent_id, parent_id))
                continue
            if spawned_by is None:
                warnings.append(untold_spawner_warning(agent_id, parent_id))
        # `cross_repo` keeps its meaning: filed under ANOTHER repo's project directory.
        if agent_path.parents[2] not in this_repo_dirs:
            agent_cross_repo.add(agent_id)
        agent_start[agent_id] = agent_start_ts
        agent_end[agent_id] = agent_end_of(agent_lines)
        agent_parent[agent_id] = parent_id
        agent_selected_by[agent_id] = "pinned"
        agent_briefs[agent_id] = brief_feature_of(agent_lines)
        price_subagent(totals, parent_id, agent_id, agent_lines)

    # A pinned session none of this repo's directories carry — launched in another
    # checkout, on whatever branch, before this feature existed — is looked for
    # everywhere else and claimed on its id alone, window and cwd notwithstanding.
    for session_id in sorted(pinned_session_ids - matched_session_ids):
        lines, _session_copies, session_merge = load_session(session_id, skip_dirs=this_repo_dirs,
                                                             warnings=warnings)
        if not lines:
            continue
        # The same collision rule as the walk above: a runner id is passed over unless its
        # transcript also holds interactive lines, and then only those are claimed.
        if session_id in runner_excluded_ids:
            collision = runner_collision(lines)
            if collision is None:
                continue
            kept, _flags = collision
            collided_ids.add(session_id)
            warnings.append(collision_warning(
                session_id, runner_sidecars[session_id], len(lines) - len(kept)
            ))
            lines = kept
        reachable_session_ids.add(session_id)
        if select_parent(
            lines, session_id, window, warnings, matched_session_ids,
            session_start, session_end, session_branch, set(), totals,
            share_ctx, share_detail, pinned=True,
        ):
            session_selected_by[session_id] = "pinned"
            session_cwd[session_id] = next(
                (line.get("cwd") for line in lines if isinstance(line.get("cwd"), str)), ""
            )
            warn_multiple_copies(warnings, session_id, session_merge)

    # A cross-repo id priced last time and unpinned since is not *gone*: the guard
    # below reads "unreachable" as "expired", so prove the transcript is still on disk
    # before it looks. Nothing is priced here — an unpinned id earns nothing.
    for agent_id in prior_cross_repo_ids(output_path) - reachable_agent_ids:
        if find_pinned_elsewhere(agent_id, this_repo_dirs) is not None:
            reachable_agent_ids.add(agent_id)

    warnings += check_unmatched_branches(branches, branches_seen_anywhere, feature_worktree_str)
    for cwd, seen_branches in sorted(launched_elsewhere.items()):
        warnings.append(
            f"session(s) carrying branch(es) {sorted(seen_branches)} were launched from "
            f"{cwd!r}, which this feature cannot claim from: that is the primary checkout "
            f"{session_dir_str!r} outside {claim_fences[0]!r} (other features' worktrees), "
            f"this feature's worktree {feature_worktree_str!r}, and its legacy sibling "
            f"{legacy_worktree_str!r}, and the harness tree of each of its branches "
            f"{[harness_tree_path(session_dir_str, b) for b in sorted(set(branches))]!r} — "
            "launch the coordinator inside the feature worktree, "
            "or pin each session id in the manifest's `sessions`"
        )
    for session_id in sorted(pinned_session_ids - reachable_session_ids):
        warnings.append(
            f"pinned session {session_id!r} matched no transcript under ~/.claude/projects/ "
            "— the id is wrong, or the transcript has aged out"
        )
    for session_id in sorted(pinned_session_ids & set(manifest.get("exclude_sessions") or [])):
        warnings.append(
            f"session {session_id!r} is both pinned and in exclude_sessions — the pin wins; "
            "drop one of them"
        )
    warnings += check_unmatched_subagents(pinned_agent_ids, reachable_agent_ids)
    warnings += check_brief_headers(agent_briefs, repo_name, slug)
    for agent_id in sorted(pinned_agent_ids & excluded_agent_ids):
        warnings.append(
            f"subagent {agent_id!r} is both pinned and in exclude_subagents — the pin "
            "wins; drop one of them"
        )

    # `started_at`/`ended_at`/`duration_s` are the transcript's first and last instants
    # and the seconds between — a span, with the caveat `duration_seconds` states.
    sessions = []
    for sid in sorted(matched_session_ids):
        entry = {
            "session_id": sid,
            "git_branch": session_branch[sid],
            "selected_by": session_selected_by.get(sid, "branch"),
            "cwd": session_cwd.get(sid),
            "date": session_start[sid].date().isoformat(),
            "started_at": session_start[sid].isoformat(),
            "ended_at": session_end[sid].isoformat(),
            "duration_s": duration_seconds(session_start[sid], session_end[sid]),
        }
        # Present only when some other feature's capture already claimed this session —
        # a coordinator that spans features, which is not refused (see
        # `other_session_claimants`) but must not be quoted as this feature's cost alone.
        # Absent otherwise, so an ordinary feature's planning.json is unchanged.
        also_claimed_by = other_session_claimants(session_claims, sid, repo, slug)
        if also_claimed_by:
            entry["also_claimed_by"] = also_claimed_by
        sessions.append(entry)

    subagents = [
        {
            "agent_id": agent_id,
            "parent_session_id": agent_parent[agent_id],
            "date": agent_start[agent_id].date().isoformat(),
            "started_at": agent_start[agent_id].isoformat(),
            "ended_at": agent_end[agent_id].isoformat() if agent_end.get(agent_id) else None,
            "duration_s": duration_seconds(agent_start[agent_id], agent_end.get(agent_id)),
            "selected_by": agent_selected_by[agent_id],
            "cross_repo": agent_id in agent_cross_repo,
        }
        for agent_id in sorted(agent_start)
    ]

    own_feature = f"{repo_name}/{slug}"
    priced = []
    total_is_partial = False
    for key in sorted(totals.keys(), key=lambda k: (k[0], k[1] or "", k[2], k[3], k[4])):
        session_id, agent_id, model, is_sidechain, refs = key
        tokens = totals[key]
        # A subagent is dated by its own start, not its parent's: a four-day coordinator
        # spawns architects on every one of those days, and the rate tier is per day.
        started = agent_start[agent_id] if agent_id else session_start[session_id]
        ended = agent_end.get(agent_id) if agent_id else session_end[session_id]
        as_of = started.date().isoformat()
        cost, rates_applied = compute_cost(model, tokens, as_of=as_of)
        if cost is None:
            where = f"subagent {agent_id} of session {session_id}" if agent_id else f"session {session_id}"
            warnings.append(f"no rate for model {model!r} ({where}); excluded from cost total")
            total_is_partial = True
        row = {
            "session_id": session_id,
            "agent_id": agent_id,
            "model": model,
            "is_sidechain": is_sidechain,
            "date": as_of,
            "duration_s": duration_seconds(started, ended),
            "tokens": dict(tokens),
            "cost_usd": cost,
            "rates_applied": rates_applied,
        }
        # A response with more than one owner carries only this feature's share here —
        # divided, so cost_usd.main/.sidechain/.total and every downstream sum
        # (report.py's roll-up, frozen_session_costs) are already right without being
        # touched — alongside the undivided full_cost_usd, the share fraction, and who
        # else it is shared with. A row with one ref (an unshared session, or the head
        # or tail of a shared one this feature owns alone) or none (a subagent) gains
        # none of these. `cost` is never divided when it is None — an unpriced row
        # stays unpriced exactly as today.
        if cost is not None and len(refs) > 1:
            row["full_cost_usd"] = cost
            row["cost_usd"] = cost / len(refs)
            row["share"] = 1 / len(refs)
            row["shared_with"] = sorted(f for f in refs if f != own_feature)
        priced.append(row)

    # session_id -> this feature's own share of that session's cost, from the rows just
    # priced above (a subagent's cost is excluded, same as `frozen_session_costs` below).
    # Used to fill in the shared-session fields on `sessions[]` and the warning naming
    # this feature's share — the session's own (undivided) cost is priced separately,
    # from `share_detail`, since these divided rows do not sum back to it.
    session_share_cost = {}
    for row in priced:
        if row["agent_id"]:
            continue
        session_share_cost[row["session_id"]] = (
            session_share_cost.get(row["session_id"], 0.0) + (row["cost_usd"] or 0.0)
        )

    # Which claimants had no stamped `to` when this record was frozen — filled in by the
    # loop below from the claims it actually split against, and written to the record so
    # it says on its face that some of its bounds were derived rather than stamped.
    open_claimant_features = set()

    for entry in sessions:
        sid = entry.get("session_id")
        detail = share_detail.get(sid) if sid else None
        if detail is None:
            continue
        intervals = detail["intervals"]
        as_of = session_start[sid].date().isoformat()

        session_cost = 0.0
        for (model, is_sidechain), tokens in detail["session_tokens"].items():
            cost, _rates = compute_cost(model, tokens, as_of=as_of)
            if cost is None:
                warnings.append(
                    f"no rate for model {model!r} (session {sid}'s own undivided cost); "
                    "session_cost_usd excludes those tokens and is a lower bound"
                )
                continue
            session_cost += cost

        unclaimed_cost = 0.0
        for (model, is_sidechain), tokens in detail["unclaimed_tokens"].items():
            cost, _rates = compute_cost(model, tokens, as_of=as_of)
            if cost is None:
                warnings.append(
                    f"no rate for model {model!r} (session {sid}'s unclaimed remainder); "
                    "unclaimed_usd excludes those tokens and is a lower bound"
                )
                continue
            unclaimed_cost += cost

        # The head's own dollars, for the disclosure below. No warning of its own on an
        # unpriced model: these tokens are a SUBSET of the remainder's, so the loop above
        # has already said that model has no rate and that the figure is a lower bound —
        # a second copy of the same sentence would say nothing new, and both figures are
        # then lower bounds together.
        unclaimed_head_cost = 0.0
        for (model, is_sidechain), tokens in detail["unclaimed_head_tokens"].items():
            cost, _rates = compute_cost(model, tokens, as_of=as_of)
            if cost is None:
                continue
            unclaimed_head_cost += cost

        share_basis = []
        for claim in intervals:
            basis = {
                "feature": claim["feature"],
                "from": _iso_or_none(claim["from"]),
                "to": _iso_or_none(claim["to"]),
                "source": claim["source"],
            }
            # A co-claimant that had not been captured yet when this record was frozen.
            # `to` is the bound derived from its own branch evidence and `provisional_to`
            # repeats it under a name that says so, which is what `annotate_corpus`
            # compares against the bound that feature's close eventually stamps. Absent
            # on every other claim, so a record with no open co-claimant is unchanged.
            if claim.get("open"):
                basis["open"] = True
                basis["provisional_to"] = _iso_or_none(claim["provisional_to"])
                open_claimant_features.add(claim["feature"])
            share_basis.append(basis)
        entry["share_basis"] = share_basis
        entry["session_cost_usd"] = session_cost
        entry["session_duration_s"] = duration_seconds(session_start[sid], session_end[sid])
        # This feature's SHARE of the span, replacing the whole-span default set above —
        # started_at/ended_at are left untouched, since they are the transcript's own
        # bounds and only duration_s is apportioned.
        per_feature_seconds, unclaimed_seconds, unclaimed_head_seconds = partition_seconds(
            session_start[sid], session_end[sid], intervals
        )
        entry["duration_s"] = int(per_feature_seconds.get(own_feature, 0.0))
        if unclaimed_cost:
            entry["unclaimed_usd"] = unclaimed_cost
        # Gated on the seconds, NOT on the dollars. The two are not the same condition:
        # a session whose last line is non-billable — a user message, a tool result, a
        # `<synthetic>` notice — past every claimant's `to` has unclaimed *time* and no
        # unclaimed *cost*. Keyed off the dollars, that session's claimants' duration_s
        # would silently fail to sum to session_duration_s with nothing in the record or
        # on stdout saying where the difference went, and no field to read it from.
        if unclaimed_seconds:
            entry["unclaimed_duration_s"] = int(unclaimed_seconds)

        other_features = sorted(c["feature"] for c in intervals if c["feature"] != own_feature)
        own_share_cost = session_share_cost.get(sid, 0.0)
        if other_features:
            warnings.append(
                f"session {sid} is shared by {len(intervals)} claimant(s); this feature's "
                f"share is ${own_share_cost:.4f} of the session's own ${session_cost:.4f}, "
                f"the rest going to {', '.join(other_features)}"
            )
        else:
            # The sole-claimant cut: nobody to share with, so nothing here may call it a
            # share — the part outside the window is the unclaimed remainder below.
            warnings.append(
                f"session {sid} is pinned and claimed by this feature alone, so it is cut "
                f"to the window: this feature's part is ${own_share_cost:.4f} of the "
                f"session's own ${session_cost:.4f}"
            )
        # Either quantity is worth reporting on its own: unclaimed time with no unclaimed
        # dollars still means a stretch of the session belongs to nobody, and the advice
        # for repairing it is the same.
        # Two sentences for two remedies. Everything past every claimant's `to` — and
        # everything in a gap between two windows — is repaired by widening a `to` bound
        # forwards or by pinning the session, which is what this warning has always said.
        # A head is not reachable that way at all: it lies BEFORE the earliest `from`, so
        # no `to` can grow to cover it, and `from` has no `set-window-to` to move it with
        # (`analysis/manifest.py` only ever moves `to`, and only inwards). Said with one
        # figure, the reader reaches for the remedy that cannot work. So the head is named
        # with its own dollars and seconds whenever there is one, and the sentence for a
        # remainder that is all tail is left exactly as it was.
        if unclaimed_head_cost or unclaimed_head_seconds:
            rest_cost = unclaimed_cost - unclaimed_head_cost
            rest_seconds = unclaimed_seconds - unclaimed_head_seconds
            # A remainder that is ALL head has no rest to name — the mirror of the
            # tail-only case above, and not a rare one: one claimant whose window covers
            # the session's last instant leaves no tail, and a single claimant leaves no
            # gap between windows either. Said anyway, the sentence reads "and $0.0000
            # (0s) is the rest" and then hands the reader the `to`-widening remedy for
            # exactly nothing — the one remedy that provably cannot reach a head, since
            # no `to` grows backwards. So the clause and its sentence go together, and
            # with nothing to contrast the head against, its own remedy stops being
            # introduced as "For the head".
            rest_clause = ""
            rest_remedy = ""
            if rest_cost or rest_seconds:
                rest_clause = f" — and ${rest_cost:.4f} ({rest_seconds:.0f}s) is the rest"
                rest_remedy = (
                    ". For the rest, widen a claimant's `to` bound, or pin the session "
                    "to the feature it belongs to, to have it counted"
                )
            head_remedy_lead = "For the head, pin" if rest_clause else "Pin"
            # The head's second remedy has a tool now (design §4). Naming it with the
            # session id and the instant to move to is the whole of the repair: the head
            # begins at the session's own first instant, which is also the earliest
            # instant `set-window-from` will accept for this session, so the command
            # printed here is the one that covers the whole of it. Said as "by hand" it
            # asked for the one edit every manifest says not to make.
            earliest = earliest_dated_claim(intervals)
            earliest_slug = earliest["feature"].split("/")[-1] if earliest else slug
            head_from = _iso_or_none(session_start[sid])
            warnings.append(
                f"session {sid} has ${unclaimed_cost:.4f} ({unclaimed_seconds:.0f}s) "
                f"unclaimed by any feature, of which ${unclaimed_head_cost:.4f} "
                f"({unclaimed_head_seconds:.0f}s) is the opening stretch — further before "
                "the earliest claimant's `from` than that claimant's own window is long"
                f"{rest_clause}. {head_remedy_lead} the session to the feature that "
                "planning belongs to, or move the earliest claimant's `from` back over it: "
                f"manifest.py [--self] {earliest_slug} set-window-from {head_from} "
                f"--session {sid}{rest_remedy}"
            )
        elif unclaimed_cost or unclaimed_seconds:
            warnings.append(
                f"session {sid} has ${unclaimed_cost:.4f} ({unclaimed_seconds:.0f}s) "
                "unclaimed by any feature — widen a claimant's `to` bound, or pin the "
                "session to the feature it belongs to, to have it counted"
            )

    # The merge. The committed record is the baseline: every row this scan reached is
    # re-priced above, and every priced row it could not reach — the previous round's
    # container in the cloud, an expired transcript on a laptop — is kept from the record,
    # stamped with the capture that originally priced it. A deselected-but-reachable
    # session and a session a usage.json has since claimed are not in `lost`, so a
    # manifest correction still takes effect. Only `--force` throws the record away and
    # rebuilds from what this scan reaches; there is no refusal here any more, because a
    # merge cannot lower the figure to zero and so has nothing to protect.
    lost, _prior_total = check_frozen_cost(
        output_path, reachable_session_ids, excluded_ids, reachable_agent_ids
    )
    carried_from = None
    if lost and not force:
        carried_from, c_sessions, c_subagents, c_priced = carry_lost_entries(output_path, lost)
        sessions += c_sessions
        subagents += c_subagents
        priced += c_priced
        for entry in c_subagents:
            agent_selected_by[entry["agent_id"]] = entry.get("selected_by", "pinned")
        for entry in c_sessions:
            session_selected_by.setdefault(entry["session_id"], entry.get("selected_by", "branch"))
        stamps = carried_stamps([*c_sessions, *c_subagents])
        warnings.append(
            f"{len(lost)} entr{'y' if len(lost) == 1 else 'ies'} carried forward from the "
            f"committed planning.json — this scan cannot reach their transcripts, so each "
            f"keeps the figure of the capture that priced it "
            f"({', '.join(stamps)}): {', '.join(lost)}. --force rebuilds without them"
        )

    main_cost = sum(
        (p["cost_usd"] for p in priced if not p["is_sidechain"] and p["cost_usd"] is not None),
        0.0,
    )
    sidechain_cost = sum(
        (p["cost_usd"] for p in priced if p["is_sidechain"] and p["cost_usd"] is not None),
        0.0,
    )
    # The part of `sidechain` that came from subagent transcript files rather than
    # inline sidechain messages — reported separately because it is the figure the
    # delegation-tier comparison needs, and it was invisible before this scan read them.
    subagent_cost = sum(
        (p["cost_usd"] for p in priced if p["agent_id"] and p["cost_usd"] is not None),
        0.0,
    )
    total_cost = main_cost + sidechain_cost

    # Summed over the entries above, carried ones included, so a re-capture that kept an
    # old entry counts its time exactly as it counts its cost. An entry captured before
    # this field existed has none and contributes nothing — the figure is then a lower
    # bound, exactly like a partial cost total, and `sessions_without_duration` says so.
    sessions_duration = sum((e.get("duration_s") or 0) for e in sessions)
    subagents_duration = sum((e.get("duration_s") or 0) for e in subagents)
    without_duration = sorted(
        e.get("session_id") or e.get("agent_id")
        for e in [*sessions, *subagents]
        if e.get("duration_s") is None
    )

    live_models = [row["model"] for row in priced if is_live(row.get("rates_applied"))]
    if live_models:
        warnings.append(live_price_warning(live_models))

    if is_rates_stale():
        warnings.append(
            f"rate history is stale (checked {RATES_VERIFIED}); refresh "
            f"analysis/{HISTORY_FILENAME} with analysis/refresh_rates.py in an "
            f"agentTooling self feature"
        )

    data = {
        "slug": slug,
        "captured_at": datetime.now(timezone.utc).isoformat(),
        "manifest_branches": branches,
        "manifest_subagents": sorted(pinned_agent_ids),
        "sessions": sessions,
        "subagents": subagents,
        # The co-claimants that were still in flight when this record was frozen, as
        # `<repo>/<slug>`. Their `to` in `share_basis` is `provisional_to`, derived here
        # from their own branch evidence by the function their close will call; if that
        # close stamps a different bound, this feature's share moved and `annotate_corpus`
        # says so at the next capture. Empty on a record no open claimant touched.
        "open_claimants": sorted(open_claimant_features),
        "excluded_session_ids": sorted(excluded_ids_encountered),
        "excluded_agent_ids": sorted(excluded_agent_ids_encountered),
        # Parent-selected delegates left to the feature that pins them — present always,
        # `[]` when none, so a reader can tell "nothing yielded" from "predates the rule".
        "yielded_agent_ids": [
            {"agent_id": agent_id, "to": to} for agent_id, to in sorted(yielded.items())
        ],
        "priced": priced,
        "cost_usd": {
            "main": main_cost,
            "sidechain": sidechain_cost,
            "subagents": subagent_cost,
            "total": total_cost,
            "total_is_partial": total_is_partial,
        },
        # Kept as two figures, never one: a subagent's span is its working time, a
        # session's span is a span (see `duration_seconds`). report.py's Time table
        # shows both rows and lets the reader weigh them.
        "duration_s": {
            "sessions": sessions_duration,
            "subagents": subagents_duration,
            "entries_without_duration": without_duration,
        },
        "rates_source": f"agentTooling/analysis/{HISTORY_FILENAME} checked={RATES_VERIFIED}",
        "warnings": warnings,
    }
    # The earliest stamp among the carried rows, so the record says on its face how far
    # back the oldest part of its figure was measured; absent when every row is this
    # scan's own.
    if carried_from:
        data["carried_from"] = carried_from
    # Why the close was let through with this build unclaimed (`feature-close.sh
    # --allow-unclaimed`, written to the fence by `manifest.py allow-unclaimed`): the record
    # carries the reason, and report.py prints it. Absent otherwise.
    if manifest.get(ALLOW_UNCLAIMED_KEY):
        data[ALLOW_UNCLAIMED_KEY] = manifest[ALLOW_UNCLAIMED_KEY]

    # The close's question stops here, having written nothing (`claim_check`).
    if dry_run:
        return {
            "sessions": [entry["session_id"] for entry in sessions],
            "subagents": [entry["agent_id"] for entry in subagents],
            "excluded_on_branch": sorted(excluded_on_branch),
            "runner_ids": runner_excluded_ids,
            "window": window,
            "repo_name": repo_name,
            "unreadable": unreadable_paths(warnings),
            "pinned_sessions": sorted(pinned_session_ids),
            "pinned_subagents": sorted(pinned_agent_ids),
        }

    # Three causes for an unmatched zero are indistinguishable from here — a wrong branch
    # name, sessions launched outside this worktree, or aged-out transcripts — so the
    # refusal below spells out all three rather than guessing which applies. A fourth
    # outcome is not a cause for refusal: when `excluded_on_branch` is non-empty, an
    # excluded session (a runner session, or one named in the manifest's
    # `exclude_sessions`) was seen carrying one of these branches, from a directory this
    # feature can claim from, so the name is confirmed right and the zero is evidenced
    # rather than suspicious — that case falls through to the block below instead of
    # refusing. `excluded_ids_encountered` is deliberately NOT the set used here: it holds
    # every excluded session whose transcript sits in this repo's directories, so in any
    # repo that has ever run a batch it is non-empty regardless of branch, and a typo'd
    # `branches` would read as an evidenced $0.00 instead of the refusal it is.
    if not sessions and not subagents and not excluded_on_branch and not force:
        elsewhere = (
            "; ".join(
                f"{sorted(b)} seen from {cwd!r}" for cwd, b in sorted(launched_elsewhere.items())
            )
            or "no transcript carrying these branches was seen outside the primary checkout"
        )
        print(
            f"{slug}: REFUSING to write planning.json — no session and no subagent matched, "
            'and a $0.00 record reads as "planning was free". One of three things is true:'
        )
        print(
            f"  1. a branch name is wrong: `branches` is {branches} — check `git branch "
            "--list` and copy the name exactly, with no prefix;"
        )
        print(
            f"  2. the sessions were launched somewhere else: {elsewhere} — launch the "
            f"coordinator inside the feature worktree ({feature_worktree_str}), or pin "
            "each session id in the manifest's `sessions`;"
        )
        print(
            "  3. the transcripts have aged out of ~/.claude/projects/ — the cost is "
            "unrecoverable, and --force writes the honest zero."
        )
        for warning in warnings:
            print(f"WARN: {warning}")
        return "refused"

    if not sessions and not subagents and excluded_on_branch:
        note = (
            f"no planning session matched, but {len(excluded_on_branch)} excluded "
            f"session(s) on {branches} were met — the branch name is right and the zero is "
            "evidenced; their cost is in usage.json or belongs to the feature that excluded them"
        )
        warnings.append(note)
        print(f"{slug}: {note}; writing planning.json with cost $0.00")

    conflicts = check_claims(agent_selected_by, repo, slug, claims)
    if conflicts:
        print(
            f"{slug}: REFUSING to write planning.json — {len(conflicts)} subagent(s) are "
            "already claimed by another feature, and one transcript's cost cannot belong "
            "to two:"
        )
        for agent_id, other_repo_name, other_slug, other_repo, other_selected_by in conflicts:
            print(f"  {agent_id}  claimed by {other_repo_name}/{other_slug}")
            if (
                agent_selected_by.get(agent_id) == SELECTED_BY_PINNED
                and other_selected_by == SELECTED_BY_PARENT
            ):
                print(pin_over_parent_advice(other_repo, other_repo_name, other_slug, repo))
        print(
            "  Drop the pin from one manifest (or re-capture the other feature without "
            f"it) and run again. Ledger: {claims_ledger_path()}"
        )
        for warning in warnings:
            print(f"WARN: {warning}")
        return "conflict"

    with open(output_path, "w") as f:
        json.dump(data, f, indent=2)

    agent_costs = {}
    session_costs = {}
    for entry in priced:
        if entry["agent_id"]:
            agent_costs[entry["agent_id"]] = (
                agent_costs.get(entry["agent_id"], 0.0) + (entry["cost_usd"] or 0.0)
            )
        else:
            # A session's OWN dollars, its delegates' excluded: a subagent is claimed by
            # exactly one feature, so rolling its cost in here would report money that is
            # not in fact counted twice.
            session_costs[entry["session_id"]] = (
                session_costs.get(entry["session_id"], 0.0) + (entry["cost_usd"] or 0.0)
            )
    # Every entry of the record's own `subagents[]`, in its order — pinned or
    # parent-selected, priced or not (see `record_claims`). The carried entries are in it
    # too: `carry_lost_entries` appends them to `subagents` and to `agent_selected_by`
    # together, and a carried delegate is as claimed as any other.
    record_claims(
        claims, [entry["agent_id"] for entry in subagents], agent_costs,
        agent_selected_by, repo, repo_name, slug,
    )
    record_session_claims(
        session_claims, session_costs, session_selected_by, repo, repo_name, slug, window
    )
    # This feature's claims are now exactly what the ledger holds for it, so its absence
    # from any other session's claims is a fact from here on, not a gap (design 2026-10-05
    # §6): an annotation may remove a stale mention of it.
    seen = ledger[LEDGER_SEEN_KEY]
    mark_seen(seen, repo, repo_name, [slug])
    save_ledger(claims, session_claims, seen)

    cost_str = "cost unavailable — see warnings" if total_is_partial else f"${total_cost:.4f}"
    print(
        f"{slug}: {len(sessions)} sessions matched, {len(subagents)} subagents, "
        f"{len(excluded_ids_encountered)} excluded, total {cost_str}"
    )
    for agent_id, to in sorted(yielded.items()):
        print(
            f"{slug}: agent-{agent_id} yields to {to}, which pins it — its parent session "
            "is selected here, and a pin outranks that"
        )
    for warning in warnings:
        print(f"WARN: {warning}")
    return "captured"


def main():
    # No abbreviations: `--forc` would be `--force` to argparse and a word the hook's exact
    # listing shape never names (self/features/python-entry-exact/)
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument(
        "slug",
        nargs="?",
        help="feature slug under plans/features/<slug>/ (or self/features/<slug>/ "
        "with --self)",
    )
    parser.add_argument(
        "--all",
        action="store_true",
        dest="all_features",
        help="walk every feature in the corpus instead of one, capturing those that "
        "have no planning.json yet; with --recapture, a full refresh",
    )
    parser.add_argument(
        "--recapture",
        action="store_true",
        help="rebuild planning.json even for a feature already captured (the default "
        "is to leave a frozen record alone). Implied by --force",
    )
    parser.add_argument(
        "--force",
        action="store_true",
        help="throw the committed planning.json away and rebuild it from what this scan "
        "reaches alone — dropping the rows it would otherwise carry forward (see "
        "check_frozen_cost) — and write a $0.00 record where nothing matched",
    )
    parser.add_argument(
        "--list-subagents",
        action="store_true",
        help="print every subagent transcript reachable from this repo's project "
        "directories — date, id, parent, branch, model, cost, opening prompt — instead "
        "of capturing anything. How to find an id for a manifest's `subagents` pin",
    )
    parser.add_argument(
        "--list-sessions",
        action="store_true",
        help="print every top-level session launched in this repo's primary checkout "
        "(feature worktrees under .worktrees/ included) or a legacy sibling worktree "
        "— date, id, branch, cwd, model, cost, opening prompt — "
        "instead of capturing anything. With --unclaimed, only those no feature "
        "accounts for; the id is what a manifest's `sessions` pin takes",
    )
    parser.add_argument(
        "--last-branch-instant",
        metavar="SLUG",
        help="print the bound feature-capture.sh stamps as session_window.to for this "
        "feature — one second past the last instant of the sessions its `branches` and "
        "`session_window` select, and of their subagents — as ISO 8601 UTC with a Z, or "
        "nothing at all (exit 0) when it has no branch-selected session. Pins are not "
        "consulted: the coordinator a manifest pins outlives the feature. Reads "
        "timestamps only; writes nothing",
    )
    parser.add_argument(
        "--claim-check",
        metavar="SLUG",
        help="ask what feature-close.sh asks before its PR: would this feature's capture "
        "claim any session or subagent for its build (a delegate it would auto-claim "
        "counts)? Exit 0 when it would, or when nothing at all was met; exit "
        f"{CLAIM_CHECK_UNCLAIMED_EXIT} when nothing is claimed but excluded or unclaimed "
        "sessions or delegates were met in its window, each printed with the manifest.py "
        "command that pins it; exit "
        f"{CLAIM_CHECK_UNREADABLE_EXIT}, claimed or not, when a transcript this feature "
        "could claim cannot be read, each file named (any other unreadable one is a WARN "
        "line only). Writes nothing",
    )
    parser.add_argument(
        "--own-session",
        nargs=2,
        metavar=("SESSION_ID", "CHECKOUT"),
        help="with --claim-check: the session asking and the feature's checkout (the cloud "
        "close passes its own). When the session began in that checkout and no orchestration "
        "record names it — the feature's implementer, coordinator_check.py --pinnable's "
        "test — and the capture would claim no copy of its transcript, print its pin "
        f"command and exit {CLAIM_CHECK_OWN_UNCLAIMED_EXIT}; when a copy of its own "
        f"transcript cannot be read, name it and exit {CLAIM_CHECK_OWN_UNREADABLE_EXIT}",
    )
    parser.add_argument(
        "--ignore-to",
        action="store_true",
        help="with --last-branch-instant: read the window with no upper bound — the "
        "on-branch reading feature-capture.sh uses, where `to` is the provisional bound an "
        "earlier capture stamped and must not fence the evidence that moves it later. "
        "Still bounded by the `from` of a later feature sharing the branch name",
    )
    parser.add_argument(
        "--carry-lost",
        action="store_true",
        help="DEPRECATED, accepted as a no-op alias of the default: every capture now "
        "merges into the committed planning.json, keeping the prior entries whose "
        "transcripts it cannot reach (marked carried_from) and adding what this scan "
        "reaches. Still implies --recapture, as it always did",
    )
    parser.add_argument(
        "--annotate-frozen",
        action="store_true",
        help="refresh every already-captured record in this corpus's "
        "sessions[].also_claimed_by from the claims ledger and print the slug of each "
        "record that changed, one per line, instead of capturing anything. Opens no "
        "transcript and changes no figure. What feature-capture.sh runs after its own "
        "capture, so a feature frozen earlier can say who else claims its sessions; "
        "--except is the feature whose capture is running",
    )
    parser.add_argument(
        "--except",
        dest="except_slug",
        metavar="SLUG",
        help="with --annotate-frozen: the one feature to leave alone — its own capture "
        "wrote the same annotation from the same ledger moments ago",
    )
    parser.add_argument(
        "--unclaimed",
        action="store_true",
        help="with --list-subagents or --list-sessions: only those no feature has claimed in the "
        f"ledger (~/.claude/{CLAIMS_LEDGER_NAME}), scanning every project directory, "
        "with the feature each brief names — the pins still to write",
    )
    parser.add_argument(
        "--for",
        dest="for_feature",
        metavar="REPO/SLUG",
        help="with --list-subagents --unclaimed: keep only the delegates whose brief "
        "names exactly this feature, compared as the (repo, slug) pair the brief "
        "carries and never as text in the printed table. What feature-capture.sh's "
        "unclaimed-delegate warning reads",
    )
    parser.add_argument(
        "--everywhere",
        action="store_true",
        help="with --list-subagents: scan every project directory, not just this "
        "repo's, and show each parent's cwd — for a delegate spawned from a "
        "coordinator in another repo",
    )
    parser.add_argument(
        "--since",
        metavar="YYYY-MM-DD",
        help="with --list-subagents or --list-sessions: only those that started on or after this UTC date",
    )
    add_self_flag(parser)
    add_arm_root_flag(parser)
    args = parser.parse_args()
    apply_arm_root(parser, args)

    # --for narrows a list of unclaimed delegates to one feature's; on any other run
    # there is nothing for it to narrow, and silently ignoring it would be a filter the
    # caller believes in and did not get.
    only_feature = None
    if args.for_feature is not None:
        if not (args.list_subagents and args.unclaimed):
            parser.error("--for takes --list-subagents --unclaimed")
        only_feature = parse_feature_ref(args.for_feature)
        if only_feature is None:
            parser.error(f"--for takes <repo>/<slug>, not {args.for_feature!r}")

    if args.list_subagents:
        if args.slug or args.all_features:
            parser.error("--list-subagents takes no slug and no --all")
        list_subagents(
            session_root(args.self_mode), args.since, args.everywhere, args.unclaimed,
            only_feature=only_feature, features_dirs=all_features_roots(),
            # The corpus this query is for. Both are still read when it holds no
            # manifest for the slug; see `manifest_pinned_subagents`.
            preferred_features_dir=features_root(args.self_mode),
        )
        return
    if args.list_sessions:
        if args.slug or args.all_features:
            parser.error("--list-sessions takes no slug and no --all")
        list_sessions(session_root(args.self_mode), args.since, args.unclaimed, all_features_roots())
        return
    if args.annotate_frozen:
        if args.slug or args.all_features:
            parser.error("--annotate-frozen takes no slug and no --all")
        # Slugs only, one per line: feature-capture.sh loops over them to re-render each
        # report and to name each record in its own output, the way it reads
        # `routing.py --refresh-for`.
        for slug in annotate_corpus(features_root(args.self_mode), args.except_slug):
            print(slug)
        return
    if args.except_slug is not None:
        parser.error("--except takes --annotate-frozen")
    if args.last_branch_instant:
        if args.slug or args.all_features:
            parser.error("--last-branch-instant takes its own slug and no --all")
        moment = last_branch_instant(
            args.last_branch_instant, features_root(args.self_mode),
            session_root(args.self_mode), ignore_to=args.ignore_to,
        )
        # Nothing, exit 0, when there is no branch-selected session: an empty answer is a
        # fact about the feature, not a failure, and feature-capture.sh reads it as its cue
        # to stamp at its own clock and announce that it did.
        if moment is not None:
            print(_iso_or_none(moment))
        return
    if args.ignore_to:
        parser.error("--ignore-to takes --last-branch-instant")
    if args.own_session and not args.claim_check:
        parser.error("--own-session takes --claim-check")
    if args.claim_check:
        if args.slug or args.all_features:
            parser.error("--claim-check takes its own slug and no --all")
        sys.exit(claim_check(
            args.claim_check, features_root(args.self_mode), session_root(args.self_mode),
            all_features_roots(), own_session=args.own_session,
        ))

    if args.all_features == bool(args.slug):
        parser.error("give either a feature slug or --all, not both and not neither")

    features_dir = features_root(args.self_mode)
    sessions_dir = session_root(args.self_mode)
    # Both corpora: `features_dir` says where to write, but a runner session on a
    # feature's branch may belong to a feature in the other tree.
    both_corpora = all_features_roots()
    # --force is the stronger ask of the two — it rebuilds past the merge — so it cannot
    # be stopped by the already-captured skip that sits in front of it. --carry-lost is
    # the deprecated spelling of the default and keeps implying --recapture.
    recapture = args.recapture or args.force or args.carry_lost

    slugs = feature_slugs(features_dir) if args.all_features else [args.slug]

    # Phase one of the annotate-only path, before a single feature is looked at: every
    # frozen record in this run registers its own session claims in the ledger, so the
    # annotation each of them then reads is the whole run's and not just the part swept
    # before it (`register_frozen_claims`). Skipped under --recapture, where every
    # feature re-derives its claims from transcripts anyway.
    if not recapture:
        register_frozen_claims(
            slugs, features_dir, args.all_features, whole_corpus=args.all_features
        )

    counts = {
        "captured": 0, "annotated": 0, "skipped": 0, "refused": 0, "conflict": 0,
        "unreadable": 0, "in_flight": 0,
    }
    for slug in slugs:
        try:
            # A corpus-wide run must not freeze a feature that is still being built: its first
            # capture is feature-capture.sh's, on its branch, which stamps `to` first. A
            # record frozen here would be a premature figure that capture then has to
            # replace. Only --all skips; naming the slug still captures.
            if args.all_features and window_is_open(features_dir, slug):
                print(
                    f"{slug}: in flight — session_window.to is null, so feature-capture.sh has "
                    "not run yet; skipped (name the slug to capture it anyway)"
                )
                counts["in_flight"] += 1
                continue
            outcome = capture_feature(
                slug, features_dir, sessions_dir, both_corpora, recapture, args.force,
            )
        except (ValueError, OSError, json.JSONDecodeError) as exc:
            # One unparseable manifest must not end a corpus-wide run — the features
            # after it are the ones whose transcripts are still expiring. It is still a
            # real problem, so it is counted and it colours the exit code.
            if not args.all_features:
                raise
            print(f"{slug}: cannot read manifest — {exc}")
            counts["unreadable"] += 1
            continue
        counts[outcome] += 1

    if args.all_features:
        print(
            f"{len(slugs)} features: {counts['captured']} captured, "
            f"{counts['skipped']} already captured, {counts['refused']} refused"
            + (f", {counts['annotated']} annotated" if counts["annotated"] else "")
            + (f", {counts['in_flight']} in flight" if counts["in_flight"] else "")
            + (f", {counts['conflict']} in conflict" if counts["conflict"] else "")
            + (f", {counts['unreadable']} unreadable" if counts["unreadable"] else "")
        )
        unclaimed = unclaimed_under(find_transcript_dirs(sessions_dir), load_claims())
        if unclaimed:
            print(
                f"{len(unclaimed)} subagent transcript(s) under this repo's project "
                "directories are claimed by no feature anywhere — run "
                "--list-subagents --unclaimed and pin them while they still exist"
            )

    if counts["refused"] or counts["conflict"] or counts["unreadable"]:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
