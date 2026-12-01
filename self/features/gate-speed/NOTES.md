# gate-speed — notes

## 1. The gate's time

Measured in a Claude Code cloud container: the baseline is the start's base gate (`./feature-start.sh`,
2026-11-30, the tree at `origin/main` 205d2ce). "After" is `./self/gate.sh` on this branch,
with the item 3 fixtures and the driver's `py_compile` check added.

| | before | after |
|---|---|---|
| whole gate | 31 min 32 s (1,890 s of checks, 260 checks) | about 16 min 10 s (970 s of checks, 263 checks) |
| `allow-repo-commands.sh` | 492 s | 36 s |
| `hook-orchestrator-role.sh` | 319 s | 31 s |
| `hook-cloud-profile.sh` | 145 s | 18 s |
| `hook-editable-inputs.sh` | 80 s | 15 s |

The owner's brief measured 39 min 53 s in #192's container. This container's baseline was
31 min 32 s, so compare the "after" column with the "before" column here, not with the
40 minutes.

### Where a hook call's time went

`hooks/allow-repo-commands.sh`, one `ls src` case, averaged over 20 calls:

| phase | ms |
|---|---|
| `python3 -c pass` (interpreter start) | 11.5 |
| compiling the hook's source, in-process | 22.6 |
| the hook loaded and nothing decided (start + compile + module-level tables + sibling imports) | 70.8 |
| a full call | 77.0 |
| `main()` alone, in-process (cProfile) | 2 (one `bash -n` subprocess is most of it) |

So about 90% of every call was load, and none of the load depends on the case: every
environment, cwd and file read in `hooks/` is inside a function. Through the driver a case
costs 4–11 ms (fork plus the decision, plus whatever git or bash the decision runs).

### What changed

- `self/tests/hook_driver.py` (new): one server per hook file loads the hook once; each case
  is a `fork()`ed child given the case's whole environment, its cwd and stdin, and the exit
  code the interpreter would give. It falls back to the real process where it cannot vouch
  for the fork (`self/tests/README.md` has the entry). The container sets
  `PYTHONUNBUFFERED`: the first draft refused to fork under any `PYTHON*` variable, so every
  case fell back. The server is now started with the case's `PYTHON*` variables and keyed
  by them.
- The four tests: their single hook-call helper calls `hook_driver.run`, and each gains an
  `E2E` group that runs cases both ways (`hook_driver.parity`) — 18 in `allow-repo-commands`
  per profile (both hooks), 20 in `hook-orchestrator-role`, 30 in `hook-cloud-profile`, 32 in
  `hook-editable-inputs`. No case was removed, merged or changed: before and after, the same
  `ok` lines, plus the `E2E` ones. `HOOK_DRIVER=process` runs every case the old way.
- `hooks/` is unchanged; the security audit's paths are untouched.
- `self/gate.sh`: `py_compile hook driver`; the header's duration.
- `LIFECYCLE.md` (the base gate's duration and when to call a start stuck), `self/README.md`, `self/tests/README.md`.

### What remains, and why not under 15 minutes

About 16 minutes, against a 15-minute target. What is left is 260-odd checks run one after
another, and none of the large ones calls the hook: the harness smoke test 121 s,
`feature-lifecycle.sh` 100 s, `security-audit.sh` 83 s, `self-settings.sh` 63 s,
`brief-conformance.sh` 61 s, the grammar differential 49 s (already in-process). Converting
the last two small hook tests (`hook-escalation.sh` 11 s, `hook-brief-header.sh` 7 s) would
save about 13 s. The lever that is left is running independent checks concurrently, which
changes `_record`'s ordering, resume state and per-check guard: filed in `self/BACKLOG.md`
rather than done here.

## 2. SIGPIPE under `pipefail`

W1e: `grep -B2 -A12 -F … hooks/README.md | grep -qF "$BYPASS_MODE"`. Every file in
`self/tests/` runs under `set -o pipefail` and `eval`s its checks in that shell, so every
`… | grep -q` there could fail the same way when the command upstream is still writing at
grep's first match. Each was rewritten `… | grep >/dev/null -<flags> …`. The redirect goes
first so that the end of grep's arguments never has to be found. A grep that sends its output
to `/dev/null` reads to EOF, with the exit status `-q` gives. Comment lines were left alone.
173 occurrences in 33 files:

| file | n | file | n |
|---|---|---|---|
| brief-conformance.sh | 3 | owner-decisions-section.sh | 37 |
| capture-guard.sh | 2 | pr-body-refresh.sh | 2 |
| capture-merge.sh | 12 | readme-index.sh | 3 |
| check-plans.sh | 7 | recover-at-close.sh | 1 |
| claims-ledger.sh | 1 | report-carried-streams.sh | 2 |
| cloud-start.sh | 2 | resolve-commit.sh | 1 |
| delegate-cost-claims.sh | 6 | review-report-untrack.sh | 1 |
| env-profile.sh | 4 | routing-record.sh | 1 |
| feature-lifecycle.sh | 26 | session-share.sh | 2 |
| gate-readable-failures.sh | 1 | session-start.sh | 1 |
| generated-hand-edit.sh | 1 | split-tests-pair.sh | 1 |
| held-pr-no-merge-request.sh | 2 | start-tree-guard.sh | 1 |
| orchestrator-brief.sh | 1 | subagent-capture.sh | 18 |
| owner-brief-scope.sh (W1e among them) | 10 | subtree-chain.sh | 2 |
| sync-check.sh | 2 | template-version-bump.sh | 8 |
| tiered-gates.sh | 3 | update-cloud-branch.sh | 3 |
| vanilla-pair.sh | 6 | | |

Not done: a `| head` under `pipefail` can cut its upstream off in the same way, but the
brief named `| grep -q`.

## 3. #191's leftovers — all three fixed

All in `analysis/capture_planning.py`'s transcript loading. New helpers
`read_transcript_copy` and `session_subagents` sit beside `load_session` and
`merge_session_copies`. The call sites changed: `last_branch_instant`'s walk,
`price_session_in_window` and `capture_feature`'s walk and pinned fallback.
Session selection is untouched.

- **Parsed twice:** the walk parsed `<id>.jsonl`, then `load_session` parsed the same file
  again. `load_session`/`merge_session_copies` take `loaded={path: lines}`. 19r counts the
  parses in-process: 2 before the fix, 1 after.
- **Split subagent under-priced:** the feature walk met the same `agent-<id>.jsonl` under
  two directories and priced the first, skipping the second as the same id.
  `session_subagents` merges a subagent's copies as a session's are, in all three readers;
  `price_session_in_window` had its own copy of that merge, now replaced by the helper. 19n
  failed before, 19o passed before too (a regression guard).
- **Unreadable copy:** `load_transcript_lines` raised `UnicodeDecodeError`/`OSError` and the
  capture exited 1. Now the copy is skipped with `transcript <path> could not be read
  (<error>); skipped`. 19p–q failed before.

Nothing filed for item 3.

## Checks that failed on a first run

None in the gate. While building: the driver's first draft never forked (`PYTHONUNBUFFERED`,
above); 19n–r were run against the pre-fix `capture_planning.py` to see them fail (four
failed, 19o passed, as above).
