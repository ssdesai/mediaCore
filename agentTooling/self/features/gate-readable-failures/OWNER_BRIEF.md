# Owner brief — gate-readable-failures

The owner's request (backlog queue item 5, "readable gate failures": FAIL lines get dropped,
only the last 40 lines are shown, stale state after an interrupt). After PR #187
(`hook-editable-inputs`) the owner said "seems you can merge and move on" (2026-11-27), which
is the go-ahead for this item.

A gate that fails has to say why without a second run. Today a failing section keeps only
its last `OUTPUT_TAIL_LINES` lines, and a gate stopped partway leaves behind state that makes
the next run lie. The items below are the two `self/BACKLOG.md` entries this queue item
names, by their assertions, held in both gates: agentTooling's own `self/gate.sh` and the
consuming-repo template `templates/plans/gate.sh`.

## 1. A failing check's failure lines survive into the report

The `self/BACKLOG.md` entry "The gate report drops a failing test's FAIL lines". A section
whose check exits non-zero keeps every line matching the check's failure marker ahead of
the tail, in output order, so the report names each failing check however long the output
after it runs. A passing section is written as today. The marker is a named constant a
consuming repo can set for its own runner's output; if the kept lines are capped, the
section says how many were left out. Assertion: a stub check printing one `FAIL` line
followed by 60 `ok` lines and exiting 1 leaves that `FAIL` line in the gate report, in both
gates; the same stub exiting 0 leaves the report as today's tail. A section reused under
`GATE_RESUME` is unaffected (only passes are reused).

## 2. An interrupted gate leaves nothing that changes the next run's result

The `self/BACKLOG.md` entry "Interrupting `gate.sh` leaves a stale environment". A gate
stopped by SIGINT or SIGTERM partway: stops the check it is running and that check's
children, so nothing it started outlives it; removes its own temporary files (the temporary
index, a half-written resume record); and leaves a report that says it was interrupted,
never a partial report a reader could take for a finished one. The template gains a
repo-owned reset step, run at the start of every gate, for the state only the consuming
repo knows (a test database, a server, fixtures), with a comment saying what belongs there;
a run killed so hard no trap fires is then still cleaned by the next run's start.
Assertion: a gate killed partway through a check, then run again, reports the same result
as a fresh run, in both gates; the interrupted run's report carries no verdict other than
the interruption, and no process the killed check started is still running.

## 3. The template version, the READMEs and the backlog

`templates/plans/gate.sh` gets a template-version bump with its `TEMPLATE_VERSIONS` line
saying what a seeded copy must merge by hand. The READMEs that describe either gate's
report say what a failing section and an interrupted run look like. The two backlog
entries above are removed from `self/BACKLOG.md` by name, or narrowed to what is left open.

## Scope

- **Owned:** 1, 2, 3.
- **Not owed:** the rest of the backlog queue (the orchestration and classifier gaps, the
  conformance fence entry, the quoted pattern character entry), editing any consuming
  repo's own seeded gate copy, and whatever state the consuming repo that raised the
  interrupt entry actually left behind.
- **Process:** none. Starting the feature, the gate, the review and the close are process and
  carry no item number.
