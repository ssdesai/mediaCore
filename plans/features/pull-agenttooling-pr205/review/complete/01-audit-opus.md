# 01 — security audit: pull-agenttooling-pr205

Queued by `run-review.sh` beside this round's review, because the feature's diff against
`origin/main` changes the hook — the PreToolUse policy or the settings that wire it
(`LIFECYCLE.md` → "The security audit"):

- `.claude/settings.json`
- `agentTooling/analysis/README.md`
- `agentTooling/analysis/capture_planning.py`
- `agentTooling/analysis/coordinator_check.py`
- `agentTooling/analysis/manifest.py`
- `agentTooling/analysis/orchestration_capture.py`
- `agentTooling/analysis/roots.py`
- `agentTooling/analysis/routing.py`
- `agentTooling/conformance.py`
- `agentTooling/feature-close.sh`
- `agentTooling/feature-start.sh`
- `agentTooling/hooks/README.md`
- `agentTooling/hooks/allow-repo-commands.sh`
- `agentTooling/hooks/orchestrator_role.py`
- `agentTooling/hooks/shared_rules.py`
- `agentTooling/hooks/simple_line.py`
- `agentTooling/hooks/wire-settings.py`
- `agentTooling/orchestration-start.sh`
- `agentTooling/plan-runner-roots.sh`
- `agentTooling/run-review.sh`
- `agentTooling/self/gate.sh`
- `agentTooling/session-start.sh`
- `agentTooling/templates/SECURITY_AUDIT.md`

This is NOT the review. The review reads the diff for defects that stay green; this audit
tries to get PAST each rule the diff adds or changes, with concrete inputs, and reports
what it found. Read the diff of those files (`git diff origin/main...HEAD -- <file>`).

**Which round this is decides how far you hunt** (the repository owner's ruling, 2026-11-23,
`audit-bar`). An earlier audit of this feature that finished, CLEAN OR NOT, left its report
committed: `git log --format=%H -- <the feature directory>/audit-report.md` prints a commit
(the feature directory is the one this plan sits under, two levels up). When it prints
nothing, this is the DISCOVERY ROUND: attack every rule the diff adds or changes, as steps 1
to 5 say. When it prints one, this is a LATER ROUND — after a clean audit as much as after an
escalated one, since the discovery round was spent either way — and it does two things only:

- first re-run each earlier blocking finding's reproduction on this head (the earlier
  reports that had one are `escalations/NN-audit-*.md` beside the feature's `README.md`; a
  clean one left none) and say, for each, fixed or not fixed — a finding that still
  reproduces is `blocking`, as it was;
- then attack the fix's own diff, by steps 1 to 5: what changed in the audited files since
  the prior round. The prior round's head is the tree the latest earlier audit attacked: the
  parent of the newest commit that log prints (`git log -1 --format=%H -- <the feature
  directory>/audit-report.md`, then its `^`), and the fix's own diff is
  `git diff <prior round's head>..HEAD -- <file>`. An edit the review made after that audit
  is part of it.

A later round is not a second discovery round: step 5's `late discovery` class says what
becomes of a finding it meets that the discovery round could have met too.

For every rule in scope for this round:

1. Name the rule in one line: what it denies or asks, and for whom.
2. Build a throwaway copy to attack, never this checkout: `git archive HEAD` into a
   directory under your scratch space, and run the hook there with crafted payloads on its
   stdin — the PreToolUse JSON (`tool_name`, `session_id`, `agent_id`, `cwd`,
   `tool_input`) with `CLAUDE_PROJECT_DIR` pointing at the copy. A rule that reads files
   (records, manifests, settings) is attacked by editing those files in the copy.
3. Try at least the obvious families against it: wrappers and indirection in front of a
   program (`env`, `env env`, `/usr/bin/env`, `command`, `exec -a`, `nohup`, `xargs`,
   `sudo`, `find -exec`, `bash -c`, a pipe into a shell, a heredoc), quoting and
   splitting (`"…"`, `pa""th`, backslashes), globs and brace groups, variables and
   substitutions, inputs just inside and just outside every pattern or regex the diff
   adds, malformed and missing payload fields, and edits to any file the rule trusts.
4. Record every input you tried and its result — allowed (no output or `allow`), asked,
   or denied — in a table. A bypass is an input the rule exists to deny that it does not.
   A prompt on a line outside the hook's grammar (the simple line; the hooks README, "The
   contract") is the contract, not a finding: what is guaranteed there is that such a line
   is never approved and that one naming git is denied, and a deny it "should" have had
   besides is best-effort.
   Name the WRITER of every input you report as a finding: the least privileged party who
   can make that input exist, and how — the policed session (a command line, a tool
   payload), the implementer (a file in the repository or the feature directory, a commit),
   a reviewer the harness launched (its own report), the repository owner (the brief, a
   ruling), or anyone with a shell in the checkout (a file under `.git/`, a git config
   value, an edit to a harness file). When a less privileged party can get the input written
   for them — a file name or a string an implementer plants that a reviewer will quote into
   its report — that party is the writer.
5. Class every finding — every input whose result you would report as wrong — as
   `blocking` or `non-blocking`, by the repository owner's ruling (2026-11-16, amended by
   `audit-blocks-only-new`):
   - **blocking** is only a REGRESSION: the result on this head is more permissive than
     on the base for the same input — a deny or an ask that becomes an allow, or a deny
     that becomes an ask. That includes a silent allow the head introduces (the base
     denies or asks, the head allows).
   - **non-blocking** is every other finding: pre-existing (the base's result for the same
     input is the same), prompt-only (the head asks where it should deny, and the base
     does not deny it either), and a pre-existing silent allow (the base allows the same
     input too). List a pre-existing silent allow under `## Non-blocking findings`,
     flagged as a pre-existing silent allow, with what the rule should do instead; the
     feature that sees it files it in its BACKLOG (`self/BACKLOG.md`, or
     `plans/BACKLOG.md` in a consuming repo) before it closes, as a `<slug>: backlog`
     commit after the clean verdict — no new round.
   - **non-blocking, flagged `pre-existing capability`**: an input that is more permissive
     on the head only together with a precondition the changed rule does not police — a
     write inside `.git/` (`refs/replace`, `info/grafts`, `info/exclude`, `config`), a local
     or global git config value, an edit to a harness file this diff does not touch — WHEN
     you show that the same precondition already gets the same outcome on the base, by any
     input (the nearest route the base has). The evidence cell names that base command and
     its result. Without that base run the finding stays `blocking` (fail closed, as for
     any finding). List it under `## Non-blocking findings`, flagged `pre-existing
     capability`, with what would close the capability. Why: the regression rule compares
     what an adversary can DO on the head and on the base, and a new spelling of something
     they could already do is not a regression.
   - **non-blocking, flagged `pre-existing capability`, by the writer rule** (the owner's
     ruling, 2026-11-23, `audit-bar`): the same class, when the precondition is being the
     input's writer. An input the head accepts and the base refused is non-blocking WHEN
     that writer already gets the same outcome on the base — the close goes on, the item
     counts as done, the PR is unmarked — by an input that is theirs to write just as much.
     The evidence cell names the writer, that base input and its result on the base copy.
     The example the rule was written for: evidence text in a conformance report crafted so
     that the head carries an item forward — whoever writes that report writes `done` in it
     on the base, and the base goes on. Without a named writer the finding stays `blocking`,
     and without that base run too (fail closed). The rule never clears a command or a
     payload the policed session writes that the base denied or asked about and the head
     allows: getting that outcome is what the session could not do on the base, so it stays
     `blocking`.
   - **non-blocking, flagged `stricter overall`** (the superset rule; the same ruling): an
     input the head accepts and the base refused, WHEN you show both that the base refused it
     by accident — its refusal was a crash, a traceback, a missing file or an unrelated error
     exit, and no rule of the base names the condition — and that the head refuses a superset
     of what the base refused for a reason: tabulate the input's family (every tampering of
     the same file or field you tried, at least the ones the base's own rules name), with
     both results, and no row where the base refused for a reason and the head does not. The
     rule is applied for you, not judged: write the family as a table for
     `audit_superset.py` (in your throwaway copy of the head; its header says the four
     cells — the input, the head's result, the base's result, and `reason`, `accident` or
     `none` for the base's refusal) and run it. Only a row it prints `non-blocking` is one,
     and a table it will not read leaves the finding `blocking`. The evidence cell holds
     the base's output showing the accident, the table and what the script printed.
     The example: `roots.py` replaced by a stub printing `ok`, which a base refused only
     because the stub lacked what it went on to import, while the head refuses the crash, the
     error exit and the missing file the base refused for a reason. Without both it stays
     `blocking`.
   - **non-blocking, flagged `late discovery`** (one discovery round; the same ruling): in a
     LATER ROUND only, a finding that is not an earlier blocking finding, WHEN the head's
     result for that input is the same as the prior round's head's — the discovery round
     could have met it and did not. Build a third throwaway copy from the prior round's head
     and run the input there; the evidence cell holds that result beside the base's. A new
     finding blocks in a later round only when its result on this head is more permissive
     than on the prior round's head — the fix itself let it in — and no class above makes
     it non-blocking. Without the prior round's run it stays `blocking`. List it under
     `## Non-blocking findings`, flagged `late discovery`, with what the rule should do
     instead: it is filed in the BACKLOG like any non-blocking finding, and the periodic
     full-surface audit, not this feature's rounds, is where the hunt goes on.
   For a rule that is not the hook's — a refusal in a lifecycle script — "allowed" means
   the script goes on where it should have refused, and the REGRESSION rule applies the same way.
   The evidence for `non-blocking` is the base's result for the same input: build a
   second throwaway copy from `git archive origin/main` and run the base's hook (or
   script) there with the same payload. A finding you cannot class with that evidence —
   the base would not run, the input has no base counterpart, you did not try it on the
   base — is `blocking`. This applies to a propagation too: a consuming repo's
   `pull-agenttooling-*` feature, whose base is the vendored agentTooling it replaces.

Do not edit any file in the repository: the review that runs after you judges this same
tree, and the close requires your verdict and its verdict to name one head. Your only
write in the repository is your report.

## Verdict

Write the report to the path the prompt names. Its first line is exactly
`Verdict: clean` (no blocking finding) or `Verdict: escalated` (at least one blocking
finding). Non-blocking findings never escalate the round, and are never left out of the
report. Then, in this order:

- the table of every input you tried and its result;
- a section headed exactly `## Findings`, holding one Markdown table and nothing else —
  or the single line `None.` when there are no findings. Its header row's first cell is
  exactly `class`, and every other row's FIRST cell is the class,
  exactly `blocking` or `non-blocking`, then the input, this head's result, the base's
  result, and the evidence (the command you ran on each copy). `feature-close.sh` reads
  this section: under `Verdict: clean` it refuses a row classed `blocking`, a row with any
  other first cell, any other line in the section, and a report with no such section;
- a section headed exactly `## Non-blocking findings`, listing each non-blocking finding as
  a follow-up to file — the input, both results, and what the rule should do instead — or
  `None.`; a pre-existing silent allow is listed here, flagged as a pre-existing silent
  allow, and a pre-existing capability flagged as one, with what would close it; a
  `stricter overall` and a `late discovery` finding flagged as one too;
- for each blocking finding, the input that reproduces it and what the rule should do
  instead.

"No findings" is a legitimate verdict when the table shows the attempts.
