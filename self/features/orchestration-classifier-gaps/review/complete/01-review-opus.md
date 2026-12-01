# 01 — review: orchestration-classifier-gaps

Judge this diff against `OWNER_BRIEF.md` (its four items, all owned) and the contracts below.
"No findings" is a legitimate verdict: say so plainly when the diff does what the items ask
and keeps the contracts.

## What the feature was supposed to do

Four items, closing five `self/BACKLOG.md` entries:

1. **Parallel features that edit the same files.** Docs only. `ORCHESTRATION.md` tells the
   orchestrator to compare the files each implementer brief names before running features side
   by side, and to sequence them or fix the shared interface in both briefs. `AGENT_PLANS.md`
   gains a splitting rule: carried-in items, or two kinds of acceptance, become their own
   feature. `templates/plans/ORCHESTRATOR_SESSION_BRIEF.md` says the same where it tells the
   orchestrator how to brief its children.
2. **The owner brief is mandatory for an orchestrated start.** `feature-start.sh
   --orchestration <slug>` without `--owner-brief` is refused before anything is written,
   naming the flag. A start with no `--orchestration` keeps today's behaviour (the brief stays
   optional). `--backlog` starts are unaffected (they already refuse both flags).
   `templates/plans/ORCHESTRATOR_BRIEF.md`'s start line carries `--owner-brief`.
3. **Normalized repo names in the record classifier.** `analysis/roots.py`
   `legacy_record_claim` normalizes each `features[].repo`, and the home names, the way
   `capture_planning.repo_display_name` derives a repo name (last path segment, `.git`
   stripped), whitespace stripped, `casefold()`, through ONE shared helper rather than a second
   copy. `" consumer"` and `"consumer.git"` read as the consumer's; a fence listing `consumer`
   and `agentTooling.git` (or `"agentTooling "`, or agentTooling's origin URL) is ambiguous.
4. **Every fence, and an unparseable fence refused.** The classifier reads the union of every
   fence's `features` (not only the last); a record whose first fence lists `agentTooling` and
   whose last lists only the consumer is ambiguous. A record whose fence does not parse, or
   whose `features` is not a list of dicts with string `repo`s, is unclassifiable:
   `orchestration-start.sh <slug>` exits 1 naming the file and writes nothing. The hook's G9
   decision (`orchestrator_record_is_stranded`) must agree with `roots.py` on every tested case.

Excluded: the escalated-round count (the sibling feature `round-integrity`);
`plan-runner-roots.sh`, `run-review.sh` and `feature-close.sh` are not to be edited here; the
BACKLOG entry "An edited `analysis/roots.py` still decides `orchestration-start.sh`'s
refusals" is not in scope.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff.

## Contracts to hold it to

- `roots.legacy_record_claim` stays the ONE classifier every record tool, `roots.py stranded`,
  `roots.py start-refusal` and `orchestration-start.sh` derive from; its answers are
  `CLAIM_STRANDED`, `CLAIM_AMBIGUOUS`, `CLAIM_OWN` and a new unclassifiable answer, whose
  start refusal names the record's README. `roots.py start-refusal` still prints exactly
  `shared_rules.ROOTS_CLI_GO_AHEAD` on exit 0 to go on, and `orchestration-start.sh` still fails
  closed on anything else.
- The hook (`hooks/allow-repo-commands.sh`, `orchestrator_record_is_stranded`) still decides in
  its own process and runs nothing from `analysis/`; it approves the record move only when
  `roots.py` would answer stranded, on every case the tests hold; a missing `shared_rules.py`
  or `orchestrator_role.py` approves nothing. This is an audit path: no approval the base
  refused, other than what the agreement with `roots.py` requires, should appear.
- `hooks/shared_rules.py` stays stdlib `re`/`sys` only with no I/O at import
  (`self/tests/shared-rules.sh` S1); no other file restates one of its literals (S3); any
  binding of a shared value is a reference (S2).
- `capture_planning.repo_display_name` returns what it returned before for every input (the
  brief header's repo half and the claims ledger depend on it).
- agentTooling's own shipped records (`self/orchestrations/*`) all still classify (none becomes
  unclassifiable), so a consumer's start of an unrelated slug is unaffected.
- Tests: `self/tests/orchestration-records-in-repo.sh` (R15: the items 3–4 assertions, three-way
  agreement of `roots.py stranded`, the start and the hook), `self/tests/hook-editable-inputs.sh`
  (`CLASSIFIER_AGREES` rows equal in both columns), `self/tests/brief-conformance.sh` (S1f: the
  orchestrated start without a brief is refused naming the flag, nothing written; the template's
  start line carries the flag), `self/tests/feature-lifecycle.sh` (S2h now passes a brief).
- Docs: `ORCHESTRATION.md`, `LIFECYCLE.md`, `AGENT_PLANS.md`, `analysis/README.md`,
  `hooks/README.md` describe the new behaviour; the five BACKLOG entries named in the owner's
  request are gone and no other entry was removed.

## Verdict
