# owner-handoff-links — notes

Docs-only; no script, hook, `LIFECYCLE.md` or gate change.

## A sentence that sits near item 2

`ORCHESTRATION.md` → "Cloud sessions", the parent-merges bullet, reads: "otherwise it hands
the merge to the owner or to a session that holds the repo." It does not say to relay a word to
a child, so it is not rewritten; I appended the sentence that a merge the parent cannot make
goes to the owner as the hand-off block, never as a word relayed to the child. A reader could
still take "to a session that holds the repo" as a hand-off to another session, which item 2
says a child refuses if it is only a relayed word. Left for the owner to rule on.

No rule about which PRs may merge without the owner's word was changed.

## Templates

The two orchestrator brief templates are markdown with no `template-version` line and are not
in `TEMPLATE_VERSIONS`, so no version bump applies. `ORCHESTRATOR_BRIEF.md` stays at 80 lines
(B5): the session URL was added inside its existing "Report, terse" line.
