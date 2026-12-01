# 02 — review: hook-allowlist-deny, round 2

The re-review of round 2's rework, scoped to the two blocking findings of round 1's security
audit (`../../escalations/01-audit-opus.md`). It does not hunt for new problems outside them.
"No findings" is a legitimate verdict.

## What the feature was supposed to do

Round 1's review was clean. The security audit escalated two blocking findings, both in the
orchestrator allowlist (`orchestrator_read` / `orchestrator_command_allowed` in
`hooks/allow-repo-commands.sh`, owner item 1), where a line `main`'s allowlist denied is now
approved or prompted. The rework owes:

1. **A glued redirect before a separator** is refused again in an orchestrator session:
   `ls >/dev/null;ls`, `ls 2>&1;ls`, `ls 2>&1|cat`, `ls 2>&1&&ls`, `ls 2>&1||ls`,
   `ls >/dev/null&&ls`, `ls >/dev/null|ls`, `echo "a" 2>&1;echo b`, `cat x 2>&1|grep y`,
   `grep y x 2>&1|sort` and `git status 2>&1;git push -u origin claude/x` are denied with the
   allowlist's denial, as on `main`.
2. **Text after the heredoc word** is refused again in an orchestrator session: `git commit -m
   "$(cat <<'EOF'⏎m⏎EOF⏎)"` followed by a blank, a tab, ` 2>&1`, ` >/dev/null`, `;ls`,
   `&&ls`, ` 2>&1;ls` or ` && git push -u origin claude/x` is denied with the allowlist's
   denial, as on `main`.
3. Each of those lines is a row in `self/tests/hook-orchestrator-role.sh` asserting the deny.

Round 1's review also suggested rewording one sentence of `hooks/README.md` → "The deny side",
rule 3 ("no spelling gets past it"), since `gi$'t' push --force origin x` prompts; the rework
may take that wording change.

Excluded: everything round 1's review judged done; the `[decide]` deviations recorded in
`NOTES.md`, which are the owner's to rule and are carried forward as they stand.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff. The rework alone is the diff from the commit
`hook-allowlist-deny: review stamps` of round 1 to `HEAD`.

## Contracts to hold it to

- The rework only narrows: no line an orchestrator or a general session got on round 1's head
  becomes more permissive. Every row of `self/tests/hook-orchestrator-role.sh` that was an
  ALLOW on round 1's head and on `main` (the spaced joins, `ls >/dev/null ; ls`,
  `ls 2>&1 | cat`, `ls 2>&1 &&ls`, the bare heredoc commit) keeps its verdict.
- The fix reads the reader's output (offsets or tokens it returns), not a second tokenizer of
  the raw line.
- Each of the audit's reproduction lines is denied on the head; check them by driving the hook
  as the audit did, in a fixture whose orchestration record names the session.
- Named constants for any new literal; `hooks/README.md`, `self/tests/README.md` and the
  feature's `NOTES.md` and `CHECKPOINT.md` describe the change; `./self/gate.sh` is green on
  the head.
- The acceptance table carries every owned item of `OWNER_BRIEF.md`, and the deviations
  section carries round 1's deviations forward with their tags.

## Verdict
