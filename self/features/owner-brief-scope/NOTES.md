# owner-brief-scope — rulings

The yardstick is `OWNER_BRIEF.md`. R1–R6 are the coordinator's design calls from the
implementer brief, restated in one line each with what the build pinned under them; R7–R10
are the coordinator's later requirements (its cross-check of
`humanNetworkMap/plans/orchestrations/entity-linking-2026-11-20/lessons-agenttooling.md`);
R11 on are the implementer's own.

## The coordinator's calls

- **R1. Scope format.** An owner brief's Scope section holds three lists — owned, not owed,
  process — naming item ids; `conformance.py` is the one parser (`scope`, and `items` for the
  items to judge); every item sits in exactly one list. Pinned here: the heading is any level
  with the text `Scope` (a parenthesis may follow, as in the working example's `## Scope
  (orchestrator, 2026-11-21)`), to the next heading; the three column-0 bullets open with
  `Owned`, `Not owed`, `Process` (or `Process items`), any case, bold or not, colon or not;
  each exactly once; at least one item owned; two Scope sections refused.
- **R2. Start.** `feature-start.sh --owner-brief` refuses a brief with no valid Scope before
  anything is written. A Scope-less brief that reaches `run-review.sh` or the close another
  way is judged whole with one `note` from each (`conformance.py scope` exit 5); an INVALID
  Scope is refused by both — only an absent one is the rollout.
- **R3. Conformance judges owned items only.** Not-owed and process items are in neither
  prompt as items to judge (both list them under NOT JUDGED), need no row in either table,
  and are never a reason the close refuses — a not-done row for one is skipped.
- **R4. Owner rulings.** `rulings.md`, a `## Rulings` table `| Item | Ruling | Reason | Ruled
  by |` (the date goes with who ruled). Handed to the conformance check and the review
  verbatim. The close clears an owned item it names and goes on through the ordinary PR,
  capture and records commit; every row is listed in the PR's deviations section.
- **R5. Trust.** See R9.
- **R6. Lazy numbering.** Top-level list items are numbered by position (the list's first
  number, then +1); a brief whose ids still collide is refused (exit 4) by `items`, `scope`
  and `check-close`, so at the start, the review and the close.

## The coordinator's later requirements

- **R7. Conformance never turns a ruling into "not done".** *(Superseded in round 2 by
  R20–R21: a ruled item is judged like any other.)* A not-owed or process item is
  never put to the check. An owned item `rulings.md` names is not put to it as an item to
  judge either: both prompts list it as `(ruled)` and ask for one row with Result `ruled`
  and the ruling as Evidence. The close reads a ruled item as cleared **whatever** either
  table says — `ruled`, `not done`, `partial`, or no row — so it does not depend on the model
  obeying (`owner-brief-scope.sh` R2e: the stub answers `not done`, the close goes on,
  marked). `ruled` for an item no ruling names clears nothing (U4m).
- **R8. Scope changes after the start are rulings.** `OWNER_BRIEF.md` stays immutable. A
  ruling's text is free (`not owed`, `split out to <feature>`, `accepted as it stands`); any
  ruling on an owned item clears it and lists it in the PR. No class of ruling is special,
  so there is one mechanism and nothing to mis-spell.
- **R9. The template and the rules.** `templates/plans/ORCHESTRATOR_BRIEF.md` carries the
  Scope section under the owner's words, says the brief holds only the passages the feature
  owns, and tells the implementer session to record an owner ruling in `rulings.md` itself,
  never through a subagent. `ORCHESTRATION.md` → Rules says both. **Deviation from the
  coordinator's wording:** it asked for the template's `TEMPLATE_VERSIONS` bump; that
  template has no `template-version` line and is not in `TEMPLATE_VERSIONS`
  (`templates/README.md`: the table is for the repo-owned seeded scripts; this one is
  generated and overwritten every pull), so there is nothing to bump, and
  `self/tests/template-versions.sh` passes unchanged. `self/tests/orchestrator-brief.sh`
  B3f–B3h hold the new contents instead. The template was at its 80-line cap (B5): the new
  lines were paid for by re-wrapping existing paragraphs wider, their text unchanged.
- **R10. Rejected, not reopened.** A "close by hand" script, batching late records into an
  orchestrator's PR, and advisory conformance. NOTES.md is still not given to the check:
  the implementer writes it. Only `rulings.md` is.

## The implementer's rulings

- **R11. How a bullet names its ids.** The bullet's text is split at commas, semicolons,
  dashes (`—`, `–`), the word `and` and sentence ends; a piece that is a **bare number** is an
  id, everything else is prose. So `1, 2.`, `3 — the metrics feature's.` and `1 and 2` work,
  `none` writes an empty list, and `3 rounds of docs` or `(item 4)` names nothing. Chosen
  over "a piece that starts with a number": prose that happens to open with a number would
  then silently move an item out of the judging, and the Scope decides what is judged. A
  miss fails closed — the item is in no list, and the refusal prints the spelling. No ranges
  (`1-4`): one more spelling to get wrong, and four ids are four tokens.
- **R12. A brief with no numbered item** is one item, id `1` (as before), owned without
  being named: there is no id to name it by, and the working example
  (`claim-entity-metrics`) is exactly this shape, with prose bullets. It still needs all
  three bullets.
- **R13. Where a list ends** (R6): at a heading, at a fence opening at column 0, and at a
  column-0 line that follows a blank line. A column-0 line straight under an item is a lazy
  continuation and ends nothing. A change of delimiter (`1.` then `2)`) does not start a new
  list, as before. Two lists in one brief therefore both keep their own numbers, and collide
  only if they overlap — which is refused, naming the id and the titles.
- **R14. Trust (R5).** *(Rules 2 and 3 superseded in round 2 by R22–R24, after the audit's
  finding A; rule 1 stands, extended by R23.)* Three mechanical rules, none of which asks a
  model anything:
  1. **A ruling is never silent.** Every row of `rulings.md` — whether this round needed it
     or not — is listed in the PR's deviations section with its reason and who ruled, which
     titles the PR `[deviations]`; an orchestrator never merges such a PR without the owner's
     word. The close refuses outright when rulings exist and the seeded `pr.sh` is older than
     template-version 8, which could not list them.
  2. **A ruling is its own commit.** The close reads `rulings.md` from git at `HEAD`, never
     the working tree, and requires its LAST writer to be a `<slug>: rulings` commit with one
     parent that touches nothing else and leaves it a regular file (`commit_changes_only`,
     the rule the `<slug>: backlog` commit already has). A ruling written inside a build
     commit, or by a review round (the round commit would be its last writer), clears
     nothing: the refusal names that commit. It is the last writer, not every writer, so the
     coordinator can repair a bad file by committing it whole — a history rule would have
     made one stray edit permanent. `<slug>: cost records` and `<slug>: PR` commits may not
     carry the file.
  3. **A round does not start on a ruling that is not that commit.** `run-review.sh` refuses,
     before anything runs, a `rulings.md` that is uncommitted, changed since, or last written
     under another subject — because a ruling now takes an item out of the round's judging,
     and finding that out at the close would cost the round. It checks the subject only; the
     nothing-else rule is the close's (BACKLOG).
  What this does not do, and is filed in `self/BACKLOG.md`: a subject is a string anyone can
  type, so an implementer delegate that commits `<slug>: rulings` itself is stopped by
  nothing but rule 1. Denying delegates the file in the PreToolUse hook is the real fix and
  is a hook feature of its own.
- **R15. A ruling made after a refusal needs no new round.** `<slug>: rulings`, touching only
  `rulings.md`, is accepted after the judged head like `<slug>: backlog`: it changes no code a
  review or an audit judged (`rulings.md` is no audit path), only which items the close holds
  to `done`. This is the whole of owner item 2: the round the conformance check refused is
  the round that closes, through the ordinary capture, so `report.json` is in the feature's
  own PR and no records-only PR exists.
- **R16. A ruling may name any item of the brief.** One on a not-owed or process item
  changes nothing and is still listed; one on an id the brief does not define is refused (a
  typo would otherwise clear nothing and say so nowhere).
- **R17. Exit codes.** `conformance.py` 4: a refused owner brief or rulings file, reasons on
  stderr; 5: `scope` on a brief with no Scope section, its rows still printed, every item
  owned. `plan-runner-roots.sh` mirrors 5 as `CONFORMANCE_NO_SCOPE_RC`.
  `CONFORMANCE_SCRIPT_NAME` moved there from `feature-close.sh`, now that the start reads the
  helper too.
- **R18. `pr.sh` is untouched.** The rulings reach the PR body the way the audit's open
  findings do: a file named in the environment (`OWNER_RULINGS`), read by `conformance.py
  pr-body`. No template-version moves, so no consuming repo hand-merges anything.
- **R19. Existing fixtures.** `self/tests/brief-conformance.sh`'s two owner briefs gained a
  Scope section owning every item, which the start now requires; its K1f edit of the brief
  after the start became a line of prose instead of a third item, because an item in no
  Scope list is now refused by the runner before the round (`owner-brief-scope.sh` L1d) and
  K1f is the close's "differs from the start's copy" refusal. No assertion was loosened.

## Round 2 — the audit rework (security audit 01; the owner's ruling "Visible + ask rule")

The owner's ruling (2026-11-21, `review/incomplete/02-review-opus.md`) is binding and not
reopened: a ruling does not stop an item being judged, it only stops the close refusing; the
PR lists each ruled item with the ruling, its reason, conformance's actual result and the
provenance of the commit; writing `rulings.md` through Edit/Write is a permission ask in
both layouts; a shell-side write is the accepted residual risk, documented. **R7, R14 and
the "R5. Trust" call above are superseded by R20–R25**; R15, R16, R18 stand.

- **R20. A ruling takes no item out of the judging (replaces R7).** `conformance.py items`
  prints every owned item and neither `items`, `scope` nor `summary` takes `--rulings` any
  more — the one reader of the rulings is the close (`check-close --rulings`, `rulings`,
  `pr-body`). The class `ruled` and the table result `ruled` are gone: a result of `ruled`
  reads `unknown:ruled`, which the close passes over for a ruled item (as it does `not
  done` and no row) and refuses for any other. Dropping the flag rather than ignoring it
  makes "a ruling decides what is judged" unrepresentable instead of merely unused.
- **R21. What the prompts are told.** The NOT JUDGED paragraph names only the Scope's
  not-owed and process items. The rulings are still handed to both prompts — owner item 1
  says the check "reads the feature's recorded rulings as evidence" — but as a record: the
  block says a ruling takes no item out of the judging, that the result is reported exactly
  as with no ruling, that the close decides, and that the harness cannot tell who wrote the
  file. The **review alone** is also told that a row that is not `done`, for an item a ruling
  names, is by itself no reason to escalate: its verdict is what the close refuses on, so
  without that sentence a ruling could let the round it was made in close (R15) and no
  later one. It still judges the item and writes the real result in its row, which is at
  the top of the PR. Known cost, accepted with the owner's ruling: a forged ruling softens
  the review's verdict on that item too, and is visible in the same listing.
- **R22. The `<slug>: rulings` last-writer check is removed (replaces R14 rules 2 and 3).**
  It did not earn its keep. As a trust rule it was the audit's finding A: a subject anyone
  can type. With rulings no longer deciding what a round judges, `run-review.sh` has nothing
  to protect and refuses nothing over them (two `note` lines instead). At the close the
  refusal's only remaining use was hygiene, and it worked against the new rule: it taught a
  forger to type the right subject, after which the PR would have shown a tidy `<slug>:
  rulings` commit. Read whoever wrote it, the same forgery is listed as `commit abc1234
  '<slug>: the work' by …`. It also had a trap — a `rulings.md` swept into a round commit
  could only be "repaired" by changing its bytes. **Kept:** the `<slug>: rulings` commit
  (one parent, `rulings.md` alone, mode 100644) is still the only way a ruling may FOLLOW
  the judged head without a new round (R15), and `cost records` / `PR` commits still may not
  carry the file — those are rules about unreviewed changes after a review, not about trust.
- **R23. Provenance, and where each fact comes from.** `feature-close.sh` names the commit
  that last wrote `rulings.md` at `HEAD` — `commit <short sha> '<subject>' by <author
  name> <email>, Claude-Session: <trailer values>` or `…, no Claude-Session trailer` — and
  exports it as `OWNER_RULINGS_PROVENANCE`; `conformance.py pr-body` puts it on every ruled
  item's line with the conformance check's answer, which it reads from `--conformance` (the
  result, `no row`, or "no report was given"). The subject is included though the brief
  asked for sha, author and trailer: it is the fact that tells a build commit from a rulings
  commit at a glance. One commit per file, not per row: `git blame` per row was more
  machinery than a listing needs. `pr.sh` is still untouched (R18).
- **R24. The ask rule.** `hooks/wire-settings.py` writes `Edit(**/plans/features/*/rulings.md)`
  for a consumer and `Edit(**/self/features/*/rulings.md)` under `--self`, each last in its
  ask list, as new constants (`RULINGS_ASK_RULES`, `SELF_RULINGS_ASK_RULES`) so
  `POLICY_ASK_RULES` keeps the exact tuple `shared-rules.sh` S2 holds. One `**/` rule per
  layout, without the root-anchored twin the `hooks/` rule has: `**/` already matches at the
  root, and the twin there is insurance for the policy itself. An ask, not a deny: the
  coordinator records the owner's word through the Edit tool, and a deny refuses the human
  it is for. The file name and the two features directories restate
  `plan-runner-roots.sh`, which Python cannot import; `owner-brief-scope.sh` W1 reads the
  name from there. `.claude/settings.json` was regenerated with `--self --write`.
- **R25. An owner item's own row (finding C).** In the review's table a row is passed over
  only when its id is a not-owed, process or ruled item **and** its first cell is that
  item's own: the id alone, or the id, a separator and the item's title (case, spacing,
  emphasis and backticks ignored; more text may follow the title). Anything else that is not
  `done` refuses, quoting the cell and saying how the two kinds of row are spelled. Chosen
  over the audit's two options: refusing every numeric row for a not-owed id would break
  owner item 1's assertion when a review writes a row for such an item anyway (R3), and
  "only a `ruled` result" died with R20. The prompt now asks for owner rows as listed
  (`<id> — <title>`, which is how real reports already spell them) and for plan and
  contract rows that open with a word. The conformance table is the runner's own format,
  one row per id, and is read by id as before. This closes the BACKLOG entry round 1 filed
  on it, with that entry's own assertion.
- **R26. The non-blocking findings.** **B1 fixed**: both prompts are handed
  `git show HEAD:<rulings.md>`, never the working file, and the note that the working copy
  differs compares content hashes (`git hash-object` against `HEAD:<path>`), which
  `--assume-unchanged` cannot hide. **X1 fixed**: a Scope bullet indented up to three spaces
  is read as a top-level bullet, so the decoy is a list written twice. **D2 filed** in
  `self/BACKLOG.md`: listing a late brief's unjudged items in the PR needs a third
  environment contract between the close and `pr-body` and its own tests — not small.
- **R27. BACKLOG.** Removed: "A `<slug>: rulings` commit is a subject anyone can type"
  (replaced by the accepted-residual entry, with what would close it), "`run-review.sh`
  checks a `rulings.md` commit by subject only" (the check is gone) and "An acceptance line
  of the review's own that opens with a number…" (R25). Added: the shell-side write, and D2.

## Not done here

- The feature manifest's prose (`README.md`) and the review brief stub are the
  coordinator's; the close refuses a manifest still matching its template.
- The whole gate was not run: it is the coordinator's.
- Round 2 edits `hooks/wire-settings.py` and `hooks/README.md`, which are audit paths (the
  round-1 diff touched none under `hooks/`): the security audit runs again beside review 02.
