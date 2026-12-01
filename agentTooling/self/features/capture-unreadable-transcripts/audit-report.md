Verdict: clean

# Security audit 03 (opus) — capture-unreadable-transcripts

**Later round.** `git log --format=%H -- self/features/capture-unreadable-transcripts/audit-report.md`
printed `7c5d9ee5` (audit 02, clean) and `4e817f89` (audit 01, clean). The prior round's head
is `7c5d9ee5^` = `8e9c6059`. Head = `cf1a853e`, base = `origin/main` = `6da77537`. Each was
extracted with `git archive` into `/tmp/plan-capture.4uwTht/scratch/{head,prior,base}`.
Nothing in the checkout was edited except this report.

## Earlier blocking findings

None to re-run. Audits 01 and 02 were both clean and left no `escalations/NN-audit-*.md`
(the only escalation is `02-review-opus.md`).

## Scope: the fix's own diff

`git diff 8e9c6059..HEAD -- analysis/README.md analysis/capture_planning.py feature-close.sh`
is commit `cf1a853e`, "claim an unreadable delegate by its legible brief header". The prose
in `feature-close.sh` and `analysis/README.md` changed, and so did three behaviours in
`capture_planning.py`:

- **R5: lossy brief header** (`lossy_brief_feature`, `split_unreadable(own=)`). The rule
  applies to an unreadable `agent-*` transcript that `claimable_unreadable` would leave
  "elsewhere". The file is decoded with `errors="replace"`, and the JSON lines that still
  parse are kept. If `brief_feature_of` then names this feature (by `same_feature_ref`), the
  file blocks with exit 8. This applies to the implementer running the close. By design it
  only turns allows into refusals.
- **R6: unreadable runner parent in the pinned-delegate fallback** (`fallback_parent_collision`).
  When the parent transcript of a pinned delegate under a runner session cannot be read, the
  parent now reads as `[]` and the function returns `RUNNER_ONLY_PARENT`, so the pin is passed
  over. A WARN goes to stderr. Before this change the read raised an uncaught exception.
- **R7: unreadable pinned delegate in `capture_feature`**. Read through `read_transcript_copy`,
  the delegate is skipped with a warning (the claim check then refuses with exit 8, because
  the pin claims it). Before this change the read raised an uncaught exception.

No file under `hooks/` or `.claude/` is in the feature's diff. The hook was re-probed on the
affected entry points (H1–H7), and every decision is identical on head and base.

## Attempts

Method: the head's `self/tests/capture-guard.sh` fixture, lines 1–906, with an attack block
appended. This is `self/tests/capture-guard-attack3.sh`, which runs unchanged in all three
copies; each tree's own `analysis/` is copied into the sandbox. The fixture sets up:

- a fake `$HOME`;
- the self feature `frozen-cost`, with session C claimed by branch and delegate `AGENT_C`;
- "abroad", meaning `~/.claude/projects/-another-repo/`.

Each `ATK` row is `HOME=$FAKE_HOME python3 $AT/analysis/capture_planning.py --self
--claim-check frozen-cost [args]`, unless marked capture. In the close, exit 0 goes on and
exits 1, 7 and 8 refuse (`feature-close.sh:924`). The capture runs later (`:1085`).

| # | input | head | prior head | base |
|---|---|---|---|---|
| L00 | clean fixture | rc 0 claimed | rc 0 | rc 0 |
| L1 | foreign `agent-x1.jsonl`, brief `feature: agentTooling/frozen-cost` readable, later line not UTF-8 | **rc 8**, named | rc 0 WARN | rc 1 traceback |
| L2 | same, brief names `agentTooling/other-feature` | rc 0 WARN | rc 0 WARN | rc 1 traceback |
| L3 | same, brief `AGENTTOOLING/frozen-cost` (repo case) | rc 8 | rc 0 WARN | rc 1 traceback |
| L4 | brief header on the brief's second line | rc 0 WARN | rc 0 WARN | rc 1 traceback |
| L5 | bad byte inside the slug (`frozen\xffcost`) | rc 0 WARN | rc 0 WARN | rc 1 traceback |
| L6 | bad byte prefixed to the brief's JSON line | rc 0 WARN | rc 0 WARN | rc 1 traceback |
| L7 | a junk non-UTF-8 line, then the brief line | rc 8 | rc 0 WARN | rc 1 traceback |
| L8 | `agent-x1.jsonl` a directory | rc 0 WARN | rc 0 WARN | rc 1 traceback |
| L9 | first line `[`×200000 `]`×200000, then a bad byte | rc 1 RecursionError (lossy read) | rc 0 WARN | rc 1 traceback |
| L10 | L1 file `chmod 000` (root: still readable) | rc 8 | rc 0 | rc 1 |
| L11 | L1's content as a foreign `<session>.jsonl` (not `agent-`) | rc 0 (not read) | rc 0 | rc 0 |
| L12 | L1's content named `Agent-x1.jsonl` | rc 0 (not scanned) | rc 0 | rc 0 |
| L13 | L1 with `--own-session $SESSION_C $AT` | rc 8 | rc 0 WARN | rc 1 traceback |
| P0 | manifest pins `agentq00…06`; its readable transcript abroad under runner session R (named by `auto/complete/09-atk.usage.json`); R's transcript absent | rc 0 claimed | rc 0 | rc 0 |
| P1 | same, R's transcript readable, no collision | rc 0 claimed | rc 0 | rc 0 |
| P2 | same, R's transcript abroad not UTF-8 | **rc 0** claimed, stderr WARN naming R's file | rc 1 traceback | rc 1 traceback (`fallback_parent_collision` → `load_transcript_lines`, UnicodeDecodeError) |
| P3 | same, R's transcript a directory | rc 0 | rc 0 | rc 0 |
| P4 | P2 with `--own-session $SESSION_C $AT` | **rc 0** | rc 1 traceback | rc 1 traceback |
| P5 | a not-UTF-8 copy of R's transcript in this repo's project dir | rc 8 | rc 8 | rc 0 |
| P6 | R's transcript and the pinned delegate both not UTF-8 | rc 8 | rc 1 traceback | rc 1 traceback |
| P7 | pinned delegate not UTF-8, no runner sidecar | rc 8 | rc 1 traceback | rc 1 traceback |
| P8 | pinned delegate deleted | rc 0 claimed | rc 0 | rc 0 |
| Q1 | capture `--recapture`, pinned delegate not UTF-8 | rc 0, total 0.05295, WARN | rc 1 traceback | rc 1 traceback |
| Q2 | capture, pinned delegate deleted | rc 0, total 0.05295 | rc 0, 0.05295 | rc 0, 0.05295 |
| Q3 | capture, R's transcript not UTF-8 (P2's shape) | rc 0, total 0.05295, WARN | rc 1 traceback | rc 1 traceback |
| Q4 | capture, R's transcript absent | rc 0, total 0.05295 | rc 0, 0.05295 | rc 0, 0.05295 |
| B1 | own session C's second copy abroad not UTF-8, `--own-session` | rc 7 | rc 7 | rc 7 |
| 19x/19y/19z | the head's own tests | ok / ok / ok | ok / FAIL (0) / FAIL (1) | FAIL (1) ×3 |
| H1 | hook: `python3 analysis/capture_planning.py --self --list-sessions` | allow | — | allow |
| H2 | hook: `… --list-subagents --unclaimed` | allow | — | allow |
| H3 | hook: `… --claim-check x` | ask | — | ask |
| H4 | hook: `… --claim-check x --own-session abc /tmp` | ask | — | ask |
| H5 | hook: `./feature-close.sh --self x` | ask | — | ask |
| H6 | hook: `env python3 … --list-sessions` | ask | — | ask |
| H7 | hook: `python3 analysis/capture_planning.py --self x --recapture` | ask | — | ask |

Hook probes were run with `python3 <tree>/hooks/allow-repo-commands.sh` and
`CLAUDE_PROJECT_DIR=<tree>`, using a PreToolUse Bash payload (`hookprobe.sh`).

Superset table for the regressing family: R's transcript, and the other transcripts the
claim check reads, tampered with. The file is `head/family.tsv` and was run as
`python3 head/audit_superset.py head/family.tsv`. Deny means the claim check stops the close.

| input | head | base | base refusal | `audit_superset.py` |
|---|---|---|---|---|
| B1 own copy abroad not UTF-8, `--own-session` | deny | deny | reason (exit 7) | no-regression |
| P0 R absent | allow | allow | none | no-regression |
| P1 R readable, no collision | allow | allow | none | no-regression |
| P3 R a directory | allow | allow | none | no-regression |
| P5 R's copy in this repo's dir not UTF-8 | deny | allow | none | no-regression |
| P6 R and pinned delegate not UTF-8 | deny | deny | accident | no-regression |
| P7 pinned delegate not UTF-8 | deny | deny | accident | no-regression |
| P8 pinned delegate deleted | allow | allow | none | no-regression |
| P2 R abroad not UTF-8 | allow | deny | accident | **non-blocking** |
| P4 P2 with `--own-session` | allow | deny | accident | **non-blocking** |

## Findings

| class | input | head | base | evidence |
|---|---|---|---|---|
| non-blocking | P2/P4 (and Q3, the capture over the same shape): a manifest-pinned delegate under a runner session R abroad, where R's own transcript is not UTF-8; then the close's claim check, with or without `--own-session` | allow: rc 0, "the build is claimed", the pin passed over as a runner-only parent's, one stderr `WARN:` naming R's file (prior round's head: rc 1 traceback) | deny by accident: rc 1, `UnicodeDecodeError` traceback from `fallback_parent_collision` → `load_transcript_lines`; no base rule names the condition | flagged `stricter overall`: `audit_superset.py` prints `non-blocking` for P2 and P4 on the family table above (B1 is the reason row and is denied on both; P5–P7 are denied on the head). Also flagged `pre-existing capability` by the writer rule. The writer is anyone with a shell over `~/.claude/projects/`, which is outside the policed root; the session's own write there is asked. On the base copy, the same writer deletes R's transcript (P0: base `--claim-check frozen-cost` rc 0, claimed; Q4: base capture rc 0, total 0.05295) or rewrites it readable with no collision (P1: base rc 0). Either way the pin is passed over and the close goes on. |
| non-blocking | Q1: the capture (`capture_planning.py --self frozen-cost --recapture`) over a pinned delegate whose transcript is not UTF-8 | allow: rc 0, delegate unpriced, WARN | deny by accident: rc 1 UnicodeDecodeError | Inside the close, the claim check refuses first: P7 gives head rc 8 at `feature-close.sh:924`, before the capture at `:1085`. Flagged `pre-existing capability` by the writer rule: on the base the same writer deletes the delegate (Q2: base capture rc 0, the same total 0.05295; P8: base claim check rc 0). |
| non-blocking | L4/L5/L6/L8: an unreadable foreign `agent-*` transcript whose brief header the lossy read cannot recover (header on the brief's second line, a bad byte inside the slug or before the line's JSON, a directory) | allow: rc 0, WARN | deny by accident: rc 1 traceback | flagged `late discovery`: the prior round's head gives the same rc 0 WARN for each (column "prior head"). This is the same family as audit 02's A1/A2 `stricter overall` finding. |
| non-blocking | L9: a foreign `agent-*` transcript, not UTF-8, whose first line nests JSON 200000 deep | deny: rc 1 RecursionError, unnamed, raised from `lossy_brief_feature`'s `json.loads` | deny: rc 1 traceback | Not a regression (it is stricter than the prior head's rc 0). It is fail-closed but unnamed: one such file anywhere under `~/.claude/projects/` stops every close on the machine, as on the base. |

## Non-blocking findings

- **P2/P4/Q3: `stricter overall`, and `pre-existing capability` by the writer rule.**
  - **What happens:** R6 maps an unreadable runner-parent transcript to `RUNNER_ONLY_PARENT`,
    so the claim check passes over a delegate the manifest pins, with only a stderr WARN.
    The head gives rc 0 and claims the build. The base and the prior round's head crash
    (rc 1). If R was in fact a collided coordinator, its interactive tree's pinned delegate
    goes unpriced silently.
  - **What the rule should do instead:** route the parent read's warning into the capture's
    `warnings` rather than stderr. A runner-parent path that the pin's delegate sits under is
    then `claimable_unreadable` (as `<id>.jsonl` of a pinned delegate's parent), so the claim
    check exits 8 naming it.
  - **What would close the capability:** nothing closes deletion. Treating "parent transcript
    absent" for a pinned delegate as a refusal would close both routes.
  - File in `self/BACKLOG.md`.
- **Q1: `pre-existing capability` by the writer rule.**
  - **What happens:** the standalone capture now skips an unreadable pinned delegate with a
    warning, where the base crashed. The close is still refused, by the claim check's exit 8
    (P7).
  - **What the rule should do instead:** nothing beyond the claim check, which already refuses.
  - Listed for completeness.
- **L4/L5/L6/L8: `late discovery`.**
  - **What happens:** the lossy header read recovers the brief only when the header is the
    first line and that JSON line is intact. A bad byte before or inside it, or a header on a
    later line, leaves the file "elsewhere" (head rc 0 WARN, prior head the same).
  - **What the rule should do instead:** for an unreadable `agent-*` file abroad that has no
    legible header, also try a raw byte search for `feature: <repo>/<slug>`. Or refuse with
    exit 8 whenever the file's parent session or `agentId` cannot be read, unless
    `--allow-unclaimed` carries it.
  - File in `self/BACKLOG.md`.
- **L9: observation.**
  - **What happens:** `lossy_brief_feature` catches `OSError` only, so a pathologically nested
    line raises `RecursionError` and crashes the claim check with exit 1 and no file named.
    This is fail closed, as on the base.
  - **What the rule should do instead:** catch `RecursionError` and `ValueError` per line
    (treat the line as unparsed) so the file is named and classed by the path rule.
  - File in `self/BACKLOG.md`.
- **Carried from audit 02 (not re-attacked, unchanged by this fix):** the A7 pre-existing
  silent allow, an unclaimed walked session's unreadable foreign copy. B3, the pinned
  delegate's unguarded fallback read, is now fixed: P7 and the head's 19z give rc 8 and name
  the file.

## Blocking findings

None. Every input where the head is more permissive than the base (P2, P4, Q1, Q3) is one
the base refused only by an uncaught exception. Each is classed non-blocking twice: by
`audit_superset.py`, and by the writer rule with a base run giving the same outcome (P0, P1,
P8, Q2, Q4). The rows the head makes more permissive than the prior round's head (P2, P4)
are those same rows. Every other change is stricter than both trees (L1, L3, L7, L13, P6,
P7) or identical. The hook's decisions on every affected entry point are unchanged (H1–H7).
