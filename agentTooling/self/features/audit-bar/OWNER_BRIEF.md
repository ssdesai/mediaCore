# Owner brief — audit-bar

The owner's request (handoff of 2026-11-23, "Queue, by importance", item 2; the owner's words,
unchanged): "The audit bar. A finding stops blocking when head refuses a superset of what base
refused for a reason; today a stub roots.py still escalates. Discuss the per-PR/periodic split
with the owner first."

The discussion happened on 2026-11-23. The implementer proposed the three per-PR rules below,
with the periodic full-surface audit filed as a backlog entry and not built, and the owner
answered "Yes". The items below are that proposal, in the words the owner approved.

Background the proposal rested on: in `conformance-carry-forward` (#182) all 47 blocking
findings across three audit rounds were crafted text in the conformance reviewer's own report.
They blocked because the base had no carry-forward, so the base "refused" every such input and
the template's per-input rule called each a regression. Anyone who can write that report can
write `done` on the base, so none gave anyone a new ability. The audit never asks who can
write the input.

## 1. Writer rule

The audit names who can write each input. A finding blocks only if that writer cannot already
get the same outcome on the base. This widens the existing `pre-existing capability` class,
and it would have cleared #182 in round 1.

## 2. Superset rule

As written in the backlog ("The security audit blocks on any reachable input, with no 'no
worse than base' bar"), for accidental base refusals: a finding is non-blocking when head
refuses a superset of the tampered inputs base refused for a reason. Assertion: the audit
template states it, and the stub-`roots.py` fixture is reported non-blocking.

## 3. One discovery round

Round 1 hunts freely. Later rounds only re-run the earlier blocking findings and attack the
fix's own diff. A new class found later is filed to the backlog as non-blocking. This is what
guarantees the rounds converge.

## 4. File the periodic full-surface audit

The periodic full-surface audit is a backlog entry for the owner to run when they choose, not
built now, to protect the budget. File it in `self/BACKLOG.md`.

## Scope

- **Owned:** 1, 2, 3, 4.
- **Not owed:** none. Outside this feature and not numbered above: building the periodic
  full-surface audit, fixing the findings `conformance-carry-forward` left open, and the rest
  of the queue — later features.
- **Process:** none. Starting the feature, the gate, the review and the close are process
  and carry no item number.
