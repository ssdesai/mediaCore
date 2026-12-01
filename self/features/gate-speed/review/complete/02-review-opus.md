# 02 — review: gate-speed

Round 2. Round 1 judged head `6fd0c25` clean, with its security audit and conformance
check clean too (`../../review-report.md`, `../../audit-report.md`,
`../../conformance-report.md`). Two commits followed. The close refuses any commit that no
review has read, so this round reads them. "No findings" is a legitimate verdict: say so if
both commits hold the contracts below.

## What the feature was supposed to do

Unchanged from round 1 (`../complete/01-review-opus.md`, `../../OWNER_BRIEF.md` items 1 to
3). The two new commits change no code. They are:

1. `9c20de6 gate-speed: backlog` — files the round-1 security audit's one non-blocking
   finding in `self/BACKLOG.md` (the claim check passes over an unreadable transcript
   without reporting it; `--list-sessions`/`--list-subagents` still crash on one), as the
   audit report asked.
2. `08812b9 gate-speed: feature record's goal and plans` — fills in
   `self/features/gate-speed/README.md`, which `feature-close.sh` refused while it was still
   the template: the title and goal paragraph, the Plans table, what was built directly, and
   Deliberately excluded. The Levels and Contracts sections are deleted (one level). The
   machine-readable fence is untouched.

## The diff

Base is the round-1 head: `git diff 6fd0c25..HEAD`, which touches only `self/BACKLOG.md`
and `self/features/gate-speed/README.md`. To check a claim in those files against the
feature's code, read `git diff origin/main...HEAD` (fetch `origin main` first).

## Contracts to hold it to

- The `self/BACKLOG.md` entry states the audit's finding accurately
  (`../../audit-report.md` → "Non-blocking findings"): the input, head's and base's
  behaviour, the fix it proposes, an assertion that would catch it, and who raised it.
  It follows the entry shape the file's header describes. The `gate-speed` entry above it,
  on a parallel gate, is unchanged from round 1.
- The feature README's prose matches the code and `NOTES.md`: the timings (1,036 s → 100 s
  for the four hook tests; 31 min 32 s → about 16 min for the gate), the counts (173 grep
  rewrites in 33 files), the helper names, and the files named as built. Its Plans table
  lists exactly the stems in the fence's `plans` (plus this round's, which the runner adds).
- The machine-readable fence is byte-identical to round 1's except for what the harness
  writes itself (`plans`, `session_window`).
- No code changed after `6fd0c25`.

## Verdict
