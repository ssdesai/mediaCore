Handed over 2026-11-30 from the "backlog management" project at the owner's request: "Next is item 6, the orchestration/classifier gaps: parallel file collisions, an optional brief, the escalated-round count trusting the commit subject, and the classifier recording repo names and the last fence." The orchestrator split item 6 in two (the round-count part is the sibling `round-integrity`) and proposed this scope; the owner answered "ya".

### 1. Parallel features that edit the same files

Parallel features that edit the same files cost each other rounds, and nothing checks for it (the `self/BACKLOG.md` entry of that name).

### 2. The owner brief is optional

An orchestrated feature can still start without `--owner-brief` and skip the yardstick (the entry "The owner brief is optional, so an orchestrated feature can still skip the yardstick").

### 3. The record classifier's repo names

`legacy_record_claim` compares raw `repo` strings, lower-cased only (the entry of that name).

### 4. The record classifier's fences

Only a record's last fence is counted when it is classified, and a vendored record whose last fence cannot be read counts as agentTooling's own (the two entries of those names).

## Scope

- **Owned:** 1, 2, 3, 4.
- **Not owed:** none.
- **Process:** none.
