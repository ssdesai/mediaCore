# 01 — review: cloud-claim-moved-cwd

Review this feature's diff against the owner's request (`../../OWNER_BRIEF.md`) and the
contracts below. "No findings" is a legitimate verdict: report one only when it is a real
defect against what the feature was supposed to do or a contract it must keep.

## What the feature was supposed to do

A Claude Code cloud container can restart mid-session. Afterwards the session's working
directory is `/home/user`, not the checkout: its later transcript lines land in a second
copy of the same session id under another `~/.claude/projects/` directory (`-home-user/`),
and carry no feature branch. humanNetworkMap's `pull-agenttooling-pr192` recorded its build
at $0 that way: its implementer (about $3.74) was claimed by neither the branch route nor
#192's start pin, and only $0.27 of it was listed as unclaimed.

The feature must:

1. **Claim the session that ran the start, wherever its later copies live.** A cloud
   session whose transcript began in this checkout and that ran this feature's
   `feature-start.sh` is claimed by the feature — preferably by #192's pin (recorded at
   the start), all its copies merged and priced as one through #191's reader
   (`capture_planning.load_session`), whatever directory a later copy sits in. In
   particular, the start's questions about a session — `coordinator_check.py --pinnable`
   (may the start pin it?), the coordinator advisory, and `manifest.py session-start` (the
   window's `from`) — must not judge a session by whichever copy a glob happens to list
   first: `-home-user/` sorts before `-home-user-<repo>/`, so a start re-run after a
   restart (the base gate takes about 40 minutes) read the moved copy, saw `/home/user`,
   and did not pin.
2. **Keep one owner per session.** An orchestrator, or a session that coordinates from
   outside the checkout and whose delegate ran the start, is still never pinned; a session
   an orchestration record names is never claimed by the start.
3. **Make the close say so.** Under the cloud profile, `feature-close.sh` (the ordinary
   close) refuses — or warns loudly, with the remedy — when the session running it is this
   feature's implementer and no copy of its transcript is claimed; it is silent when it is
   claimed. A refusal names the one command that fixes it. `NOTES.md` says which was chosen
   and why, why the humanNetworkMap session was missed, and why only $0.27 showed.
4. **Documentation**: `LIFECYCLE.md`, `ORCHESTRATION.md` and `analysis/README.md` where
   they describe how a cloud session is claimed; every touched folder's README.

Excluded: repairing humanNetworkMap's frozen record; the sibling feature `gate-speed`
(the hook self-tests' speed, `hooks/`, `self/tests/allow-repo-commands.sh`,
`self/tests/hook-*.sh`, `self/tests/owner-brief-scope.sh`); changes to
`capture_planning.load_session`'s transcript loading beyond session selection.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff.

## Contracts to hold it to

- **Tests with fixture transcripts** (beside the related start/capture tests, not appended
  at the end of a list): one session id with a first copy under the checkout's project
  directory (`gitBranch: HEAD`, then the feature branch) and a second under the parent
  directory's project with no branch:
  - the start pins it even when the second copy already exists, and `report.json` prices
    it as the sum of both copies with no hand pin;
  - an orchestrator / a session that began outside the checkout is still not pinned or
    claimed;
  - the close's check fires for an unclaimed implementer, naming the fixing command, and
    is silent when it is claimed.
- Existing contracts kept: `coordinator_check.py --pinnable` still refuses a non-plain id
  (H1e) and exits 1 on any error; `manifest.py session-start` still prints the instant
  truncated to the millisecond; `capture_planning.py --claim-check`'s exit 0 / 5 meanings
  are unchanged for callers that do not ask the new question; the close's other refusals
  and `--allow-unclaimed` behave as before.
- No change under `hooks/` or `.claude/`; no edit to `OWNER_BRIEF.md`.
- Named constants for any new literal (CONVENTIONS.md → "Named constants").
- `./self/gate.sh` green.

## Verdict
