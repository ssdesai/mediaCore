# cloud-claim-moved-cwd — notes

Owner item 1 of `OWNER_BRIEF.md`. Built directly by the coordinator session, which ran the
start itself.

## Why a moved session was missed

Established from the code on `main` (at the start of this feature) and from fixture
transcripts built like the humanNetworkMap case; the case's own transcripts and record were
not readable from here (its container is archived, and this session has no access to that
repository).

A cloud session can reach a feature by two routes, and each had a gap for a session whose
working directory moved:

1. **The pin (#192).** The start pins its own session when `coordinator_check.py --pinnable`
   finds its transcript beginning in the checkout. It found the transcript with
   `routing.find_transcript`, a sorted glob that takes the first hit. A restarted container
   files the session's later lines under `-home-user/`, and that name is a prefix of
   `-home-user-<repo>/`, so it sorts FIRST. Read alone, that copy's first `cwd` is
   `/home/user`: the implementer looked like a coordinator working from elsewhere, got the
   advisory instead of the pin, and nothing else claimed it. The same glob fed `manifest.py
   session-start`, so `from` would have been the move, not the session's start. On `main`,
   the fixture with both copies present gives `--pinnable` exit 1 (H2b), `session-start` the
   move's instant (H2c), and an unpinned start (H2f). The start's base gate takes about 40
   minutes, which is a long time for a restart to land in, and a start re-run after one is
   exactly this case.
2. **The branch route.** The capture walks only the project directories whose names hold the
   checkout's (`find_transcript_dirs`). Once it meets one copy there, #191 merges every copy
   and prices them as one, so a split session IS claimed by branch — but only when some line
   of it carries the feature's branch and it starts inside the window. A session whose
   checkout copy stops before the branch was cut (the restart came during the start) and
   whose moved copy carries no branch is claimed by no line.

So humanNetworkMap's implementer was lost when both routes failed: no pin (either the start
was run by humanNetworkMap's vendored copy from before the pull — the feature was the pull
that brought #192 in, so its start had no pin at all — or it was re-run after the restart and
`--pinnable` read the moved copy), and no line carrying the branch.

**Why only $0.27 showed as unclaimed.** The unclaimed listing (`session_rows`, which
`--list-sessions --unclaimed`, `--claim-check` and the close's residue all read) walks the
same directories one FILE at a time, with no merge: it saw only the copy under the
checkout's directory — the stretch before the restart — and priced that alone. The moved copy,
under `-home-user/`, is in no directory it reads. A fixture of the same shape lists $0.06 of
a $0.66 session.

**Why the close did not stop it.** `--claim-check` passes when anything at all is claimed —
and a review runner session on the feature's branch counts (its cost is in a `usage.json`).
Every close follows a review, so for a direct build the check passes whether or not the
implementer is claimed.

**A fact in the brief that does not hold as written.** The brief's fixture is a first copy
with `gitBranch: HEAD` then the branch, and a second with no branch. With a line carrying the
branch in the first copy, `main` already claims the session by branch and prices both copies
(the experiment in this feature's build, and H2d passes on `main`). That shape loses the
session only when it is not pinned AND the branch line is missing, or when the pin and the
window were read from the moved copy, which is what H2b, H2c and H2f exercise.

## What changed, and why this way

**Selection, not pricing.** The pricing was already right once a session is selected (#191).
The fix extends #192's pin, as the brief preferred: `routing.load_session_lines` reads every
copy of a session, merged in the order `capture_planning.merge_session_copies` prices by
(copies by their earliest instant, then path; a line met twice kept once). It lives in
`routing.py` because `manifest.py` imports `routing` and may never import `capture_planning`.
`coordinator_check.py` (`--pinnable` and the advisory) and `manifest.py` (`session-start`,
`set-window-from`) read through it, so "where the session began" and "its first instant" are
the earliest copy's, whichever directory a later copy sits in. No new heuristic: a session is
still claimed by the start's pin or by its branch, never by parsing tool calls.

**One owner per session holds, on the earliest copy.** A session whose EARLIEST line is
outside the checkout is still never pinned, even when a later copy of it sits in the
checkout's own project directory and sorts first (H2g; on `main` that orchestrator shape
WAS pinned, from the in-checkout copy). An orchestration record naming the session still
blocks the pin.

**The close refuses, and `--allow-unclaimed` does not pass it.** For a feature whose fence
says `profile: "cloud"`, `feature-close.sh` asks `capture_planning.py --claim-check <slug>
--own-session $CLAUDE_CODE_SESSION_ID <checkout>`. When that session is the implementer — the
start's own test, `coordinator_check.pinnable` — and the dry run claims none of it, the check
exits 6 and the close stops before its PR, naming `manifest.py [--self] <slug> pin-session
<id>`. A refusal rather than a warning: the capture runs after the PR and the container is
archived after the merge, so a warning scrolls past the only moment the cost can still be
recorded, which is what happened. The remedy is one idempotent command whose manifest edit is
a cost record, so the re-run passes the tree checks. `--allow-unclaimed` does not pass it,
because an implementer's own session is the feature's by construction: there is no honest
reason to give. A session that began elsewhere (a coordinator, an orchestrator — an
orchestrator is refused earlier anyway) is not asked about.

Two choices inside that:
- **The profile comes from the fence**, not from `env-profile.sh`. The close sources no
  profile adapter, and the fence records where the start ran, which is the question.
- **`--own-session` takes the checkout explicitly** (`<id> <checkout>`, like `--pinnable`),
  so "began in this checkout" is judged against the feature's checkout the close runs in,
  not against the primary the capture walks from — the same directory in a cloud container,
  and what lets `feature-lifecycle.sh` UO test it in its worktree fixture.

## Round 2: the sync with #194 (gate-speed)

`feature-sync.sh` merged `origin/main` at 324060e (#194) with no conflict. #194 made the
capture skip a transcript copy it cannot read, with a warning (`read_transcript_copy`), inside
`--claim-check` too. Two consequences for the own-session question, both fixed:

- **An unreadable own copy must not pass as claimed.** Skipped, the copy is priced at nothing,
  and if it is the copy the session began in, the pin test reads a later one. So
  `--claim-check --own-session` now reads every copy of the asking session first, and when any
  cannot be read prints it and exits 7 (`CLAIM_CHECK_OWN_UNREADABLE_EXIT`), claimed or not;
  the close refuses naming the file. The remedy is to make it readable, or, if it cannot be
  recovered, to move it out of `~/.claude/projects/` and lose its cost knowingly.
  `--allow-unclaimed` does not pass it, for the same reason it does not pass exit 6: the move
  is a deliberate act that leaves a trace on the machine, where a reason in the fence would
  let a recoverable file be closed over by mistake. Test: `feature-lifecycle.sh` UOh.
- **`routing.load_lines` now returns `[]` for bytes that are not UTF-8**, as it already did for
  an `OSError`, so `load_session_lines` skips such a copy like #194's loader rather than
  raising out of `--pinnable` (which would exit 1) or `session-start`.

The one piped quiet `grep` this feature added (`feature-lifecycle.sh` UOf) is in #194's form.

## Tests

- `self/tests/cloud-start.sh` H2: the moved-cwd session, pinned by the start (H2a), still
  pinnable with both copies present (H2b), `session-start` from copy 1 (H2c), priced in
  `report.json` as the sum of both copies with no hand pin (H2d), pinned by a start run after
  the move (H2f), and the orchestrator shape not pinned (H2g). Against `main`'s
  `coordinator_check.py` and `manifest.py`, H2b, H2c, H2f and H2g fail; H2a and H2d pass,
  since they hold through #191 and #192.
- `self/tests/feature-lifecycle.sh` UO: the cloud close's refusal (UOa–d), silence for a
  session that began elsewhere (UOe) and for a pinned one (UOf–g).

Not done: `routing.py`'s router records and `--unpinned-builder`, and `recover_attempts.py`,
still read one copy (`find_transcript`); see the README's "Deliberately excluded".
