Verdict: escalated

# Review — start-light-path

## What the batch was supposed to do

Three owner items, all about the start of a feature in a cloud container:

- **1:** a cloud implementer whose transcript says `gitBranch: HEAD` throughout is priced by its feature with no hand step.
- **5:** a `--backlog` start and close for a change to the BACKLOG file alone. Also remove the leftover `self/features/backlog-cost-capture-gaps/` folder.
- **7:** find out whether the base gate hangs during a start, and make a slow gate visible.

## Does it do it

Mostly yes, with one contract gap in the backlog close.

**Item 1.** The cloud start now pins its own session through `manifest.py init --session`, or `pin-session` on a resumed start. It does this only when `coordinator_check.py --pinnable` shows three things: the session's transcript is found, it begins in this checkout, and no orchestration record names it. So a session coordinating from outside the checkout keeps the advisory and gets no pin (W1d). Test H1 is the brief's assertion: a transcript that says `HEAD` on every line is selected `pinned`, and `report.json` prices the implementer above zero. Its control, unpinned, claims nothing. These docs agree with the code: `LIFECYCLE.md`, `ORCHESTRATION.md`, `TEMPLATE.md`, `analysis/README.md`, `PROJECT_FACTS.md` and the start's header and printed lines.

**Item 5.** The `--backlog` start reuses the start's own code up to the branch cut, so it gets every refusal on the name and every cloud refusal. It then exits before the hook, the gate, the manifest, the review stub, the routing record and the start commit. It refuses each flag that would write a record, by name.

The `--backlog` close:
- branches off before the ordinary close's refusals;
- refuses a dirty tree before `pr.sh`, an existing feature record, and the base branch;
- checks that the backlog file is still `100644` at HEAD;
- opens the PR through `pr.sh` with auto-merge and the conformance variables removed from its environment;
- runs no capture, no review and no merge request.

No hook changed: the push is `pr.sh`'s, run as a subprocess of the close. The leftover folder is removed whole, and nothing on the tree names it. Of #190's entries in `self/BACKLOG.md`, only the item-1 entry is removed. That is correct: `origin/main` has no commit after the #190 merge (`195c5dd`), so none of the other three fixes has landed. `session-start.sh` shows the backlog hint on `main` and on a detached HEAD (C4e). `LIFECYCLE.md` and `CONVENTIONS.md` describe the new path.

**Item 7.** NOTES.md diagnoses the gate as slow, not hung: 39 min 53 s for 260 checks, with per-check timings, four hook self-tests taking about 24 minutes, and the cost explained at about 6,500 fresh `python3` hook processes of about 0.09 s each. It also explains why the start changes nothing except that it threw the output away. `self/gate.sh` now prints `run <label>` when a check starts and adds the duration to its `ok`/`FAIL`/`note` line. The report format, exit codes and resume are unchanged, and the gate is green. `feature-start.sh` passes those lines through behind `gate +MM:SS` (G6). `LIFECYCLE.md` says to expect about 40 minutes and to allow 75. Neither the gate's speed nor `self/tests/allow-repo-commands.sh` changed, as the owner asked.

The gate report ran in full (`all checks passed`, nothing skipped).

## Fixed in this pass

Nothing.

## Escalated to the next round

1. **The backlog close does not compare paths NUL-separated, and a file can slip into the PR past its allowlist.** In `feature-close.sh:326-331` (`backlog_close`), git outputs `--name-only -z`, but `tr '\0' '\n'` turns the separators back into newlines. The result is held in a variable, then read line by line.
   - **The bypass:** a committed file named `self/BACKLOG.md` plus a trailing newline. git prints `self/BACKLOG.md\n\0`. That becomes `self/BACKLOG.md\n\n`, and `$(…)` strips the trailing newlines. The only "path" compared is then `self/BACKLOG.md`, so `others` stays empty. The mode check reads the real `self/BACKLOG.md` (`100644`), and `pr.sh` opens a PR carrying the extra file.
   - **A second case:** a name holding two backlog paths joined by a newline splits into two lines that both pass.
   - **Why this one matters and `audit_paths_in_range` does not:** that function uses the same pattern (`plan-runner-roots.sh:318`), but splitting is harmless there. It flags any piece under an audit prefix, so the error can only add flags. An equality allowlist is the case it breaks.
   - **What it contradicts:** the code's own comment ("read NUL-separated so a name git would quote is compared as it is"), NOTES.md item 5, and the review brief's contract.
   - **Fix:**
     1. Write the diff to a temp file: `git … -z "$diff_base...HEAD" > "$tmp" || refuse …`.
     2. Read it with `while IFS= read -r -d '' path; do …; done < "$tmp"`.
     3. Count the entries for the "changes nothing" refusal.
     4. Refuse any path that is not byte-equal to `$backlog_file`, the empty path included.

   (No process substitution with `wait $!`: it is not portable to bash 3.2.)
   - **Missing test:** add `cloud-start.sh` BL2e. Commit a file whose name is `self/BACKLOG.md` followed by a newline, next to a real backlog edit, and assert the close exits 1 with no forge call.

2. **Missing assertions for refusals the contract names.** The close also refuses a rename, a deletion, a mode change or a gitlink beside the backlog file, an existing feature record for the slug, and running on the base branch. None of these has a test; BL2a–BL2c cover only another file, a dirty tree and the accepting case. Add BL cases:
   - `chmod +x self/BACKLOG.md`, committed, is refused;
   - `git rm self/BACKLOG.md`, committed, is refused;
   - a `self/features/cs-blog/` directory present makes the close refuse;
   - the close run on `main` is refused.

   Each should assert that no forge log is written. This is cheap work for a lower model, and the gate would hold these refusals from then on.

## Acceptance

| Item | Evidence | Result |
|---|---|---|
| 1 — A detached-HEAD cloud implementer is claimed by no feature | `feature-start.sh:1010-1019` (pin via `coordinator_check.py --pinnable`), `analysis/coordinator_check.py` `pinnable`; `self/tests/cloud-start.sh` H1a–H1d, W1d, A1g, N1c, N4 | done |
| 5 — No lightweight path for a docs-only change from a cloud session | `feature-start.sh` `--backlog` (refusals at :370-389, exit at :886-903); `feature-close.sh` `backlog_close`; leftover folder removed; `cloud-start.sh` BL1a–BL2d, `session-start.sh` C4e | done |
| 7 — The base gate hung during `feature-start.sh --self` | NOTES.md "Item 7" (timings, diagnosis: slow, not hung); `self/gate.sh` `_record` run/duration lines; `feature-start.sh` `gate_progress`; `LIFECYCLE.md` step 2; `cloud-start.sh` G6 | done |
| Contract: start refusals apply unchanged to `--backlog`; record-writing flags refused | `feature-start.sh:370-389`; `cloud-start.sh` BL1d, BL1e | done |
| Contract: ordinary start's outputs unchanged except the cloud coordinator in `sessions` | `cloud-start.sh` A1–A4, G1–G5, N1–N4 pass on the green gate | done |
| Contract: `manifest.py init --session` (or `pin-session`) is the only writer of the pin | `feature-start.sh:1054-1081` | done |
| Contract: backlog close skips capture, review and merge request; refuses a dirty tree, an existing record and the base; compares paths NUL-separated with renames off and submodules never ignored | `feature-close.sh:303-366`; NUL comparison defeated by `tr '\0' '\n'` at :326 (escalation 1); rename, mode, gitlink, record and base refusals untested (escalation 2) | partial |
| Contract: `self/gate.sh` keeps its contract with `run-batch.sh`; only stdout gains lines | `self/gate.sh` `_record`; `self/gate-report.txt` VERDICT `all checks passed` | done |
| Contract: tests for the detached-HEAD pin, the backlog start and close, and the gate's progress, each in `self/tests/README.md` | `cloud-start.sh` H1, BL, G6; `self/tests/README.md` entries for H1, BL, G6, W1d, C4e | done |
| Contract: READMEs of touched folders still describe them; README-index check passes | `analysis/README.md`, `self/README.md`, `self/tests/README.md`, root `README.md`; gate green | done |
| Contract: no model identifier committed, no edit under `.claude/`, no edit in another feature's folder except removing `backlog-cost-capture-gaps` | `git diff origin/main...HEAD --name-status` | done |

## Deviations from the brief

- [note] The backlog close also refuses `--no-push`, `--allow-unclaimed` and a detached HEAD, which the request did not name; all three follow from "it always pushes, and it has no build to claim".
- [note] The backlog start accepts `--no-gate` as a no-op (it runs no gate anyway); every other record-shaping flag is refused.
- [note] Three of #190's four BACKLOG entries remain, because none of their fixes is on `origin/main` yet (the brief removes an entry only once its fix has landed).
- [note] A cloud coordinator whose transcript does carry the branch is now selected `pinned` rather than `by branch` (A3b, N1e), which is the mechanism item 1 chose; its cost is the same.
