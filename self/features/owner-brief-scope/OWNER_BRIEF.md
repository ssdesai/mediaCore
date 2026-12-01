# Owner brief — owner-brief-scope

The owner's request (2026-11-21): "I want to carefully go through the backlog items in terms of
importance and fix design issues causing them ... make sure design and implementation are
clean." This feature is the first and highest-ranked of those fixes: the close/conformance
pipeline judges a feature against a whole brief with no scope and no record of owner rulings,
and its only exit is a hand-opened PR plus a records-only PR. The items below are the
`self/BACKLOG.md` entries it closes, as the owner's coordinator selected them.

## 1. An owner brief carries a scope, and conformance judges only owned items

From `self/BACKLOG.md`, "An OWNER_BRIEF has no scope, so a feature is judged on items other
features own": `feature-start.sh` requires an OWNER_BRIEF `## Scope` section (owned / not owed /
process) when an owner brief is given, and conformance judges only owned items and reads the
feature's recorded rulings as evidence. Assertion: an item listed under "not owed" is not
judged, and the close does not refuse on it; a process item is not judged by the check.

## 2. A recorded owner ruling lets the close go on, with the cost records in the same PR

From `self/BACKLOG.md`, "A conformance refusal has no override, so the only way past one is a
PR opened by hand, which skips the cost capture": the close accepts a recorded owner reason for
an item (`rulings.md` in the feature directory, which conformance also reads) and still runs
the capture and commits the records before the PR opens. Assertion: a feature whose
conformance refuses only on items `rulings.md` names closes through `feature-close.sh`, with
`report.json` in its own PR, and that PR is marked as deviating and names each ruled item.
Owner's words: "needing a records only pr also seems like a bad design".

## 3. A lazily numbered owner list does not collapse items onto one id

From `self/BACKLOG.md`, "A lazily numbered owner list collapses its items onto one id":
`conformance.py items` on a brief written `1. **Add A.**` / `1. **Add B.**` prints ids `1` and
`2` (numbered by position as a renderer does), or refuses the brief.

## 4. The backlog and the docs say what is closed and what is left

Remove the backlog entries this feature closes (and the (a)/(b) parts of "The other three
proposals of the 2026-11-21 close rework"), update `LIFECYCLE.md` → "The owner's brief and the
conformance check", `templates/plans/ORCHESTRATOR_BRIEF.md` and every README of a folder
touched, so a coordinator writing the next owner brief writes a Scope section.

## Scope

- **Owned:** 1, 2, 3, 4.
- **Not owed:** conformance verdict carry-forward between rounds ("flips done→partial"), a
  budget of docs-only rounds past the cap, making conformance advisory, the audit's "no worse
  than base" bar — later features.
- **Process:** starting the feature, the gate, the review, the close.
