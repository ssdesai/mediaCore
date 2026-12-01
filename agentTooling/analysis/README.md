# analysis

This folder holds the `plan-analytics` feature's tooling — stdlib-only Python 3 scripts (no pip installs, no venv) that price and report what a feature cost to plan and build, plus the JSON artifacts they read and write under `plans/`. Scripts are run directly (`python3 agentTooling/analysis/<name>.py`), not installed as a package.

## Where to run them

**Run the copy vendored into the repo you want to analyze**, i.e. `<that-repo>/agentTooling/analysis/<name>.py`. Which copy you invoke still selects the repo, and `cwd` is still irrelevant — every root the scripts use derives from the script's **own location on disk**, via `roots.py`, never from `cwd` and never from an argument.

Without `--self`, the artifact root is the consuming repo (`roots.AGENT_TOOLING_DIR.parent`, i.e. `parents[2]` from a script's own file) and the feature tree is `plans/features/`. With `--self`, both are the agentTooling checkout itself: the artifact root is `roots.AGENT_TOOLING_DIR` (`parents[1]`) and the feature tree is `self/features/` — the corpus for features whose diff is entirely inside agentTooling.

**Two roots, not one.** `capture_planning.py` alone also reads `~/.claude/projects/`, whose directory names encode the `cwd` a session actually ran from. Under `--self` that is the enclosing repo, not `agentTooling/` — a `--self` executor's cwd is the agentTooling directory (see `agentTooling/CLAUDE.md`), but interactive planning sessions ran from the repo root above it. So the session root is resolved separately, as the nearest ancestor holding `.git`. Concretely: a `--self` capture in a subtree checkout reads `~/.claude/projects/-Users-…-vinylCatalogue/` (the session root) but writes `agentTooling/self/features/<slug>/planning.json` (the artifact root) — two different directories, both correct for what they're used for.

A standalone `agentTooling` clone works too, with both roots landing on the clone itself — that is why the session-root rule is "nearest ancestor holding `.git`" rather than "the parent directory": one rule covers both a vendored subtree and a standalone checkout.

**A feature worktree's copy is the right copy before the merge.** `feature-capture.sh` runs in the worktree, on the branch (`../LIFECYCLE.md` → step 5), so the capture it runs is the worktree's copy, and it writes `planning.json` into the worktree's own corpus — which is the branch, and what the PR carries. A worktree holds a `.git` of its own (a file rather than a directory, which is why the rule tests `.exists()`), and the session root follows it home: when the nearest `.git` is a linked worktree's file, `roots.session_root` reads its `gitdir:` line and that directory's `commondir` and returns the **primary checkout** the common git dir belongs to (`roots.worktree_primary`, no subprocess). So a worktree's copy scans the same transcript directories and claims from the same roots as `R`'s own copy would; only where it writes differs. A submodule's `.git` file has no `commondir` and resolves as before. Asserted by `self/tests/capture-from-worktree.sh`.

**Which launch directories a feature claims from.** For slug `<slug>`, `capture_planning.claim_roots` names four roots — the primary `R`, the feature's worktree `R/.worktrees/<slug>`, the legacy sibling `R-<slug>` a feature started before worktrees moved inside the primary still has, kept claimable for good so that a `--recapture` of such a feature finds every session it found before, and, for each entry of the manifest's `branches`, the experiment harness's own tree `R-<Branch>` (`harness_tree_path`; camelCase, `harness_worktree_path` in `harness/lib.sh`, the cwd of every harness `claude` session — implementer, review and rework, whose manifests all carry the feature branch; no such root when `branches` is empty) — and one fence, `R/.worktrees`. The fence is needed because every other feature's worktree is under `R` too, and a prefix test on `R` would hand each feature's sessions to all the others. A cwd is claimable when the longest of the roots and the fence that it equals or sits under is a root (`cwd_claimable`), so `R/.worktrees/<other>` falls to the fence while `R/.worktrees/<slug>` is claimed by its own, longer root. Capture, `--last-branch-instant` and the `launched_elsewhere` warning all use that one rule; `--list-sessions` and `--list-subagents` are discovery across every feature, and apply no fence. Both worktree paths are derived from the slug rather than looked up, so they stay matchable after the next `feature-start.sh` prunes the merged worktree. **The project directory** Claude Code files a session under is the launch cwd with every `/` and `.` turned into `-` (`transcript_dir_name`, `TRANSCRIPT_DIR_MANGLED_CHARS`), so a nested worktree's transcripts are under `…-R--worktrees-<slug>`, which contains `R`'s own mangled name and is found by the same substring scan as every other (`find_transcript_dirs`). Mangling `/` alone, as it once did, left a `.` in `R`'s own path unmangled and matched no directory at all.

`feature-start.sh` still refuses to run from a worktree's copy — a feature is started from the primary — while `feature-capture.sh` runs from the worktree's copy before the merge and from the primary's after it.

The scripts never take a repo path, so there is no way to point one repo's checkout at another repo's plans. That is deliberate: the subtree is shared across repos, and a `--repo` flag would make it possible to write one repo's costs into another's `plans/` tree. `--self` does not weaken this — it selects between two fixed roots derived from the script's own location, not an arbitrary path.

The one exception is `--arm-root <checkout>` on `capture_planning.py` and `report.py` (not with `--self`), for the experiment harness: *measuring is the driver's, building is the arm's*. A fixture's historical base leaves an arm's worktree with an old vendored `agentTooling/`, whose rates table has no price for today's models; the harness therefore runs the **driver's** copy of these scripts and points its ordinary artifact root at the arm's worktree, so `plans/features/<slug>/` is read and written there while the rates and capture rules are the driver's. The session root is unchanged (the primary checkout the worktree belongs to), so transcripts are found exactly as when the arm's own copy ran. Nothing else takes it, and it must name an existing directory.

## Every instant is UTC

One convention, because cost depends on it: **every timestamp is normalized to UTC before it is compared, sorted, or turned into a date.** `transcript.to_utc` does the parsing and `transcript.utc_date` the dating; nothing here slices `timestamp[:10]` or compares two ISO strings with `<`.

- **Transcripts** are written UTC with a `Z`. That is what makes string handling *look* correct — it is right only while every string is the same shape, and nothing enforced that.
- **`session_window` bounds** are typed by a human, usually read off `git log`, which prints **local** time. **End every bound with `Z`.** One with no offset is interpreted as UTC — what every bound in the committed corpora already means — so a local time pasted bare silently shifts the window by your UTC offset, 4–5 hours in US Eastern, which is more than the gap between consecutive features. Write local only with the offset spelled out (`2026-07-17T18:00:00-04:00`); it is converted. `capture_planning.check_naive_bounds` warns on any bound that declares no zone, because the string cannot describe itself and nothing else can catch it.
- **The pricing date** (`as_of`) is the UTC date of a session's earliest instant, and it selects the rate history entry in effect (`rates_history.json`). An offset timestamp late in the day belongs to the *next* UTC day, so dating it locally can price a session on the wrong side of a price change — a dollar error, not a display one.
- **Wall-clock "today"** is `pricing.utc_today()`, never `date.today()`, so the one date that does not come from a transcript is UTC like the rest.

Asserted by `self/tests/timestamps-are-utc.sh`.

## How to run them

**One feature is captured by `../feature-capture.sh <slug>` on its branch, not by hand**
(`../LIFECYCLE.md` → step 5): `run-review.sh` runs it after the PR opens, from the
feature's worktree. It runs steps 3 and 4 below for that slug in the order that makes it
safe — `session_window.to` stamped from evidence, then `recover_attempts.py --for`, then
`capture_planning.py`, then `report.py` — shows what was claimed before the number is
quoted, and commits the records on the branch. **The stamp comes before the capture, not
after**: the capture's share split divides a multiply-claimed session by the windows its
claimants hold, so a bound written afterwards freezes this feature's own record against a
window that is still open, and a `to` taken from the wall clock hands it an equal share
of the coordinator for every hour since its work actually stopped. The bound is
`capture_planning.py --last-branch-instant <slug>` (below); before the merge it is
provisional and moves either way (`manifest.py set-window-to --replace`) — later too,
because the on-branch run asks for it with `--ignore-to`, so the `to` an earlier capture
stamped does not fence the sessions that began after it — and a capture that refuses
rolls the stamp back with the recovered sidecars.

**The capture is also where the corpus-wide work happens now.** After its own report it
refreshes `sessions[].also_claimed_by` on every other already-captured record in this
corpus from the claims ledger (`capture_planning.py --annotate-frozen`) and re-renders
those features' reports, then prints the **residue**: the rate history's `checked` date
and staleness and `refresh_rates.py --check`'s diff against LiteLLM (news only — the
capture never writes the history; a moved price is a `WARN`, a model the history lacks
only a `note`, since the live fallback prices it already), one `tiers` line — the summary of
`refresh_rates.py --tiers`, whether any model the corpus uses carries a tiered rate —
and the sessions and delegates of the last week that no feature claims, routers excluded.
Informational — it is about the corpus rather than this feature, and nothing in it can
refuse a capture.

**There is no weekly sweep.** `sweep.sh` is retired
(`../self/DESIGN-2026-09-16-lifecycle-restructure.md` §3.5). Every step of it either runs
at a feature's own capture, where the transcripts it depends on still exist —
`recover_attempts.py --for <slug>`, the capture, the report, the annotation, the rates
line, the unclaimed listings — or is a **repair**, run with a reason rather than on a
cadence. The repair tools are below. What made the sweep look necessary was that a
feature's own record was only written *after* the merge, so everything corpus-wide had to
be caught later; on the branch there is nothing left over to catch weekly.

**No option may be abbreviated.** `capture_planning.py`, `manifest.py` (both its parsers)
and `report.py` set `allow_abbrev=False`: the permission hook approves their read-only
forms by exact words (`../hooks/README.md` → "The harness's own entry points"), and an
abbreviation such as `--forc` for `--force` was a second spelling it never saw
(`../self/features/python-entry-exact/`). Spell every option in full.

### Repair tools

Reach for one of these when something is *already* wrong, or when a corpus predates the
rule that would have kept it right. Each names the reason.

**The rate history, when a figure looks wrong.** Costs are tokens × `rates_history.json`;
there is no cost field in a transcript to fall back on, so a stale history silently skews
every figure it touches. The capture prints its `checked` date and diffs it against
LiteLLM on every run; this is how to ask on its own (read-only: it writes nothing):

```bash
python3 agentTooling/analysis/refresh_rates.py --check
```

Exit 0 means no model's rates differ from LiteLLM's; 1 means a recorded price moved
(and names each change); 4 means the only differences are models the history lacks,
which the live fallback below already prices, so no figure is wrong yet; 3 means the
fetch failed and says why. The capture's residue prints a `WARN` for 1 and a `note` for
4. The first line is the history's `checked` date and whether it is more than
`STALENESS_THRESHOLD_DAYS` old. **To refresh**, start an agentTooling self feature and
run `python3 analysis/refresh_rates.py` there: it appends a dated `litellm` entry for
each change and sets `checked`, and the diff is one line per changed price. **Check a
moved price against Anthropic's pricing page first** — the live page
(`platform.claude.com/docs/en/about-claude/pricing`), never a cached or remembered copy of
it, which is how Sonnet 5.5's correct cache read was once held as wrong — LiteLLM's list is hand-maintained
and an appended entry is permanent; to take some changes and decline others, name the
ones to take with `--only <model>` (repeatable) and the rest print as `held`. **Never refresh in a consuming repo** — the history ships through the
subtree, and a local edit is overwritten by the next pull or conflicts with it. A rate
LiteLLM does not carry (Mythos 5.1 today) is added by hand as a dated `"manual"` entry
appended to that model's list; never edit or remove an existing entry, since every
session priced before it would re-price differently. `capture_planning.py` and
`report.py` also surface staleness in their `warnings[]` — they warn, never fail, so an
unread warning becomes a wrong number.

**A model released after the last refresh is priced live, not left at `None`.**
`pricing.py` asks LiteLLM itself, once per process, the first time it meets a model the
history has no entry for, and prices it with `source: "litellm-live"` (`pricing.py`
above). Such a figure is real but rests on an unrefreshed history, so every place that
says where a price came from names it: a `warnings[]` line in `planning.json` and in
`report.json`/`report.md` (`pricing.live_price_warning`, "priced from LiteLLM live
(litellm-live), not from analysis/rates_history.json: <models> — refresh the history with
analysis/refresh_rates.py in an agentTooling self feature, then capture_planning.py
--recapture this feature"), the `WARN:`
line `report.py` prints and `feature-capture.sh` shows, and a `live:` line in
`recover_attempts.py`'s summary. **That warning is the cue to refresh**: start a self
feature, run `refresh_rates.py`, which writes the model's first entry at `0000-01-01`, and
`--recapture` the feature — the figure stays the same unless LiteLLM changed the price in
between, and the record then names `source: "litellm"`. A model LiteLLM lacks too, or a
fetch that failed, stays `(None, None)` with the old "no rate for model" warnings. A record
captured before live-model-rates with a model the history then lacked is short by that
model's tokens (`total_is_partial: true`, a "no rate for model" warning): refresh, then
`--recapture` it while its transcripts survive — live-model-rates did exactly that for
`sandbox-consumer-reads`.

**Unconfirmed: `claude-sonnet-5`'s `2026-08-22` entry** — the start date of Sonnet 5's
2/10 entry (announced as an introductory price, made permanent on 2026-09-01) was
inferred from observed billing ratios across this repo's own corpus (every sonnet day from
2026-07-30 to 2026-08-21 billed 1.5x what the 2/10 rate computes, 2026-08-22 billed 1.0x),
not read off a published price list, and `checked` does not vouch for it — confirm it
against Anthropic's published rates at the next look.

**Unconfirmed: `claude-sonnet-5-5`'s cache read before `2026-10-13`.** Anthropic's live
pricing page prices Sonnet 5.5 cache hits at 0.05× input, $0.10, and the history takes that
from `2026-10-13` (`self/features/rates-sonnet-5-5-cache-read/`). The `0000-01-01` entry
it follows says $0.20 and is left as written, append-only, so a Sonnet 5.5 session dated
earlier still prices its cache reads at twice the published rate. Nobody has established
whether $0.20 was ever the billed rate; if it never was, those records are high by half
their Sonnet 5.5 cache-read dollars.

**Owed work: planning.json price correction** — every `planning.json` frozen before 2026-08-22 was priced with the intro tier applied retroactively and is therefore roughly 33% low. Correcting them means a full refresh (`capture_planning.py --all --recapture`) and committing the diff — and it is now only possible for features whose transcripts still exist, which is the whole argument for doing it promptly. This batch has not done so; see the feature manifest.

**`backfill_usage.py`, for a batch that ran before the runner captured usage itself.** It converts a `.stream.jsonl` still on disk into the committed `usage.json` the runner would write today. Nothing produces that gap any more, so this is for an old corpus — and for one on a machine whose streams have not been swept away yet. Idempotent, so it is safe (and cheap) to run again:

```bash
python3 agentTooling/analysis/backfill_usage.py
```

**`recover_attempts.py` over a whole corpus, when a feature reports a suspicious `$0`.** It prices from session transcripts what the CLI never did — a killed run, or a run that exited 0 while its stream lost its `result` event; neither is gated on `outcome`. The per-feature form is not a repair at all: `feature-capture.sh` runs it on the branch before every capture. Idempotent: an attempt that already carries `recovered_cost_usd` is skipped unless `--force`:

```bash
python3 agentTooling/analysis/recover_attempts.py                 # the whole corpus — the repair
python3 agentTooling/analysis/recover_attempts.py --for <slug>    # one feature, what feature-capture.sh runs
```

**`capture_planning.py --all`, for a corpus with features nobody captured.** It walks the corpus and captures the features that have no `planning.json` yet, **skipping the ones that already do**, and skipping any feature whose `session_window.to` is still `null` — in flight, its capture is `feature-capture.sh`'s on its branch, and a record frozen here would be a premature figure that capture then has to replace. Under the current lifecycle every feature is captured on its own branch, so a clean corpus has nothing for this to do; it is how a repo whose features merged under the old flow, or a consuming repo just brought up to date, is brought level in one pass. A frozen record is not rebuilt unless you ask for it, so the run cannot rewrite a figure it can no longer reproduce, and it costs almost nothing (a skipped feature is never scanned). Follow it with `report.py --all`, which writes the report of every feature that has a `planning.json` and no `report.json` and then prints the trend table.

**A frozen record still gets its shared-session annotation refreshed, and only that.** The one thing `--all` writes to a feature it does not re-derive is `sessions[].also_claimed_by`, read from the claims ledger — no transcript is opened and no dollar, duration or `captured_at` changes (`annotate_frozen_record`). The run reports such a feature as `annotated` rather than `skipped`, and `report.py` turns the field into `cost.shared_sessions[]` and the footnote under the Cost table, so re-render every feature the run named. **`capture_planning.py --annotate-frozen [--except <slug>]` is that refresh on its own, over the corpus, printing the slug of each record it changed** (it registers the corpus's frozen records in the ledger first, and never removes a mention of a claimant the ledger has not seen — see the `capture_planning.py` entry, "The ledger knows what it has seen") — what `feature-capture.sh` runs after its own capture, and why this is no longer something a repair run is needed for: a feature frozen before another claimed the session they share is annotated at that other feature's capture, and its report re-rendered and committed with the cost records. Without it the only route would be `--recapture`, which rebuilds its money from transcripts that are expiring — exactly what the freeze exists to prevent. **An annotated session with no `share_basis` predates the share rule**, and `--all` prints a `WARN` saying so on **every** run, whether or not that run changed anything: that entry's figure still counts the session in full rather than by concurrent share, the annotation only adds who else claims it, and `--recapture` is named as the repair — while the transcript still exists to rebuild it from. The annotation converges on the first pass and the stale figure does not, so a warning tied to "this run wrote something" would ask for the repair once and then go quiet for as long as the transcript had left; `annotate_frozen_record` returns `(annotated_ids, changed)` for exactly that reason, and `annotated` versus `skipped` in the run's own summary still means "did this run write".

**Cross-repo, the annotation converges on the second pass over each repo, and cannot converge sooner.** Within one `--all` run all of a corpus's frozen records are registered in the ledger before any of them is annotated, so N features of the same repo sharing one coordinator all end up naming the other N−1 regardless of the order the corpus is walked in. Across repos there is no such ordering to fix: the ledger is the only seam, each repo writes its own corpus, and a record can only name the claimants whose repos have already registered. So once every repo has captured — which each feature's own capture does — the ledger is complete, and each record is final after the next capture in its repo looks. A repo that captures once and never again keeps a partial list, which is a stale annotation rather than a wrong figure.

`report.py` reads only what is already on disk, so re-run it for whatever changed — it is the capture step that has to be careful, not this one.

**A full refresh is `--all --recapture`, the heaviest repair here.** It re-derives every `planning.json` from transcripts, so reach for it with a reason — a pricing correction, a manifest fix — and read the diff before committing. On a corpus older than transcript retention it does two different things: where a *priced* session is gone, the capture **merges** — it keeps that entry from the committed record, marked `carried_from` with the date it was originally captured (the file gaining a top-level `carried_from`, the earliest such date), adds what the scan reaches, and prints one `WARN` naming the carried rows; which is also how a subagent pin is added to a feature whose own sessions have expired, and `--force` is the only thing that drops them; where only a *runner* session is gone, the feature re-captures with fewer `excluded_session_ids` than before, which is a silent metadata loss no guard catches. Both are reasons the default is to skip.

Each command takes `--self` in the same position to operate on agentTooling's own corpus instead:

```bash
python3 agentTooling/analysis/backfill_usage.py --self
python3 agentTooling/analysis/recover_attempts.py --self
python3 agentTooling/analysis/capture_planning.py --self --all
python3 agentTooling/analysis/capture_planning.py --self --annotate-frozen
python3 agentTooling/analysis/report.py --self <slug>
python3 agentTooling/analysis/report.py --self --all
```

### Why the capture is on the branch

Both capture steps read sources that expire, which is why they run at the feature's own capture — on its branch, before the merge — rather than whenever somebody next wants a number:

- `.stream.jsonl` is gitignored and lives only on the machine that ran the batch. It is the sole cost record for any plan predating runner-side usage capture, and `backfill_usage.py` is what converts it into a committed `usage.json` before it is lost. The runner writes the sidecar itself now, so nothing new depends on that conversion.
- Session transcripts under `~/.claude/projects/` are on a retention clock — roughly four weeks, measured on this machine. `capture_planning.py` freezes each session's cost into `planning.json` as dollars; once a transcript ages out, an uncaptured feature's planning cost is unrecoverable. Similarly, an unpriced attempt's cost — killed, or completed with no `result` event in its stream — is recoverable from its session transcript by `recover_attempts.py` only while that transcript survives. `feature-capture.sh` runs both on the branch, days after the work rather than weeks: a cadence nobody schedules is a cadence that runs after the evidence is gone, which is what retiring the sweep is about.

Both write into `plans/` — the capture commits them on the branch, so the PR carries them and merging it freezes them.

## The brief header

**The one specification** of the line every delegate brief — an Agent or subagent prompt —
opens with, naming the feature its cost belongs to (`../self/features/delegate-cost-claims/`).
`../CONVENTIONS.md` → "Delegate briefs" states the rule and points here;
`../hooks/brief_header.py` is the one implementation, which the hook and this directory
both read (the hook may not import `analysis/`, so it lives on the hook's side and
`capture_planning.py` reaches it by path).

    feature: <repo>/<slug>
    feature: none — <reason>

- **Where**: the prompt's first non-empty line, compared with its leading and trailing
  whitespace stripped. A header anywhere else in the prompt is not the header.
- **`feature: <repo>/<slug>`** names the feature: `<repo>` is the repository's name — its
  origin URL's last segment without `.git` (`repo_display_name`; `agentTooling` for this
  repo's own corpus, `feature_repo_name` in `../plan-runner-roots.sh`, the name
  `feature-start.sh` prints the line with) — and `<slug>` the feature's slug. Each half is
  one or more of `A–Z a–z 0–9 _ . -`, joined by one `/`, and **nothing follows the slug**:
  `feature: musicMap/x (setup; read on)` is no header.
- **`feature: none — <reason>`** names no feature, for work no feature owns (read-only
  analysis, an orchestrator's survey). The separator may be `—`, `–`, `-` or `--`; the
  reason is any non-empty text.
- **Two headers name the same feature** when the slugs are equal and the repo halves equal
  ignoring case (`same_feature_ref`): a lowercase cloud clone's `musicmap/x` is
  `musicMap/x`. `<slug>-two` is never `<slug>`.
- **Ambiguous**: a brief carrying a second header line further down that names a different
  feature (`brief_is_ambiguous`). No reader resolves it by guessing.

Who reads it:

- the PreToolUse hook (`../hooks/README.md` → "The brief header") sends back an `Agent` call
  whose prompt does not open with a header, naming both forms;
- `capture_planning.py --list-subagents --unclaimed`'s "brief names (pin here)" column
  (`<repo>/<slug>`, `none`, or `-` for no header) and `--for`, through `brief_feature_of`;
- the pinned-brief check (`check_brief_headers`): a pin whose brief names another feature
  is warned about;
- **the capture's auto-claim** (`auto_claim_briefed`): an unclaimed delegate whose header
  names the feature being captured is pinned through `manifest.py pin-subagent` — never one
  another feature pins, one this feature excludes, an ambiguous one, one whose parent is a
  runner session, or one a parent this capture selects already claims;
- **the close's claim check** (`capture_planning.py --claim-check`): a delegate with no
  header, or one naming this feature, is listed as possibly the build; one naming another
  feature or `none` is not.

## Scripts

- `roots.py` — root resolution shared by the other scripts below (`transcript.py`
  imports neither `roots` nor any of them — it is pure transcript parsing). Exposes
  `AGENT_TOOLING_DIR`, `SELF_CORPUS_IDENTITY`, `add_self_flag(parser)`,
  `add_arm_root_flag(parser)` / `apply_arm_root(parser, args)` (the harness's `--arm-root`:
  sets the process-wide ordinary artifact root `artifact_root(False)` and
  `features_root(False)` answer with; a usage error with `--self`),
  `artifact_root(self_mode)`,
  `features_root(self_mode)`, `all_features_roots()`, `orchestrations_root(self_mode)` (`--self`:
  agentTooling's `self/orchestrations/`; otherwise the consuming repo's `plans/orchestrations/`,
  `artifact_root(False)`-relative so `--arm-root` applies — a record lives in the repo that
  ran it, as a feature does; `ORCHESTRATIONS_SELF_PARTS` / `ORCHESTRATIONS_CONSUMER_PARTS`
  are `../hooks/shared_rules.py`'s `ORCHESTRATIONS_SELF_REL` / `ORCHESTRATIONS_CONSUMER_REL`
  split on `/` — the one definition the role rule and `../orchestration-start.sh` read too),
  `all_orchestrations_roots()` (both,
  self first, for readers; only the self root from agentTooling's own checkout, as the hook's
  `record_roots`), `legacy_orchestrations_root()`,
  `legacy_record_claim(slug)` (the ONE classifier, by the union of `features[].repo` over EVERY
  fence of the vendored record — `../hooks/orchestrator_role.py`'s `record_repo_keys`, each name
  normalized by `../hooks/shared_rules.py`'s `record_repo_key`: last path segment, `.git`
  dropped, whitespace stripped, case-folded — `../self/features/orchestration-classifier-gaps/`:
  `CLAIM_STRANDED` when it lists the consumer (`orchestration_home_repo(False)`, normalized the
  same way) and not agentTooling (`orchestration_home_repo(True)`); `CLAIM_AMBIGUOUS` when it
  lists both, or the consumer's name is agentTooling's and it lists it;
  `CLAIM_UNCLASSIFIABLE` when the README cannot be read, has no fence, or a fence is not a
  JSON object whose `features` is a list of objects each with a string `repo`; `CLAIM_OWN`
  otherwise, a folder with no README included — `../self/features/pull-round-cleanups/`),
  `is_stranded_record(slug)` (claim is stranded; also
  `python3 roots.py stranded <slug>`, exit 0 for stranded; the permission hook no longer asks
  it — `../hooks/allow-repo-commands.sh` decides in-process as
  `orchestrator_record_is_stranded`, through the same two shared functions, and
  `../self/tests/hook-editable-inputs.sh` `CLASSIFIER_AGREES` and
  `../self/tests/orchestration-records-in-repo.sh` R15 hold the two equal, so a change to the
  rule here is a change there), `legacy_start_refusal(slug)` (the
  start's refusal: `LEGACY_RECORD_REFUSAL` when stranded, `AMBIGUOUS_RECORD_REFUSAL` — both
  readings named, no bare `git mv` — when ambiguous, `UNCLASSIFIABLE_RECORD_REFUSAL` — naming
  the README — when unclassifiable, None for agentTooling's own or no record;
  also `python3 roots.py start-refusal <slug>`, exit 0 printing exactly `CLI_GO_AHEAD`
  (`shared_rules.ROOTS_CLI_GO_AHEAD`) to go on, else the text and 1, which
  `../orchestration-start.sh` asks and fails closed on — an exit 0 without that line included,
  `../self/features/orchestrator-move-length-cap/`), `is_standalone_checkout()` / `standalone_refusal(self_mode)` (`checkout_of(AGENT_TOOLING_DIR)
  == AGENT_TOOLING_DIR`, never under `--arm-root`: agentTooling's own checkout has no consuming
  repo, so `STANDALONE_REFUSAL` names `--self`; it is `shared_rules.STANDALONE_REFUSAL`, which
  `../orchestration-start.sh` reads), `orchestration_home_repo(self_mode)` (the repo name a record's own
  features carry: agentTooling under `--self`, else the consuming repo's as the brief header names
  it) and `record_refusal(self_mode, slug)` (without `--self`: the standalone refusal; else, for a
  slug with no record in the consuming repo but one at the old vendored
  `agentTooling/self/orchestrations/<slug>`, `LEGACY_RECORD_REFUSAL` ending in the `git mv` when
  stranded, `AMBIGUOUS_RECORD_REFUSAL` when ambiguous, `UNCLASSIFIABLE_RECORD_REFUSAL` when
  unclassifiable (all through `legacy_start_refusal`),
  `OWN_RECORD_NOTE` — agentTooling's own record, read it with `--self` — when neither;
  else `None`; every record tool prints it, exit 1, writing nothing; `LEGACY_RECORD_REFUSAL`
  and `LEGACY_RECORD_MOVE` are `shared_rules`' too, so the shell's start prints the same text,
  asserted as output by `../self/tests/orchestration-records-in-repo.sh` R3/R7),
  `self_record_write_allowed()` (`is_standalone_checkout()` under the name its two askers use:
  `record_write_refusal` below, and `coordinator_check.py`'s advisory, which names `--self`
  only where it holds),
  `record_write_refusal(self_mode, slug)` (what a tool that WRITES into a record folder asks
  instead — `manifest.py --orchestration` `add-feature`/`set-feature`/`set-window-to`,
  `orchestration_capture.py`, `report.py --orchestration`: under `--self` in a copy that is
  not a standalone checkout — vendored in a consuming repo, decided by
  `is_standalone_checkout()` and nothing else — `VENDORED_SELF_WRITE_REFUSAL`, naming
  `plans/orchestrations/<slug>/` and saying to drop `--self`, because a file under the vendored
  `self/orchestrations/` is a local edit to code every repo receives; otherwise
  `record_refusal`'s answer. A read — `manifest.py --self --orchestration … get`, the role
  hook, the coordinator advisory — is not refused, so a shipped record stays readable; also
  `python3 roots.py self-write <slug>`, exit 0 printing exactly `CLI_GO_AHEAD` to write, else
  the text and exit 1, which
  `../orchestration-start.sh --self` asks before any write and treats any other outcome as a
  refusal; `../self/features/consumer-record-guard/`, asserted by
  `../self/tests/consumer-record-guard.sh`),
  `ORCH_KIND_KEY` / `ORCH_KIND_COORDINATOR` / `ORCH_KIND_ORCHESTRATOR` and
  `orchestration_kind(record)` (a record's fence `kind`: `"coordinator"` when it says so, else
  `"orchestrator"`; the key and the coordinator value are `shared_rules.KIND_KEY` /
  `KIND_COORDINATOR`), `shared_rules` itself (`../hooks/shared_rules.py`, appended to
  `sys.path` from `HOOKS_DIR` and imported unguarded here; `manifest.py`, `routing.py`,
  `coordinator_check.py` and `orchestration_capture.py` take it with `from roots import
  shared_rules`, so nothing in `hooks/` can shadow an analysis module, and a missing module is
  an ImportError that writes nothing), `session_root(self_mode)`,
  `checkout_of(path)` (the nearest ancestor of `path`, inclusive, holding `.git` — a
  linked worktree counts as its own checkout — or `None`; what `session_root` starts from
  and `routing.feature_dir_in_worktree` measures the corpus against),
  `worktree_primary(checkout)` (the primary a linked worktree belongs to, or `None`; what
  `session_root` follows, see "Where to run them"). Every
  script resolves its roots through this module rather than computing `parents[N]`
  itself, so the ordinary and `--self` modes cannot drift apart.
  `all_features_roots()` returns **both** corpora and is read-only — it exists because
  the two trees share one branch namespace, so anything scanning for "every session a
  runner spawned" must span both. Everything that *writes* uses
  `features_root(self_mode)`.
  **`SELF_CORPUS_IDENTITY` is the third root-like fact, and the only one that is declared
  rather than derived**: `https://github.com/ssdesai/agentTooling.git`, who
  `self/features` belongs to. Neither root can answer it — `self/features` can only ever
  belong to agentTooling, and a copy vendored into a consumer has no `.git` of its own, so
  `git -C <consumer>/agentTooling remote get-url origin` walks up and answers with the
  **consumer's** origin. The same URL is `update.sh`'s `DEFAULT_REMOTE` and what the root
  `README.md` → "Updating" passes to `git subtree`; all three move together, and each
  names the others. `capture_planning.corpus_identity` is its only reader.
  **Feature mentions** — the `<repo_name>/<slug>` strings in `also_claimed_by` and
  `share_basis[].feature` — are compared and deduplicated here, so `capture_planning.py`
  and `report.py` (which must not import it) agree: `feature_mention_key(mention)` is
  `(repo_name.lower(), slug)`; `preferred_mention(spellings)` keeps a spelling that is not
  all lowercase over one that is, ties to the smallest string; `collapse_feature_mentions(
  mentions)` returns one preferred mention per key, sorted — deterministic in the set, so a
  refresh that runs it twice writes the same list. It exists because a Claude Code cloud
  container clones from a **lowercase** origin URL (`https://github.com/ssdesai/musicmap`),
  so its captures name `musicmap/<slug>` the feature a laptop calls `musicMap/<slug>`, and
  no local rule can recover the case (`../self/features/cloud-pull-fixes/NOTES.md` 13–16).
- `routing.py` — the **routing record**: who started which feature, and what that cost.
  A *router* is the session that ran `feature-start.sh`. Under the rule in
  `../self/DESIGN-2026-09-16-lifecycle-restructure.md` §2 it is never pinned into a
  feature's manifest — one coordinator session per feature, launched in that feature's
  worktree — so its spend belongs to no feature's buckets and would go unreported
  without a category of its own. **A record of a link lives in the feature it links**:
  `feature-start.sh` writes it to `plans/features/<slug>/routing.json`
  (`self/features/` under `--self`) and commits it in the `<slug>: start` commit, so the
  link from router to feature is in git before the transcript it is derived from can
  expire — for every start **except `--pin`**: a pinned session is that feature's, never
  also a router, so `feature-start.sh --pin` writes no record (one owner per session;
  `../self/features/shell-write-rewrite/` part 2). **`split_pinned(records,
  features_dir)` is the other half**, for records already on disk: it returns `(kept,
  skipped)`, skipping every record whose `session_id` some manifest in the corpus pins in
  `sessions` (`pinned_sessions(features_dir)` → `{session_id: [slug, …]}`, read through
  `parse_manifest`, the last ```json fence of `<slug>/README.md` — report.py and
  capture_planning.py import it from here rather than keeping copies of their own, since
  every analysis module already imports this one and it imports none of them;
  `capture_planning.parse_manifest is routing.parse_manifest`, asserted by
  `self/tests/manifest-pin-subagent.sh` P9). The Routing table, its fraction and the "routed
  by" line all call it; none of them reads a manifest on its own, and no reader modifies a
  record file. Without it a pinned router's cost sat in the feature's frozen total *and*
  in the Routing table, both sides of `--all`'s fraction. `load_records`, `routers_of`
  and `refresh_for` still see such a record — the skip decides what is counted, not what
  is on disk. Usage: `python3 agentTooling/analysis/routing.py [--self] --session ID --slug
  SLUG [--primary DIR]`, or `… [--self] --refresh-for SLUG`, which `feature-capture.sh`
  runs: SLUG's own record (`routers_of`) is re-derived from its router's transcript as it
  stands then (`refresh_record`), keeping the prior record's `features_started` entries
  the transcript does not carry — the slug each start was written for went in with a null
  `at` and may never reach the transcript — so a refresh never drops a feature's "routed
  by" line; it prints the path it rewrote, nothing when the feature has no record, and
  leaves a record whose transcript has aged out untouched with a warning on stderr. It
  rewrites **that feature's copy only**: another feature's copy of the same router's
  record is that feature's capture to write, and one this run wrote would ride this
  branch's cost commit with no claim on it.
  The record, every field derived from the router's own transcript:
  `{ captured_at, cost_usd, duration_s, ended_at, features_started[{slug, at}],
  git_branch, launched_in, model, session_id, started_at }` — `launched_in` and
  `git_branch` are the transcript's `cwd` and `gitBranch`; `started_at`/`ended_at` its
  first and last timestamped instants and `duration_s` their whole-second span;
  `cost_usd` the whole transcript priced per model through `pricing.compute_cost` on the
  session's own date, and `model` those models `/`-joined (a session that switched models
  has no single one); `features_started` the `feature-start.sh <slug>` Bash tool calls in
  the transcript, in order, first occurrence of each slug kept, **unioned with the slug
  being started now** — that one carries a null `at` until the current tool call reaches
  the transcript; `captured_at` the instant the content is current *as of*.
  **A start's slug is read off the start's own line** (`slug_of_start_command`, over
  `slug_of_start_line`; `../self/DESIGN-2026-09-18-minutes-slug-and-quoting.md` §2). A
  Bash tool call is usually several commands, one per line, so the text is first joined
  at its `\`-newline continuations (`LINE_CONTINUATIONS`) and then matched a line at a
  time — `COMMAND_POSITION_RE` carries no `re.MULTILINE` for exactly this reason. Under a
  multiline match the script token landed on one line while the positional scan ran past
  the break into the next, which went wrong both ways: `./feature-start.sh --self` with
  `ls` under it recorded a feature named `ls` (`ls` passes `SLUG_RE`) and made an ordinary
  maintenance session a router, dropping it out of `--list-sessions --unclaimed`, the one
  listing whose job is to surface unclaimed cost; while a start split with a trailing `\`
  yielded no slug at all, so that router was never recorded as one. Several lines may run
  the script and the first that NAMES a slug wins — a slugless start names no feature, so
  the scan passes over it and keeps looking, but only at another line that *runs* the
  script, never at an arbitrary word. Past the script token the flags are read
  positionally against `START_BARE_FLAGS` and `START_VALUE_FLAGS` (`--method`, `--base`,
  `--branch`, `--session`, `--orchestration` take a value), so `--base x` or `--branch
  claude/x` before the slug does not become one.
  **`is_router_lines` follows from that and needs no rule of its own**: it asks
  `bool(feature_start_slugs(lines))`, and a start that names no feature contributes no
  entry — so a session whose only `feature-start.sh` call carries no slug started nothing,
  is not a router, and keeps its place in the unclaimed listing where its cost can still
  be seen. Asserted by `self/tests/routing-record.sh` R4i and R10.
  **`captured_at` is derived, not the wall clock**, and that is load-bearing twice over:
  the output is byte-identical for identical input (sorted keys, floats rounded to
  `COST_DECIMALS`, instants truncated to the second), so a refresh that finds the router
  unchanged shows up in no diff — and it is what **latest wins** ranks by.
  **One router, one record per feature it started, and the reader keeps the latest**
  (`self/DESIGN-2026-09-18-ledger-and-routing.md` §1). A router that opens three features
  leaves three copies of its record, each derived from the same transcript at its own
  `captured_at`, and `load_records` globs `*/routing.json`, groups by `session_id` and
  keeps the copy that ranks highest by `record_rank` — the latest `captured_at`, and on a
  tie the copy naming more features. A router only ever grows, so that copy's
  `features_started` is a superset of every other's; keeping an older one instead would
  drop the newer slug out of the record, and with it that feature's row in the Routing
  table. That rule used to live in a human's head: under the old shared path,
  `<corpus>/routing/<session-id>.json`, two features one router started before either
  merged each *added* that one path with different content, and the second merge was an
  add/add conflict resolved by hand by taking the later side. No two features share a path
  now, so there is nothing to resolve, and the rule is in one reader.
  **`--migrate` is how a corpus written under the old rule catches up**:
  `python3 agentTooling/analysis/routing.py [--self] --migrate` copies each legacy
  `<corpus>/routing/<id>.json` into `<slug>/routing.json` for every slug its
  `features_started` names, deletes the legacy file and prints one line per decision;
  `sync-plans.sh` runs it on every write pass and says to commit what moved. Idempotent,
  and nothing at all to do when the directory is absent. Three cases are not moves and each
  says so: a slug with **no feature directory** in this corpus is skipped and no directory
  is created for it (a directory under the features root is a feature to everything that
  walks that tree); a target already holding a record captured **as late or later** is
  skipped rather than overwritten, by the same `record_rank`; and a legacy record none of
  whose slugs has a directory is **kept**, since deleting it would destroy the only copy of
  it. No reader reads the legacy directory — one location, one reader, a migration tool.
  A missing transcript is never a refusal: the record is written with the current slug,
  null figures and one warning on stderr, because a start must not fail on a transcript
  that has not flushed or has aged out.
  Two things are not visible from its imports. It **deliberately imports nothing from
  `capture_planning.py`** — that module imports *this* one, for the router predicate, so
  the dependency can only run one way; a session's transcript is found by globbing
  `~/.claude/projects/*/<session-id>.jsonl`, the way `recover_attempts.py` does and for
  the same reason (ids are unique), and `cwd`/`gitBranch` are read off the lines rather
  than off a project-directory name. There are **two predicates, one reader each**, and
  neither is re-implemented at its call site: `is_router_lines(lines, primary)` decides
  whether a *session* is a router — launched in the primary checkout itself, not in one of
  its worktrees, on `main`, with at least one `feature-start.sh` call at **command
  position** — and is called only by `capture_planning.list_sessions`, for the
  `--unclaimed` exclusion; `routers_of(features_dir, slug)` decides which *records* name a
  slug and is called only by `report.render_routed_by`, for the "routed by" line — it
  opens `<slug>/routing.json` and nothing else, and returns a list of at most one because
  a feature has one router and may have none. Command
  position (`COMMAND_POSITION_RE`) is the first word of a simple command — start of line,
  or after `&&`, `||`, `;`, `|`, `&` — optionally preceded by `bash` and with any directory
  prefix, so `grep -n foo feature-start.sh hooks` is not a start and the maintenance
  session that ran it keeps its place in the unclaimed listing.
  **A router that builds its feature must be pinned** (`../self/features/router-built-pin/`).
  The design has a different session, launched in the worktree, build the feature. A router
  that does the work itself built it, and unpinned its whole build is routing overhead
  while the feature reports only its review. `unpinned_builder(features_dir, slug)` returns
  `(session_id, evidence)` for the router when three things hold, and `None` otherwise:
  - SLUG's own record names a session (`routers_of`);
  - no manifest in the corpus pins it in `sessions` (`pinned_sessions`, the predicate
    `split_pinned` reads, so the pin that stops the Routing table counting a router also
    satisfies this);
  - its transcript shows it building in `feature_worktree_path(launched_in, slug)`
    (`worked_in(lines, worktree, feature_dir)`, which returns the evidence or `None`): a
    line whose `cwd` is at or under that directory (evidence `cwd <path>`), or an `Edit`,
    `Write` or `NotebookEdit` aimed at a path under it (`WRITING_TOOL_PATH_KEYS`,
    evidence `<Tool> <path>`) **other than the router's own writes**
    (`../self/features/router-brief-writes/`, `is_router_write`): a path at or under
    `<feature dir>/review/` (`REVIEW_DIR_NAME`) or exactly `<feature dir>/README.md`
    (`MANIFEST_NAME`) — LIFECYCLE steps 3 and 5. Nothing else in the feature directory
    is carved out. The first such line in file order is the evidence.

  `<feature dir>` is the feature's directory as the worktree holds it,
  `feature_dir_in_worktree(features_dir, worktree, slug)`: the worktree joined with where
  `features_dir` sits in its own checkout (`roots.checkout_of`, the nearest ancestor
  holding `.git`) and the slug — `plans/features`, `self/features`, or
  `agentTooling/self/features` when vendored — derived, not hard-coded, and the same
  whether the primary's copy or the worktree's runs. Depends on transcripts recording
  absolute paths under `launched_in`. A `features_dir` in no checkout carves out nothing.
  Containment is by whole path component (`is_at_or_under`), so `.worktrees/<slug>-two`
  is not `<slug>`'s, nor `review-old/` the review directory. Reads are not work, and a
  transcript that cannot be found names nobody. `routing.py [--self] --unpinned-builder
  SLUG` prints nothing, or one line `<session_id>\t<evidence>`
  (`BUILDER_FIELD_SEPARATOR`), and exits 0 either way. Its one consumer is
  `feature-close.sh`, which splits that line on the tab and refuses on it before the PR,
  and on a non-zero exit (fail closed). The refusal names the evidence and
  `manifest.py pin-session` as the remedy.
  **The feature worktree layout lives here too**: `WORKTREES_DIR_NAME` (`.worktrees`,
  which `feature-start.sh` holds in a constant of its own, and the two move together) and
  `feature_worktree_path(primary, slug)`. `capture_planning.py` imports both for its claim
  roots, so the capture and the close derive a worktree one way.
  Exposes
  `record_path(features_dir, slug)`, `legacy_routing_dir`, `find_transcript`,
  `find_session_transcripts`, `load_session_lines` (every copy of one session merged: the
  copies in order of their earliest instant, then path, a line met again — same `uuid`, or
  the same canonical line — kept once; the order `capture_planning.merge_session_copies`
  prices by, written here because `manifest.py` imports this module and may not import
  that one. What `coordinator_check.py` and `manifest.py session-start` read, so a session
  whose working directory moved — its later copy under a project directory that sorts
  first — is judged where it began; `../self/features/cloud-claim-moved-cwd`),
  `load_lines`, `feature_start_slugs`,
  `is_router_lines`, `build_record`, `serialize`, `write_record(features_dir, slug,
  record)`, `read_record`, `record_rank`, `load_records`, `started_slugs`, `routers_of`,
  `parse_manifest`, `pinned_sessions`, `split_pinned`, `feature_worktree_path`,
  `is_at_or_under`, `feature_dir_in_worktree`, `is_router_write`, `worked_in`,
  `unpinned_builder`,
  `migrate`. Asserted by `self/tests/routing-record.sh` (R11 for the pinned skip, R12 for `unpinned_builder`), and end to end — two features one
  router starts from one `main`, merged in turn, and a router that built its feature
  refused at the close, with its evidence, until it is pinned (RB) — by
  `self/tests/feature-lifecycle.sh`.
- `pricing.py` — cost calculator over the rate history; holds no rates itself. Loads `rates_history.json` **from its own directory at import** (`HISTORY_FILENAME`, `HISTORY_PATH`, `load_history(path)`) — a missing or malformed file is an import error, so every sandbox that copies `pricing.py` copies `rates_history.json` beside it — and imports `litellm_prices` at import, so every such sandbox copies `litellm_prices.py` too. Exposes `utc_today()` (today's UTC date — the wall-clock source for everything here, since `date.today()` is the machine's *local* date and would disagree with every transcript-derived date for part of each day), `RATES_VERIFIED` (the history's `checked` date, under its old name), `STALENESS_THRESHOLD_DAYS`, `RATE_FIELDS` (the five rate keys), `normalize_model_id(model_id)` (re-exported from `litellm_prices`, where it lives so that module needs nothing from this one), `get_rates(model_id, as_of) -> RatesApplied | None` (the model's last entry whose `from` is on or before `as_of`; for a model with **no history entry at all**, the live fallback below; `None` when neither has it), `compute_cost(model_id, tokens, as_of) -> (cost_usd | None, rates_applied | None)` (never `(0.0, None)`: an unpriced model is `(None, None)`), `is_rates_stale(today=None, checked=None) -> bool`, `is_live(rates_applied) -> bool` and `live_price_warning(models) -> str` (the one sentence every caller that surfaces price provenance uses for a live price — `capture_planning.py`'s and `report.py`'s `warnings[]`, `recover_attempts.py`'s summary). **The live fallback** (`self/features/live-model-rates/`): a miss — a model the history has no entry for, i.e. one released after the last refresh — is priced from LiteLLM's list through `litellm_prices.fetch` + `upstream_rates`, the very selection and conversion `refresh_rates.py` appends from, with `source: "litellm-live"` (`LIVE_SOURCE`) and `from: "0000-01-01"` (`litellm_prices.FIRST_ENTRY_FROM`, the first entry a later refresh writes, so a `--recapture` after the refresh reproduces the figure unless LiteLLM's price moved in between). The list is fetched **only on a miss, at most once per process** — success and failure both cached in `_live_upstream`, so a capture over many unknown-model sessions never retries — with `litellm_prices.FETCH_TIMEOUT_S`, and **never at import**; a model the history knows never fetches. A failed fetch prints one stderr line and leaves the miss `(None, None)` exactly as before, the callers' unknown-model warnings still firing; a model LiteLLM lacks (Mythos 5.1) is `(None, None)` too. **It never writes `rates_history.json`** — only `refresh_rates.py`, in a self feature, does. Depends on two env vars: **`RATES_CHECK_SOURCE`** (`LIVE_SOURCE_ENV`; a URL or local path to read the list from instead of `LITELLM_PRICES_URL` — the same seam `feature-capture.sh` hands `refresh_rates.py --check`, and how the tests stay offline) and **`RATES_LIVE_LOOKUP`** (`LIVE_LOOKUP_ENV`; `off` or `0` — `LIVE_LOOKUP_OFF_VALUES` — disables the lookup; `self/gate.sh` and every self-test that prices export it). **`RatesApplied { model, input, output, cache_read, cache_creation_5m, cache_creation_1h, tier, from, source }`** — the `rates_applied` written into `planning.json`'s `priced[]` and a `usage.json` attempt: `model` is the normalized id, the five rates are USD per million, `tier` is always `"standard"` (kept for readers of records written when Sonnet 5's price was an `"intro"` window), `from` is the applied entry's start date (`"0000-01-01"` for a live price) and `source` is `"manual"` or `"litellm"` (a history entry's) or `"litellm-live"` (the live fallback's — the history had no entry for the model when this was priced; refresh it). Records written before litellm-pricing carry no `from`/`source` and may say `tier: "intro"`. Any script that prices tokens imports `compute_cost` / `get_rates` / `is_rates_stale` from here rather than hardcoding rates — the history lives in exactly one place.
- `litellm_prices.py` — LiteLLM's public price list: **the one fetch, selection and conversion**, imported by both `pricing.py` (the live fallback) and `refresh_rates.py` (the refresh), so a live price and the entry a later refresh appends cannot disagree. Imports nothing from this package — `refresh_rates.py` imports `pricing.py`, so `pricing.py` could not import `refresh_rates.py`, and this module importing `pricing` back would be circular; that is why `normalize_model_id` lives here. Importing it fetches nothing. Exposes `LITELLM_PRICES_URL`, `FETCH_TIMEOUT_S` (15), `URL_SCHEMES`, `ANTHROPIC_PROVIDER`, `CLAUDE_KEY_PREFIX`, `LITELLM_FIELDS` (history field ← LiteLLM per-token field), `TOKENS_PER_MILLION`, `RATE_DECIMALS` (6), `FIRST_ENTRY_FROM` (`"0000-01-01"`), `FetchError`, `normalize_model_id(model_id)` (strips a trailing `-YYYYMMDD`), `fetch(source) -> dict` (a URL or a local path; any read, parse or HTTP error, or a non-object, is `FetchError`), `per_million(cost_per_token)`, `upstream_entries(data) -> ({model: winning entry}, [skipped])` and `upstream_rates(data) -> ({model: {field: rate}}, [skipped])` — the selection and conversion `refresh_rates.py` below describes, moved here unchanged by live-model-rates. Rulings in `self/features/live-model-rates/NOTES.md`; asserted by `self/tests/rates-history.sh` (H*, L*).
- `rates_history.json` — the dated rate history every figure here is priced from. `{ checked, source_url, models{<normalized model id>: [{from, input, output, cache_read, cache_creation_5m, cache_creation_1h, source}]} }`: rates are absolute USD per million tokens (no multipliers); each model's entries are sorted by `from` (`YYYY-MM-DD`), the first at `0000-01-01`, and an entry applies from its `from` until the next one's; `source` is `"manual"` (the seed, and anything added by hand) or `"litellm"` (appended by `refresh_rates.py`) — never `"litellm-live"`, which only a `RatesApplied` carries: `pricing.py`'s live fallback reads LiteLLM and never writes here; `checked` is the last date anyone checked it against its source; `source_url` is LiteLLM's raw price list. **Append-only**: an entry is never rewritten or removed, which is what makes re-pricing any session dated before a change give the dollars it gave before — and why `--recapture` reproduces the figures it replaces. Written one entry per line (`refresh_rates.serialize`) so a diff is one line per price. Seeded from the hand-maintained table `pricing.py` held until litellm-pricing, figure for figure (`self/tests/rates-history.sh` H1 holds it to a fixture of that table's output); Sonnet 5's old introductory window is two ordinary entries, 3/15 from `0000-01-01` and 2/10 from `2026-08-22` — a start date inferred from observed billing ratios in this repo's own corpus, not read off a price list (see "Repair tools" → "The rate history"). Ships to every consuming repo with the subtree: refresh it only in an agentTooling self feature.
- `refresh_rates.py` — `refresh_rates.py [--check | --tiers] [--only <model> ...] [--source <path or url>] [--history <path>]`: appends to `rates_history.json` from LiteLLM's `model_prices_and_context_window.json` (`LITELLM_PRICES_URL`; `--source` for another URL or a local file, which is how the tests stay offline; `--history` for another history file, default `pricing.HISTORY_PATH`). Stdlib only. The fetch, the selection and the conversion below are `litellm_prices.py`'s (`fetch`, `upstream_entries`, `upstream_rates`, `per_million`, and the constants they use, re-bound here under their old names), shared with `pricing.py`'s live fallback. Reads the entries whose `litellm_provider` is `"anthropic"` and whose key starts `claude-`, normalized with `pricing.normalize_model_id` — an undated key beats a dated one, and among dated keys only the latest date wins; an entry missing any of the five rates is skipped and named. Converts `input_cost_per_token`, `output_cost_per_token`, `cache_read_input_token_cost`, `cache_creation_input_token_cost` (→ `cache_creation_5m`) and `cache_creation_input_token_cost_above_1hr` (→ `cache_creation_1h`) to per-million and rounds to `RATE_DECIMALS` (6), so conversion noise never reads as a change; integral rates are stored as integers. For each model whose rates differ from its latest entry it appends one from today (UTC), `source: "litellm"`; a model with no entry gets its first at `0000-01-01`; a model LiteLLM lacks is untouched; then `checked` is set to today. `--check` prints the same diff and writes nothing, exiting `NO_CHANGES_EXIT` (0), `CHANGES_EXIT` (1) when a model the history holds changed price, or `NEW_ONLY_EXIT` (4) when every difference is a model the history lacks — one `pricing.py`'s live fallback already prices from the same list; its last line is `CHANGED_SUMMARY` ("N model(s) differ from litellm: M price change(s), K new; check each changed figure against Anthropic's pricing page, then refresh …") or `NEW_ONLY_SUMMARY` ("N model(s) in litellm are missing from the history — priced live from litellm meanwhile …"), chosen by `summary(changes)`. **`--only <model>`** (repeatable, a dated alias normalized; refused beside `--check`/`--tiers`) restricts the write mode to those models: every other difference prints as `held …` and is not appended, a named model with no difference prints `no change for …`, and `checked` still becomes today — how a refresh takes a new model while declining an upstream figure that disagrees with Anthropic's pricing page, since an appended entry is never taken back (`self/features/rates-haiku-live-warning/NOTES.md`). Either mode prints the history's `checked` date and staleness first, and a source that cannot be read or parsed exits `FETCH_FAILED_EXIT` (3) with the reason, having written nothing. Fetches time out after `FETCH_TIMEOUT_S`. **`--tiers`** (mutually exclusive with `--check`) writes nothing either: it lists the models the corpus's cost records name (`corpus_models` over `roots.all_features_roots()` — `*/planning.json` `priced[].model` and every `*usage.json`'s `model_usage`, `attempts[].rates_applied` and `attempts[].recovered_tokens` keys, normalized; `PLANNING_GLOB`, `USAGE_GLOB`), and prints one line per model — `<model>: no tier`, `<model>: not in litellm`, or `<model>: above 200k: input …, output …, …` in USD per million — read from the **same winning entry** the refresh reads (`upstream_entries`, which `upstream_rates` now calls). **`TIER_SUFFIXES`** is `{label: suffix}` for every `_above_<N>k_tokens` threshold in LiteLLM's list (32k, 128k, 200k, 256k, 272k, 512k; only 200k occurs on Anthropic's entries), and a tier rate is read only as one of the five flat fields plus that suffix exactly (`entry_tiers`) — so the `_batches`/`_priority`/`_flex` service-tier variants are never read, and `…_above_1hr` (the 1h cache write) is never a tier. Its **last line** is the summary, `NO_TIER_SUMMARY` ("no model in the corpus carries a tiered rate") or "N model(s) carry an above-200k tier: <models> — " + `TIER_UNBUILT_NOTE` ("tiered pricing is unbuilt, see self/BACKLOG.md"); it skips the history's status line so that holds, and a fetch failure's one stderr line is the last line instead. Exits `TIERS_FOUND_EXIT` (1) when a corpus model carries a tier, `NO_TIERS_EXIT` (0) when none does, `FETCH_FAILED_EXIT` (3). **No copy of LiteLLM's list is cached**: offline, pass `--source <file>`. Run by `feature-capture.sh`'s residue as `--check` and then `--tiers` (each with `--source "$RATES_CHECK_SOURCE"` when that is set — the tests' seam), the second printed as one `tiers` line, the last line of its output. Imports `roots`, `pricing` and `litellm_prices` (so every sandbox copying this file copies all three, and `rates_history.json`). Rulings in `self/features/litellm-pricing/NOTES.md`, `self/features/rates-tier-check/NOTES.md`, `self/features/live-model-rates/NOTES.md` and `self/features/rates-haiku-live-warning/NOTES.md`; asserted by `self/tests/rates-history.sh` (H0–H11, T1–T8b) and `self/tests/feature-lifecycle.sh` C3a2–C3a3.
- `transcript.py` — session-transcript parsing shared by `capture_planning.py` and
  `recover_attempts.py`. Exposes `to_utc(timestamp) -> aware datetime | None`,
  `utc_date(timestamp) -> "YYYY-MM-DD" | None`, `SYNTHETIC_MODEL`,
  `iter_billable_messages(lines) ->
  yields (model, usage, is_sidechain)`, `add_usage(totals, key, usage)`.
  `iter_billable_messages` bills each API response exactly once — a response is written
  to a transcript as several `assistant` lines, one per content block, each repeating
  that response's `usage` verbatim, so it dedups on `message.id` (summing per line
  measured 2.4x–2.8x over) and skips `model: "<synthetic>"` lines (locally-generated
  notices with all-zero usage). `add_usage` folds one message's `usage` into a
  five-key token bucket (`input`, `output`, `cache_read`, `cache_creation_5m`,
  `cache_creation_1h`) — the shape `pricing.compute_cost` consumes, and the only place
  the 5m/1h cache-creation split survives; `usage.json`'s own `usage{}` block flattens
  it into one total (see "Do not re-price build or verify cost" below).
  `to_utc` is the single parse point for the UTC convention above: it normalizes `Z` to
  `+00:00` (`datetime.fromisoformat` rejects `Z` before Python 3.11, and these scripts
  are stdlib-only on whatever interpreter a consuming repo has) and treats an
  offset-less value as UTC rather than local, which is what the committed
  `session_window` bounds already mean. `utc_date` is what replaced `timestamp[:10]`
  everywhere; the slice read the date in whatever zone the string carried, so an
  evening offset timestamp was dated a day early and could price against the wrong
  rate history entry.
- `recover_attempts.py` — recovers an unpriced attempt's cost from its own session
  transcript. **Two things leave an attempt unpriced**, and it handles both: a *killed*
  run, which never reached the end of its stream, and a *completed* run — exit 0, work
  done, PR opened — whose captured stream lost its `result` event anyway (`outcome:
  "complete"` with `result_event: "missing"`; cause unknown, `self/BACKLOG.md`). Nothing
  here is gated on `outcome`, deliberately: a null `total_cost_usd` with a `session_id`
  beside it is the whole precondition. `--for <slug>` restricts the walk to one feature
  directory and refuses a slug that names none — what `feature-capture.sh` runs
  immediately before its capture, so a feature is priced on its branch while its
  transcripts still exist. Without it the whole tree is walked: the corpus-wide repair run
  ("Repair tools" above), for a feature reporting a suspicious `$0`.
  Walks every `usage.json` under `roots.features_root(self_mode)` (or that one feature);
  for each
  `attempts[]` entry with `total_cost_usd: null` and a `session_id`, sums that session's
  tokens with `transcript.iter_billable_messages` + `add_usage`, prices them with
  `pricing.compute_cost` using the session's own earliest timestamp, and writes
  `recovered_cost_usd`, `recovered_tokens` (the five-key shape, per model),
  `recovered_from: "transcript"`, `recovered_at`, `rates_applied` onto the attempt —
  never onto `total_cost_usd`, which must stay distinguishable as the CLI's own figure.
  A model the transcript names but `rates_history.json` has no rate for is excluded from
  `recovered_cost_usd` rather than coerced to 0 (the rule `pricing.py` states): that
  attempt also gets `unpriced_models[]` naming the excluded ids and
  `recovered_is_partial: true` — its `rates_applied` entry for those models is `null` —
  and the run prints them under a `partial (unpriced models excluded from
  recovered_cost_usd):` heading.
  **The same transcript bounds the run.** An attempt with a null `duration_ms` also gains
  `recovered_duration_s` — the seconds between the transcript's **first and last
  timestamped lines**, over every line rather than only the ones
  `iter_billable_messages` yields, since a session's last assistant response is not its
  last instant and the span is meant to bound the run rather than the billing. It reuses
  the instants already parsed to date the session for its rate history entry. A transcript with
  fewer than `MIN_MOMENTS_FOR_SPAN` (2) timestamped lines writes **nothing**, not `0.0`:
  one line gives an instant, not a duration, and a zero beside a real dollar figure reads
  as a run that took no time. `duration_ms` itself is left null forever, exactly as
  `total_cost_usd` is, so a measured figure and a recovered one stay distinguishable —
  `report.py` renders the recovered one under its own mark and never in the column a
  measurement would occupy. An attempt recovered before this field existed carries a
  `recovered_cost_usd` and no span, and is skipped by the idempotence check like any
  other recovered attempt; `--force` is what backfills it.
  Also sets the sidecar's top-level `recovered_cost_usd` to the sum over its recovered
  attempts, but only on a run that recovered something: a re-run that skips every
  already-recovered attempt rewrites nothing, so `--force` is what repairs a top-level
  figure that has drifted from `attempts[]`. A killed attempt whose transcript has aged
  out is left untouched, counted, and printed under an `unrecoverable:` heading; the run
  still exits 0. Idempotent, like
  `backfill_usage.py`: an attempt that already carries `recovered_cost_usd` is skipped
  unless `--force`. The top-level `recovered_duration_s` is kept in step by the same
  walk, with one difference: it is written only when some attempt carries a span, since a
  sum over none is `0.0` and a top-level zero beside real recovered dollars reads as a
  run that took no time. Both top-level figures are conveniences — `report.py` reads the
  durable `attempts[]` values. Usage:
  `python3 agentTooling/analysis/recover_attempts.py [--self] [--force]`.
  Depends on two things not visible from its imports: it locates a transcript by
  globbing `~/.claude/projects/*/<session_id>.jsonl` directly, never via
  `roots.session_root` — session ids are unique, and a `--self` executor's cwd
  (`agentTooling/`) differs from a host-repo executor's (the repo root), so the two
  land in different `~/.claude/projects/` directories, and a glob is correct for both;
  and it depends on the runner writing `session_id` into every `attempts[]` entry,
  including a killed one, in `write_usage_sidecar` (`plan-runner-lib.sh`) — that field
  is the one thing a killed run still yields.
- `backfill_usage.py` — one-shot extraction of `<plan>.usage.json` sidecars from
  `.stream.jsonl` files already on disk, for batches that ran before the runner
  captured usage directly (plan 52). Idempotent: skips a plan that already has a
  `usage.json` unless `--force` is passed. Run once, promptly — `.stream.jsonl` is
  gitignored and is the only surviving cost record for pre-existing batches. Output
  is field-for-field identical in shape to the runner's own `usage.json` (see
  `AGENT_PLANS.md` / the runner's `finalize_plan`) so downstream tooling never needs
  to distinguish the two.
  **A stream with no `result` event gets a sidecar too**, and this is the case that
  most needs one: `result_event: "missing"`, the session id from the first event, every
  CLI-reported figure null, one attempt with a null `total_cost_usd` — the same shape
  `write_usage_sidecar` writes for a live run that lost its result event, so
  `recover_attempts.py` can price it from the transcript afterwards. It used to return
  early with `WARN: no result event … skipping`, written when the result event was the
  only source of any figure; the plan then had no `usage.json` at all and landed in
  `report.py`'s `missing_usage_plans`, which reads as "this never ran". The only file
  skipped now is one with no parseable event in it, and the summary line counts the
  resultless sidecars separately because they are the ones worth acting on.
- `capture_planning.py` — mines `~/.claude/projects/` session transcripts for a
  feature's branches, excludes runner-spawned sessions (any id already in a
  `usage.json`) and `exclude_sessions`, sums tokens per `(session, model,
  is_sidechain)`, prices each with `pricing.compute_cost` using that session's own
  date, and freezes the result as dollars into `<features root>/<slug>/planning.json`.
  Cost is computed once here; nothing downstream recomputes it. **Project-directory
  contract:** Claude Code files a session at `~/.claude/projects/<directory derived from
  its working directory>/<session id>.jsonl`, and when the working directory moves a
  second file with the same id starts under the other project directory — holding either
  the whole session again from its first line (a superset of the first, which stops
  growing) or only what came after the move (the two split it). For every session id
  priced (by branch, by cwd or by pin) the capture finds every such file across every
  project directory (`session_transcript_copies`, not only the repo's own) and prices them
  all as one session (`load_session` → `merge_session_copies`: the copies in order of
  their earliest instant, each distinct line once — keyed on its `uuid`, or on the whole
  line when it has none — and billing still de-duplicated by message id), so a split is
  priced as the sum of its files and an overlap once. It looks for the session's
  subagents beside every copy, and a subagent filed under two of them is merged the same
  way and priced as one agent (`session_subagents(copy_dirs, session_id, warnings)` →
  `[(path, lines)]`, one per file name, `path` the first copy, which names the agent), counts
  the session once (`last_branch_instant`, the
  evidence for the window's `to`, reads the same merged session, so the bound is never
  stamped from one copy alone), and warns `session <id> has transcripts in <n> project
  directories; priced as one session, every copy merged: <path> (<k> lines), …; <s>
  line(s) held by more than one copy counted once`. Every file it reads goes through
  `read_transcript_copy(path, warnings=None, loaded=None)`: a file that cannot be read (a
  decode error, a permission) is skipped with the warning `transcript <path> could not be
  read (<error>); skipped` — to `warnings`, or stderr when none is given — rather than
  stopping the capture, and `loaded` (`{path: lines}`, which `load_session` and
  `merge_session_copies` take too) hands over a file the walk has already parsed, so a
  single-copy session is parsed once. `session_rows` and `subagent_rows` (so
  `--list-sessions` and `--list-subagents`) read through it too, taking `warnings=None`:
  an unreadable file is named in a `WARN:` line on stderr and the readable rows are listed,
  exit 0. Tested by `self/tests/capture-guard.sh` phase 19
  (19l-m the split, 19n-o a split subagent, 19p-q an unreadable copy, 19s-w the claim check
  and the listings over unreadable files, 19x another repo's unreadable delegate only
  warned about, 19y-z one whose lossily-read header names the feature or that the manifest
  pins refused on, 19r one parse). The pinned-delegate fallback and
  `fallback_parent_collision` read through `read_transcript_copy` too.
  Usage:
  `python3 agentTooling/analysis/capture_planning.py <slug>`,
  `… --all [--recapture]`, `… --annotate-frozen [--except <slug>]`,
  `… --list-subagents [--since YYYY-MM-DD]`,
  `… --list-subagents --unclaimed [--for <repo>/<slug>]`,
  `… --list-sessions [--unclaimed] [--since YYYY-MM-DD]`, or
  `… --last-branch-instant <slug> [--ignore-to]`.
  **`--last-branch-instant <slug>` is the bound `feature-capture.sh` stamps**, and the one
  mode here that writes nothing at all: it prints, as ISO 8601 UTC with a `Z`, one second
  past the last instant of every session this feature's `branches` and `session_window`
  select and of those sessions' own subagents — or nothing, exit 0, when the feature has
  no such session, which is the capture's cue to fall back to its own clock and say so in
  one line. One second because `session_window.to` is exclusive and the share split is
  half-open on it too, so a bound at the last instant itself would drop the very response
  it came from; truncated to whole seconds first, so the bound is written at the
  resolution every other bound in both corpora has. **Pins are not consulted**: a
  manifest's `sessions` entry claims a session regardless of branch, window or `cwd`, and
  the one `feature-start.sh` pins is the coordinator that started N features and outlives
  every one of them — a pinned session the branch route would select anyway still counts,
  since it is on the branch and in the window. **A runner session does count**, which is
  the one term that differs from what the capture itself selects: its dollars are in a
  `usage.json` and it is never priced here, but a `claude -p` executor draining a plan in
  the feature's own worktree is the plainest evidence of when work on the branch stopped,
  and dropping it finds a bound for one of agentTooling's sixteen features instead of
  nine. The manifest's own `exclude_sessions` is honoured — a session the author disowned
  is not this feature's work by the author's own word. It opens no ledger and runs no git
  command, because `--recapture` calls it with the branch long deleted. **`--ignore-to`
  (`last_branch_instant(..., ignore_to=True)`) is the on-branch reading**, and only
  `feature-capture.sh`'s on-branch path passes it: before the merge the fence's `to` is the
  provisional bound an earlier capture stamped from this same evidence, and read as written
  it would leave out every session that began after it — a later round's runner, a
  rework's parent — so a feature once captured could never have its `to` moved later.
  With it, sessions and delegates are admitted on `from`, branch, `cwd` and exclusions
  alone, with no upper bound but the `from` of a later feature in the same corpus sharing
  one of its `branches` (`chained_successor_from`: a cloud `claude/…` branch reused for the
  next feature after a merge; locally the branch is the slug and never shared). The
  post-merge `--recapture` path and the claim index's `provisional_to` (which only bounds a
  window whose `to` is null, where the two readings agree) read the window as written.
  **A session may belong to more than one feature, and the ledger says so.** Top-level
  session claims are recorded in the same file under its `sessions` section, `{
  <session-id>: [ { repo, repo_name, slug, selected_by, cost_usd, claimed_at, window:
  {from, to} }, … ] }` (a third section, `seen`, is below) —
  a **list**, because the two arities differ: a subagent transcript belongs to exactly one
  feature and a second claim is refused, while a coordinator session legitimately spans
  features. Such a session is therefore **not refused**. Instead its `planning.json`
  entry gains `also_claimed_by: ["<repo>/<slug>", …]`, `report.py` carries that into
  `cost.shared_sessions[]`, and `report.md` prints one line under the Cost table naming
  the session, its dollars and the other features counting it.
  **A session with one claimant is priced whole only when it was selected by branch.**
  The sole-claimant cut (`../self/features/cost-capture-collisions/`, "The sole-claimant
  cut: decided"): a **pinned** session goes through the same split two claimants do,
  with the claim set `[this feature]` when nobody else claims it — its responses in
  `[from, to)` are this feature's, the opening stretch before `from` is this feature's for
  as far back as the window is long (`head_bound`), and everything else is the disclosed
  unclaimed remainder (`unclaimed_usd`, `unclaimed_duration_s`, the existing warning with
  its remedies, `set-window-from` among them). A pin claims a session regardless of
  branch, window or `cwd`, and the sessions it is written for — a coordinator launched on
  `main`, a design session moved to the branch half-way — did other work too; billed
  whole, `cloud-self-gate` carried a 9.7-hour design session for a 14-minute feature. A
  branch-selected sole claimant is still billed whole: its window is stamped from that
  same session's evidence, so a cut would remove nothing at the first capture. The cut is
  taken only when it removes something (`pin_is_cut` — one claim's coverage is
  contiguous, so the session's first and last instants decide), so a pin wholly inside its
  window, and one whose `to` is still `null` (no tail to cut, an unbounded head), keeps the
  unshared record byte for byte; a cut one carries `share_basis` naming its own claim
  alone, `session_cost_usd`, the apportioned `duration_s`, and no divided `priced[]` row,
  and `report.py`'s `compute_shared_sessions` lists no shared session for it (its
  `share_basis` names only `self`). Its stdout line reads `pinned and claimed by this
  feature alone, so it is cut to the window` rather than `shared by N claimant(s)`.
  **And the warning about what lies outside the window says how much**: `may span the
  window boundary` fires for any selected session whose last
  instant is at or after its window's `to`, and carries the dollars and the seconds that
  fall outside it (`boundary_warning` / `outside_window_cost`, dated by each response's
  FIRST line and priced exactly as the unclaimed remainder is, `at least` when a model in
  that stretch has no rate). It also says whether they were counted: `counted in full` on
  the unshared path — a branch-selected sole claimant, priced over its whole transcript —
  and `not counted here` on the share path, where the split has already given each of
  those responses to whichever claimants' windows still cover it — a later-bounded
  claimant owns the part of that stretch it covers, and only what is past *every*
  claimant's `to` is the unclaimed remainder, which with chained windows is the smaller
  stretch of the two — and on a cut pin, where it says the stretch went to the unclaimed
  remainder and speaks of no other claimant. When there is nothing out there to measure the sentence goes back to the
  qualitative one it replaced, ``no billable response of it falls at or after `to` `` —
  because the warning fires on the last LINE past `to` while the quantity counts billable
  RESPONSES at or after it, and a transcript ending in a `user` line or a `<synthetic>`
  notice, or overrunning by under a second, would otherwise disclose `$0.0000 and 0s`
  (`NO_OUTSIDE_COST_USD` and `MIN_REPORTED_OUTSIDE_SECONDS`, and both are required: an
  unbilled ten-minute tail is a real overrun, and a sub-second one that cost money is real
  money). Prose only — no figure in `planning.json` moves, which is what
  keeps the branch-selected single-claimant path a disclosed over-count rather than a
  silent under-count.
  A session with more claimants — or a cut pin — is split by
  concurrent claim: each response goes to every claimant whose window covers it,
  divided equally among them; the opening stretch before any window opens goes to the
  earliest claimant alone, but only as far back as that claimant's own window is long
  (`head_bound`); the tail past every claimant's `to` goes to nobody, and is
  reported rather than dropped — as both dollars (`unclaimed_usd`) and seconds
  (`unclaimed_duration_s`), each written whenever its own quantity is non-zero rather than
  both keyed off the dollars: a session whose trailing lines past every `to` are
  non-billable has unclaimed time and no unclaimed cost, and gating the pair on cost alone
  let the claimants' `duration_s` fail to sum to `session_duration_s` with no field to
  read the difference from. **Another feature's empty claim is dropped from the claim set
  entirely**, with a warning naming it, rather than merely refused a share:
  `select_parent` branches on `len(intervals) <= 1`, so counting one would flip a
  genuinely single-claimant session onto the share path and cost its one real owner
  everything past its own `to` — a single malformed manifest anywhere in either corpus
  would do that to any feature. The capturing feature's own claim is never dropped, since
  it is `intervals[0]` by contract, which is why a claim whose *own* window is empty is
  also excluded from the opening-stretch ranking (`earliest_dated_claim`, the ranking both `share_owners` and
  `head_bound` order with, calls `is_empty_window`, the same predicate
  `check_empty_window` warns from — the rule is written once so the warning and the
  arithmetic cannot disagree). Filtering it in the ranking is not redundant with the
  `in_window` test: a feature that pins a session by id is admitted past window matching
  entirely, so a backwards window reaches the split intact, and the ranking orders on
  `from` alone. Left in, it breaks the opening stretch two ways — paid it outright when
  its `from` sorts first and still follows the session's start, or, when its `from`
  precedes the session, stranding the stretch in the unclaimed remainder because no
  instant is "before every `from`" any more and the legitimate earliest claimant is
  quietly underpaid. The split is exact by construction — the claims
  partition the transcript, so the claimants' shares plus the unclaimed remainder equal
  the session's own cost — but it is an *estimator* where claims overlap, not a
  measurement: concurrent features genuinely interleave, and an even split is the
  least-wrong reading available. That is why every `sessions[]` entry for a shared
  session carries `share_basis`, naming every claim the split used, so the number can be
  re-derived rather than taken on faith. **The claimant set is indexed once per capture**
  (`build_claimant_index`, called where `share_ctx` is built): one pass over both corpora
  reducing every manifest to `{features_dir, repo, repo_name, slug, window, pins,
  branches, excluded}`, with `corpus_identity` run once per features dir, after which
  `session_claim_intervals` filters that list in memory and touches no file.
  `select_parent` calls it once per selected session, and before the index each of those
  calls re-globbed and re-parsed every `README.md` under both features roots and ran two
  `git remote get-url` subprocesses — roughly 1200 parses and 60 subprocesses for one
  capture of a 40-feature corpus, all answering the same question.
  **An open co-claimant is bounded by its own evidence, not read as unbounded.** A
  feature nobody has captured carries `to: null`, and taken at face value that is a claim
  running to the end of every transcript: on a shared coordinator the in-flight feature
  took an equal share of every response from its `from` onwards, however long the session
  ran afterwards. So `build_claimant_index` bounds every claimant but the one being
  captured, whose window is open, by `last_branch_instant(slug, ITS OWN features_dir,
  sessions_dir)` — the identical function that feature's own close will call, which is why
  the two figures agree whenever the transcripts do, and which is the whole answer to the
  objection that a bound derived here might disagree with the stamped one. The entry keeps
  `open: True` and the `provisional_to` it was bounded with, and both reach
  `share_basis`. With **no** evidence — no branch session yet, the shape of a feature
  started an hour ago — the claim is written as an empty window and the existing
  empty-claim rule drops it, with a warning naming it as open with no evidence rather than
  as the malformed manifest it is not. The capturing feature is exempt because its own
  `to` was stamped from this same evidence by `feature-capture.sh` moments earlier and
  because its claim is `intervals[0]` by contract; that exemption is also what keeps an
  in-flight earliest claimant's unbounded head (`head_bound`) intact. The bound is derived
  in the index rather than per session for the reason everything else in it is: one
  transcript walk per open co-claimant per capture. `sessions_dir` is what switches it on,
  so a reader that passes none — `annotate_corpus` — gets the manifest reduction alone and
  opens no transcript.
  **The opening stretch is bounded by the earliest claimant's own window length**
  (`head_bound`, `from - (to - from)`): an instant before every dated claimant's `from` is
  that claimant's planning only when it lies no further before its `from` than its window
  is long, and earlier than that nobody owns it — `share_owners` returns `[]` and the
  response or span joins the unclaimed remainder exactly as the tail does. The unbounded
  rule was true of minutes and false of days. Session `2d8b1236` ran 45 hours coordinating
  fifteen features in three other repos before the first of its three agentTooling
  claimants opened; the earliest of those, ahead by 49 seconds with a 25-minute window,
  was paid **$50.12** of its $50.92 share for a head it planned none of, and no rule can
  attribute that head correctly — each of those fifteen features selects its sessions by
  branch and never claims this one. The bound is *relative* and not a fixed grace period
  because the head is planning for the feature that follows and that scales with the
  feature: a fixed hour pays a two-minute feature an hour it did not plan for. An earliest
  claimant whose `to` is still `null` keeps the unbounded head — a window with no end has
  no length to bound by, and a feature in flight is the case where the opening stretch
  really is its own planning; `feature-capture.sh` stamps `to` and the capture that
  follows applies the bound. `head_bound` is consulted by `share_owners` for the dollars
  and added to `partition_seconds`' cut points for the seconds — the `is_empty_window`
  pattern, one rule written once, and without that edge the whole `[start, min_from)` span
  would be judged at `start` and the paid part of the head lost from `duration_s`. No new
  `planning.json` field: the head nobody owns is in `unclaimed_usd` and
  `unclaimed_duration_s` with the sum invariants unchanged. What changes is the
  disclosure — whenever any of the remainder lies before every claimant's `from`, the
  "unclaimed by any feature" warning names that head's dollars and seconds apart from the
  rest and names the remedies that can reach it: pin the session into the feature the work
  belongs to, or move the earliest claimant's `from` back over it. Both are needed because
  neither of the tail's remedies works on a head — no `to` bound widened forwards reaches
  behind the earliest `from`, and `manifest.py set-window-to` moves `to` only. The second
  remedy is a command now rather than an instruction to edit the fence by hand: the
  warning prints `manifest.py [--self] <earliest claimant's slug> set-window-from <the
  session's own first instant> --session <id>`, ready to run, the instant being the whole
  of the head and also the earliest bound that command will accept for this session. When the remainder is all tail
  the warning is the sentence it always was, and when it is all **head** — two claimants
  chaining windows over everything after the earliest `from`, or the commoner single
  claimant whose window covers the session's last instant — the "and $… is the rest"
  clause and its "For the rest" sentence are dropped rather than printing `$0.0000 (0s)`
  and offering the one remedy that provably reaches nothing; with no rest to contrast it
  against, the head's own remedy stops being introduced as "For the head".
  **The `repo` half of the key comes from `corpus_identity(features_dir)`, not from
  `repo_identity` on the directory two levels up**, and that is one rule for the whole
  script: `capture_feature`, `register_frozen_claims` and the `--all` loop's
  `annotate_frozen_record` call all ask it too, so a feature cannot enter the ledger under
  one identity and be looked for under another. It returns `roots.SELF_CORPUS_IDENTITY`
  for `features_root(True)` and `repo_identity(features_dir.parents[1])` for every other
  corpus, so a `--self` operation asks `git` who it is at no point. It had to: for the
  self corpus vendored into a consumer, `features_dir.parents[1]` is the vendored
  `agentTooling/`, which has no `.git`, so `git` answered with the **consumer's** origin
  and every self-corpus manifest entered that repo's claim set as `(<consumer origin>,
  <slug>)` while the ledger held the same feature as
  `(https://github.com/ssdesai/agentTooling.git, <slug>)` — two keys for one feature, both
  surviving the `(repo, slug)` dedupe, the feature counted twice and `share_basis` naming
  a `<consumer>/<slug>` that exists nowhere. Session `ed088063` from vinylCatalogue
  yielded 13 intervals for 11 real claimants. The standalone checkout was unaffected only
  because `session_root(True)` there happens to be the agentTooling checkout itself.
  *Indexing* changed no answer — that was a pure optimisation, and assertion 9 of
  `self/tests/session-claims.sh` counts the parses; *identity* changed the answer for the
  vendored self corpus deliberately, which is what phase 10 of that file and
  `session-share.sh` pin.
  Measured cases: session `3571cc77`, at $47.18 of
  real cost, was being booked as $188.71 by four features counting it in full; session
  `ed088063`, at $70.50, as $563.97 by eight features across two repos. Every session in
  `sessions[]` is recorded,
  pinned or branch-selected, since two features sharing a branch can double-count as
  quietly as a shared pin; the dollars recorded are the session's own `priced[]` rows,
  its delegates excluded, because a subagent belongs to exactly one feature by the
  refusal above. A ledger file carrying **neither** section key is the original flat
  `{<agent-id>: …}` map and is read as the subagents section entire, so an old ledger
  loads unchanged and the sectioned shape is written by the next capture.
  **The ledger knows what it has seen** (design 2026-10-05 §6,
  `../self/features/cost-capture-collisions/`). A third section, `seen`, records whose
  claims this ledger has ever held: `{ <normalized repo identity>: { repo, repo_name,
  registered_at, features: { <slug>: <instant> } } }` — `repo` the identity as written,
  `repo_name` its display name, `registered_at` the instant this corpus's frozen records
  were first registered by a whole-corpus walk (`null` until then), and `features` each
  slug with the instant its claims were first written (by its own capture) or registered
  (by `register_frozen_claims`). First-seen instants, never refreshed, so a second run
  over an unchanged corpus writes nothing. It exists because the ledger is local to one
  machine: a fresh container's EMPTY ledger, read by `--annotate-frozen` as "no longer a
  claimant", deleted `also_claimed_by` from 11 frozen sibling records at `cloud-close`'s
  close. Now an `also_claimed_by` mention is removed only for a claimant the ledger has
  seen (`claimant_seen`, matching the mention's `<repo_name>/<slug>` against each seen
  repo's display names, case-insensitively, and its features); a mention of an unseen
  claimant is **kept**, and named once on **stderr** as `not re-checked` — never stdout,
  which `feature-capture.sh` reads as slugs. A ledger with no `seen` section (every one
  written before this) loads as nothing seen, which removes nothing: safe by default.
  **Repo identity is normalised for comparison only** (`normalize_repo_identity` behind
  `claim_key`: scheme, `user@`, port, an scp-style `host:` and a trailing `/` or `.git`
  dropped, lowercased, so `https://github.com/o/r` and `git@github.com:o/R.git` are one
  repo) at every `(repo, slug)` comparison the ledger takes part in; nothing stored is
  migrated, and no display name in `also_claimed_by` or `share_basis` is derived from it,
  so no frozen record moves without a recapture.
  **A record frozen before the other feature existed is annotated in place, not
  re-captured.** `capture_planning.py --all` with no `--recapture` — the repair run — puts
  every frozen record in the run into the ledger first
  (`register_frozen_claims`, adding a claim only where the ledger has none, so a second
  run writes nothing), then refreshes each one's `also_claimed_by` from it
  (`annotate_frozen_record`, writing `planning.json` only when the list changed and
  removing the key when the list is empty). **One mention per feature whatever the case of
  its repo half**: the ledger's claimants (`other_session_claimants`) and the union with
  the mentions a record keeps are collapsed through `roots.collapse_feature_mentions`, a
  kept mention is matched to the ledger's by `feature_mention_key`, and the spelling the
  record already holds competes with the ledger's — so a record frozen with both
  `musicMap/x` and `musicmap/x` is rewritten once to `musicMap/x` and then left alone
  (`../self/tests/claimant-case.sh`). The drift check's claimant lookup is keyed the same
  way, and the brief-header check (`check_brief_headers`) and `--list-subagents --for`
  compare the repo half case-insensitively (`same_feature_ref`). The feature is reported as `annotated`
  instead of `skipped`. Registering all of them before annotating any is what makes N
  frozen features sharing a coordinator converge in a single run rather than in the order
  the corpus happens to be walked in; across repos it takes a second pass over each,
  because each repo writes the shared ledger from its own corpus (see "Repair tools"
  above). Nothing else about the record moves — no transcript is read, and the figures are
  the ones the capture froze.
  **`--annotate-frozen [--except <slug>]` is that path on its own**, for the ordinary
  case: it **registers this corpus's frozen records first** (`register_frozen_claims`
  over every feature, in-flight ones skipped, marking each seen and the corpus
  registered), then refreshes every already-captured record in this corpus
  (`annotate_corpus`) and prints the slug of each one it changed. Registering first is
  what makes a fresh ledger safe: the siblings' claims are read from their own records
  instead of their absence being read as "no longer a claimant". Over this corpus from an
  empty `HOME` it prints no slug and changes no file. That is
  what `../feature-capture.sh` runs after capturing, which is why a shared session's
  co-claimants now appear without anyone running a corpus-wide pass.
  **The same pass is where a provisional bound is answered for**, and that half writes
  nothing at all: for every claim a record froze with `open`/`provisional_to`
  (`frozen_provisional_claims`), the claimant's manifest is read as it stands now and, if
  its `to` has since been stamped to a *different* instant, one WARN names the record,
  both bounds and `--recapture` (`check_provisional_drift`) — the case where that feature
  kept working after this capture, so the share frozen here is no longer the share the
  same arithmetic would produce. Equal bounds print nothing, and a claimant still open has
  stamped nothing to disagree with. The WARN goes to **stderr**, deliberately:
  `feature-capture.sh` reads this pass's stdout as a list of slugs, one per line, and
  would read a warning among them as a feature. The windows it compares against come from
  `build_claimant_index` over both corpora with no `sessions_dir`, so the check opens no
  transcript and cannot bound anything itself.
  **Sessions are pinned the way subagents are.** A manifest's
  `"sessions": ["<session-id>"]` claims a top-level session outright — across every
  project directory, regardless of branch, window or `cwd`. That is how a planning
  session which began on `main` before the feature branch existed is claimed without
  widening `branches` to `main`, which would sweep in every later session in that
  checkout; `feature-start.sh` pins the session that ran it, so the ordinary case needs
  no hand edit (`../LIFECYCLE.md`). A pinned session that branch and window would also
  select is priced once, every `sessions[]` entry records `selected_by`
  (`"pinned"`/`"branch"`) and the `cwd` it was launched in, and a pin also listed in
  `exclude_sessions` warns and wins. `--list-sessions` is the discovery step: every
  top-level session launched in the primary checkout — every feature worktree under
  `.worktrees/` included — or in a legacy sibling worktree `<primary>-*`,
  with date, id, branch, `cwd`, model, cost, minutes and opening prompt. `--unclaimed`
  keeps the ones no manifest pins, no `planning.json` in either corpus lists as selected
  or excluded, and no `usage.json` already holds as runner cost — sessions that belong to
  somebody and are counted by nobody, which is the pin still to write.
  **`--unclaimed` also drops the routers** (`routing.is_router_lines`): a session
  launched in the primary checkout, on `main`, whose transcript **runs**
  `feature-start.sh` has a category of its own — routing overhead, reported from
  the routing records — and no manifest will ever pin it, so listing it as cost nobody
  counts would ask for a pin the rule forbids. Everything else on `main` stays listed,
  including a session on a feature branch that ran a start, one launched in a
  worktree, and one that only *names* the script (`grep -n foo feature-start.sh hooks`
  is not a start — `routing.COMMAND_POSITION_RE` matches at command position only).
  A plain `--list-sessions` is discovery and hides nothing.
  **Time is frozen beside cost.** Every session and subagent entry carries
  `started_at`/`ended_at`/`duration_s` (the transcript's first and last instants), every
  `priced[]` entry the `duration_s` of what it prices, and `duration_s{sessions,
  subagents}` sums them at the top — two figures, never one, because a delegate's span
  is its working time while a session's includes every idle minute and, for a
  coordinator, every minute spent waiting on a batch. `report.py`'s Time table keeps
  the rows apart for that reason. A `planning.json` captured before this existed has no
  `duration_s`; re-capture it while the transcripts survive. `--list-subagents` shows
  each delegate's minutes beside its cost.
  **Subagent transcripts are priced too.** A session that spawned delegates keeps their
  transcripts beside its own, at `<session-id>/subagents/agent-<id>.jsonl`; before this
  scan read them, an opus architect's whole cost was invisible — $184 across one
  four-repo program, next to a $206 coordinator that was on `main` and therefore also
  unmatched. A subagent inherits its parent's `gitBranch` and `cwd` at spawn and never
  records its own, so it cannot be selected by branch. Two routes in: a subagent whose
  **parent is selected** is priced when its own start is inside the `session_window`;
  and a manifest's `"subagents": ["<agent-id>"]` **pins** one on its id alone,
  bypassing branch and window — the coordinator-on-`main` case, where the pin is the
  human's word, written with `manifest.py <slug> pin-subagent <agent-id>` (below) and
  never by editing the fence; every advice line `--list-subagents` prints names that
  command (`PIN_SUBAGENT_COMMAND`), as does `feature-capture.sh`'s unclaimed-delegate
  warning, filled in with the id. A pin also outranks an `exclude_sessions` entry on its parent, so a
  feature can drop the coordinator's context cost and keep its architect; only
  runner-spawned sessions (already priced by a usage.json) refuse pins. A pin is also
  honoured across repos: the transcript is filed under the *parent's* cwd, so an
  architect a coordinator in repo A spawned to work on repo B sits under A's project
  directory — B's manifest pins it by id and it is priced from there (`cross_repo:
  true`); `--list-subagents --everywhere` is how B finds it.
  **The claims ledger enforces the pins.** Every subagent this tool **captures** is
  recorded
  in `~/.claude/subagent-claims.json` under its `subagents` section — `{ <agent-id>: {
  repo, repo_name, slug, selected_by, cost_usd, claimed_at } }`, `repo` being the origin
  URL so worktrees and clones agree and `repo_name` its last segment (what a brief's
  `feature:` line says) — beside the transcripts and scoped like them.
  **Captured, not priced: the ledger records claims.** `record_claims` walks the record's
  own `subagents[]` — pinned or parent-selected, priced or not — and writes each id's
  `cost_usd` as 0 where nothing in that transcript was billable. Written from the
  `priced[]` rows instead, as it was, a pinned delegate whose transcript holds no
  `assistant` line (a brief and then a kill, or a run that billed nothing) produced no row,
  entered the ledger under no feature, and `--list-subagents --unclaimed` listed it
  forever, telling the human to write a pin that was already written. Such a transcript is
  captured into `subagents[]` like any other — selection reads timestamps
  (`agent_start_of`), never usage — so the record and the ledger now agree about what this
  feature claims. The double-claim refusal (`check_claims`) has always read the whole
  selected set rather than the priced subset, for the same reason. Its path derives
  from `Path.home()` and has **no override but `$HOME` itself**, deliberately: the same
  function resolves the transcript glob, so redirecting `$HOME` moves the ledger and the
  transcripts together and no test can end up reading the machine's own transcripts
  against a scratch ledger (`self/tests/README.md`). A capture whose subagent
  is already claimed by a *different* feature (in any repo) is refused outright, since
  neither manifest can see the other and two features cannot own one transcript's
  cost; re-capturing a feature replaces its own entries, so a dropped pin becomes
  unclaimed again. `--list-subagents --unclaimed` lists every transcript on this
  machine no feature has claimed, with the feature its brief names (the
  `feature: <repo>/<slug>` first line `ORCHESTRATION.md` requires) as the pin to
  write; adding `--for <repo>/<slug>` keeps only the rows whose brief names exactly that
  feature, compared as the `(repo, slug)` pair rather than as text in the printed table —
  a `<slug>-two` delegate is somebody else's and a name too long for the 26-character pin
  column is still matched — which is what `feature-capture.sh`'s unclaimed-delegate
  warning reads, after its capture, and it is a usage error without `--unclaimed`.
  The brief's header is read from its **first non-empty line only**, by the one definition
  ("The brief header" above): a header further down, or one with a remark after the slug,
  is the column's `-`, and a `feature: none — …` header is `none`. The rows themselves are
  `subagent_rows` — dicts `{ start, started_at, agent_id, parent, branch, model, cost,
  minutes, cwd_name, header, named, named_text, ambiguous, prompt }` — which the auto-claim
  and the claim check below read too, so the three select by one piece of code
  (`session_rows`, `{ start, started_at, session_id, branch, cwd, model, cost, minutes,
  prompt }`, is `--list-sessions`' twin).
  **The capture auto-claims a delegate whose brief names its feature**
  (`../self/features/delegate-cost-claims/`). After its walk, `capture_feature` asks
  `briefed_delegates` for the rows `--list-subagents --unclaimed --for <repo>/<slug>
  --since <from-date>` would print — the listing's rules, by its code — and pins each one
  through `manifest.py`'s own `cmd_pin_subagent` (in-process, with the arguments its CLI
  parses: the same id check and fence rendering, `--arm-root` honoured), printing
  `<slug>: auto-claim pinned delegate <id> …`; the pin fallback then claims it like any
  other pin, and the manifest it dirtied rides the capture's cost commit. It leaves alone, and
  prints `auto-claim left delegate <id> unpinned — <why>` for, a delegate another feature
  pins (`other_feature_pins`: a manifest in this corpus's copies, or a ledger pin), one
  this manifest's `exclude_subagents` names, an ambiguous brief, a delegate whose parent is
  a runner-only session (its runner's `usage.json` holds its cost; a pin would only read
  back as "matches no transcript"), and one the walk already priced through a parent it
  selected (claimed by the parent route; a pin would duplicate it). A partial match is no
  match: the header grammar refuses a remark after the slug and `same_feature_ref` compares
  the slug exactly. The delegates it leaves are still `feature-capture.sh`'s warning.
  **`--claim-check <slug>` is the close's question before its PR** (`claim_check`): would
  this capture claim any session or subagent for the build? It runs `capture_feature(...,
  dry_run=True, ignore_to=True)` — the capture's own selection, with the on-branch reading
  of the window (`to` ignored up to a later feature chained on the same branch name), a
  delegate the auto-claim WOULD pin counted as pinned and nothing written: no manifest, no
  ledger, no `planning.json`. Exit 0 and one line when something is claimed — a runner
  session on the feature's branch counts, as it does for the capture, which writes that
  zero as evidenced (a feature built entirely by `run-batch.sh` is claimed) — or when
  nothing at all was met (the capture's own zero refusal then speaks); exit
  `CLAIM_CHECK_UNCLAIMED_EXIT` (5) when nothing is claimed but something was met in the
  window, each printed with the exact `python3 <abs>/analysis/manifest.py [--self] <slug>
  pin-session|pin-subagent <id>` that claims it: manually excluded sessions on the branch
  (`exclude_sessions` entries in the set behind the evidenced-zero note), `session_rows(…,
  unclaimed)` that started in the window, and
  `subagent_rows(…, unclaimed)` that started in the window whose brief names this feature
  or nothing (one naming another feature, or `none`, is not this build). Any other
  non-zero exit is a check that could not run. `feature-close.sh` reads the 5 as its stop
  (its `CLAIM_CHECK_UNCLAIMED_RC`; `self/tests/feature-lifecycle.sh` UBa2 holds the two in
  step). A manifest's `allow_unclaimed` reason (below) is copied into `planning.json`.
  **`--own-session <id> <checkout>`** (the cloud close's, for a fence with `profile:
  "cloud"`; `../self/features/cloud-claim-moved-cwd`) is asked first: when that session is
  the feature's implementer by the start's own pin test (`coordinator_check.pinnable`: a
  plain id, every copy merged, beginning in `<checkout>`, no orchestration record naming it)
  and the dry run's `sessions` does not hold it, one line with its `pin-session` command and
  exit `CLAIM_CHECK_OWN_UNCLAIMED_EXIT` (6), whatever else is claimed; `feature-close.sh`
  refuses on it (`CLAIM_CHECK_OWN_UNCLAIMED_RC`; `feature-lifecycle.sh` UOc holds the two in
  step), `--allow-unclaimed` or not. A session that began elsewhere is not asked about.
  Before that, claimed or not, any copy of the asking session's own transcript that
  `read_transcript_copy` cannot read is printed and the check exits
  `CLAIM_CHECK_OWN_UNREADABLE_EXIT` (7): skipped, it would price the session short and could
  be the copy it began in (`CLAIM_CHECK_OWN_UNREADABLE_RC` in the close; UOh).
  **Any other transcript this feature could claim that cannot be read** stops the check
  next, claimed or not, `--own-session` or not
  (`../self/features/capture-unreadable-transcripts`): the dry run returns `unreadable`,
  `[(path, warning)]` (`unreadable_paths`, picking the `UnreadableCopyWarning` strings — a
  `str` carrying `.path` — that `unreadable_copy_warning` writes into the capture's
  `warnings`), covering the walk over this repo's directories, a walked or pinned session's
  copies anywhere, its delegates and the auto-claim's scan of every project directory
  (`briefed_delegates`/`auto_claim_briefed` take `warnings`), plus `pinned_sessions` and
  `pinned_subagents`; the listings the check runs after add any they meet.
  `split_unreadable` sorts each file by `claimable_unreadable(path, repo_dirs,
  claimed_sessions, claimed_subagents)`, which reads the owner from the path alone (the file
  cannot be read): under one of `find_transcript_dirs`' directories; `<id>.jsonl` or
  `<id>/subagents/…` for an `<id>` the dry run claims or the manifest pins; or
  `agent-<id>.jsonl` for a delegate it claims or pins (`TRANSCRIPT_SUFFIX`,
  `SUBAGENTS_DIR_NAME`, `AGENT_FILE_PREFIX`); and, for an `agent-*` file that rule leaves
  out, `lossy_brief_feature(path)` — its bytes decoded with every bad byte replaced
  (`TRANSCRIPT_ENCODING`), each line that still parses kept, `brief_feature_of` applied —
  naming `(repo name, slug)` by `same_feature_ref` (None for a file that cannot be opened).
  Each such file is printed as `unreadable
  transcript <path> could not be read …` and the check exits `CLAIM_CHECK_UNREADABLE_EXIT`
  (8; `refuse_unreadable`), which `feature-close.sh` refuses on in both profiles, naming the
  remedy, `--allow-unclaimed` or not (`CLAIM_CHECK_UNREADABLE_RC`; `feature-lifecycle.sh` UUc
  holds the two in step). Every other unreadable file — another repo's delegate the scan met
  — is one `WARN: claim-check  <slug>: transcript <path> could not be read …` line
  (`warn_unreadable_elsewhere`) and the check goes on. So a claimed session whose second
  copy is not UTF-8 stops a local close as it stops a cloud one, and a bad file in another
  repo stops none.
  **A delegate the feature's own manifest pins is not unclaimed** and is dropped from
  that list (`manifest_pinned_subagents`, looked up by slug — never by the `(repo, slug)`
  pair. Not for want of an identity to compare against: `corpus_identity` declares the
  self corpus's, so a `--self` feature's `repo` reads as `agentTooling` wherever the
  lookup runs. It is the other half that cannot be trusted — the pair is what a human
  typed after `--for`, matched against what a coordinator wrote into a brief's `feature:`
  line, both free text, and a brief that names the slug with the enclosing repo in front
  of it, the shape every vendored coordinator wrote before the identity was declared,
  would drop the pin in exactly the case that matters). The lookup does
  prefer the corpus the query is *for* — `self/features` under `--self`,
  `plans/features` otherwise — when that tree holds a manifest for the slug, falling
  back to the slug alone across both when it does not. Two features may share a slug
  across the two corpora, and reading both would let the other corpus's pin suppress a
  genuinely unpinned delegate: `feature-capture.sh`'s unclaimed-delegate warning would
  then never fire on the one delegate it exists to name, and its cost would be lost with
  nothing said. The pin IS the claim, and the ledger cannot say so on its own when the
  question is asked before a capture has written it. Without this, all seven closes of
  2026-09-07 printed their own pinned delegates under "unclaimed" and told the human to
  write pins that were already there.
  `--all` ends by counting the unclaimed
  under this repo's directories. A pin
  whose brief names another feature is warned about — the pin is the human's word,
  the brief the coordinator's, and one is wrong.
  **A parent-selected delegate another feature pins yields**
  (`../self/features/unpin-and-yield/`). The parent route used to claim every delegate a
  selected session spawned in the window, even one another feature pins, and the ledger
  then refused the pinning feature's capture as a double claim. Now the parent arm checks
  first: if `other_feature_pins` names the id, it is skipped and recorded in
  `yielded_agent_ids` as `{ agent_id, to }`, `to` the pinning feature's `<repo_name>/<slug>`,
  with one output line per id. "Another feature pins it" is the union of the `subagents`
  of every manifest in this corpus's copies reachable from this repo
  (`corpus_copies`: the primary checkout and each `<primary>/.worktrees/*/`, at the same
  corpus-relative path, found through `roots.checkout_of` + `roots.worktree_primary`, never
  the other corpus; this slug's own skipped in every copy; an unparseable manifest
  skipped) and of the ledger claims by a different `(repo, slug)` whose `selected_by` is
  `"pinned"` — the cross-repo case; the first found names `to`, manifests before the
  ledger. Only a pin outranks: a `"parent"` claim elsewhere is still the double-claim
  refusal. This feature's own pin and `exclude_subagents` are judged before the yield and
  are unchanged. A newly yielded delegate is not "lost" to `check_frozen_cost` — it is
  already in `reachable_agent_ids` when the arm runs. The one order the rule cannot fix
  alone — this capture pins an id the ledger already holds as `"parent"` for another
  feature — is still refused, and `check_claims`' message (`pin_over_parent_advice`) names
  that feature and its recapture, which will now yield it (`./feature-capture.sh [--self]
  <slug> --recapture` from its primary if merged, `./feature-capture.sh [--self] <slug>` in
  its worktree if not); across repos that recapture cannot see the pin, and the message says
  so (`../self/BACKLOG.md`). `exclude_subagents` is the pin's
  inverse — a selected session's children that another feature pins, so a
  coordinator's manifest and its arm's manifest do not both claim the architect
  (recorded in `excluded_agent_ids`). **It is legacy now**: the yield does that job on
  its own, so the list is needed only for records captured before the rule, and it is
  still read so a recapture of one of those selects what it selected before.
  `manifest.py unexclude-subagent` takes an entry out; nothing writes one. Dropping a cross-repo pin does not
  trip `check_frozen_cost`: the transcript is proved still on disk before the guard
  looks, so "unpinned" is not read as "expired".
  `--list-subagents` is the discovery step: every reachable subagent with
  its date, id, parent, branch, model, priced cost and opening prompt, so the plan
  author can be told from the reconnaissance one-shot. An **empty** narrow scan says
  which root it scanned and names `--everywhere`, because "no subagent transcripts
  found" has two causes that look identical from the output — there genuinely are none,
  or the copy of the script that was invoked resolves a session root the transcripts are
  not under (see "Where to run them"). The `--everywhere` and `--unclaimed` scans keep
  the bare message: they already looked everywhere. Pinned cost lands in
  `subagents[]` (`agent_id`, `parent_session_id`, `date`, `selected_by: parent|pinned`,
  `cross_repo`),
  in `priced[]` under its `agent_id`, and in `cost_usd.subagents` — a subset of
  `cost_usd.sidechain`, reported apart because it is the figure the delegation-tier
  comparison needs. A subagent of a runner session is never priced here (its parent is
  excluded, and the sidecar's `total_cost_usd` already includes it) — a pin on one is
  reported unmatched. **A pin the walk did not reach is looked for in every project
  directory, this repo's included** (`find_pinned_anywhere`, design 2026-10-05 §4 rule 3),
  passing over only a delegate whose parent is a runner-only session. Each hit's parent
  is judged from **its own transcript** (`fallback_parent_collision`), never from what the
  main walk recorded, so the order of the two fallbacks cannot matter: a parent named by a
  usage.json whose transcript collides — a pinned coordinator filed under another project
  directory, reached only by the pinned-session fallback, or one in this repo's
  directories under an unclaimable cwd — has the delegate attributed by `spawning_tree`
  as in the main walk (the runner tree's: not priced, the pin warned ignored; untold:
  priced and warned). A runner id whose transcript is not on disk is runner-only. A pinned delegate
  whose parent sits in this repo's directories but was never walked — launched from
  another feature's worktree, say — used to be lost outright, because the search skipped
  exactly those directories. `cross_repo` stays true only for a hit under another repo's
  directory. `check_unmatched_subagents` and `check_subagent_overlap` are the
  pin's versions of the branch checks: a pinned id no transcript carries, and an id two
  manifests both pin. `check_frozen_cost` covers subagents the same way it covers
  sessions, reporting a lost one as `agent-<id>`.
  **Populates only what is not yet populated.** `prior_capture` reads the existing
  `planning.json`'s own `captured_at` — not its mtime, which a checkout or a rebase
  resets on every committed file at once — and a feature that has one is skipped:
  exit 0, file untouched, one line naming when it was captured, **what total is already
  recorded**, and that `--recapture` rebuilds it. `--force` implies `--recapture`, since
  it is the stronger ask of the two and must not be swallowed by the guard in front of
  the one it overrides.
  The total is on that line because a frozen `$0.00` is the one prior capture worth
  revisiting — the last run found nothing, which a corrected `branches` entry or a run
  from the right checkout may now find — and a skip is the one path where nothing else
  says so: `check_unmatched_branches`, the warning that usually explains a zero, has no
  scan to speak from. Nothing retries a captured feature on its own.
  This sits *before* the transcript scan, so `--all` over a mostly-frozen corpus is
  near-instant, and it protects a strictly wider surface than `check_frozen_cost` below:
  that guard asks only whether a re-capture would drop a *priced* session, while a
  re-capture that drops none still rewrites `captured_at`, `rates_source` and
  `excluded_session_ids` — and that last one shrinks as runner transcripts age out, so an
  unasked-for re-run quietly forgets which sessions were runner cost. Observed, twice, on
  this repo's corpus.
  On a skip the two manifest checks (`check_naive_bounds`, `check_branch_overlap`) still
  run and still print, since they read READMEs rather than transcripts and a missing `to`
  bound stays worth hearing about after the cost is frozen.
  `check_unmatched_branches` cannot run there — its evidence is the scan that did not
  happen.
  The skip is not quite a no-op any more: `annotate_frozen_record` refreshes
  `sessions[].also_claimed_by` from the claims ledger on the same path, which reads one
  JSON file and writes `planning.json` only when that one key changed, so the run stays
  near-instant and `capture_feature` returns `"annotated"` rather than `"skipped"` when
  it wrote. Every other field, `captured_at` included, is left exactly as it was.
  `--all` walks `feature_slugs(features_root(self_mode))` — every directory holding a
  `README.md`, the same set `check_branch_overlap` scans — one full capture per feature,
  not a shared walk. It never aborts partway: a refusal, or a manifest that will not
  parse, is counted, printed, and the walk continues, with the exit code set from the
  counts at the end. One expired feature must not cost you the run.
  Excludes a runner session by finding its id in some `usage.json` — reading
  `attempts[]`, not only the top-level `session_id`, since that field names only a
  resumed plan's last invocation (`runner_session_sidecars`, which also keeps which
  sidecars name each id). Anything the sidecars do not account for is priced
  here, so a runner session the runner failed to record does not go missing, it
  reappears as planning cost.
  **An id a `usage.json` names is runner-only when its transcript holds nothing but a
  runner's conversation** (design 2026-10-05 §4). A `claude -p` that inherited its
  parent's `CLAUDE_CODE_SESSION_ID` reported the parent's id and appended its lines to the
  parent's transcript as a second conversation tree, so the coordinator was excluded
  whole: `cloud-close` recorded $1.92 of roughly $9.30. `plan-runner-lib.sh` no longer lets
  the id through (`../RUNNER.md` → "The executor's environment"); for transcripts already
  written, `tree_flags` follows `uuid` → `parentUuid` (a `compact_boundary` line's
  `logicalParentUuid` continuing its tree) and calls a tree **headless** when its opening
  prompt — the first `user` line with prompt text, never a tool result — carries
  `HEADLESS_PROMPT_MARKER`, the sentence every runner prompt carries (asserted by
  `../self/tests/stream-capture.sh` 11i–11m; `entrypoint` is inherited and cannot tell).
  A transcript holding a headless tree AND interactive lines is a **collision**
  (`runner_collision`): one WARN names the session and every sidecar that names it, the
  interactive lines are selected, priced and timed as any session's would be (the
  session's span is theirs), and the headless tree's lines — whose cost the sidecar
  holds — are dropped. A line whose tree cannot be told (no `uuid`, a dangling chain, a
  tree with no prompt) is never evidence and never dropped, so a runner transcript with no
  recognisable headless tree is runner-only and excluded exactly as before. A collided
  session's delegates go to the tree that spawned them (`spawning_tree`: the
  `agent-<id>.meta.json` `toolUseId` beside the delegate, matched to the parent line
  holding that tool call, else a parent line whose `toolUseResult.agentId` is the
  delegate's): one the runner's tree spawned is the sidecar's and never priced here, a pin
  on it warned about and ignored; one whose tree cannot be told is priced as the
  coordinator's, with a WARN naming it — a disclosed possible over-count, not a silent
  loss. The same holds for a delegate the pinned-delegate fallback reaches: its parent is
  judged from the parent's own transcript (`fallback_parent_collision`, the
  `<project dir>/<parent id>.jsonl` beside the delegate's directory), not from the main
  walk's sets. Depends on Claude Code's transcript fields `uuid`, `parentUuid`, `subtype`,
  `logicalParentUuid`, `message.content[].{type,id,tool_use_id,text}`, `toolUseResult` and
  the `meta.json` beside each delegate — none visible from an import line. Rulings in
  `../self/features/cost-capture-collisions/NOTES.md`; asserted by
  `../self/tests/subagent-capture.sh` phase C.
  `check_unmatched_branches` warns for each declared branch that no transcript in this
  repo carries. A name that matches nothing — a typo, or an owner prefix the branch
  never had — leaves every session on it uncounted and the feature reporting `$0.00`,
  which is indistinguishable in the output from a feature that genuinely had no planning.
  The warning names both possible causes, since expired transcripts produce it too and
  the two cannot be told apart from here.
  `check_naive_bounds` warns for each `session_window` bound that states no timezone,
  naming the field and the value and saying it was read as UTC. Scoped to the captured
  feature's own manifest — `check_branch_overlap` reads every other manifest in both
  corpora, and warning about those would bury the actionable line under noise about
  files the author is not editing. It warns rather than fails because the committed
  corpora were all written naive against exactly that reading.
  Its `session_window` bounds are **half-open** — `from` inclusive, `to` exclusive — and
  a session is matched atomically on its start (`min(timestamps)`), the whole session or
  none of it. Exclusive `to` is what lets consecutive features chain windows end to end
  (`{"to": T}` then `{"from": T}`) and be genuinely disjoint, which is how this corpus is
  already written; under an inclusive `to` every such handoff is a latent double-count.
  `check_empty_window` is the other edge of that half-openness: a window with
  `from == to` selects nothing, and `from > to` is the same emptiness written backwards.
  Either way every session on the branch is dropped and the feature freezes at `$0.00`
  with a perfectly correct branch name — the `check_unmatched_branches` failure arriving
  by a route that warning cannot see. Unlike the overlap warning this is *proven* from
  the manifest alone rather than over-approximated, so the message says the feature will
  capture as zero rather than hedging. It compares the normalized instants, not the raw
  strings, so `19:00:00-04:00` against `23:00:00Z` reads as the empty window it is. The
  comparison itself lives in `is_empty_window`, which `earliest_dated_claim` shares — and
  through it `share_owners` and `head_bound` — so that a
  window this check calls "proven to match nothing" is never handed a share of one.
  Two features in `self/features/` shipped with `from == to` and held **$38.76** of real
  planning cost at zero until this check was added.
  `check_branch_overlap` warns when two manifests share a branch **and** their windows
  intersect, using the same half-open test — the two must agree, since a guard stricter
  than the matcher warns about safe manifests and a looser one stays silent through a real
  double-count. It previously warned only when *neither* manifest declared a window, which
  meant declaring one on both silenced the only check there was: two open-ended windows on
  a shared branch, the natural thing to write mid-feature, then double-counted every shared
  session in total silence. Shared branch plus overlapping windows is a *possible* double
  count rather than a proven one — it is computed from two manifests without walking a
  transcript — and that over-approximation is deliberate: a false warning costs a `to`
  bound, a missed one costs a silently wrong number.
  That scan, and the branch-overlap warning, both read `roots.all_features_roots()` —
  **both** corpora, never just the one being captured. A branch carries whatever ran on
  it, so a host-repo feature's executor sessions can sit on the same branch as a
  `--self` feature's planning; scoping the scan to one tree prices them a second time,
  as planning, on top of their `usage.json`. This is only visible as an inflated
  planning figure, never as an error.
  Sums tokens for each transcript via `transcript.iter_billable_messages` +
  `add_usage` — see that entry above for the two transcript-format facts
  (per-`message.id` dedup, skipping `model: "<synthetic>"` lines) this depends on but
  that are not visible from the import line.
  It is the only one of these scripts that calls `roots.session_root` rather than
  `roots.artifact_root` for its transcript lookup — nothing in its imports reveals
  that; see "Where to run them" above for why the two must differ under `--self`.
  **No silent zero.** A capture that matches no session and no subagent writes nothing
  and exits non-zero, printing the three things that can be true — a wrong branch name
  (with `git branch --list` as the check), sessions launched somewhere the feature
  cannot claim from (each `cwd` seen, and the feature worktree to launch inside or the
  ids to pin), or transcripts that have aged out. `--force` writes the zero, which is
  the honest record for the third case. Under `--all` a refused zero is counted with the
  other refusals: the walk continues and the run exits non-zero at the end. A `$0.00`
  reads as "planning was free", which is why it has to be asked for. Except when it is
  evidenced: an excluded session — a runner session, or one named in `exclude_sessions`
  — that **carries one of the manifest's `branches` and passed `repo_match`** proves the
  branch name is right and lifts the refusal without `--force`, with a warning saying so.
  Only that narrower set (`excluded_on_branch`) lifts it. The serialized
  `excluded_session_ids` is wider — every excluded session whose transcript sits in this
  repo's directories, on any branch, from any directory — so it is non-empty in every
  repo that has ever run a batch, and a typo'd `branches` would read as an evidenced
  `$0.00` if the refusal rested on it. A session that carries the branch but was launched
  somewhere the feature cannot claim from is the *launched somewhere else* cause above,
  not evidence against it.
  **The one script here that could destroy data, and how it no longer can: every
  capture merges into the committed record.** `check_frozen_cost` compares the sessions
  and subagents the prior `planning.json` priced against the ones **this scan could
  reach**: a prior row that is neither reachable nor in `excluded_ids` is unreproducible,
  and the capture keeps it from the committed record (`carry_lost_entries`) — marked
  `carried_from` with the `captured_at` of the capture that originally priced it, a row
  carried twice keeping its first stamp — while every reachable row is re-priced from its
  transcript. One `WARN` names the carried rows and the capture dates they chain, the
  record gains a top-level `carried_from` (the earliest stamp), and `report.py` says so
  in one line. `--force` is the only thing that drops them: it throws the record away
  and rebuilds from what this scan reaches. This used to be a **refusal** — exit 1, the
  record untouched, `--carry-lost` the hand remedy — and that was the right rule on a
  laptop, where every round runs on one machine and an unreachable transcript meant it
  had aged out or the capture was running from the wrong checkout; absent it, the
  documented per-feature loop above was a data-loss cadence: one run over
  humanNetworkMap zeroed 11 features, `add-component-tests` from $151.58 to $0.00. In a
  Claude Code cloud container the unreachable transcript is the **normal** case from
  round 2 on — each round runs in a new container, and the previous round's cost
  survives only as the rows its close committed to the branch — so the refusal fired at
  every multi-round cloud close and each close needed a hand `--carry-lost` (the
  `propagate-agenttooling-access` notes, ruling 9). The merge is safe in both places
  because it never drops a row it cannot see: what one scan reaches it re-prices (and a
  deliberate deselection may lower it), what it cannot it keeps, and only an explicit
  `--force` discards. `--carry-lost` is kept as a
  deprecated no-op alias (still implying `--recapture`).
  Reachability is recorded during the walk, at the point `repo_match` proves the
  transcript is usable from this checkout, which is what keeps ordinary work carrying
  nothing — a session dropped by narrowing a `session_window` (what settling a
  `check_branch_overlap` warning does) stays reachable and is **dropped**, not carried,
  so a manifest correction still takes effect; and a session a `usage.json` has since
  claimed as runner cost is dropped too, its dollars being in that sidecar. The merge
  keeps only what cannot be seen.
  **Reachability, not file existence** — the distinction is load-bearing, and getting it
  wrong let the old guard fail open on the very case it was written for. Asking whether
  a file named `<session_id>.jsonl` exists anywhere under `~/.claude/projects/` is a wider
  question than whether this scan can use it: planning that ran from a git worktree
  leaves transcripts in that worktree's own project directory, whose name contains the
  repo's fragment (so the scan walks it) but whose `cwd` is the worktree (so `repo_match`
  fails, permanently, from this checkout). A filename glob finds that file and vouches
  for a session the scan can never select again — which re-zeroed two features on
  musicMap with exit 0 and no `--force`; under the merge the same mistake would drop the
  row instead of carrying it.
  Asserted by `self/tests/capture-guard.sh` (the merge replacing the refusal, phases 3, 8
  and 13), `self/tests/subagent-capture.sh` (phases 5 and 15, for delegates and for a
  pin added to a feature whose sessions have expired) and `self/tests/capture-merge.sh`
  (the provenance rules: first stamp kept, earliest at the top, deselected and
  reclassified rows dropped, `--force`, the report line, the alias).
- `report.py` — **a close let through with its build unclaimed says so**: a
  `planning.json` carrying `allow_unclaimed` (`feature-close.sh --allow-unclaimed`) adds
  one `warnings[]` line, `ALLOW_UNCLAIMED_WARNING` with the reason, to `report.json` and
  `report.md` (`../self/features/delegate-cost-claims/`).
  **The plain single-feature mode refuses a feature nothing has captured
  yet.** `report.py <slug>` (no `--all`, no `--rounds-md`) reads `planning.json`
  unconditionally, so calling it between a feature's start and its close (or its capture,
  once merged) used to raise a bare `FileNotFoundError` with a full traceback. It now
  checks for the file first and, when it is absent, prints one line to stderr naming the
  path and the fix — `feature-close.sh [--self] <slug>` from the worktree before the
  merge, `feature-capture.sh [--self] <slug>` for one already merged — and exits non-zero
  with no traceback (`UNCAPTURED_FEATURE_MESSAGE`,
  `UNCAPTURED_FEATURE_EXIT_CODE`). Neither `--all` nor `--rounds-md` can hit this path:
  `--all`'s `fill_missing_reports` globs `*/planning.json` and only ever visits a feature
  that has one (see below), and `--rounds-md` (`run_rounds_md`) is the one caller meant to
  run before the capture — it already treats a missing `planning.json` as optional input,
  since `feature-close.sh` calls it to compose the PR body before the capture that writes
  the file. **`--all` fills the gaps before it ranks anything.** The trend table reads
  `*/report.json` and nothing else, so a feature whose cost was captured and never
  reported is absent from it with no mark and no warning — three of this repo's own were.
  `fill_missing_reports` renders every feature holding a `planning.json` with no
  `report.json` beside it, prints `<n> report(s) written — every planning.json that had no
  report.json`, and only then prints the table; a feature whose manifest or record cannot
  be read is named in a `WARN` and skipped, and the table still prints. Nothing here
  re-prices anything (the no-recompute contract), which is why filling a gap is free of
  the risk a capture carries.
  **A read of a report does not rewrite it.** `report.md` and `report.json` are written
  only when the body they would hold differs from the file on disk somewhere other than
  `generated_at` (`write_record`, comparing through `masked_body` and the one named
  `GENERATED_AT_MASK_RE`, which is anchored on the JSON key and on `report.md`'s
  `Generated ` line — never on a bare ISO-timestamp pattern, which would also mask the
  Time table's wall-clock instants and hide a real change). Both files are still printed
  either way; a record that does not exist yet is always written, and `--all` follows the
  same rule per feature. **`generated_at` therefore means when the body last changed, not
  when the report was last read** — a read that moves nothing leaves the earlier instant
  in place, and the `--all` trend table's "generated" column shows that instant. Before
  this, every run moved `generated_at` in both files, so a merged worktree whose report anyone had *read* was dirty and `feature-start.sh`'s prune
  kept it — "merged into origin/main but has uncommitted changes", which is what held
  `policy-module` and `lifecycle-records-and-numbering` on 2026-09-18 over one timestamp
  line each. Asserted by `self/tests/report-footnotes.sh` phase 11.
  **A re-render with the streams gone keeps what the streams said.** Three sections come
  from `.stream.jsonl`, which is gitignored and lives only in the worktree the runner
  ran in: `plan_length_vs_loc[].loc_changed`, `re_hunting` and `edit_overlap`. Once
  `feature-start.sh` prunes that worktree no stream is left. The committed `report.json`
  was computed while the streams existed, so it is the frozen record of them, and
  `report.py` reads it before rewriting anything (`previous_report`). A plan with no
  stream carries its `loc_changed` from the previous report's row for the same plan
  (`carried_loc`), and when **no** plan has a stream, `re_hunting` and `edit_overlap` are
  carried whole (`carried_section`). Only a value that was computed is carried: an
  integer, or a list. With nothing to carry — no previous report, one that does not
  parse, or one that already said so — the value is `STREAMS_UNAVAILABLE` (`not
  computed: streams unavailable`), as before. A stream that exists is always computed
  fresh. When some plans have streams and some do not, the two sections are computed from
  the ones that exist and warn about the rest — unless `planning.json` holds rows marked
  `carried_from` (`compute_carried`), when the missing streams are an earlier round's
  container's and the warning is dropped, the Cost table's one `carried` line already
  saying the figure is a chain. A record with no carried row still warns: that is a live
  feature missing a stream, not a pruned one. Nothing marks a carried value, since a mark would itself
  be a diff on every re-render. This is what keeps `feature-capture.sh`'s annotate step,
  which re-renders every frozen record whose `also_claimed_by` it changed, and a
  `--recapture` from the primary from writing `not computed` over a frozen report and
  committing that into another feature's cost records
  (`../self/features/carry-stream-sections/`). Asserted by
  `self/tests/report-footnotes.sh` phase 12.
  **It also reports routing overhead.** `--all` prints a **Routing** table
  under the trend table, one row per routing record (`routing.load_records`): the router
  session's id, its cost, its minutes, and every feature it started with that feature's
  own frozen total from its `report.json` beside it — two records compared, never a
  record against an estimate — then routing spend as a fraction of the trend rows' total
  feature spend. A figure neither record carries prints `n/a` and never `0`, since a
  zero in a spend table reads as "free". `report.py <slug>` prints one
  `routed by <session-id>, alongside <slugs>` line under its summary when a routing
  record names that slug, and nothing at all when none does — the "names that slug"
  predicate is `routing.routers_of`, called rather than repeated here. **A record whose
  session some manifest pins in `sessions` is in neither** — no row, not in the fraction,
  no "routed by" line — because that session is the pinning feature's and its cost is in
  that feature's total already; `routing.split_pinned` decides it, and `--all` prints one
  `skipped routing record <session>: pinned in the sessions of <slugs>, …` line
  (`ROUTING_SKIPPED_PINNED_LINE`) for each, so the omission is visible. Both are a **sum**, never a
  split: the router's dollars stay the router's, which is the arithmetic the no-pin rule
  exists to remove. Nothing of this is written into `report.json` — the routing record is
  the one copy of the link, so a second copy inside a frozen feature report could only
  disagree with it.
  It reads a feature's manifest, `planning.json`, and every
  manifest plan's `usage.json` and `.md`, and writes `plans/features/<slug>/report.md`
  / `.report.json` (cost roll-up, re-hunting, churn ratio, cold-start tax, model fit,
  plan-length-vs-LoC, plan-drift and edit-overlap tripwires). Never recomputes a
  dollar figure — every cost comes from a `usage.json` or `planning.json` already on
  disk. Cost is rolled up by walking the manifest's `plans` array, and both directions
  of disagreement with what is on disk are reported: a listed plan with no `usage.json`
  (`missing_usage_plans`) and a `usage.json` with no manifest entry
  (`orphan_usage_plans`). One absence is not a disagreement and is filtered out of the
  first list: a level-verify the runner **skipped** because its level's gate was green
  has no `usage.json` by design, and is reported as `skipped_plans[]` with a one-line
  note instead of making the feature's total a lower bound. The second is the one worth understanding — the runners are
  directory-driven and never read the manifest, so a plan authored into a queue but
  omitted from `plans` runs, bills, and is then excluded from every figure here, making
  the total quietly too low rather than visibly incomplete. Both set `total_is_partial`.
  Within a loaded plan, the recovered figure it rolls up is read from `attempts[]`'s
  own `recovered_cost_usd` values, summed — the durable location. The sidecar's
  top-level `recovered_cost_usd` (`recover_attempts.py`'s convenience sum, as of when it
  last ran) is read too, but only as a cross-check: `write_usage_sidecar`
  (`plan-runner-lib.sh`) rebuilds the sidecar from a fixed key set on any later write to
  a resumed plan, which drops the top-level key while the attempt-level fields survive
  it. They survive because that rebuild merges `attempts[]` **by `session_id`** and a
  resumed attempt is a fresh `claude -p` with a fresh id, so an existing entry passes
  through untouched; an entry whose id *does* match is replaced by the rebuilt five-key
  attempt, which would take `recovered_cost_usd` with it. "Resume gets a new session id"
  is what makes the attempt-level location the durable one.
  When both are present and disagree by more than a cent, `report.py` warns naming
  both figures rather than silently preferring either — a disagreement means something
  rewrote the sidecar since recovery ran.
  Each `attempts[]` entry with `total_cost_usd: null` is further split into three
  buckets: recovered (`recovered_cost_usd` present, `recovered_is_partial` absent — the
  whole transcript priced cleanly; folded into the relevant
  `cost.build`/`cost.verify`/`cost.review` bucket and totalled separately as
  `cost.recovered`), partially recovered (`recovered_cost_usd` present but
  `recovered_is_partial: true` — `recover_attempts.py` found a model in the transcript
  absent from `rates_history.json`, so the recovered figure prices only the rest; still
  folded into the queue bucket and `cost.recovered`, but named in
  `cost.partially_recovered_attempts[]`), or unrecoverable (`recovered_cost_usd` absent
  too — either `recover_attempts.py` has not been run over this feature yet, or it ran
  and the transcript was already gone; named in `cost.unrecoverable_attempts[]`). The
  partially-recovered and unrecoverable buckets both set `total_is_partial`; only a
  plan whose every killed attempt fully recovered reports a whole, non-partial total.
  **A prior sidecar's attempts are classified the same way**, so a prior attempt with
  neither a `total_cost_usd` nor a `recovered_cost_usd` sets `total_is_partial` and is
  named in `cost.unrecoverable_attempts[]`, exactly as the same shape on the live
  sidecar already did. That is a deliberate widening of `stale-failed-sidecars` ruling
  4, which read the priors through their top-level total only and so let a killed
  attempt that really did bill read as free until somebody ran `recover_attempts.py`.
  It changes what `total_is_partial` means for every feature in both corpora, which is
  the point. Attempts are deduplicated by `session_id` across the live sidecar and every
  prior: an attempt reachable through two files — which needs a hand-copied sidecar to
  occur, since `write_usage_sidecar` merges by `session_id` into the file at the plan's
  current path — contributes its dollars once and is named once. **The copy those
  dollars come from is whichever carries a figure**, best first: the live copy's
  `total_cost_usd`, then its `recovered_cost_usd`, then the prior's `total_cost_usd`,
  then the prior's `recovered_cost_usd` — so a session priced by ANY copy is priced, and
  only a session null in every copy is unrecoverable. Where the live and prior copies
  both carry a figure and disagree, the live one wins: it is the file the runner writes
  to at the plan's current path, and the file every other figure in the report is read
  from.
  `report.py` still never reprices a recovered figure — it only reads
  `recovered_cost_usd` and sums it in, exactly like `total_cost_usd`.
  **A session another feature also counts is named, and its dollars are that feature's
  share.** `compute_shared_sessions` reads the **union** of `planning.json`'s
  `sessions[].also_claimed_by` (written by `capture_planning.py` from the claims ledger,
  so it names only features that have already captured) and the non-`"self"` features in
  that entry's `share_basis` (the claim set the split itself used, which reaches a
  co-claimant still in flight through its manifest alone), collapsed to one mention per
  feature whatever the case of its repo half and sorted (`roots.collapse_feature_mentions`),
  and returns
  `cost.shared_sessions[{session_id, cost_usd, session_cost_usd, also_claimed_by}]`, the
  dollars being that session's own `priced[]` rows with its delegates excluded — this
  feature's *share* of them on a split session — and `session_cost_usd` the entry's
  recorded `session_cost_usd`, the session's own **undivided** cost, omitted on a record
  frozen before the split (see the `capture_planning.py` entry above for the split rule
  itself). The union is what keeps a divided figure from ever being printed without a
  footnote saying what divided it: `feature-start.sh` pins the running session into every
  manifest it starts, so a feature that closes while a co-claimant is still in flight is
  the corpus's normal case, and that co-claimant has no ledger claim yet. Keyed off
  `also_claimed_by` alone such a feature reported half its money with nothing saying
  where the other half went — a silent under-count, strictly worse than the disclosed
  over-count the split removed;
  `report.md` prints one line under the Cost table. The figure in the table is unchanged
  and unmarked — it is correct for this feature — and what the line adds is that the
  session is shared: for a split session, that the claimants' shares sum to the session's
  own cost, so summing several features' totals now counts a coordinator once, not once
  per feature; for a record with no `session_cost_usd`, the old full-count sentence, since
  that figure predates the split.
  A manifest with **no** `plans` key at all is a warning rather than a `KeyError`:
  `manifest_plan_stems` falls back to the stems that left a `usage.json`, sorted into
  batch order, and sets `total_is_partial` itself — the recovered list is built from the
  usage index, so neither `missing_usage_plans` nor `orphan_usage_plans` can speak for a
  plan that never ran. `plans/features/TEMPLATE.md` omitted the key for long enough that
  manifests written from it lack it; the template now carries it, and the fallback is for
  the ones already written.
  Resolves each manifest stem to a `usage.json` **within that feature's own
  directory only**: plan numbers restart per feature, so stems like `05-tests-sonnet`
  exist in several features at once and a tree-wide scan would silently price the
  wrong one. Nothing in the imports reveals that constraint.
  **Two sidecars can claim one stem, and `build_usage_index` chooses between them
  deterministically.** The runner files a plan's four sidecars as a set, so a run that
  exited non-zero leaves `<stem>.progress.md` and `<stem>.usage.json` in
  `<queue>/failed/`; a manual retry (`../RUNNER.md` → the `failed/` paragraph) moves only
  the `.md` back and writes a fresh log and sidecar beside the plan's new home, leaving
  the first pair behind with no plan file next to it. That pair stays there on purpose —
  it is the record of the killed attempt and the only surviving copy of its session id,
  which `recover_attempts.py` needs. So the index returns
  `PlanUsage { live, priors }` per stem rather than one path: candidates are **sorted**,
  never taken in `rglob`'s filesystem order, and ranked by whether the sibling
  `<stem>.md` exists (the plan file travels with the current run), then by
  `USAGE_STATE_PREFERENCE` — `complete` > `inprogress` > `incomplete` > `failed` — then
  by path string, so the answer is the same on every machine. `live` is what every table
  reads; `priors` is what `compute_cost_rollup` adds back, since a killed attempt
  `recover_attempts.py` later prices has its `recovered_cost_usd` written into exactly the file that
  lost the ranking. A plan's cost is therefore the live sidecar's `total_cost_usd`, plus
  its own `attempts[].recovered_cost_usd`, plus — **per prior attempt, merged by
  `session_id` into the live sidecar's attempts and every prior already read** — that
  attempt's own figure, taken once from the first copy that has one — the
  `ATTEMPT_FIGURE_FIELDS` order within a copy, live before prior across them. A prior
  copy of a session the live file already priced adds nothing; a prior copy of a session
  the live file left null takes its place, and its figure counts. The two fields cannot overlap within one attempt, since
  `recover_attempts.py` fills an attempt's recovered figure only where its
  `total_cost_usd` is null. Summed over `attempts[]` rather than read off the prior's
  top-level `total_cost_usd`, because that top-level figure IS that sum and cannot have
  one member removed from it; a prior with no `attempts[]` at all — written before the
  array existed — falls back to the top level and has no session id to deduplicate on
  either way. Every attempt in that merged list is then classified alongside the live ones, so one
  with no figure in any copy marks the total a lower bound instead of
  contributing a silent zero — and one the prior copy priced no longer marks it at all. A plan is reported as priced
  without cost only when the live file has null cost **and** no prior attempt
  contributed anything.
  **`cost.multi_sidecar_stems[]` says how many sidecars a stem has**, which nothing
  else in the report did: the per-plan roll-in warning fires only when a prior holds
  money, and `find_orphan_usage` is blind to a twin of a stem the manifest lists.
  **A missing sibling `.md` is a warning, never a crash.** `read_plan_md` is the single
  reader; `compute_plan_length_vs_loc` and `compute_plan_drift` skip a plan whose plan
  file is absent, with one warning naming the path they looked for (deduplicated, since
  two tables reading the same absent file is one fact). Before that guard, a feature
  holding one retried plan could not be reported at all — the run ended in a
  `FileNotFoundError` for a path the retry had moved away, which is what stopped the
  close (now `feature-capture.sh`) on vinylCatalogue's `group-commit-all-adjudication`. Asserted by
  `self/tests/stale-failed-sidecars.sh`.
  Its model-fit flags
  also cover *scope* — a build-queue plan over `PLAN_HIGH_TURN_THRESHOLD` turns is
  flagged as one to split, not as one on the wrong model (`AGENT_PLANS.md`, "Sizing
  plans for executor cost"); verify- and review-queue plans are exempt, as the
  `--max-budget-usd` their own runners pass is their guard. **Time is rolled up the way cost is.** A `## Time` table mirrors the Cost table row
  for row — planning split into sessions and delegates (from `planning.json`'s
  `duration_s`), build/verify/review from each `usage.json`'s `attempts[].duration_ms`
  — with dollars per minute beside each. Executor minutes sum over plans, so a parallel
  pair counts twice; the wall clock under the table is the runner's own record,
  read from the feature's `timing.jsonl` (`stamp_timing`, `plan-runner-roots.sh`):
  batch span, each pass, the gates, and when the PR opened. A feature with no
  `timing.jsonl` ran before stamping existed and says so. A missing duration input
  marks the time total `(partial)` and suppresses its rate, for the same reason a
  partial cost total is marked. **A plan whose `duration_ms` is null but whose
  attempts carry a `recovered_duration_s` contributes that span** to its bucket and to
  the total instead of a `0.0`, is listed in `time.recovered_duration_plans[]` rather
  than in `time.missing_duration_plans[]`, and its row is marked with a second glyph —
  `†` says the bucket has no figure, `‡` says it has one and it is a lower bound. The
  total stays partial either way: a transcript span includes the model's own waiting and
  excludes whatever the runner did around the call, so it bounds the run without
  measuring it. **The manifest's `method` decides what `planning.json`
  means:** absent or `"plans"`, its dollars and minutes are planning; `"direct"`
  (`AGENT_DIRECT.md`), they are the build — the implementer's transcript — and both
  tables say so (`cost.implementer`, `time.implementer_s`). A direct feature that
  stamped `checkpoint` events into `timing.jsonl` gets that one span subdivided:
  `compute_checkpoint_spans` reads the first instant of each `status` and
  `render_time_section` renders `tests_s`, `direct_build_s` and `gate_s` as sub-rows
  under the implementer row. A planned feature's report is unchanged by this even if
  checkpoint events are somehow present — the spans divide an implementer's span, and a
  planned feature has none. An unknown value is warned
  about and read as `"plans"`.
  **Rounds are the newest table.** A feature is a sequence of rounds — build → gate →
  verify → review, ending in that review's verdict — and `rounds[]` is one row per
  round, ascending (`compute_rounds`):
  `{round, build_usd, build_min, verify_usd, verify_min, review_usd, review_min,
  review_plan, verdict, escalations_file}`. The dollars and the minutes are not derived
  a second time — the two roll-ups hand out their own per-plan figures
  (`plan_usd_out` / `plan_seconds_out`) and this table partitions those, so a round's
  build figure cannot drift from `cost.build`. A plan belongs to the round its
  `plan_start`/`plan_end` stamp carries, **last stamp winning**: a plan re-run in a later
  round has one sidecar whose `total_cost_usd` sums every attempt, so the figure
  describes the round it last ran in and cannot be split. A **transcript-priced** build
  (`method` direct or hand, where `planning.json` IS the build) is one undivided figure
  and is attributed by the round its `checkpoint` stamps carry — exactly one round and it
  is that round's outright; none, or several, and it cannot be divided at all, so the
  whole figure sits in round 1 and the build column is marked in **every** row with the
  Cost and Time tables' own `†` (`rounds_unpartitioned[{bucket, reason}]`, written only
  when some column is marked: one marking reused, not a second one invented here).
  `verdict` is the review plan's own `plan_end` stamp and is `null` when it carries none
  — "unknown" must never render as `clean`, which is the one verdict `feature-close.sh`
  lets a feature ship on. `escalations_file` is `escalations/<review-stem>.md` relative
  to the feature directory when the verdict was `escalated` or `unreadable` **and** the
  file is on disk, else `null`; the brief is model-written, so it is linked and never
  parsed.
  **Two things about it are invisible from an import line.** The whole table depends on
  `stamp_timing` (`plan-runner-roots.sh`) writing `round` onto every event a pass stamps
  — `pass_start`, `pass_end`, `plan_start`, `plan_end`, `checkpoint` — and on
  `run-review.sh` stamping `verdict` and `head` onto the review plan's `plan_end`
  (`../self/DESIGN-2026-09-17-close-and-review-rounds.md` §3 and §4). Every detail value
  in `timing.jsonl` is a **string**, so `"round":"2"` is the shape on disk and
  `event_round` parses it; a line with no `round` key at all is round 1, which is every
  `timing.jsonl` written before this existed — such a record renders as exactly one
  round, which is what it was. And
  `python3 agentTooling/analysis/report.py [--self] <slug> --rounds-md` prints **only**
  that table, as markdown, to stdout, writing no file: `feature-close.sh` calls exactly
  this to compose the PR body (design §5.2), which happens *before* the capture that
  writes `planning.json` and `report.json`, so every input there is optional — a feature
  whose build nobody has frozen yet gets a marked build column rather than a bare zero,
  and a feature with no rounds at all gets the header row alone. One renderer
  (`render_rounds_section`) for the PR body and for `report.md`, so the two cannot
  disagree about what a round cost. `--rounds-md` refuses to combine with `--all`.
  `--all` scans every committed `*.report.json`
  and prints a cross-feature trend table (with a minutes column) to stdout (no file
  written). Usage:
  `python3 agentTooling/analysis/report.py <slug>` or
  `python3 agentTooling/analysis/report.py --all`.
- `orchestration_capture.py` — `orchestration_capture.py [--self] <slug>`, run by
  `../orchestration-capture.sh`: prices the orchestrator's own transcript into
  `plans/orchestrations/<slug>/planning.json` (`self/orchestrations/<slug>/planning.json`
  under `--self`; `roots.record_write_refusal` applies: the standalone-checkout refusal, a stranded
  record's `git mv`, agentTooling's own record's note, and `--self` from a vendored copy). It reads the record's `session` and
  `session_window` (`to` null = now) and calls
  `capture_planning.price_session_in_window(session_id, window)` — the one pricing path
  for a bare session id. That function prices **every** `~/.claude/projects/*/<id>.jsonl`
  (a working directory that moved, or a restarted container, files one id again) as one
  session through `load_session`, the feature capture's own reader (each distinct line
  once: a split session is priced as the sum of its files, two overlapping copies once),
  and `warnings` names every file merged with its line count and the lines counted once;
  it counts a response when its first line's instant is in the half-open window (the
  dating rule of `outside_window_cost`), and prices the `<id>/subagents/agent-*.jsonl`
  beside every copy too (one agent id filed twice merged the same way), as subagent cost. Exit 1,
  nothing written, when there is no record, no `session`, or no transcript. Output shape:
  "JSON artifacts" → orchestration `planning.json`. **A coordinator record** (`"kind":
  "coordinator"`, `../self/features/coordinator-cost-records/`) passes
  `price_session_in_window(…, subagent_filter=coordinator_owns(claimed))`: a delegate is
  priced only when its brief opens `feature: none — …` (`brief_header_of`) and its agent id
  is in neither the claims ledger's `subagents` (`load_ledger`) nor any readable manifest's
  `subagents` pins (`manifest_pins`, both corpora) — the coordinator's own analysis and
  bookkeeping; every other one is claimed by, or briefed for, a feature and is listed in
  `subagents_not_priced` instead. A manifest `sessions` pin of the coordinator's session, or
  the ledger's session section naming it, is one warning each (`session_claimants`): that
  feature already counts the transcript. Asserted by `../self/tests/coordinator-records.sh`
  K3.
- `coordinator_check.py` — also `coordinator_check.py --pinnable <session-id>
  <checkout-dir>`, the cloud start's question before it pins its own session in the
  manifest's `sessions` (`../feature-start.sh`'s `COORDINATOR_PINNABLE_ARG`,
  `../self/features/start-light-path`, item 1): exit 0 when the id is a plain token
  (`PINNABLE_SESSION_ID_RE`: letters, digits and hyphens — the copies are found through a
  glob, so a `*` or a `../` would judge another session's transcript), the session's
  transcript is found, its first `cwd` — read from every copy merged, earliest first
  (`session_first_cwd` → `routing.load_session_lines`), never the copy a glob lists first:
  a cloud session whose container restarted goes on in `/home/user`'s copy, which sorts
  before the checkout's (`../self/features/cloud-claim-moved-cwd`) — lies in the checkout
  `<checkout-dir>` sits in and no orchestration record names it; exit 1 otherwise and on any
  error, so a failure pins nothing (`pinnable`, the advisory's complement; also asked by
  `capture_planning.py --claim-check --own-session`). And `coordinator_check.py <session-id> <checkout-dir> [--self]`
  (`--self`: the start is a `--self` start, and the advisory's command reads
  `orchestration-start.sh --self <slug> …` — in agentTooling's own checkout only: from a copy
  vendored in a consuming repo that start is refused, so the command names no flag there,
  `roots.self_record_write_allowed`, `../self/features/consumer-record-guard/`;
  `../feature-start.sh` passes its `SELF_FLAG`), run by
  `../feature-start.sh` under the cloud profile once the start has taken its session for the
  feature's coordinator (`COORDINATOR_CHECK_MODULE`), its stdout printed as `  warn` lines.
  Prints one line when the session's transcript (every copy, `routing.load_session_lines`;
  a non-plain id is silence) records a first
  `cwd` outside the checkout `<checkout-dir>` sits in (`roots.checkout_of`) and no
  orchestration record of either kind, in either root (`roots.all_orchestrations_roots`:
  `self/orchestrations/` and the consuming repo's `plans/orchestrations/`), names the
  session — a delegate starting a feature
  for a wave coordinator elsewhere, whose session id it shares, so no branch claims that
  coordinator — naming `orchestration-start.sh [--self ]<slug> --coordinator --session <id>`
  (`--self ` only when run for a `--self` start); and a
  second line when that `cwd` is in no git checkout at all, so the session ran under no
  repository's hooks. Silent otherwise, and exit 0 always (an advisory: a missing
  transcript or any error is silence). Depends on the transcript's `cwd` field and on the
  record fence's `session`. Asserted by `../self/tests/coordinator-records.sh` K5 and
  `../self/tests/cloud-start.sh` W1 and H2 (a moved session's copies).
- `report.py [--self] --orchestration <slug>` — the **group report**: `report.py` reads
  `plans/orchestrations/<slug>/README.md` (`self/orchestrations/<slug>/README.md` under
  `--self`; `roots.record_refusal` refuses a stranded legacy slug with the `git mv`, an
  agentTooling-own legacy slug with a note naming `--self`, and any no-`--self` run in
  agentTooling's own checkout; `roots.record_write_refusal`, since it writes, also refuses a
  `--self` run from a vendored copy) and writes
  `report.md` and `report.json` beside
  it. `compute_orchestration_report(record, folder, repo_root, checkouts=None, home_repo=None, tooling_root=None)` is the one function holding
  the arithmetic and returns the dict `report.json` serialises; `render_orchestration_md`
  only prints it. One row per `features[]` entry: priced from that feature's `report.json`
  (`cost.total`, read by `read_total_usd`, the one loader — also used for the
  orchestrator's `planning.json` `cost_usd.total`) when its `report` path (relative to
  `repo_root` — the record's own repo root, `artifact_root(self_mode)`: the consuming repo's,
  agentTooling's under `--self` — or, for an `agentTooling` entry, to the agentTooling
  directory) is a file holding a number, else `unpriced` with one
  of three reasons: `no report path in the record`, `report path does not exist: <path>`,
  `no total in <path>`. The overhead is the orchestrator's `planning.json` total, or
  `unpriced: not captured`. **Unpriced features are not in the group total**
  (`group_total_usd` = priced features + overhead) and the report says how many there are
  (`unpriced_count`); `overhead_pct` is overhead over the group total, null when there is
  no overhead or the total is zero. Output fields: "JSON artifacts" → orchestration
  `report.json`. Asserted by `../self/tests/orchestration-records.sh` S6.
  **Where a `report` path is read from** (no `--checkout`): an `agentTooling` entry
  (`ORCH_TOOLING_REPO`, `self/features/<slug>/report.json`) from the agentTooling directory,
  which is on disk in every checkout, so a consuming repo's record prices an agentTooling
  feature without a `--checkout` (`compute_orchestration_report(…, tooling_root=)`, passed
  `artifact_root(True)`; omitted, the entry is read like any other); any other entry from
  `repo_root`. Asserted by `../self/tests/orchestration-records-in-repo.sh` R2
  (`self/features/orchestration-record-fixes/`).
  **`--checkout REPO=PATH`** (repeatable, `--orchestration` only — anything else is a usage
  error, as is a word with no `=` or a PATH that is not a directory): a feature entry whose
  `repo` is REPO resolves its `report` under PATH instead of the default root above, so a
  record can price the features it ran in other repositories; an entry in a repo other than
  the record's own (`roots.orchestration_home_repo(self_mode)`: `agentTooling` under `--self`,
  else the consuming repo's name by `capture_planning.corpus_identity` →
  `repo_display_name`, compared case-insensitively; passed as `home_repo`) with no checkout
  and no file is unpriced with
  `in <repo>: pass --checkout <repo>=<its checkout>`. `kind` (`roots.orchestration_kind`)
  is carried into `report.json` and picks the wording (`ORCH_WORDING`): a coordinator
  record's report is titled `Coordination report`, names the `Coordinator session` and
  calls its line `Coordination overhead`. Asserted by `../self/tests/coordinator-records.sh`
  K4; the consuming-repo mode (a feature at `plans/features/<f>/report.json` priced with no
  `--checkout`) by `../self/tests/orchestration-records-in-repo.sh` R2.
- `manifest.py` — reads and writes a feature manifest's machine-readable fence, and reads
  what its `planning.json` claimed: the JSON edits the lifecycle scripts need, kept out of
  bash. Thirteen subcommands, `--self` first as everywhere. `check-prose` prints one
  `unfilled  <section>` line per part of the README's prose (above `## Machine-readable`)
  that is still word for word the template's fill-in text or carries one of its
  `<placeholders>` of eight characters or more, and exits 1 — what `feature-close.sh`
  refuses on before a PR; a deleted Levels or Contracts section is fine, a missing README
  exits 1. `init --method M --branch B --base
  BASE --from TS [--profile local|cloud] [--gate green|skipped] [--session ID]… [--plan STEM]…` writes `<features root>/<slug>/README.md`
  from `templates/plans/features/TEMPLATE.md` with the template's fence replaced by a
  filled one (`profile` then `gate` after `base` in `FENCE_KEY_ORDER`, each only when
  given; an unknown value of either — `KNOWN_PROFILES`, `KNOWN_GATE_RECORDS` — is
  refused), and refuses if the file exists — `feature-start.sh` runs it once, in
  the new checkout. `session-start <id>` prints that session's first transcript instant
  as a fence bound, UTC, **truncated (never rounded) to the millisecond**
  (`2026-10-05T22:05:29.123Z`, `.000` when the transcript has no fraction;
  `fence_instant`, `FENCE_INSTANT_TIMESPEC`), or nothing and exit 1 when no transcript
  carries the id (found as `set-window-from` finds one, through `routing.load_session_lines`:
  every copy of the session, so a later copy under another project directory never moves
  the instant to the move; `../self/features/cloud-claim-moved-cwd`);
  it reads no manifest, so the start calls it before `init`, for the `from` of a
  coordinator (self/features/execution-profiles, the start-instant ruling). Never later
  than the session's first line, and for a millisecond transcript exactly it — so
  `set-window-from "$(… session-start <id>)" --session <id>` passes its earlier-than-the-
  session refusal, which is NOT loosened; until issue #82 it printed the floor to the
  second, which that refusal turned away (self/features/session-start-precision). `get <key>` prints one scalar or JSON array from the **last** fenced JSON block,
  the one `capture_planning.py` reads — the same fence `plan-runner-roots.sh`'s
  `manifest_field` reads on the shell side with awk and `jq`, which is how
  `run-review.sh` gets `base` for `FEATURE_BASE` without a Python call. `set-window-to [TS] [--tighten|--replace]` replaces a `null` `to` bound with TS (default: now,
  UTC, `Z`) and touches nothing else in the file; a bound already set is left alone and
  reported, since a second stamp would move a boundary another manifest may chain to.
  There is one exception per side of the merge, and the two flags together are refused.
  **`--replace`, before it**: the bound on a feature's branch is provisional, so a bound
  already set is replaced in **either** direction, printing `session_window.to replaced:
  old -> new` — what `feature-capture.sh` runs on the branch, so a re-run after more work
  moves `to` later (`REPLACE_HELP`). **`--tighten`, after it**, and only ever inwards: it
  replaces a bound already set
  with an **earlier** instant, printing `session_window.to tightened: old -> new`, treats
  the same instant as a no-op (exit 0, nothing written) and **refuses a later one**,
  naming both bounds, with **exit 3** (`WIDEN_REFUSED_EXIT`). That code is the widen
  refusal's alone, and it is a contract with `feature-capture.sh --recapture`, which
  continues past exactly that one — the bound it declined to widen is the one already
  published — and refuses on every other non-zero, quoting what this printed. Deliberately
  not 2: argparse exits 2 on a usage error, and a capture reading a malformed invocation as
  a declined widen would record a merged feature whose window was still open. Both flags
  **refuse a bound at or before the fence's `from`** — an empty window, which
  `capture_planning.is_empty_window` drops from every other feature's claim set, leaving
  the feature owning nothing with only a WARN at the next capture to say so — as a plain
  exit 1, naming both, and skips the check when the fence carries no parseable `from`. It
  is unreachable from evidence (a branch-selected session starts at or after `from`, so a
  bound one second past its last instant is later than `from`) and guards the hand
  invocation the repair path invites. Instants, never strings — `to_instant` gives a bound the
  same reading `transcript.to_utc` does, since `18:00:00-04:00` sorts below `22:00:00Z`
  and is the same moment. `feature-capture.sh --recapture` is what passes `--tighten`: it
  is the repair path for a merged feature's `to`, and a widened bound would re-admit
  sessions a neighbouring feature's window may already have chained onto.
  `set-window-from <TS> --session <id>` is the **head's remedy**, and the only thing here
  that moves `from`. It moves that bound BACK, over an opening stretch the capture has
  disclosed as unclaimed, and prints `session_window.from moved back: old -> new`. Three
  refusals, each a plain **exit 1** — no code is reserved here, since nothing reads these
  the way `feature-capture.sh` reads `set-window-to --tighten`'s 3:
  an instant **earlier than the named session's own first timestamped instant** (a `from`
  before the session it is meant to cover claims no more of it and reaches back over
  whatever else ran then; the message names that instant); a **later** instant, since this
  command widens a claim backwards and *nothing* narrows a `from` — `set-window-to` moves
  `to`, and narrowing `from` would un-claim work a frozen record already counts, so the
  message says to edit the fence by hand if a recorded `from` is genuinely wrong; and a
  fence whose `from` is **null or unparseable**, there being no bound to move. The same
  instant is a no-op (exit 0), as with `set-window-to`, and on a feature that already has
  a `planning.json` the edit is applied and the output adds the **frozen-record note**
  (`print_frozen_note`, shared with the removers below): the fence is input to the next
  capture, and the frozen figure does not move until one runs — on the branch
  `feature-capture.sh`, after the merge `feature-capture.sh --recapture`. `capture_planning.py`'s "unclaimed by any
  feature" warning prints this command, filled in, as the head's second remedy.
  Two things about it are not visible from its imports. The session's transcript is found
  with `routing.load_session_lines` — a glob over every project directory, every copy merged,
  because the session a head belongs to is by definition one this feature did not launch —
  and the **import direction is the point**: `routing` imports `pricing`, `roots` and
  `transcript` and nothing else, so it cannot close a cycle, while `capture_planning` is
  the module that READS this fence on every capture and must never be imported by its
  writer. And the already-captured note is read straight off `planning.json`
  (`captured_at_of`) rather than through `capture_planning.prior_capture`, for that same
  reason.
  `set-plans <stem>...` replaces the manifest's `plans[]` with the given stems, in the order given, and refuses a stem that is not `NN-name-MODEL` — a sentinel is never a plan.
  `pin-session <id>` appends one session id to the fence's `sessions[]`, prints the new
  list, treats an id already there as a no-op (exit 0, nothing written) and refuses an
  empty one (exit 1). Nothing else in the file moves. It is the remedy
  `feature-close.sh` names when the feature's router built it unpinned
  (`routing.unpinned_builder`, `../self/features/router-built-pin/`), and it is a script
  so that nobody has to edit the fence by hand. The manifest is one of `COST_FILES`, so
  the dirty `README.md` it leaves passes the close's stray check on the re-run, and the
  capture commits it.
  `pin-subagent <agent-id>` is its twin for the fence's `subagents[]`, and **the only
  sanctioned writer of that list**: same output (`subagents = [...]`, or `subagents
  already pins <id>` with nothing written), same exit codes. It refuses, exit 1 with the
  file untouched, an empty id, one still carrying the transcript filename's `agent-`
  prefix (naming the bare id to pin instead), and anything else that is not 17 lowercase
  hex characters (`AGENT_ID_RE`) — the shape of every `agentId` Claude Code has written
  and every id `capture_planning.py --list-subagents` prints, so a session UUID, a
  truncated column or the template's `<agent-id>` placeholder is refused rather than
  pinned as an id that matches nothing. It does **not** look at other manifests: a
  delegate another feature already claims is judged by the capture (the two-manifest
  warning, and the claims ledger's double-claim refusal across repos). It is how a
  coordinator launched outside the feature's worktree claims a delegate it spawned
  (`../LIFECYCLE.md` rule 1, `../ORCHESTRATION.md` → "Coordinator shapes"), and the command
  `feature-capture.sh`'s unclaimed-delegate warning prints. Asserted by
  `self/tests/manifest-pin-subagent.sh`, and end to end by `feature-lifecycle.sh` C2f–C2i.
  Its id check is `agent_id_refusal`, the one every agent-id command calls.
  **The three removers** (`../self/features/unpin-and-yield/`) are the writers' exact
  inverses, same argument order: `unpin-session <id>` is `pin-session`'s, taking one id out
  of `sessions[]`; `unpin-subagent <agent-id>` is `pin-subagent`'s, out of `subagents[]`;
  `unexclude-subagent <agent-id>` takes one out of `exclude_subagents[]`, the list with no
  writer (hand-written before the yield rule made it unnecessary). Each prints the new list
  in its twin's shape (`sessions = [...]`, `subagents = [...]`, `exclude_subagents =
  [...]`), exit 0; an id the list does not hold — or a fence without the key — is a no-op,
  exit 0, nothing written, `<key> does not hold <id>`; an empty id is refused, exit 1, and
  the two agent-id removers refuse exactly what `pin-subagent` refuses, by the same
  `agent_id_refusal`. **Only that one list value moves** (`remove_from_fence`): it is
  rewritten in place as a compact one-line list (`FENCE_LIST_VALUE_RE`) rather than
  re-rendering the fence, so a hand-written fence keeps every other byte, and on one in
  `render_fence`'s shape pin-then-unpin is byte-identical; the edit is parsed back and must
  equal the old fence less the id, or nothing is written (exit 1). On a captured feature
  they print the frozen-record note. The dirty manifest passes the stray check as a
  `COST_FILES` entry, as `pin-session`'s does. How a pin written in error comes out without
  a hand edit — the humanNetworkMap wave router's, for one. Asserted by
  `self/tests/manifest-unpin.sh`.
  `allow-unclaimed <reason>` writes the fence's `allow_unclaimed` — why a close went ahead
  with no session or delegate claimed for the build — replacing one already there and
  refusing an empty reason (exit 1); `feature-close.sh --allow-unclaimed` is its caller,
  after `capture_planning.py --claim-check` stopped, and the manifest it dirties is a cost
  record. The same `pin-subagent` code path, `cmd_pin_subagent`, is what the capture's
  auto-claim calls in-process — this module still imports nothing from `capture_planning`.
  Asserted by `self/tests/delegate-cost-claims.sh`.
  `claimed` prints the sessions and subagents `planning.json` holds, each with how it was
  selected and where it was launched, plus the total — what `feature-capture.sh` shows the
  human before the number is quoted. The fence it writes is
  `{ slug, method, plans[], branches[], base, session_window{from,to}, exclude_sessions[],
  exclude_subagents[], sessions[], subagents[], allow_unclaimed? }`, one key per line in that order with
  compact values — the shape every hand-written manifest in both corpora already has, so a
  diff after `init` or `set-window-to` shows the change and nothing else. `method` is one
  of `plans`, `direct`, `hand`. Depends on `TEMPLATE.md` still carrying a fenced JSON block to
  replace, and on `roots.features_root` for where the file goes.
  **The orchestration scope** (`../self/features/orchestration-records/`):
  `manifest.py [--self] --orchestration <slug> <subcommand>` — `--orchestration` is the **first**
  word (after an optional `--self`), which is what selects it (after a slug it is `init`'s
  flag, below) — edits
  `plans/orchestrations/<slug>/README.md` (`self/orchestrations/<slug>/README.md` under
  `--self`; refused, exit 1, by `roots.record_refusal` as for `report.py` above, and the three
  writing subcommands by `roots.record_write_refusal`, which adds `--self` from a vendored copy;
  `get` is a read and still reads a shipped record there),
  a different file from a feature manifest, through
  the same last-fence reader. Four subcommands, the feature ones untouched: `get <key>`
  (a scalar or JSON from the record's fence, dotted path, empty when absent);
  `add-feature repo=R slug=S [session=ID] [branch=B] [pr=URL] [report=PATH]`, which
  appends the entry and **replaces in place** one with the same repo *and* slug (same slug
  in two repos are two entries; unset fields are null), printing `added` or `replaced`;
  `set-feature repo=R slug=S key=value…`, changing named fields of one entry (`null` or an
  empty value clears a field; a key outside `repo, slug, session, branch, pr, report`, and
  an entry that is not there, are refused, exit 1); and `set-window-to <instant|now>`,
  stamping `session_window.to` in either direction but refusing one not after `from`.
  The fence is rewritten one top-level key per line with `features` one entry per line
  (`render_orchestration_fence`), in `ORCH_KEY_ORDER` — `slug, kind, session, agent_tooling,
  session_window, features`, `kind` written only when the record has one. **`init --orchestration <slug>`** writes the feature
  manifest's optional `orchestration` key (after `gate` in `FENCE_KEY_ORDER`), refusing a
  slug that fails the lifecycle's pattern; `get orchestration` reads it.

## JSON artifacts

Usage, planning, and report artifacts (`usage.json`, `planning.json`, `report.json` / `report.md`) written under `plans/features/<slug>/` by the scripts above, plus the manifest fence they all key off.

- The **feature manifest's fence** — the last fenced JSON block in
  `plans/features/<slug>/README.md`:
  `{ slug, method, plans[], branches[], base, profile?, gate?, orchestration?,
  session_window{from,to}, exclude_sessions[], exclude_subagents[], sessions[], subagents[],
  allow_unclaimed? }`. `allow_unclaimed` is written by `manifest.py allow-unclaimed` for
  `feature-close.sh --allow-unclaimed "<reason>"`, and the capture copies it into
  `planning.json`. Written by
  `manifest.py` on behalf of `feature-start.sh` (`init`) and `feature-capture.sh`
  (`set-window-to`: `--replace` on the branch, `--tighten` under `--recapture` after the
  merge; the bound comes from
  `capture_planning.py --last-branch-instant`, not from the wall clock), and by a
  coordinator through `pin-session` / `pin-subagent` for `sessions` / `subagents` (taken
  out again by `unpin-session` / `unpin-subagent`, and `exclude_subagents` entries by
  `unexclude-subagent` — no command adds one); read by
  `capture_planning.py` (`branches`, `session_window`,
  `exclude_sessions`, `exclude_subagents`, `sessions`, `subagents`),
  by `report.py` (`method`, `plans`, `profile`, `gate`) and by `run-review.sh` (`base`, through
  `plan-runner-roots.sh`'s `manifest_field`). `profile` is `"local"` or `"cloud"` — where
  `feature-start.sh` ran, as `env-profile.sh` decided (`init --profile`) — and is absent
  from every manifest started before it, which every reader takes as "not recorded",
  never as `local`; `check-plans.sh` has no check about it and accepts it. `gate` is
  `"green"` when the start's base gate ran and was green, `"skipped"` under `--no-gate`
  or with no gate script to run (`init --gate`; self/DESIGN-2026-10-05-cloud-execution.md
  §7), under the same rules: absent means "not recorded", and `check-plans.sh` accepts it
  with no check of its own (self/features/execution-profiles/NOTES.md ruling 10). `branches[0]`
  is the slug locally and the session's assigned branch in a cloud container, and
  `session_window.from` is the start's clock — or, when the session that ran the start is
  the feature's coordinator (launched on the feature's branch, or any cloud start, one that
  cut its branch with `--branch` from the base or a detached HEAD included:
  self/features/cloud-branch-window-from), that session's first transcript instant
  truncated to the millisecond (`session-start`). The capture claims that session's lines
  from before the branch existed, which carry the base's `gitBranch`, with the rest:
  `capture_planning.py` matches a session by any line's branch and selects it by its first
  instant. Every reader of a bound parses
  it as an instant, so a fractional `from` orders correctly against a whole-second `to`.
  `method` is `"plans"` (or absent),
  `"direct"`, or `"hand"` — the last two say the transcripts in `planning.json` are the
  build rather than the planning. `base` is the branch the feature branched from, which
  becomes `FEATURE_BASE` and the PR's base. `sessions` are session ids claimed outright,
  the top-level twin of `subagents`. `agentTooling/AGENT_PLANS.md` → "The feature
  manifest" is the authoring guide; this is the field list the scripts here depend on.
- `usage.json` — `{ plan, model, outcome, session_id, result_event, subtype, is_error, num_turns,
  duration_ms, total_cost_usd, usage{input_tokens,cache_creation_input_tokens,
  cache_read_input_tokens,output_tokens}, model_usage{<modelId>:{...}},
  permission_denials, tool_counts{<ToolName>:<int>}, files_edited[repo-relative
  paths], edit_count, attempts[{session_id,outcome,total_cost_usd,num_turns,
  duration_ms,recovered_cost_usd,recovered_duration_s,recovered_tokens{<modelId>:{input,
  output,cache_read,cache_creation_5m,cache_creation_1h}},recovered_from,recovered_at,
  rates_applied{<modelId>:{model,input,output,cache_read,cache_creation_5m,
  cache_creation_1h,tier,from,source}|null},recovered_is_partial,unpriced_models[]}],
  recovered_cost_usd, recovered_duration_s }` — sidecar to a plan's `.md`, written by the runner
  (`finalize_plan`) or backfilled by `backfill_usage.py`; both produce the identical
  shape. Each `rates_applied` value is `pricing.RatesApplied` (see `pricing.py` above;
  `from`/`source` are absent on attempts recovered before litellm-pricing; `source:
  "litellm-live"` marks a model priced by the live fallback, which `recover_attempts.py`'s
  summary names on a `live:` line and `report.py` names in its `warnings[]`).
  `attempts[]` holds one record per `claude -p` invocation, oldest first — a resumed
  plan has several, each with its own session id (see `RUNNER.md` → "How resume
  works"). `num_turns`, `duration_ms`, `total_cost_usd`, `usage{}`,
  `permission_denials`, `tool_counts`, `files_edited` and `edit_count` are **sums or
  unions across every attempt**; `session_id`, `outcome`, `result_event`, `subtype`,
  `is_error` and
  `model_usage` describe only the **latest**.
  **`result_event`** is `"seen"` or `"missing"`: whether that attempt's captured stream
  carried a `type: "result"` event at all. Every CLI-reported figure above comes from
  that event, so `"missing"` is what makes the nulls beside it mean *unmeasured* rather
  than *free*. It is a separate fact from `outcome`, which is computed from the exit code
  and says what the plan DID — a run can exit 0, finish its work and open its PR while
  its stream loses the result event (cause unknown, `self/BACKLOG.md`), and that sidecar
  reads `outcome: "complete"` with `result_event: "missing"`. **Anything deciding "is
  this priced" reads `result_event` and the null cost, never `outcome`**: reading a $0
  off `outcome: "complete"` is exactly how three merged reviews were recorded as free and
  the zero committed. Absent on every sidecar written before the field existed, which is
  not the same as `"missing"` — `report.py`'s `unpriced_reason` says "cause not recorded"
  for those rather than guessing. Written by `write_usage_sidecar`
  (`plan-runner-lib.sh`) and, always as `"seen"`, by `backfill_usage.py`, which returns
  early on a stream that has no result event. An attempt with `total_cost_usd: null`
  is one that reached no `result` event — killed before it could write one, or finished
  while its stream lost it: the CLI never learned its
  cost, but `recover_attempts.py` can still price it from its session transcript and
  write `recovered_cost_usd` (plus `recovered_tokens`/`recovered_from`/`recovered_at`/
  `rates_applied`) onto the same attempt — `total_cost_usd` itself is left `null`
  forever, so a measured figure and a recovered one stay distinguishable. If the
  session's transcript contains a model absent from `rates_history.json`, that model's
  tokens are excluded from `recovered_cost_usd` rather than coerced to a silent 0 (the
  rule `pricing.py` states and `capture_planning.py` already follows): the attempt
  instead carries `unpriced_models` (the excluded model ids) and
  `recovered_is_partial: true`, and `recover_attempts.py` prints the same information
  in its summary line so a partial figure isn't discoverable only by opening the JSON.
  **`recovered_duration_s`** is the same recovery's answer to the null `duration_ms`
  beside that null cost: the seconds between the transcript's first and last timestamped
  lines. It is a **lower bound**, never a measurement — the span includes the model's own
  waiting and excludes whatever the runner did around the call — and `duration_ms` stays
  null forever so the two cannot be confused. A transcript with fewer than two
  timestamped lines yields no key at all rather than `0.0`.
  The
  top-level `recovered_cost_usd` is the sum over the sidecar's recovered attempts and
  is absent until `recover_attempts.py` has run — and dropped again by
  `write_usage_sidecar`'s fixed-key rebuild on a resumed plan's later write, which is
  why `report.py` reads the durable `attempts[]` figures instead; see its entry above
  for the three-bucket rule. The top-level `recovered_duration_s` is the same sum for the
  spans, with the same caveat, and is written only when some attempt has one.
  Sidecars written before attempt-tracking landed have no `attempts` key at all, so
  consumers read the top-level `session_id` as well.
- `planning.json` — `{ slug, captured_at, carried_from?, manifest_branches[], sessions[{session_id,
  git_branch,selected_by,cwd,date,started_at,ended_at,duration_s,carried_from?,also_claimed_by[]?,
  share_basis[]?,session_cost_usd?,session_duration_s?,unclaimed_usd?,
  unclaimed_duration_s?}],
  subagents[{agent_id,
  parent_session_id,date,started_at,ended_at,duration_s,selected_by,cross_repo,carried_from?}],
  open_claimants[],
  excluded_session_ids[], excluded_agent_ids[], yielded_agent_ids[{agent_id,to}],
  priced[{session_id,agent_id,model,is_sidechain,date,
  duration_s,tokens{input,output,cache_read,cache_creation_5m,cache_creation_1h},
  cost_usd,rates_applied{model,input,output,cache_read,cache_creation_5m,
  cache_creation_1h,tier,from,source},share?,full_cost_usd?,shared_with[]?}],
  cost_usd{main,sidechain,subagents,total,total_is_partial},
  duration_s{sessions,subagents,entries_without_duration[]}, rates_source,
  warnings[], allow_unclaimed? }` — a feature's frozen planning-phase cost and time, written by
  `capture_planning.py`. `allow_unclaimed` is the reason a close went ahead with no session
  or delegate claimed for the build, copied from the manifest's fence; `report.py` prints
  it as a warning. `cost_usd` and `rates_applied` are computed once at capture
  time; `report.py` (plan 56) only reads and sums these dollar figures, never
  recomputes them. `rates_applied` is `pricing.RatesApplied` (records captured before
  litellm-pricing carry no `from`/`source`); a row whose `source` is `"litellm-live"` was
  priced by `pricing.py`'s live fallback, and `warnings[]` then carries one
  `pricing.live_price_warning` line naming every such model, which `report.py` repeats
  (`live_priced_models`, which also reads recovered attempts' `rates_applied`); `rates_source` is
  `"agentTooling/analysis/rates_history.json checked=<date>"` (older records name
  `pricing.py RATES_VERIFIED=<date>`). `duration_s` is a span in whole seconds (first to last transcript
  instant), summed separately over sessions and subagents; an entry carried forward
  from a capture that predates the field has none and is named in
  `entries_without_duration`, so the sums are then lower bounds.
  `excluded_agent_ids` are the delegates the manifest's legacy `exclude_subagents` kept off
  the parent route; `yielded_agent_ids` (sorted by `agent_id`, present always and `[]` when
  none — a record without the key predates the rule, and `report.py` reads neither) are the
  parent-selected delegates left to the feature that pins them, `to` being that feature's
  `<repo_name>/<slug>` (the capture's entry above, "yields").
  A session entry's `selected_by` is `"branch"` or `"pinned"` — which of the two routes
  claimed it (the manifest's `branches` plus `session_window`, or its `sessions` pin) —
  and `also_claimed_by` is `["<repo>/<slug>", …]` for the other features the claims
  ledger records as counting this same session — present only when there are any, so an
  ordinary feature's file is unchanged, and never a refusal: a coordinator legitimately
  spans features, and it is `share_basis` (below), not `also_claimed_by` itself, that
  apportions its cost. It is also the one field a
  *frozen* record can still gain: `--all` refreshes it from the ledger without opening a
  transcript or touching another key, which is how a feature closed before the sharer
  existed comes to say so (see the capture's entry above).
  **A shared session's entry carries the split too.** `share_basis` is the claims the
  split used — `{feature, from, to, source, open?, provisional_to?}` per claim, `source`
  one of `"self"|"manifest"|"ledger"` — so the number can be re-derived rather than taken
  on faith. `open` and `provisional_to` are present together, and only on a claim whose
  feature had not been captured yet: its manifest said `to: null`, and the `to` the split
  actually used is the bound `build_claimant_index` derived from that feature's own
  branch evidence (`last_branch_instant`), repeated under `provisional_to` so a reader can
  see it was derived here rather than stamped by that feature's close. The top-level
  `open_claimants[]` lists those features as `["<repo>/<slug>", …]`, sorted, `[]` when
  none — the record saying on its face which of its bounds are provisional. Together they
  are what `annotate_corpus` re-reads at every later capture: when that claimant's close
  has since stamped a different `to`, the share frozen here was computed against the older
  bound and a WARN on stderr names the record and `--recapture`. `session_cost_usd` and `session_duration_s` are the session's own undivided
  cost and span; `unclaimed_usd` and `unclaimed_duration_s` are what no claimant owns —
  the tail past every claimant's `to`, any gap between two windows, and the opening
  stretch further before the earliest `from` than `head_bound` allows — each present only
  when its own quantity is non-zero. The head is not broken out into a field of its own;
  the "unclaimed by any feature" warning is where the two are told apart, because their
  remedies differ. `duration_s` on such an entry is this feature's own
  share of the span, from the same split `share_basis` records — not the whole
  session — while `started_at`/`ended_at` stay the transcript's own first and last
  instants regardless, since only `duration_s` is apportioned. On `priced[]`, a row
  split across more than one claimant carries `share` (one over the claimant count) and
  `shared_with` (the other claimants), with `full_cost_usd` the row's own undivided cost
  before the split — `cost_usd` is already this feature's divided share, so every
  existing sum downstream needs no adjustment. All four session-level fields and all
  three `priced[]` fields are absent together on a session with one claimant, which is
  priced and timed exactly as it always was.
  `cwd` is the directory that
  session was launched in, the fact the whole naming
  rule turns on (`../LIFECYCLE.md`): it is what says whether a session is claimable from
  this checkout at all, and it is `null` only for an entry carried forward from a
  capture that predates the field. `subagents[]` carries its own `selected_by`,
  `"parent"` or `"pinned"`, and no `cwd` — a delegate inherits its parent's.
  **`carried_from`, on a session, a subagent or a `priced[]` row, is the `captured_at` of
  the capture that ORIGINALLY priced it**: the row was kept from the committed record
  because this scan could not reach its transcript (the capture's entry above, "merges
  into the committed record"), and a row carried through several captures keeps its
  first stamp, so the date is provenance rather than the last time it was copied. The
  top-level `carried_from` is the **earliest** of the rows' stamps — the date the oldest
  part of the figure was measured — present only when some row is carried, so a record
  every row of which this scan re-priced has no such key anywhere. `report.py` turns the
  rows into its one `carried` line (its entry below).
- `report.json` — `{ slug, generated_at, cost{method,planning,implementer,build,verify,review,total,
  planning_pct,build_pct,verify_pct,review_pct,cost_per_plan,cost_per_file,total_is_partial,
  missing_usage_plans[],unpriced_plans[{plan,queue,reason,recovery}],
  multi_sidecar_stems[{plan,queue,count}],skipped_plans[],orphan_usage_plans[],recovered,
  unrecoverable_attempts[{plan,
  session_id}],partially_recovered_attempts[{plan,session_id}],
  shared_sessions[{session_id,cost_usd,session_cost_usd?,also_claimed_by[]}]}, time{method,
  planning_sessions_s,planning_subagents_s,planning_s,implementer_s,tests_s?,
  direct_build_s?,gate_s?,build_s,verify_s,review_s,
  executor_s,total_s,total_is_partial,
  missing_duration_plans[{plan,queue,reason,unmeasured_attempts[],attempt_count}],
  recovered_duration_plans[{plan,queue,reason,recovered_s,measured_attempts,
  recovered_attempts}],wall_clock{first_at,
  last_at,batch_span_s,batch_runs,batch_runs_s,passes_s{auto,verify,review},gates_s,
  gate_runs,plans_s,plan_runs,pr_opened_at,pr_url} | null},
  rounds[{round,build_usd,build_min,verify_usd,verify_min,review_usd,review_min,
  review_plan,verdict,escalations_file}], rounds_unpartitioned[{bucket,reason}]?,
  planning_cost_split{
  sessions,subagents}, cold_start_tax_tokens,
  model_fit[{model,plan_count,total_turns,total_cost_usd,total_duration_s,flags[]}], churn[{plan,
  edit_count,files_edited,churn_ratio}], plan_length_vs_loc[{plan,plan_md_lines,
  loc_changed | "not computed: streams unavailable"}], re_hunting[{target,tool,plans[]}] | "not computed: streams
  unavailable", plan_drift[{plan,edited_not_listed[],listed_not_edited[]}],
  edit_overlap[{file,earlier_plan,later_plan,overlap_chars}] | "not computed: streams
  unavailable", warnings[], profile?, gate?, carried{rows,captured_at[]}? }` — a feature's cost roll-up and waste tripwires, written
  by `report.py`. `profile` is the manifest fence's `profile` (`local` or `cloud`, where
  the start ran) and `gate` its `gate` (`green` or `skipped`), each present only when the
  fence has it, so a feature started before the key reports byte-identically; `report.md`
  shows them as `Profile: …` and `Gate: …` lines under Generated. `carried` is present
  only when `planning.json` holds rows marked `carried_from` (sessions, subagents or
  `priced[]` rows this capture could not re-price and kept from the committed record):
  `rows` counts the session and subagent entries so marked and `captured_at[]` is the
  sorted set of their stamps, and `report.md` and the run's stdout each carry one line
  under the Cost table saying how many rows were carried from which capture date(s) — so
  a reader sees the planning figure is a chain across captures (across containers, in the
  cloud) rather than one scan's measurement. Every figure comes from a `usage.json` or `planning.json` already on
  disk — summed or divided, never repriced. The three stream-derived values
  (`loc_changed`, `re_hunting`, `edit_overlap`) are the exception. They come from
  `.stream.jsonl` while it exists and are carried from this same file once it does not,
  so `not computed: streams unavailable` means that no stream and no earlier computed
  value was ever available, not that the worktree was pruned. `total_is_partial` is set when any manifest
  plan has no `usage.json`, any loaded plan has no `total_cost_usd`, any attempt of one
  — live or from a prior sidecar — has neither a reported nor a recovered cost, or
  `planning.json`
  is itself partial; both renderings mark such a total `(partial)`, because a roll-up
  missing an input is still a number and otherwise reads as a complete one.
  `report.md` is the human-readable rendering of this same data, with no independent
  numbers of its own.
  `time.tests_s` / `time.direct_build_s` / `time.gate_s` are **present only** for a
  `method: direct` feature whose `timing.jsonl` carries `checkpoint` events (see that
  entry below); each is seconds or `null`, and a report without them is byte-identical
  to one written before they existed. They render as indented sub-rows under the Time
  table's "build: implementer", carrying minutes and no dollars — the implementer's
  transcript is priced as one span and nothing divides its cost the way the instants
  divide its minutes.
  `rounds[]` is one row per round of the feature, ascending, in the field order above,
  and `rounds_unpartitioned[]` names each column whose figure could not be divided by
  round, with the reason its footnote prints. Both are read with a `[]` default like
  every key added after the fact — no `report.json` written before them carries either,
  and a re-render of one must not raise — and `rounds_unpartitioned` is written **only**
  when something is marked, so a report whose every figure has a round is byte-identical
  to one written before these keys existed. Every figure in a row is the Cost or Time
  table's own, partitioned; the `report.py` entry above has the partition rules, the
  stamp keys they depend on, and `--rounds-md`, which renders these same rows on their
  own for a PR body.
  `cost.unpriced_plans[]` names every manifest plan that RAN and carries no
  `total_cost_usd` — `[{plan, queue, reason, recovery}]`, read with a `[]` default like
  every key added after the fact. `queue` is the `auto`/`verify`/`review` segment, i.e.
  which cost bucket the missing figure belongs to; `reason` is `no result event`,
  `killed`, or `no cost reported, cause not recorded` for a sidecar written before
  `result_event` existed, and comes from that field and never from `outcome`; `recovery`
  is `recovered $X from transcript` or `transcript not found`, and since
  `feature-capture.sh` runs `recover_attempts.py --for <slug>` immediately before the
  report, the latter means the transcript is gone rather than that recovery has yet to
  run. It exists so **no bucket ever prints a bare `$0.0000` for work that happened**:
  the cost line `feature-capture.sh` shows before it commits renders a bucket holding one
  of these as `review $0.0000 (0.0%, unpriced: 01-review-opus — no result event,
  transcript not found)`, and `report.md` **marks the bucket's own cell** — the review
  row reads `| review | $0.0000 † | 0.0% |` with a footnote directly under the table,
  `† review: unpriced 01-review-opus — no result event, transcript not found`. The mark
  goes in the cell rather than in a paragraph below the table because the figure a
  reader quotes is the cell; the **Unpriced plans** paragraph that used to sit there is
  replaced by the footnote, not joined by it. A bucket that genuinely cost nothing stays
  unmarked, and an entry whose `queue` is unreadable gets a `no queue` footnote and
  marks no row, so it is never lost with its row. Distinct
  from `cost.unrecoverable_attempts[]`, which is one *attempt* of an otherwise priced
  plan; a plan can appear in both. Every entry also sets `total_is_partial`, through
  `priced_without_cost`.
  `cost.multi_sidecar_stems[]` names every manifest plan with more than one
  `usage.json` under this feature — `[{plan, queue, count}]`, the live sidecar plus the
  priors the index outranked, `queue` being the LIVE one's since that is the file every
  other figure is read from. `find_orphan_usage` cannot see a same-stem twin (the stem
  IS listed, so it is not an orphan) and the roll-in warning is per plan rather than a
  list, so a corpus with a hand-copied or mis-filed sidecar looked identical to a clean
  one. `report.md` prints one line under the Cost table naming them, absent entirely
  when every stem has exactly one sidecar.
  **A plan's minutes are the sum over its ATTEMPTS, walked exactly as its dollars are**
  (`attempt_copies`, shared by both roll-ups): for each attempt, keyed by `session_id`,
  the live sidecar's copy before any prior one, the first copy carrying `duration_ms`
  gives a *measured* figure, else the first carrying `recovered_duration_s` gives a
  *recovered* one, else that attempt is *unmeasured*. Before this the time roll-up summed
  `attempts[].duration_ms` off the live file alone, so a resumed plan whose first attempt
  was killed and whose second completed reported the second's minutes as the whole, read
  no prior sidecar, and sat in neither list below.
  `time.missing_duration_plans[]` is the Time table's counterpart to
  `cost.unpriced_plans[]`, in the same `{plan, queue, reason}` shape plus
  `unmeasured_attempts[]` (1-based attempt numbers) and `attempt_count` — it was a bare
  list of stems, which could say which plan was missing but not which bucket's minutes to
  distrust, why, or how much of the figure was affected. `reason` comes from the same
  `result_event` field `cost.unpriced_plans[]`'s does and has the same three branches,
  worded about the minutes: `no result event`, `killed`, or `no duration reported, cause
  not recorded`. The Time table marks and footnotes a bucket exactly as the Cost table
  does (`† review: no duration for 01-review-opus — no result event; attempt 2 of 2
  unmeasured`), so a review row that used to print a bare `0.0` beside real dollars now
  names the plan and the attempt. A plan lands here whenever **any** of its attempts
  carries neither figure, however many of the rest were measured — the attempts that were
  still contribute their seconds, since a sum short by one attempt is nearer the truth
  than a zero as long as the mark says so.
  A plan none of whose attempts is unmeasured but at least one of which was bounded from
  its transcript — the session survived **and carries at least two timestamped lines**,
  so `recover_attempts.py` could bound it — goes to
  `time.recovered_duration_plans[]` instead: the same `{plan, queue, reason}` shape plus
  `recovered_s` (the part of the cell that is a bound, not the whole cell),
  `measured_attempts` and `recovered_attempts`. It is never in both lists. That list marks
  its bucket with `‡` rather than `†` and footnotes it as `‡ review: recovered 450.0s for
  01-review-opus — no result event; 1 of 2 attempts recovered from transcript —
  transcript span, a lower bound`. One mark per
  meaning: `†` is a bucket with no figure at all, `‡` a bucket whose figure is a lower
  bound. **A cell holding both a measurement and a recovered span is one figure carrying
  `‡`** — a sum with a lower-bound term is a lower bound. A bucket holding one plan of
  each kind carries both marks and one footnote line each, and
  the paragraph under the footnotes explains only the marks actually used.
  Both entry shapes are read with `.get` at render time, so a `report.json` written
  before the attempt counts existed renders without the clause rather than raising.
  `cost.skipped_plans[]` names the manifest plans the runner filed **without running**
  (`skip_level_verify`, `plan-runner-lib.sh`: a level whose gate came back green does
  not owe its level-verify, so the plan goes to `verify/complete/` with a one-line
  `.progress.md` and no `usage.json`). They are deliberately kept out of
  `missing_usage_plans` and out of `total_is_partial`: nothing ran, nothing was billed,
  and nothing is absent. Detected from the progress log's first line
  (`report.build_skipped_index`), which is the only marker on disk — read with a `[]`
  default, like every key added after the fact.
  **`cost.review`/`cost.review_pct` are read with a `0.0` default,
  never indexed** — every `report.json` written before the review queue existed lacks
  both keys, and `--all`'s whole job is ranking those historical features beside new
  ones. A feature that ran no review pass legitimately reports `0.0`.
  `cost.recovered`/`cost.unrecoverable_attempts[]`/`cost.partially_recovered_attempts[]`
  follow the same precedent, read with a `0.0`/`[]`/`[]` default: every `report.json`
  written before `recover_attempts.py` existed lacks all three. An attempt with
  `total_cost_usd: null` (the CLI never reported a cost) falls into one of three
  buckets: recovered (`recovered_cost_usd` present, `recovered_is_partial` absent — the
  whole session transcript priced cleanly, folded into `cost.build`/`cost.verify`/
  `cost.review` and counted separately in `cost.recovered`), partially recovered
  (`recovered_cost_usd` present but `recovered_is_partial: true` — at least one model in
  the transcript is absent from `rates_history.json`, so the recovered figure covers only the
  priced portion; still folded into the queue bucket and `cost.recovered`, but named in
  `cost.partially_recovered_attempts[]`), or unrecoverable (`recovered_cost_usd` absent
  too — recovery has not run over the feature, or it ran and the transcript had already
  aged out; named in `cost.unrecoverable_attempts[]`). The partially-recovered and
  unrecoverable buckets both set `total_is_partial`; `cost.unrecoverable_attempts[]` and
  `cost.partially_recovered_attempts[]` each name exactly those `{plan, session_id}`
  pairs.
  `cost.shared_sessions[]` and `time.recovered_duration_plans[]` are read with a `[]`
  default for the same reason as every key added after the fact — no `report.json`
  written before them carries either, and a re-render of one must not raise.
  `cost.shared_sessions[]` names each session another feature also counts
  (`{session_id, cost_usd, session_cost_usd?, also_claimed_by}`, the dollars being that
  session's own `priced[]` rows — this feature's share of them on a split session — its
  delegates excluded, and `session_cost_usd` the session's own **undivided** cost read
  off the entry, absent on a record frozen before the split) and marks no
  row: the figure is correct for this feature, and what the line under the Cost table
  adds is the session's split — the claimants' shares sum to its own cost, so summing
  several features' totals now counts it once, not once per feature; a record with no
  `session_cost_usd` is still counted in full there too, as before.
  `time.recovered_duration_plans[]` names each plan whose
  minutes are a recovered transcript span (`{plan, queue, reason, recovered_s}`); its
  bucket carries `‡` and its own footnote, it is never also in
  `missing_duration_plans[]`, and it keeps `time.total_is_partial` true because a span is
  a lower bound rather than the executor's wall clock.

- the orchestration record's fence (`plans/orchestrations/<slug>/README.md`, or
  `self/orchestrations/<slug>/README.md` for agentTooling's own, the last
  ```` ```json ```` block) — `{ slug, kind?, session, agent_tooling, session_window{from,to},
  features[{repo,slug,session,branch,pr,report}] }`. `kind` is present only on a
  coordinator record, `"coordinator"` (`orchestration-start.sh --coordinator`): then
  `session` is the coordinator's, the record is no role, and `report` may be relative to the
  feature's own repository (priced with `report.py --checkout`). `session` is the orchestrator's session
  id; `agent_tooling` the full commit id of the checkout it ran under, or null (a vendored
  copy has no `.git` to ask); `session_window.to` is null until
  `manifest.py --orchestration <slug> set-window-to`. A feature entry's `repo` is the
  repository name as its origin names it, `session` the implementer's session id or null,
  `report` that feature's `report.json` path relative to the record's own repo root, or relative
  to its own repository when it lives in another (priced only under `report.py --checkout`),
  or null. Written by `orchestration-start.sh` and `manifest.py
  --orchestration`; read by `orchestration_capture.py` and `report.py --orchestration`.
- an orchestration's `planning.json` (`plans/orchestrations/<slug>/planning.json`, or
  `self/orchestrations/<slug>/planning.json` under `--self`) — `{ slug,
  captured_at, orchestration: true, kind, agent_tooling, session_window{from,to},
  subagents_not_priced[]?, sessions[{session_id,
  git_branch,selected_by:"orchestration",cwd,date,started_at,ended_at,duration_s}],
  subagents[{agent_id,parent_session_id,date,started_at,ended_at,duration_s,selected_by,
  cross_repo}], priced[{session_id,agent_id,model,is_sidechain,date,tokens,cost_usd,
  rates_applied}], cost_usd{main,sidechain,subagents,total,total_is_partial},
  duration_s{sessions,subagents,entries_without_duration[]}, rates_source, warnings[] }`.
  **Where it differs from a feature's `planning.json`** (above): it carries `orchestration`,
  `agent_tooling` and `session_window` where a feature's carries `manifest_branches`,
  `manifest_subagents`, `open_claimants`, `excluded_*` and `yielded_agent_ids`; its entries
  have no `share_basis`, `also_claimed_by` or `carried_from` and its `priced[]` rows no
  `duration_s`, `share` or `shared_with` (nothing else claims the orchestrator's session, and
  a capture is a whole re-pricing); and `selected_by` is `"orchestration"`. `cost_usd.total`
  is the key `report.py` reads from both. `kind` is `"orchestrator"` or `"coordinator"`;
  `subagents_not_priced` (agent ids) is present only on a coordinator's, listing every
  delegate with an in-window response that it left to the features (`subagents` then holds
  only its own `feature: none` delegates no feature claims).
- an orchestration's `report.json` — `{ slug, kind, generated_at, session, agent_tooling,
  agent_tooling_short, session_window{from,to}, features[{repo,slug,pr,total_usd,
  unpriced_reason}], overhead{usd,unpriced_reason,total_is_partial}, features_total_usd,
  priced_count, unpriced_count, group_total_usd, overhead_pct }` — for each feature exactly
  one of `total_usd` and `unpriced_reason` is null; `group_total_usd` excludes unpriced
  features; `overhead_pct` is null when there is no overhead or the total is zero.
- `timing.jsonl` — one JSON object per line, `{ at, event, ...detail }`, appended by the
  runners (`stamp_timing`, `plan-runner-roots.sh`) as a batch runs: `batch_start`/
  `batch_end{rc}`, `pass_start`/`pass_end{queue,reason,round}`, `plan_start`/
  `plan_end{plan,queue,rc,round}` — and on a **review** plan's `plan_end` alone,
  `verdict` (`clean`/`escalated`/`unreadable`) and `head` (the sha that review judged),
  stamped by `run-review.sh` —
  `gate_start`/`gate_end{level,rc,green,regate?}`, `pr_opened{rc,url}`, plus
  `checkpoint{status,round}` appended by hand. `at`
  is UTC to the second; every detail value is a string.
  **`round`** is the number of review plans in `<features>/<slug>/review/complete/` plus
  one — computed once when a runner pass starts and held for every event of that pass
  (`TIMING_ROUND`), and freshly at each by-hand `stamp-timing.sh` stamp, so a direct
  implementer's checkpoints during a rework read round 2
  (`../self/DESIGN-2026-09-17-close-and-review-rounds.md` §4). A line carrying no
  `round` key predates the feature and is read as **round 1**. `report.py` turns these
  three keys into the Rounds table (`rounds[]`); nothing else here reads them.
  **`checkpoint{status}`** is a **direct** feature's own milestone
  (`AGENT_DIRECT.md` → "Checkpoint and resume"), written by the implementer with the
  top-level `stamp-timing.sh [--self] <slug> checkpoint status=<status>` at each rewrite
  of its `CHECKPOINT.md`. `status` is one of `planned`, `tests-written`, `implementing`,
  `gating`, `committed` — the checkpoint file's own vocabulary. There is no runner
  between a direct build's commits, so these are the only record of how its one span
  divided; `report.py` reads the **first** instant of each status (a status can be
  re-stamped by a resumed implementer) and derives `tests_s` (`planned` →
  `tests-written`), `direct_build_s` (`tests-written` → `gating`) and `gate_s`
  (`gating` → `committed`). A missing endpoint yields `null` for that span rather than a
  zero, and a feature that stamped no checkpoint gains none of the three keys at all. This is the only record of what
  happens *between* executors — the gates, the parallelism, the stretch to the PR —
  which no `usage.json` can carry. Small and committed. `report.py` pairs the
  start/end events into the Time section's wall clock; an unclosed start (a killed run)
  contributes nothing. A feature without one ran before stamping existed.

### Do not re-price build or verify cost

`usage.json.total_cost_usd` is the **CLI's own** figure, taken from the run's `result`
event; `pricing.py` exists for planning cost, which has no such figure and must be
derived from transcripts. Re-deriving build/verify cost from `usage.json.usage{}` gives a
number roughly 1.5x too low, because that block reports `cache_creation_input_tokens` as
a single total with no 5m/1h split — and these runs are **1-hour** cache writes, billed at
2x base input, not the 1.25x of a 5m write. Solved exactly against a single-model haiku
run: with input, output and cache reads accounted for, the residual divided by the
cache-creation tokens is 2.0000. `model_usage{}` carries a per-model `costUSD` if you need
the breakdown; prefer it over recomputing.
