Reported 2026-11-30 by humanNetworkMap's research-queue orchestrator; the owner answered "you can start it" to the fix below.

### 1. Conformance cannot see a deliverable inside the feature's own folder

`run-review.sh` leaves the feature's own `plans/features/<slug>/` folder out of the diff it hands the conformance pass (`exclude=":(exclude)$FEATURES_LABEL/$FEATURE_SLUG/"`). A measurement-only feature that delivers only a `FINDINGS.md` inside that folder therefore gets "No diff content was supplied", every owner item is marked not done, and `feature-close.sh` refuses even after a clean review. humanNetworkMap's `gate-time-profile` (2026-11-30) closed only on an owner ruling. The proposed fix: include in the conformance diff whatever in the feature folder is not the lifecycle's own bookkeeping (manifest, review plans, reports, timing and cost files).

## Scope

- **Owned:** 1.
- **Not owed:** none.
- **Process:** none.
