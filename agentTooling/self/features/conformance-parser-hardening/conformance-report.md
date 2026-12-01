## Conformance

| Item | Evidence | Result |
|---|---|---|
| 1 | `conformance.py:447` `fence_step` with `FENCE_OPEN_RE`/`FENCE_CLOSE_RE`, used in `numbered_items`, `scope_sections` and `split_sections`; tests U11a (the backlog assertion: a four-space pseudo-fence around a `[decide]` section, then a `None` section, holds) and U11b–U11e in `self/tests/owner-decisions-section.sh`, and U1f–U1h in `self/tests/owner-brief-scope.sh` | done |
| 2 | `conformance.py:886` `render_acceptance` / `escape_row` / `escape_outside_code`, and `uncommented` applied in `compose_body` to the notes, verdict and other sections; tests U12a (the acceptance section holding ` ## Needs your decision` and `None`), U12b–U12d, U12e (a deviations section ending `<!--`, with the verdict and later sections still rendered), U12f and U12g in `self/tests/owner-decisions-section.sh` | done |
| 3 | `conformance.py:623` `decoy_text` and `SCOPE_DECOY_LABEL_RE` with `SCOPE_DECOY_COLONS`, plus `scope_sections(with_end=True)` for the closing heading; tests `scope_refused` D6–D12 and D14 (all eight spellings) in `self/tests/owner-brief-scope.sh` | done |
| 4 | `feature-close.sh:773` builds the tracked list from the empty tree with `CONFORMANCE_EXCLUDES` and passes `--bookkeeping`; `conformance.py:1165` `bookkeeping_patterns`, checked in `carry_forward`; tests V1q in `self/tests/brief-conformance.sh` and Z3g (a round-3 `done` citing `NOTES.md`, that file then rewritten, and the close refuses) | done |

## Out of scope

None
