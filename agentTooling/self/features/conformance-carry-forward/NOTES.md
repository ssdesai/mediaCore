# Notes: conformance-carry-forward

Rulings made during the build, each with its reason; deviations from the owner brief; what is
left open. The owner brief is `OWNER_BRIEF.md`; the diagnosis of the conformance flip is in
`../orchestrator-move-length-cap/NOTES.md`, which built this carry once and had it split out.

## Rulings

- **R1. The carry-forward is the design the backlog entry recorded, ported, not redesigned.**
  `conformance.py`'s matchers and `feature-close.sh`'s block come from
  `orchestrator-move-length-cap` commit 2106a4b (three audit rounds: text matching instead of
  path parsing, the anchor walking back to the newest `done`, globs failing closed, NFC and
  `/.`). Changes in the port: the matcher is named `evidence_names` (`names_path` is now the
  out-of-scope reader's); the round commits are looked for on the judged head's first-parent
  line only; the change lists use `:(top)` pathspecs so a vendored layout lists whole-repo
  paths.
- **R2. A carried item is visible on the PR, as a note.** The earlier build printed a
  `carried` line at the close and nothing else. The PR body never showed the conformance
  table, so an owner reading the PR could not tell an item was closed on an earlier round's
  `done`. `check-close --carried-out <file>` writes one line per carry, the close exports the
  file as `CONFORMANCE_CARRIED`, and `pr-body` lists the lines under the deviations notes.
  A note holds nothing (the owner's ruling of 2026-11-21: only the decisions section holds),
  which is the point of the carry. `pr.sh` is not edited: it inherits the variable.
- **R3. The cap of the round budget is declared by the brief, beside the budget.** The brief
  says "rounds past the cap", but the only cap the harness has is the security audit's
  (`AUDIT_ESCALATED_ROUND_CAP`), which is already an exit and bounds no review round; the
  "cap" the backlog entries speak of (`claim-entity-decide` round 4, "past the cap with the
  owner's OK") was an owner's limit kept by coordinators, written nowhere a script reads. A
  mechanical budget needs a mechanical cap, and a harness-wide constant would start refusing
  rounds in every consuming repo on its next pull. So the Scope bullet carries both numbers
  (`- **Round budget:** cap 3, extra 2.`), a brief without it behaves exactly as before, and
  the owner sets the cap per feature. **This is the one place the build reads the brief's
  words more broadly than they say: it adds an opt-in cap the brief took as given.**
- **R4. Docs-only is `README.md` files, the BACKLOG and the feature's own records; merge-only
  is a clean merge of the base.** Both decided from git, commit by commit, with no judgment
  call: a narrower docs class than "any `.md`" because here most Markdown is instructions an
  agent runs under (`CONVENTIONS.md`, the templates, the audit prompt), and the case the
  owner named was README lines. A merge is covered only when `git merge-tree --write-tree`
  reproduces its tree, so a hand-resolved conflict or an evil merge is a round the owner
  approves. An executable or symlinked README is not a docs path. What this leaves out is
  filed (`self/BACKLOG.md`, "The round budget's docs-only class…").
- **R5. A round the budget does not cover is refused, and the way on is the owner's words in
  `ROUND_OWNER_APPROVAL`.** Without a refusal the rule would be advice. The variable is
  self-reported, as a ruling is: printed, and stamped as `round_past_cap` in `timing.jsonl`.
  Showing it on the PR is filed, not built.
- **R6. Budget rounds are rounds cap+1 … cap+extra, with no ledger.** A round past the cap
  that ran on the owner's go-ahead uses one of those numbers too. Simpler than counting
  which earlier rounds were "budget" rounds, and it errs toward asking the owner sooner.
- **R7. "A small budget" is at most 3 extra rounds** (`ROUND_BUDGET_MAX_EXTRA`); a larger
  number refuses the brief at the start. The owner's word was "small"; 3 is my number.
- **R8. The Scope decoy rule requires a colon and exempts nothing.** A line of the Scope
  section that, with its indentation, `>`, list marker and emphasis taken off, opens with a
  label and a colon and is not a bullet the parser read, refuses the brief — inside a code
  fence or an HTML comment as well, since exempting what "does not render" would need the
  fence reading the FENCE_RE entry says the parser gets wrong. A wrapped line that merely
  uses the words (no colon after the label) is not a decoy.
- **R9. `python3 -I` only where this feature edits and only for `conformance.py`.**
  `feature-close.sh` and `run-review.sh` run the helper isolated. `pr.sh` is not edited (no
  template-version bump, as the brief's Scope says), and the `analysis/` and `hooks/`
  scripts import their siblings by script directory, which `-I` removes. The backlog entry
  is rewritten to what is left.
- **R10. The FENCE_RE gap is filed, not fixed.** The Scope decoy rule and the carry do not
  depend on fence reading, so it did not fall in scope.

- **R11 (round 2, audit 01). A spelling that renders as another name carries nothing, and
  the anchor is a file named whole.** The audit carried a downgrade past a changed file
  written `hooks/x\_y.sh`, `fr&#111;b.sh` or with a zero-width space inside the name. Rather
  than decode Markdown and HTML (the route that kept opening gaps for globs), evidence
  holding a backslash, an `&` or a Unicode format character (category Cf) fails closed, as a
  glob does. The cost is a carry refused for evidence that says "tests & docs" or quotes a
  Windows path; that is a disagreement the owner sees, never a silent pass. The anchor
  (`anchor_names`) is now narrower than the "about" match: a tracked path followed by
  `.bak` or `/notes.txt` is another, untracked file.
- **R12 (round 2, audit 01 BA). A round-budget cap is at most 20** (`ROUND_BUDGET_MAX_CAP`),
  so a cap past the shell's integer range cannot turn the budget off. 20 is my number: no
  feature here has passed 8 rounds.
- **R13 (round 3, audit 02; the owner asked for the round, 2026-11-23). The two round-2 rules
  become allowlists.** Round 2 listed what refuses a carry and what may not follow an anchor,
  and the audit found what the lists missed (HTML tags, a code span split mid-name, combining
  marks; `~`, `,v`, `+old`, `old.README.md`). Now a carry rests on plain text only: printable
  ASCII less the fail characters, and outside ASCII a cased letter, a dash, a curly quote or
  a maths sign. An anchor is a tracked path or file name with only whitespace or an opening
  bracket or quote before it and closing punctuation or a `:line` after it. The costs, each
  a refused carry the owner sees: evidence in a caseless script (CJK), with an emoji or `…`,
  or naming its file only by an absolute or prefixed path, carries nothing.

## Deviations from the owner brief

- Item 2 (R3): the brief speaks of "the cap" as existing; the build has the brief declare it.
- Item 3: `python3 -I` covers the two scripts edited here, not every harness Python call
  (R9); the rest is in the backlog entry.

## Open

- An empty review queue still commits a round in the test fixture (filed; not checked
  against a real executor).
- The carry and the budget both find a round by its `S: review round K` subject, which
  anyone can type — the same trust as the existing escalated-round count (its backlog entry;
  audit 01's F1 and B14, filed with the Scope decoys it found, D6–D12 and D14).
