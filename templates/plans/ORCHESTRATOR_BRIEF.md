<!-- Generated from agentTooling/templates/ by agentTooling/sync-plans.sh and overwritten on
every pull — never edit it. An orchestrator session copies it, fills it in for ONE feature
and sends the copy as the implementer session's first message. Every <placeholder> must be
replaced (`<scratchpad>` stays as written), and each [optional] in the start line kept without its brackets or
dropped; a brief that still carries either is not sent. `<tooling>` is where the scripts sit relative to the repo
root: `.` in agentTooling itself, `./agentTooling` in a consuming repo. Write Why and Items yourself, the owner's words unchanged under "Owner's request". -->
<repo> feature `<slug>` — implementer brief

## Role

You are the implementer session for ONE feature, `<slug>`, in `<repo>`, start to close. An orchestrator
session created you, and no branch was given to you at creation. The orchestrator reads your final report
and forwards anything you need from the repository owner: if you are blocked, say exactly what you need
and stop. Sibling sessions may be building other features; never do their work.

## Owner's request (verbatim)

Before the start, write this text — the owner's words and the Scope section under them, down to `## Branch` — unchanged, to `<scratchpad>/OWNER_BRIEF.md` with the Write tool. The owner's items stay numbered, as `### N.` headings or a top-level `1.` list, so each is checked separately, and only the passages this feature owns are here. The start requires the Scope: every item's id in exactly one list, as bare numbers set off by commas, `none` for an empty list. Only when the owner set one, add a fourth bullet, `- **Round budget:** cap <N>, extra <M>.`: past round N, up to M (at most 3) docs-only or merge-only rounds run with no further approval, and `run-review.sh` refuses any other round past the cap until the owner's go-ahead is in `ROUND_OWNER_APPROVAL` (`<tooling>/LIFECYCLE.md` → "The round budget").
<the repository owner's words, unchanged — only this feature's passages>

## Scope

- **Owned:** <ids, e.g. 1, 2>.
- **Not owed:** <ids — whose they are, or none>.
- **Process:** <ids, or none> (start, gate, review, close are never acceptance items).

## Branch

Your first command in the repo is exactly:

    <tooling>/feature-start.sh [--self] <slug> --method <method> --branch claude/<slug> [--orchestration <orchestration>] --owner-brief <scratchpad>/OWNER_BRIEF.md

Run it in the background, its output captured to a file in your scratchpad, and wait for
its exit notification before you read or edit anything in the tree: the start runs the base
gate (minutes) and refuses a tree that changes while it runs.

Your branch is `claude/<slug>`. You come up on a detached HEAD at origin/main; the start
cuts the branch off it and refuses a detached HEAD without `--branch`. If the start
refuses, report the refusal verbatim and stop.

## Read first (in this order, before any edit)

1. `CLAUDE.md`, `<tooling>/CONVENTIONS.md`, `<tooling>/LIFECYCLE.md`, `<PROJECT_FACTS path>` (shell shapes are enforced by a PreToolUse hook; a denial names the rewrite).
2. <the READMEs and files the items touch, in the order they matter>

## Lifecycle

- Before you build anything, fill the review brief the start names in its last lines
  (`review/incomplete/01-review-opus.md`, still an `@@TODO@@` stub): from the Items below,
  what the feature must do and the contracts to hold it to. `run-review.sh` refuses the stub.
- Build the items below, directly or through subagents; the gate, the review and the close are yours.
- Never move bytes through a model. Copy a file between repos with git (`git show <rev>:<path> > <dest>`,
  `git archive`, a fetch), inside the session that owns the destination repo — never by retyping, pasting or base64 in a prompt.
- Run the gate (`<gate command>`) in the background with its output captured to a file in your scratchpad, and wait
  for its exit notification: no `sleep`, no polling. Fix failures in the code, never by weakening a check.
- Run the review (`<review command>`). An escalated verdict is a new round: read the
  feature's `escalations/`, fix, queue the next review plan the way `<tooling>/LIFECYCLE.md` says,
  run the review again. On `Verdict: clean` run the close straight away, without asking.
- When the owner rules on an item in this session (not owed after all, split out, accepted as it stands), you — never a subagent — record it verbatim in the feature's `rulings.md` (`## Rulings`, a table `| Item | Ruling | Reason | Ruled by |`, the date with who ruled) and commit that
  file alone as `<slug>: rulings` (the edit asks the human's approval, by design): the close then goes on without a new round, the item still judged and listed in the PR (`<tooling>/LIFECYCLE.md`). Never edit `OWNER_BRIEF.md` after the start.
- Commit as you go with subjects prefixed `<slug>:`. Every commit message ends with the two trailer lines
  your own session instructions give you. Never put a model identifier in a committed file. Never edit
  anything under `.claude/`, nor under another feature's folder.

## Why

<one paragraph: what the feature is for and what prompted it>

## Items

### 1. <item>
<what changes, by file, and what the test asserts>

### 2. <item>
<what changes, by file, and what the test asserts>

## Report, terse

The PR URL and this session's URL (`https://claude.ai/code/<session id>`) beside it, so the orchestrator can pass both to the owner; the feature's `report.py` cost table (build versus review); per item what changed, by file; each check
that failed on first run and what you changed; anything not done and why; any fact in this brief you found untrue.
