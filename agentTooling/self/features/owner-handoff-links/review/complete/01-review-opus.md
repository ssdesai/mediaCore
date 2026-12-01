# 01 — review: owner-handoff-links

Review the diff against the owner's request in `self/features/owner-handoff-links/OWNER_BRIEF.md`
and the contracts below, never against the builder's report. "No findings" is a legitimate
verdict: report a finding only when a contract below is broken or a doc now contradicts itself.

## What the feature was supposed to do

A docs-only change. No script or hook changes.

1. **Every hand-off to the owner carries the child's session link and the words to type.**
   Whenever an orchestrator needs the owner to act in a child session (a PR ready to merge, an
   approval only the owner can give, a block only the owner can clear), it gives the child's
   exact session URL (`https://claude.ai/code/<session id>`) and the exact text to type there —
   never only a PR number or a session title; one block per hand-off, PR first. This is a rule in
   `ORCHESTRATION.md` → "Rules", mirrored in `templates/plans/ORCHESTRATOR_SESSION_BRIEF.md`
   ("Watching" and "Report, terse"); `templates/plans/ORCHESTRATOR_BRIEF.md` → "Report, terse"
   has the implementer put its own session URL beside its PR URL so the orchestrator can pass it on.
2. **No relayed merge.** Where `ORCHESTRATION.md` tells an orchestrator to merge, or to hand a
   merge on, it says a merge the orchestrator cannot make itself goes to the owner as item 1's
   block (the child's session, or GitHub with "Create a merge commit"), and never as a word
   relayed to the child. No rule about which PRs may merge without the owner's word changes.
   A sentence found to contradict item 2 is quoted in NOTES.md and the report, not rewritten.

`templates/README.md` and `self/tests/README.md` describe these where they describe the templates.

Excluded: `self/gate.sh`, `self/BACKLOG.md`, `LIFECYCLE.md`, any script or hook, anything under `.claude/`.

## The diff

Base is `main`. Fetch it first (`git fetch origin main`), then
`git diff origin/main...HEAD --stat`, then the full diff — the local `main` only when
there is no `origin`: one older than this feature's branch point puts already-merged
commits in the diff.

## Contracts to hold it to

- The rule in `ORCHESTRATION.md` → "Rules" names `https://claude.ai/code/<session id>`, "the exact
  text to type", "one block per hand-off" and "PR first", and covers the three cases (merge,
  approval, block).
- `ORCHESTRATION.md` never tells an orchestrator to relay a merge to a child; the "parent merges
  only in its own GitHub scope" bullet sends a merge it cannot make to the owner as that block.
- The rule that an owner's word must be typed in the child's own session is unchanged; the
  "Needs your decision" and standing-rule text is unchanged in what it permits.
- `templates/plans/ORCHESTRATOR_BRIEF.md` stays at 80 lines or fewer (`self/tests/orchestrator-brief.sh`
  B5), keeps its start-line shape and every phrase that test pins, and its "Report, terse" asks for
  the implementer's session URL beside the PR URL.
- `ORCHESTRATOR_SESSION_BRIEF.md` mirrors item 1 in "Watching" and "Report, terse".
- `self/tests/orchestrator-brief.sh` gains checks (placed beside the related ones, not at a list's
  end) that fail if any of these phrases is removed; `self/tests/README.md` describes them;
  `templates/README.md` mentions the hand-off block where it describes the two briefs.
- Markdown templates carry no `template-version` line; none is added.
- No model identifier appears in a committed file.

## Verdict
