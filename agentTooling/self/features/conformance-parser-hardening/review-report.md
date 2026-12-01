Verdict: clean

# Review 02: conformance-parser-hardening

## What the batch was supposed to do

The owner reads the PR page, but the close reads `conformance.py`. Wherever the two disagree about where a fence, a section or a Scope label is, the owner and the close can be looking at different things. The owner brief asks for four of those gaps to be closed:

1. Fences are read as CommonMark reads them, through one matcher.
2. A report can no longer draw a look-alike "Needs your decision" heading, and a `<!--` can no longer hide the sections after it.
3. A Scope decoy spelling fails closed.
4. A bookkeeping file in the feature's own directory can no longer anchor a carried `done`.

Round 1 found all four done and returned a clean review, audit and conformance check. Since that head, two commits landed and nothing else changed:

- `backlog` files the audit's eight non-blocking findings and round 1's two suggestions in `self/BACKLOG.md`.
- `manifest` fills in the feature README's prose.

## Does it do it

Yes. `conformance.py`, `feature-close.sh`, `plan-runner-roots.sh`, the tests and `LIFECYCLE.md` are unchanged since round 1's judged head, so round 1's evidence still holds. Audit 02 confirms the three audit-path files are byte-identical.

**The new BACKLOG entries.** I checked each one against audit 01's findings table at `ae5e9fbd`, and each describes its finding truly:

- **F1:** the dotless and dotted capital I. The entry correctly says these spellings are refused on `main` and accepted now.
- **F2 and F8:** the Scope decoys the rule still misses, including a decoy under a later heading.
- **F3–F6:** a report section or item heading inside a fence.
- **F7:** a cell split at `\\|`.
- **Round 1's two suggestions:** the Z3g gap and the docstring clause.

The spellings, the base-versus-head behaviour and the suggested assertions all match the audit.

**The manifest prose.** It describes the diff truly:

- four entries closed
- one shared fence matcher
- the acceptance section carried as table rows only, with `<!--` escaped
- eight decoy spellings refused
- bookkeeping excluded from the carry
- the exclusions: container-block fences, the other three crafted shapes, and `pr.sh`

The machine-readable fence was not touched by hand: the commit's hunk ends at `## Machine-readable`.

The gate report reads `all checks passed`, with nothing skipped.

## Fixed in this pass

- `self/features/conformance-parser-hardening/README.md`: corrected a typo, "(items 1)" to "(item 1)".

## Escalated to the next round

Nothing.

## Acceptance

| Item | Evidence | Result |
|---|---|---|
| 1 — The FENCE_RE gap | `conformance.py` `fence_step`, unchanged since round 1; `owner-decisions-section.sh` U11a–U11e; `owner-brief-scope.sh` U1f–U1h | done |
| 2 — A look-alike decisions heading | `conformance.py` `render_acceptance`, `uncommented`; `owner-decisions-section.sh` U12a–U12g | done |
| 3 — Scope labels that render but are not parsed | `conformance.py` `decoy_text`; `owner-brief-scope.sh` eight decoy spellings | done |
| 4 — The carry-forward and bookkeeping files | `feature-close.sh` `--tracked`/`--bookkeeping`; `brief-conformance.sh` V1q, Z3g | done |
| Plan: the new BACKLOG entries describe the audit's F1–F8 and round 1's suggestions truly | `git show 4f555774`, checked against `audit-report.md` at `ae5e9fbd` | done |
| Plan: the manifest prose is true of the diff, and its fence is untouched | `git show 998d2920` (hunk ends above `## Machine-readable`) | done |
| Contract: `./self/gate.sh` passes | `self/gate-report.txt`: all checks passed | done |

## Deviations from the brief

- [note] Under item 3, `decoy_text`'s NFKC and casefold no longer fold `ı` and `İ` the way `main`'s `re.IGNORECASE` did, so `1. Owned ıtems: 2` is now accepted. Audit 01 classed this as non-blocking (F1), and it is filed in `self/BACKLOG.md`.
- [note] Item 1 closes the top-level fence gap only. A fence inside a list item or blockquote is still misread, as on `main`, and is filed in `self/BACKLOG.md`.
