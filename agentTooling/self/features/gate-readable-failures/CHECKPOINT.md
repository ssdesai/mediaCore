# Checkpoint: gate-readable-failures

status: committed
updated: 2026-11-27T05:33:07Z
gate: green on the head (self/gate-report.txt, 2026-11-27T05:33:45Z, "all checks passed",
  the new self-test included). Before that, run green by hand: self/tests/
  gate-readable-failures.sh, gate-resume.sh, sync-check.sh, template-versions.sh,
  template-version-bump.sh, self-settings.sh, readme-index.sh, feature-readme-check.sh,
  verdict-readers.sh, level-sentinel.sh, tiered-gates.sh; check-readme-index.py; bash -n
  on both gates and the two test files edited.

## Slices
- [x] acceptance tests — self/tests/gate-readable-failures.sh, committed first (b11921c;
      red on the unchanged gates but for the guards I10a-c, I11, F2, F4, F9)
- [x] 1. failure lines ahead of the tail in a failing section (`_failure_lines`, `_section`)
- [x] 2. interruption: `gate_run_check` (background job, own process group),
      `gate_interrupted` and its trap, `gate_orphan_guard` for SIGKILL, the temporary
      index made in `gate_state_init`, the template's reset block
- [x] 3. template-version 4 on both gates, TEMPLATE_VERSIONS row and comment,
      sync-check.sh's pinned version
- [x] READMEs (root "Adopting gate.sh version 4", templates/, self/, self/tests/ row,
      PROJECT_FACTS, AGENT_PLANS), the gate's `record` and syntax row, backlog (one entry
      removed, one narrowed), NOTES.md, the feature README

## Learned
- Hash: `grep -v '^# template-version:' templates/plans/gate.sh | shasum -a 256`; ANY edit
  to the template after recording it fails template-versions.sh until re-recorded.
- The interruption block and the resume functions are the same text in both gates
  (diff them after an edit); only the rule line and the marker comment differ.
- A test that backgrounds a gate needs `set -m` around the launch, or the gate starts
  with SIGINT ignored and cannot trap it.

## Resume
- Nothing to resume: next is the coordinator's `GATE_RESUME=1 ./self/gate.sh`, then
  `./run-review.sh --self gate-readable-failures`.
- If the gate is red: `bash self/tests/<the red test>.sh`, fix, re-run that file.
