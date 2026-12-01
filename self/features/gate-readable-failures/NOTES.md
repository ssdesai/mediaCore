# Notes: gate-readable-failures

Rulings made while building, each with its reason. `[note]` is a call the owner need not
decide; `[decide]` would hold the PR for one. There is no `[decide]` here.

## Item 1 — a failing check's failure lines

- `[note]` **The marker is a list of fixed strings, `FAILURE_MARKERS=("FAIL")`, not one
  pattern.** The brief says "the check's failure marker", singular. A real runner prints
  more than one (pytest: `FAILED` and `ERROR`), so the constant is a bash array; and each
  entry is a fixed string matched anywhere in the line, case-sensitive, because a regular
  expression with a typo matches nothing and would hide every failure without saying so.
  A line holding the marker mid-word (`xFAILEDx`) is therefore kept; a false positive
  costs a line, a miss costs the reproduction this feature exists to save. An empty list
  turns the feature off.
- `[note]` **Only failure lines above the tail are listed, and a section with none is
  written exactly as before.** "Ahead of the tail" is read literally: a marker line inside
  the last `OUTPUT_TAIL_LINES` is already in the tail and is not printed a second time, so
  a short failing output, and a failing output whose failures are all at its end, produce
  the pre-feature bytes. When there is something to list, the section gains three kinds of
  line between `exit: <n>` and the tail: `failure lines: <N> output line(s) above the last
  40 hold '<markers>', in output order`, the lines verbatim, and `last 40 lines of
  output:`.
- `[note]` **The cap is `FAILURE_LINES_MAX=200`, the first 200 kept.** The first failures
  are the ones a cascade follows from. Past it the section says `... <K> more failure
  line(s) left out (FAILURE_LINES_MAX=200)`.
- `[note]` **An informational check (`record_info`) that fails gets the same section.** One
  writer, `_section`; the verdict still ignores it.
- `[note]` **Matching is on bytes (`LC_ALL=C` for the one `awk`).** BSD `awk` skips a line
  that is not valid in the locale; a failure line next to binary output must still match.

## Item 2 — an interrupted gate

- `[note]` **Every check now runs as a background job in a process group of its own, the
  gate waiting on it.** Bash runs a trap only after the foreground command finishes, so a
  check run in `$(…)`, as before, would hold SIGINT or SIGTERM for as long as the check
  took. The group comes from `set -m` around the launch (macOS has no `setsid`;
  `tests/gate-resume.sh` already relies on it), which also leaves the check's SIGINT at its
  default — a plain `&` would start every check, and every test under it, with SIGINT
  ignored. The check keeps the gate's stdin, stdout-and-stderr capture and exit status;
  `tests/gate-readable-failures.sh` I11 holds the first two. Its output goes through a
  `mktemp` file, removed after each check; with no file the check runs in the foreground as
  before. One visible difference: a check that reads from the terminal, which used to
  wait for typing, is now stopped by the terminal (its group is not the foreground one).
  Checked under a pty with bash 5.2 that writing to `/dev/tty` and a nested `set -m` inside
  a check both still work.
- `[note]` **SIGHUP is trapped as well as SIGINT and SIGTERM.** The brief names two. With
  the check in its own group a closed terminal no longer reaches it directly, so the gate
  has to pass that on too (`GATE_INTERRUPT_SIGNALS`).
- `[note]` **The interrupted gate dies of the signal it was sent, after cleaning up.** Not
  `exit 0` (the runners would go on to verify) and not `exit 1` with a made-up meaning: a
  wrapper script that gets Ctrl-C stops only if its child died of SIGINT. The callers
  already stop on any non-zero gate status — `run_level_gate`, `run-batch.sh` and
  `feature-start.sh` — and their message calls it "an unusable environment (exit 130)".
  That wording was left alone: changing the runners is outside the three items, and the
  report beside the message says `INTERRUPTED`.
- `[note]` **The interrupted report keeps the finished sections and ends with the
  interruption.** A `## <label>` section for the check that was running reads
  `INTERRUPTED: stopped by SIG<name> …` in place of an exit code, then `# VERDICT` /
  `INTERRUPTED by SIG<name> — the gate did not finish (<n> check(s) had); this report is
  not a result, run the gate again`. It is the report's only `# VERDICT`, the level copy
  `gate-report.<NN>.txt` is rewritten to match (otherwise the last finished run's copy
  would stand), and a signal that arrives before the report was started writes a fresh
  one over the previous run's. A signal that arrives after the final verdict is written
  leaves that complete report as it is.
- `[note]` **A check that ignores SIGTERM gets `GATE_STOP_GRACE_TENTHS` (5 seconds), then
  SIGKILL, both to the whole group.** So an interrupt costs at most that.
- `[note]` **An orphan guard beside each check, for SIGKILL — more than the brief asks.**
  Moving the check into its own group took away something main had by accident: a
  `kill -9` of the gate's process group no longer reached the check. So each check has a
  small watcher (`gate_orphan_guard`, also in a group of its own) that stops the check's
  group when the gate's pid is gone and removes the captured output; the gate kills it as
  each check ends. It also covers `kill -9` of the gate alone, which on main left the
  check running (I13).
- `[note]` **What an interrupt still cannot do, named in the template's header and filed in
  `../../BACKLOG.md`:** a process a check moved into a session or group of its own
  (`setsid`, a daemon) is in no group the gate knows; a `gate-index.*` directory left in
  `$TMPDIR` by a SIGKILL is not swept at the next start, because another worktree's gate
  may own one with the same pattern (it changes no result); and state a check leaves
  outside its processes is the repo's reset block's job.
- `[note]` **The reset is a third REPO-SPECIFIC block in the template, empty as seeded,
  placed before the report is started.** A comment block with an example, like the other
  two, saying what belongs there (a test database, a server on a port, fixture and lock
  files), what does not (the gate's own files, tracked inputs), that it must be idempotent,
  and that a check must not be what provisions state for later checks, since a reused pass
  is not run again. `self/gate.sh` gets no such block — the brief says the template gains
  it, and every self check keeps its state in its own `mktemp -d` — and says so in its
  header.
- `[note]` **`gate_tree_sha` no longer makes its own temporary directory.** It ran inside
  `$(…)`, where the trap is reset, so a group-wide signal killed it between `mktemp` and
  `rm`. `gate_state_init` makes the directory in the gate's own shell (`GATE_INDEX_TMP`),
  passes it in, removes it after, and the trap removes it otherwise (I8). The same
  function sweeps `*.tmp` records at the start of each run (I9).

## Item 3 — version, READMEs, backlog

- `[note]` **`self/gate.sh`'s own `# template-version:` line is 4 too.** Nothing checks it;
  it says which template version the file tracks, and it tracks this one.
- `[note]` **"Its `TEMPLATE_VERSIONS` line saying what a seeded copy must merge by hand" is
  a comment above the `gate.sh 4 <hash>` row, pointing at the step-by-step in
  `../../../README.md` → "Adopting gate.sh version 4".** The table's rows are three fixed
  fields the tests parse; the adoption sections for every earlier bump live in the root
  README, so this one does too, and the comment is the pointer.
- `[note]` **`../../../templates/plans/README.md`, the generated stub, was not edited.** It
  says only that the gate writes `gate-report.txt`; the report's shape is described in
  `../../../templates/README.md`, `../../README.md` and the root README's adoption section,
  with one line each in `../../PROJECT_FACTS.md` and `../../../AGENT_PLANS.md` → "The
  mechanical gate" for a plan author reading a red or interrupted report.
- `[note]` **"template-version 3" stays where it means "since resume"**
  (`../../../AGENT_DIRECT.md`, `../../../plan-runner-roots.sh`): those say when
  `GATE_RESUME` arrived, which is still 3. `../../tests/sync-check.sh` pins the seeded
  gate's version and moved to 4.
- `[note]` **The FAIL-lines backlog entry is removed; the interrupt entry is narrowed, not
  removed.** What is left open is real and not this feature's: the three limits above, and
  the consuming repo that raised it still has to merge version 4 and write its reset
  block. The narrowed entry is "An interrupted gate cannot stop what left the check's
  process group, or reset a consuming repo's own state".

## Tests

- `[note]` **Two of the acceptance test's own lines were corrected after the tests-first
  commit, neither loosened:** F3b named a line (`ok c11`) that is one above the tail, where
  `ok c12` is the tail's first; F9 compared the run log to `c2` exactly, which the
  template's injected `reset` line precedes. I13 (SIGKILL) was added with the orphan guard.
