# 01 — review: start-light-path

Judge the diff against the three items below and the contracts after them, from the spec in
`self/features/start-light-path/OWNER_BRIEF.md` (items 1, 5 and 7), never from the builder's
notes. "No findings" is a legitimate verdict: report only what is wrong, missing or
inconsistent with the contracts, each with its file and line.

## What the feature was supposed to do

**Item 1 — the cloud start claims its own session.** A session that runs `feature-start.sh`
in a Claude Code cloud container (the cloud profile) is priced by the feature it starts with
no hand step, even when every transcript line it wrote carries `gitBranch: HEAD`. Either the
start records its own session id in the manifest's `sessions` (through `analysis/manifest.py`,
never by editing the fence), or the capture claims a session whose transcript ran the start
for that slug; NOTES.md says which and why. "One owner per session" holds: a router (a local
start from `main`), an orchestrator, and a session coordinating from outside the feature's
checkout are never pinned by it. The docs that describe the pin and the window
(`LIFECYCLE.md`, `ORCHESTRATION.md`, `templates/plans/features/TEMPLATE.md`, the start's
header and printed lines, `analysis/README.md` where it describes them) say the same thing.

**Item 5 — a `--backlog` start and close, and the leftover folder.**
`feature-start.sh [--self] <slug> --backlog --branch claude/<slug>` cuts the branch off
`origin/main` exactly as an ordinary start does (the same refusals on the name and the same
cloud refusals) and writes no feature directory, no manifest, no review plan, no routing
record and no start commit; it runs no gate. A matching close opens the PR only when
`git diff origin/main...HEAD` touches nothing but the repo's backlog file (`self/BACKLOG.md`
here, `plans/BACKLOG.md` in a consuming repo, from `backlog_path_from_top`), and refuses
anything else, naming the files and the ordinary start as the remedy. No gate, no review round,
no capture, no merge request. The push works in a cloud container with no human prompt in the
least invasive way; any hook change is minimal. `session-start.sh`'s hint, `LIFECYCLE.md` and
`CONVENTIONS.md` name the new path. `self/features/backlog-cost-capture-gaps/` is removed whole,
and `self/features/README.md` and the README-index gate still hold. In `self/BACKLOG.md` the
entry "A cloud implementer's own session is claimed by no feature" is removed, and each other
entry merged in #190 whose fix is on `origin/main` after the feature's sync.

Excluded: a backlog close that runs a review or a capture; a hook carve-out wider than this
mode needs; any change to `run-review.sh` or `analysis/orchestration_capture.py` (sibling
features own them).

**Item 7 — the base gate during a start.** The start no longer discards the gate's output:
while the gate runs it prints at least each check's name as it starts or ends and the elapsed
time, so a slow gate cannot be mistaken for a hung one. `LIFECYCLE.md` says how long the gate is
expected to take. NOTES.md records the measured per-check timings and the diagnosis (hang or
slow, and what differs when the start runs it: no stdin, `GATE_RESUME`). The owner narrowed this
item: the gate is NOT to be sped up here and `self/tests/allow-repo-commands.sh` is NOT to be
changed; a follow-up feature does that.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff.

## Contracts to hold it to

- `feature-start.sh`: the existing refusals (slug pattern, `--branch` rules, detached HEAD
  without `--branch`, second feature in a container, dirty tree, orchestrator session) apply
  unchanged to `--backlog`; flags that write a record (`--method`, `--pin`, `--session`,
  `--owner-brief`, `--orchestration`, `--open`, `--base`) are refused with `--backlog` rather
  than silently ignored. The ordinary start's outputs (manifest fence keys, the `gate` record,
  `from`, the routing record rules) are unchanged except that a cloud coordinator whose
  transcript begins in this checkout is in `sessions`.
- `analysis/manifest.py init --session` is the only writer of the start's pin; the fence is
  never edited by hand or by `sed`.
- The `--backlog` close never calls `feature-capture.sh`, `run-review.sh` or
  `pr.sh --merge-request`; it refuses a dirty tree before `pr.sh` (whose `git add -A` would
  otherwise sweep unrelated files into the PR), refuses an existing feature record for the
  slug, refuses the base branch, and compares paths NUL-separated with renames off and
  submodules never ignored, so a rename, a deletion, a mode change or a gitlink beside the
  backlog file is a refusal.
- `self/gate.sh` keeps its contract with `run-batch.sh` (exit codes, the report format, resume
  at check granularity); only its stdout gains lines. Tests that read the gate's stdout or
  report still pass.
- Tests: a cloud feature started from a detached HEAD has its implementer session priced in
  `report.json` with no hand pin; the backlog start writes no record; the backlog close refuses
  a diff touching any other file and accepts a backlog-only diff; the start's output names the
  gate's checks while it runs. New gate lines sit beside the related start tests, each with its
  `self/tests/README.md` entry.
- READMEs of every touched folder still describe it (`CONVENTIONS.md` → READMEs), and the
  README-index check passes.
- No model identifier in a committed file; no edit under `.claude/`; no edit in another
  feature's folder except the removal of `self/features/backlog-cost-capture-gaps/`.

## Verdict
