# Notes — round-integrity

## Item 1: which evidence binds a round commit to its pass

The two candidates the BACKLOG entries named were a `plan_end` stamp naming the commit's sha,
and the commit moving the round's queue files from `inprogress/` to `complete/`. Chosen: the
`plan_end` stamp — a line of a review plan (neither `NN-audit-*` nor `NN-conformance-*`) in
the feature's `timing.jsonl` whose `head` is the commit's sha and whose `round` is the N of
its subject. A line stamped before lines carried a `round` binds its head to whatever round
the subject gives (`ROUND_UNSTAMPED`, `round_head_recorded`): it still names the commit its
pass made, and reading it as round 1 would refuse every older feature's later rounds — the
gate's `feature-lifecycle.sh` RF case, which strips `round` from every `plan_end`, caught it.

Why:

- It is the record the close already stands on. `feature-close.sh` takes the judged round's
  verdict, head and round from exactly that line (`review_plan_end`); binding every earlier
  round to the same kind of line adds no file the close did not already trust.
- `run-review.sh` writes it right after it makes the commit (`flush_plan_end
  head=<HEAD after commit_pass_output>`), under the round `run_all` fixed at the start of the
  pass. Nothing else in the harness writes a `plan_end` with a `head`.
- The queue-move evidence is weaker on its own: a hand commit can `git mv` a plan file into
  `complete/` as easily as it can carry a subject, and a pass resumed from `inprogress/` or a
  review capped into `failed/` does not always show the move in its round commit.
- It also pins the round number: a real round commit whose sha the stamp names under another
  round (an empty pass stamping an earlier commit, before item 2) does not count as the round
  its subject claims.

What it does not defend: a forged `plan_end` line. Writing one is the same act as forging the
judged round's verdict, which the close already accepts from that file; closing that needs the
runner to record round shas somewhere the implementer cannot write, which is not this
feature's.

Known edge: a pass killed between `commit_pass_output` and `flush_plan_end` (the EXIT trap
flushes the held line without a `head`) leaves a real round commit unrecorded, and the close
then refuses the branch. The window is the few lines between the two calls; the refusal names
the commit, and the history is the owner's to rule on, which is the fail-closed direction.

Where it is read: `round_timing_file` is the working tree's `<top>/<feature-rel>/timing.jsonl`,
where the close reads the judged round from. The three readers:

- `audit_escalated_rounds`: only recorded round commits, one per round number, that change
  the audit report (`diff-tree --root`, so a side branch's merge cannot stand in).
- `feature-close.sh`'s carry-forward: `round_commit <checkout> <judged-head> …`, the recorded
  commit of each earlier round on the first-parent line.
- `check_round_budget`: `round_commit … HEAD …` for the previous round, after
  `round_commit_problems` — any unrecorded or doubled round commit leaves the round uncovered
  and is named in the refusal (the B14 case).

And the close refuses (`round_commit_problems` over every parent of the judged head, so a
merged side branch is walked too) any `<slug>: review round <N>` commit no pass recorded, and
any round number two such commits carry, naming each by short sha.

## Item 2: an empty pass

The plan whose `plan_end` is still held when `run_all` returns is the last plan the pass
finished (`PLAN_END_HELD_PLAN`, plan-runner-lib.sh). When it is empty, or an audit or
conformance stem, no review plan ran: the pass prints that no verdict was recorded and no
round committed, and skips the verdict block entirely (no rework brief, no archived report, no
round commit, no stamps commit). Tested by `brief-conformance.sh` E1, which reproduces the
BACKLOG's case (an empty queue and an old report on disk).

## Item 3: the docs rule in the feature's own folder

`round_docs_path` keeps a path under `<features>/<slug>/` docs-only when it is a member of
`CONFORMANCE_BOOKKEEPING` (the same list the conformance diff and the carry-forward leave
out: a directory member by prefix, `gate-report*.txt` as a glob, the rest by exact name), or
when its extension is `.md` or `.txt` (`ROUND_DOCS_FEATURE_EXTENSIONS`) and it is left a
regular non-executable file or deleted — the same mode rule a `README.md` gets. A document
there (`FINDINGS.md`) is docs; any other file (`prototype/x.py`, a `.json` fixture, a `.sh`)
is code, which the conformance diff reads, and a rework of it past the cap needs the owner's
go-ahead. Bookkeeping keeps no mode rule, as before: its members are the harness's own.

## Item 4: the audit stem added twice

Already gone on `main`. Since `review-runner-resume` (#193) nothing in `run-review.sh` writes
`plans[]` but `reconcile_review_plans`, and it never adds a stem the list already holds or it
has already queued for adding:

    for p in ${plans[@]+"${plans[@]}"} ${missing[@]+"${missing[@]}"}; do [[ "$p" == "$stem" ]] && listed=1; done

`queue_security_audit` and `queue_conformance_check` only write the plan file ("Its stem
reaches plans[] through reconcile_review_plans"). Tests that hold it: `security-audit.sh` R2
(a second queueing of the same audit stem leaves it listed once), M1d, and S6 (new: after two
audited rounds every stem in `plans[]` appears once, `02-audit-opus` included).
