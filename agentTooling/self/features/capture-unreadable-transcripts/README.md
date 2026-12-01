# Capture, unreadable transcripts: the close names them and refuses

Since `gate-speed`, the capture skips a transcript it cannot read with a warning. The close's
claim check ran that capture and dropped the warnings, so a local close went on with a file
nobody read under `~/.claude/projects/` (a claimed session's second copy among them) while a
cloud close refused the same file when it was its own session's (exit 7); and
`--list-sessions`/`--list-subagents` crashed on it. Now the claim check names every
transcript the capture met and could not read; where this feature could claim it (this
repo's project directories, a copy of a session it claims or pins, a delegate it claims or
whose brief header, read lossily, names it) it
exits 8, claimed or not, in both profiles, and `feature-close.sh` refuses on it, naming the
remedy, `--allow-unclaimed` or not; any other is a `WARN:` line and the close goes on. The
listings skip the file with a warning and list the rest. The decisions are in `NOTES.md`.

## Plans

| Plan | What it does |
|---|---|
| `review/incomplete/01-review-opus.md` | The review pass over the directly built change, against `OWNER_BRIEF.md` items 1–3. |
| `review/incomplete/02-review-opus.md` | Round 2: the re-review after exit 8 was narrowed to files this feature could claim, at the owner's request. |
| `review/incomplete/03-review-opus.md` | Round 3: the re-review of round 2's escalation — a delegate claimed by its lossily-read brief header, and the pinned-delegate test. |

Built directly by the implementer session:

- `analysis/capture_planning.py`: `UnreadableCopyWarning`, `unreadable_paths`,
  `refuse_unreadable`, `CLAIM_CHECK_UNREADABLE_EXIT` (8); the dry run's `unreadable`;
  `session_rows`/`subagent_rows` read through `read_transcript_copy`; the auto-claim's
  scan writes into the capture's `warnings`. Round 2: `claimable_unreadable`,
  `split_unreadable`, `warn_unreadable_elsewhere`, the dry run's `pinned_sessions` and
  `pinned_subagents`. Round 3: `lossy_brief_feature`, `split_unreadable`'s `own`; the
  pinned-delegate fallback and `fallback_parent_collision` read through
  `read_transcript_copy`.
- `feature-close.sh`: `CLAIM_CHECK_UNREADABLE_RC`, and the refusal on it.
- Tests: `self/tests/capture-guard.sh` 19s–z, `self/tests/feature-lifecycle.sh` UU.

## Deliberately excluded

- The capture itself (`feature-capture.sh`, after the PR) still warns and skips an
  unreadable file rather than refusing: the claim check before the PR is the stop, and a
  capture that refused would leave a merged feature with no record at all.

## Machine-readable

```json
{
  "slug": "capture-unreadable-transcripts",
  "method": "direct",
  "plans": ["01-review-opus", "01-audit-opus", "01-conformance-opus", "02-audit-opus", "02-conformance-opus", "02-review-opus", "03-audit-opus", "03-conformance-opus", "03-review-opus"],
  "branches": ["claude/capture-unreadable-transcripts"],
  "base": "main",
  "profile": "cloud",
  "gate": "green",
  "orchestration": "lifecycle-gaps-2026-11-29",
  "session_window": {"from": "2026-11-30T16:54:24.889Z", "to": "2026-12-01T04:17:28Z"},
  "exclude_sessions": [],
  "exclude_subagents": [],
  "sessions": ["7d845db5-b7d7-53a2-9dab-e9b4eff19d5e"],
  "subagents": []
}
```

**`agentTooling/feature-start.sh` writes this fence** — the slug, the method, the
branch, the base, the profile, the gate and `from`, with the id lists empty — and
`feature-capture.sh` stamps `to` on the branch, provisionally until the merge freezes it
(`agentTooling/LIFECYCLE.md`). Do not hand-copy it. Only `slug`, `plans` and `branches`
are required: `method` reads as `"plans"` when absent, `base` as `main`,
`session_window` as unbounded, and the four id lists as empty. These are the ones that
go wrong quietly:

- **`method`** — optional, `"plans"` when absent. `"direct"` marks a feature built per
  `agentTooling/AGENT_DIRECT.md` by one implementer delegate; `"hand"` one the
  coordinator built itself, with no delegate to pin and no plans. Under either, the
  transcripts `planning.json` captures are the **build**, and `analysis/report.py` files
  their dollars and minutes there instead of under planning — as `build: implementer`
  and `build: by hand` respectively. Leave it out for a planned feature; a wrong value
  here moves money between buckets without a warning about which was right.
- **`base`** — the branch the feature branched from, `main` unless
  `feature-start.sh --base` said otherwise. `feature-close.sh` reads it and exports
  `FEATURE_BASE`, which is the base `plans/pr.sh` opens the PR against, so a feature
  stacked on one that has not merged shows only its own diff. `run-review.sh` reads it
  too, to know whether it is on a branch it may commit its pass to. Cost capture ignores
  it.
- **`profile`** — `"local"` or `"cloud"`: where the start ran, as
  `agentTooling/env-profile.sh` decided it (`"cloud"` in a Claude Code cloud container,
  where the feature's checkout is the container itself and `branches` names the session's
  assigned branch). A record of where the cost was made, shown by `analysis/report.py`.
  One thing branches on it: under `"cloud"`, `feature-close.sh` also refuses while the
  session running it is this feature's implementer and no copy of its transcript is
  claimed, naming the `pin-session` that fixes it. Absent from a manifest started before
  it, which reads as "not recorded".
- **`gate`** — `"green"` or `"skipped"`: whether the start's base gate ran and was green,
  or no gate ran at all (`feature-start.sh --no-gate`, or the repo has no gate script), so
  a feature started on an unverified base says so in its record
  (`agentTooling/self/DESIGN-2026-10-05-cloud-execution.md` §7). Written by the start
  through `analysis/manifest.py init --gate`, shown by `analysis/report.py`; nothing
  branches on it. Absent from a manifest started before it, which reads as "not recorded".

- **`branches`** — copy each name from `git branch --show-current`, verbatim. It is
  matched literally against the `gitBranch` in every session transcript, so an added
  owner prefix, or a name retyped from memory, matches nothing and leaves every session
  on it uncounted — the feature then reports `$0.00`, which reads as "planning was free"
  rather than "this manifest is wrong". `analysis/capture_planning.py` warns when a
  declared branch matches no transcript. If a branch was renamed mid-feature, list both
  names: transcripts keep whatever name was current when they were written.
- **`plans`** — every plan stem in the table above, *without* the `.md` extension and
  without its queue/state path, in batch order. `analysis/report.py` prices exactly this
  list: a stem left out is a plan whose cost lands in no report, and an array left out
  entirely drops the whole feature back onto a fallback that can only see plans which
  already ran.
- **`session_window` timezone** — end every bound with `Z`. A bound with no offset is
  read as UTC, and the natural place to find a timestamp is `git log`, which prints
  **local** time — so a value copied from there and pasted bare is silently off by your
  UTC offset, four hours in US Eastern, which is enough to hand a session to the wrong
  feature. Write local time only with its offset spelled out (`2026-07-17T18:00:00-04:00`);
  `analysis/capture_planning.py` warns on any bound that states no zone.
- **`sessions`** — session ids claimed outright, across every project directory,
  regardless of branch, window or `cwd` — the top-level twin of `subagents`. **A pin is
  the exception now, not the rule.** `feature-start.sh` pins nothing unless given
  `--pin`: the session that starts a feature is a *router*, it opens several features and
  belongs to none of them, and its spend is routing overhead reported from
  `plans/features/<slug>/routing.json` rather than billed to any feature
  (`agentTooling/LIFECYCLE.md` → step 2). The coordinator belongs inside the worktree,
  where rule 1 claims it by branch with no pin at all — and a session that starts the
  feature already ON its branch, and any session that starts one in a Claude Code cloud
  container (on its assigned branch, or cutting it with `--branch`), is that
  coordinator: no routing record, and `from` set to its own first instant. In a cloud
  container the start also pins that session here itself, when its transcript begins in
  the checkout: its lines can carry `gitBranch: HEAD` throughout, which no `branches`
  entry matches (`agentTooling/LIFECYCLE.md` → step 2). What is left for this field is the
  case it was written for — a session that genuinely worked on this feature from
  somewhere else, typically one that began on `main` before the branch existed; widening
  `branches` to `main`
  instead sweeps in every later session in that checkout. A pinned session that branch
  and window would also select is priced once, and every entry in `planning.json`
  records how it was selected (`selected_by`: `"pinned"` or `"branch"`) and the `cwd` it
  was launched in. A pin that is also in `exclude_sessions` warns, and the pin wins.
  Pin with `python3 agentTooling/analysis/manifest.py <slug> pin-session <id>`, and take
  one out with `… unpin-session <id>` — never by editing the fence.
  A session claimed by more than one feature is **split** between them by the windows
  they claim it with, so the bounds on a pinned session decide dollars.
  Find an id with `python3 agentTooling/analysis/capture_planning.py --list-sessions
  [--unclaimed] [--since <date>]`, which prints every session launched in this repo's
  primary checkout or one of its feature worktrees with its branch, `cwd`, cost and
  opening prompt.
- **`subagents`** — optional; usually absent. Agent ids of delegates whose *parent*
  session was not on this feature's branch — the coordinator-on-`main` case. A subagent
  inherits its parent's `gitBranch` at spawn and never records its own, so an architect
  spawned from `main` is invisible to `branches` and `session_window` alike; pinning its
  id claims it outright. Pin with `python3 agentTooling/analysis/manifest.py <slug>
  pin-subagent <agent-id>` — the one writer of this list; a repeat is a no-op and a
  malformed id is refused — never by editing the fence; `unpin-subagent <agent-id>` is how
  a pin comes out. Find the id with
  `python3 agentTooling/analysis/capture_planning.py --list-subagents --since <date>`,
  which prints each one's cost and opening prompt. A subagent whose parent *is* on the
  branch needs no pin — it is claimed with its parent when its own start is in the window.
  A pin wins over an `exclude_sessions` entry naming its parent: excluding the coordinator
  drops the coordinator's own context cost and keeps the pinned architect. Runner sessions
  are the exception — their usage.json already holds the cost, pins included. A
  delegate's transcript is filed under its *parent's* cwd, so one spawned by a
  coordinator sitting in another repo is found by `--list-subagents --everywhere`
  and pinned here all the same. `--list-subagents --unclaimed` is the standing
  question — every delegate on this machine no feature has claimed, with the
  feature its brief names; a pin already claimed by another feature refuses the
  capture rather than counting twice. **A delegate whose brief opens `feature:
  <repo>/<slug>` for this feature is pinned by the capture itself**, through the same
  command, and the capture says so — the reason every brief opens with that line
  (`agentTooling/CONVENTIONS.md` → "Delegate briefs").
- **`allow_unclaimed`** — absent unless `feature-close.sh --allow-unclaimed "<reason>"`
  let a close through with no session or delegate claimed for the build; it holds that
  reason, written by `analysis/manifest.py allow-unclaimed`, and the capture copies it into
  `planning.json`, where the report prints it. Never hand-written.
- **`exclude_subagents`** — optional, and legacy: leave it empty. Delegates of a session
  this manifest *does* select that belong to another feature. A delegate another feature
  pins now **yields** on its own — the capture leaves it to that feature and records it in
  `planning.json`'s `yielded_agent_ids` — so nothing new needs listing here. The list is
  still read, so a record captured before the yield rule recaptures as it did; take an
  entry out with `python3 agentTooling/analysis/manifest.py <slug> unexclude-subagent
  <agent-id>`, never by editing the fence.
- **`orchestration`** — optional: the slug of the orchestration record (a group of
  features an orchestrator session spawned, `plans/orchestrations/<slug>/` in a consuming
  repo, `self/orchestrations/<slug>/` for agentTooling's own) this feature
  belongs to. `feature-start.sh --orchestration <slug>` writes it, and `manifest.py <slug>
  get orchestration` reads it. Nothing in the cost capture reads it; the group report
  (`analysis/report.py [--self] --orchestration <slug>`) is what joins the two.
- **`session_window.to`** — `null` means "still in flight", and open is the right value
  until the feature's first capture. `agentTooling/feature-capture.sh` sets it on the
  branch, from evidence: one second past the last instant of the sessions this feature's
  `branches` and `session_window` select and of their subagents, stamped before the
  capture so the shared-session split runs against the real bound
  (`agentTooling/LIFECYCLE.md` → step 5). Until the merge it is provisional, and a re-run
  of the capture after more work moves it either way (`set-window-to --replace`). Do not
  hand-write one, and never widen one on a merged feature — `analysis/manifest.py
  set-window-to --tighten` is the only path that may move it then, and only inwards. A window
  left open after the work is done is what goes wrong: two
  open-ended windows on a shared branch claim each other's sessions and price the same
  planning cost twice; `analysis/capture_planning.py` warns when two manifests' branches
  *and* windows both overlap, and a `to` bound is how you answer it.
