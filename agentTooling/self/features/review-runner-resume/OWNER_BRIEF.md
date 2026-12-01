These gaps came up while orchestrating features in ssdesai/humanNetworkMap. The owner has put humanNetworkMap feature work on hold until these fixes land, so the lifecycle there runs cleaner.

### 2. Review passes not in the manifest's `plans`

`run-review.sh` launches `NN-audit-opus` and `NN-conformance-opus` but doesn't add their stems to the manifest's `plans`, so those passes go unpriced.

### 4. Conformance reads the vendored tree first

Conformance reads the vendored `agentTooling/` tree first, so a big subtree pull fills the diff cut before the feature's own files.

### 6. `run-review.sh` can't resume cleanly after its runner dies partway

In humanNetworkMap's `item-dates`, the round-1 runner died on the account's 5-hour usage limit after the conformance pass and before the review. The brief was left in `review/inprogress/`. A plain re-run was refused ("no conformance check beside a resumed brief"), and the implementer had to move the brief back to `review/incomplete/` by hand. The runner should resume, or re-queue, by itself.

## Scope

- **Owned:** 2, 4, 6.
- **Not owed:** none.
- **Process:** none.
