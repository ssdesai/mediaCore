# hooks

Claude Code hook scripts, vendored with the rest of `agentTooling/`. A hook does nothing
until a settings file names it; `sync-plans.sh` does that wiring, so a repo gets it at
install and after every `subtree pull`. All six files are Python 3, standard library
only.

- `allow-repo-commands.sh` — `PreToolUse` hook for the `Bash` tool, and for the `Agent`
  tool: the orchestrator role ("The orchestrator role") and the brief header ("The brief
  header") — it denies or prints nothing there, never an allow. Reads the hook payload
  `{ tool_name, cwd, tool_input{command} }` on stdin and prints
  `{ hookSpecificOutput: { hookEventName, permissionDecision, permissionDecisionReason } }`
  with `permissionDecision: "allow"` when the whole command is confined to the project
  root and built only from allowlisted read/test programs and the harness's own read-only
  entry points. Its analysis answers one of three verdicts — ALLOW, **REWRITE** (it could
  not read the command and can name the rewrite) or **ASK** (it read the command and
  cannot vouch for it) — and prints nothing for the last, so the normal permission flow
  runs over a command it has read. Both sides read the line through `simple_line.py` and
  take no reading of their own ("The contract"). It emits `permissionDecision: "deny"` for
  two shapes it reads, on a line in the simple line, and refuses outright — a command
  chaining `cd` or `pushd` with any other command, with a reason naming the rewrite; a git
  command that moves a ref or rewrites history, behind an environment prefix or a wrapper
  too, with a reason naming `LIFECYCLE.md` rule 2, `feature-start.sh` and
  `feature-close.sh` — `GIT_DENY_REASON` locally, the cloud reason in a cloud container,
  where the table's two cloud-only shapes are denied too, and a push to `main` in both
  profiles (`GIT_PUSH_PROTECTED_DENY_REASON` locally) ("The git shape, by profile") — and
  where a plain `git push [-u] origin <branch>` of the started feature's own branch, run
  from the project root with no global option and nothing else on the line, is the one
  write it approves (`own_push_allowed`) — for a line outside the simple line that names
  git, denied whole by a deny that does not decay, its reason saying what put the line
  outside and how to write it inside (`outside_grammar_git_reason`) — and for every REWRITE, whose
  reason is the rewrite: a heredoc into an interpreter, code as a string, a pipe into one,
  a program or a path decided at run time, a one-line compound, a line that does not
  tokenize (which names the quote instead), a `$NAME` the shell expands, a `~`, a brace
  group the expansion refuses, a shape outside the simple line on a line that would be
  approved without it (a comment, a simple brace group, a bracket pattern, an unquoted
  backslash, a lone `&`, a stray `;`, `**`, a word starting with `=`), a `..` path component, a bare or relative `cd`, a line
  break outside a quote or a heredoc, a sequence mixing approved reads with a command
  only the human can judge, a `sleep` anywhere on the line (nobody polls: run the
  command in the background and wait for its notification — `ORCHESTRATION.md`; the
  member's program is `SLEEP_PROGRAM`, the reason `SLEEP_REWRITE_REASON`), and a file
  authored through the shell — `echo`/`printf`
  redirected to a path, `cat`/`tee` fed literally with output to a path, `sed -i` — whose
  reason names the Write and Edit tools and is judged ahead of the opaque shapes. Its git
  deny reads `policy.py`'s constants and nothing of its own, and the profile from
  `env_profile.py`, imported in-process (guarded: a missing module reads as local); it
  spells neither profile variable itself, and `self/profile-confinement.sh` keeps it that
  way. Depends on `git` on `PATH` for the cloud path (a missing or failing `git`
  there leaves today's answer) and for the config listing every approved git command is
  held to (a missing or failing `git` there approves nothing), and on the manifest fence's `branches[0]` under
  `<features dir>/<slug>/README.md` to name a started feature.
  After `OPAQUE_REWRITE_ATTEMPTS` opaque commands in one session it emits
  `permissionDecision: "ask"` instead, keyed on the payload's `session_id` and `agent_id`
  through a state file under `$TMPDIR`; under `AGENTTOOLING_HEADLESS` it prints nothing
  there. A line that is not approved and names an editable input (a feature's
  `rulings.md`, a file under this directory, the vendored `analysis/roots.py`, a git
  directory's `config`, `config.worktree` or `hooks/`) is answered `ask`, and `deny` under
  `AGENTTOOLING_HEADLESS`; every approved git command is approved only against an effective
  config whose keys are all on the hook's allowlist (two `git config --list -z` probes where
  the command runs); and the orchestrator's record move is decided from the record's fences
  in-process ("Editable inputs", below). The rulings file's name and the two features
  directories restate `../plan-runner-roots.sh`'s `OWNER_RULINGS_NAME` and `FEATURES_LABEL`s,
  and `ORCHESTRATOR_TOOLING_REPO` restates `../analysis/roots.py`'s `SELF_CORPUS_IDENTITY`;
  `self/tests/hook-editable-inputs.sh` holds both. `AGENTTOOLING_SCRATCH` names the one directory outside the root it approves a
  script from. Every approval rule is a refusal and the default is to
  refuse: a token it does not understand makes the whole command fall through to the prompt.
- `policy.py` — the git policy as **data**, and the one file both scripts above and below
  read it from. Constants: `GIT_PROGRAM`; `READ_ONLY` / `MUTATING` (how an entry is
  marked); `GIT_ALWAYS_MUTATING` (`clean`, `rebase`); `GIT_STASH` with
  `GIT_STASH_SUBCOMMANDS` (`list`, `show` READ_ONLY; `push`, `save`, `pop`, `apply`,
  `drop`, `clear`, `branch`, `create`, `store` MUTATING); `GIT_PUSH` with
  `GIT_PUSH_FORCE_FLAGS` and `GIT_PUSH_FORCE_LEASE_FLAG`; `GIT_RESET` with
  `GIT_RESET_MUTATING_FLAG`; `GIT_WORKTREE` with `GIT_WORKTREE_SUBCOMMANDS`
  (`list` READ_ONLY; `add`, `remove`, `prune`, `move`, `lock`, `unlock`, `repair`
  MUTATING); `GIT_CHECKOUT` / `GIT_CHECKOUT_BRANCH_FLAGS`; `GIT_SWITCH` /
  `GIT_SWITCH_BRANCH_FLAGS`; `GIT_BRANCH` / `GIT_BRANCH_MUTATING_FLAGS` /
  `GIT_BRANCH_LIST_FLAGS`; the **cloud-only entries** — `GIT_CLOUD_ONLY`
  (`{switch: CLOUD_SWITCH_AWAY, checkout: CLOUD_SWITCH_AWAY, push: CLOUD_PUSH_ELSEWHERE}`),
  `GIT_SWITCH_DETACH_FLAGS` (`--detach`, `-d`), `GIT_CHECKOUT_DETACH_FLAGS` (`--detach`),
  `GIT_ORPHAN_FLAG`, `GIT_PREVIOUS_BRANCH` (`-`), `GIT_PUSH_EVERY_REF_FLAGS` (`--all`,
  `--branches`, `--mirror`, `--tags`) and `GIT_PUSH_DELETE_FLAGS` (`--delete`, `-d`,
  `--prune`), **hook-only**: none of them reaches `denied_git_commands()` or
  `bash_deny_rules()`, since no command prefix can say "a branch other than the current
  one"; the **both-profile hook-only entry** — `GIT_PROTECTED_BRANCH` (`main`, one literal:
  not `master`, not a manifest's `base`), `PUSH_TO_PROTECTED` and `GIT_HOOK_ONLY`
  (`{push: PUSH_TO_PROTECTED}`), likewise never rendered as a rule, since a prefix cannot
  tell `main` from `main-x`; `BASH_RULE_TEMPLATE` (a prefix rule) and
  `BASH_EXACT_RULE_TEMPLATE` (an exact one); `GIT_BARE_DENIED` (`stash`, denied bare by
  an exact rule); and `RETIRED_DENIED_GIT_COMMANDS` (`git stash`, whose old prefix rule
  denied `git stash list` too). Functions: `cloud_only_rule(subcommand)` (the
  cloud-only entry a subcommand falls under, or None), `hook_only_rule(subcommand)` (the
  both-profile entry, or None), `worktree_read_only()`, `worktree_mutating()`,
  `stash_read_only()`, `stash_mutating()`, `denied_git_commands()`, `bash_deny_rules()`,
  which renders the `permissions.deny` twin in the fixed order below, and
  `retired_bash_deny_rules()`, what a merge removes. Every constant a rule is
  rendered from is an **ordered tuple**, not a frozenset: the rendering is compared byte
  for byte with the committed settings file, and a set has no order to compare.
  Both scripts import it by **sibling path**
  (`sys.path.insert(0, os.path.dirname(os.path.realpath(__file__)))`) with
  `sys.dont_write_bytecode = True`, because neither runs from a fixed directory — the
  hook is invoked by Claude Code from wherever the session sits, the writer with a
  `--repo` that is somebody else's checkout — and because that directory is inside the
  repo being guarded, where a `__pycache__` has no business. It is on the gate's
  `py_compile hooks` line and asserted by `self/tests/policy-table.sh`.
- `env_profile.py` — the **profile detector**: where agentTooling is running, `local` or
  `cloud` (`self/DESIGN-2026-10-05-cloud-execution.md` §1,
  `self/features/review-base-and-cloud-hook/`). The one place the rule lives and the only
  code that spells `AGENTTOOLING_PROFILE` or `CLAUDE_CODE_REMOTE` besides `../env-profile.sh`
  (which exports the answer), the adapters and the tests — `self/profile-confinement.sh`
  allowlists it, and deliberately not the hook. The rule: an explicit
  `AGENTTOOLING_PROFILE` wins (neither `local` nor `cloud` is an error); else
  `CLAUDE_CODE_REMOTE=true` → `cloud`; else `local`. `detect(environ=None)` returns
  `Detection { profile, decided_by }` — `decided_by` one of `AGENTTOOLING_PROFILE`,
  `CLAUDE_CODE_REMOTE`, `default` — over the mapping given or the process environment,
  and raises `InvalidProfile` (a `ValueError`, `.value` the bad value) for an invalid
  override; `is_cloud(environ=None)` is the yes/no, an invalid override reading as not
  cloud. Constants: `PROFILE_ENV`, `REMOTE_ENV`, `PROFILE_LOCAL`, `PROFILE_CLOUD`,
  `PROFILES`, `REMOTE_ON`, `DECIDED_BY_OVERRIDE` / `_REMOTE` / `_DEFAULT`,
  `INVALID_PROFILE_RC` (2). Two ways in: the hook **imports** it as a sibling, like
  `policy.py` — no process per Bash call; `../env-profile.sh` **runs** it once when
  sourced, `python3 -B <agentTooling>/hooks/env_profile.py`, reading two stdout lines,
  the profile then the decider (for an invalid override: the raw value and
  `AGENTTOOLING_PROFILE`, exit 2, the reason on stderr). Not `profile.py`: that would
  shadow the standard library's module. No I/O beyond the environment and, run as a
  script, those two lines. On the gate's `py_compile hooks` line; driven by
  `self/tests/env-profile.sh` (M1–M8) and, through the hook, `self/tests/hook-cloud-profile.sh`.
- `orchestrator_role.py` — the **orchestrator-role rule**, written once
  (`self/features/orchestrator-role-guard/`). `record_for_session(tooling_dir, session_id)`
  returns the path of the `<tooling_dir>/self/orchestrations/<slug>/README.md` or the
  consuming repo's `plans/orchestrations/<slug>/README.md` (`record_roots(tooling_dir)`, built
  from `record_bases(tooling_dir)`'s `(base, rel)` pairs: self first, then
  `os.path.dirname(tooling_dir)` + `plans/orchestrations` — the parent's only from a vendored
  copy: a `tooling_dir` holding `.git` (`GIT_ENTRY`) is agentTooling's standalone checkout,
  whose parent is no repository, and its role never comes from there; sorted within a root,
  so a legacy record a consumer still has under its vendored `self/orchestrations/` keeps its
  role until it is moved) ANY of whose
  ```` ```json ```` fences has `"session"` equal to the id (exact string compare) and is a
  role (`names_role`; `is_role(fence)`: anything but `"kind": "coordinator"`, or a
  coordinator fence whose `features[]` carries a non-null `session`/`branch` —
  `orchestrator_shaped`, constants `FEATURES_KEY` / `ORCHESTRATOR_FEATURE_KEYS`, which are
  `shared_rules`' and `analysis/manifest.py`'s `COORDINATOR_REFUSED_FEATURE_KEYS` too;
  `../self/features/hook-role-hardening/`), else — when no record names the session — the
  record a line of the checkout's LEDGER points at (`<git common dir>/agenttooling-orchestrators`,
  `<session> <slug>` per line, appended by `../orchestration-start.sh` for every
  orchestrator record and never a coordinator one; `LEDGER_NAME`, `ledger_lookup`,
  `git_common_dirs`, which finds the common dirs as git does but without running git; the
  ledger names a slug, not a root, so `ledger_record_path` names the first root holding that
  folder, else the last root; the Edit
  tool cannot write under `.git/`, so a record rewritten in place or deleted keeps the role;
  read line by line with bad bytes replaced; a `.git` that cannot be resolved, or a ledger
  that cannot be read, FAILS CLOSED as `LEDGER_UNREADABLE` with `LEDGER_UNREADABLE_REASON`;
  also read when a records root cannot be listed; the ledgers of EVERY enclosing
  checkout are read, and a `.git` directory without `HEAD` is unresolvable, round 2 N12) —
  and between the two, each record AS FIRST COMMITTED (`committed_role_record` /
  `added_records(base, rel)`: ONE `git -C <base> log -m --relative --diff-filter=A -p -- <rel>`
  per root — `self/orchestrations/` from the tooling directory and, from a vendored copy,
  `plans/orchestrations/` from the consuming repo's — each under `HISTORY_DEADLINE_SECONDS`,
  merges included, a shallow clone's boundary commit never read as an add — round 3, R5/R6),
  so the role reaches every clone and a working-tree edit or deletion does not drop it; git
  unavailable or past the deadline is unreadable history, a checkout with no commit yet has
  none; every source is asked and one that names the session wins, `LEDGER_UNREADABLE` only
  when none does (R4) — else `None` — a
  **coordinator record** (`../self/features/coordinator-cost-records/`) names its session
  for cost only, because a coordinator's Agent delegates send its `session_id` in their
  payloads and inherit its `$CLAUDE_CODE_SESSION_ID`, so a role there would refuse every
  feature they build; a missing directory, an unreadable file and an unparseable fence are skipped,
  never an exception; `refusal_reason(record_path)` renders the one reason from
  `REASON_TEMPLATE` (the slug, the record path and `IMPLEMENTER_BRIEF`,
  `templates/plans/ORCHESTRATOR_BRIEF.md`). CLI: `python3 -B hooks/orchestrator_role.py
  [--reason] -- <tooling-dir> <session-id>` (after `--` every word is positional, so an id
  starting with a dash is never the flag; the old `<dir> <id> [--reason]` form still works)
  prints the path (with `--reason`, the reason) or
  nothing and exits 0 always; an empty id prints nothing. Constants: `ORCHESTRATIONS_SELF_REL`
  (`self/orchestrations`), `ORCHESTRATIONS_CONSUMER_REL` (`plans/orchestrations`),
  `RECORD_NAME`, `GIT_ENTRY` (and `GIT_MARKER`), `GITDIR_PREFIX`, `COMMONDIR_NAME`,
  `SESSION_KEY`, `KIND_KEY` / `KIND_COORDINATOR`, `FEATURES_KEY`,
  `ORCHESTRATOR_FEATURE_KEYS`, `LEDGER_NAME` and `LEDGER_SLUG_RE` — every one **bound to
  `shared_rules.py`** (below), the one definition `analysis/roots.py` and
  `../orchestration-start.sh` read too, so none is restated here — and, its own, `FENCE_OPEN_RE` /
  `FENCE_CLOSE_RE` (line by line, not the data readers' regexes: the two accept different
  inputs, `self/features/shared-hook-rules/NOTES.md` ruling 17), `IMPLEMENTER_BRIEF`,
  `REASON_TEMPLATE`. It imports `shared_rules` **unguarded** (the two ship as one directory).
  **The record classifier's fence reading** lives here too
  (`self/features/orchestration-classifier-gaps/`): `record_repo_keys(text)` is the union of
  `features[].repo` over EVERY ```` ```json ```` fence of a record's text, each found both by
  `RECORD_FENCE_RE` (routing.parse_manifest's reading) and by the line reading, each name
  `shared_rules.record_repo_key`; None — the record cannot be classified — for no fence, or a
  fence that is not a JSON object whose `features` (`FEATURES_KEY`) is a list of objects each
  with a string `repo` (`FEATURE_REPO_KEY`, bound to `shared_rules`). Its two readers,
  `../analysis/roots.py`'s `legacy_record_claim` and the hook's `orchestrator_record_is_stranded`
  (G9), classify on it alone, so they cannot read a record two ways.
  Two readers: the hook **imports** it as a sibling, guarded like `env_profile.py` (a missing
  module — or a missing or broken `shared_rules.py`, whose import fails inside it — leaves the
  rule silent); `../plan-runner-roots.sh` **runs** it (`orchestrator_record_for_session`,
  `refuse_orchestrator_session`), which every lifecycle script that builds calls before its
  first write, and which **refuses the build, naming the module**, when either file is
  missing or the module exits non-zero (a failed import, or `RULE_FAILED` from a rule that
  raised): a broken install is never "no record" (`self/features/hook-silent-allow-sweep/`,
  item 7). Stdlib only; on the gate's `py_compile hooks` line; driven by
  `self/tests/orchestrator-role.sh` (U1) and `self/tests/hook-orchestrator-role.sh`.
- `shared_rules.py` — the **rules the hook shares with `analysis/` and the lifecycle
  scripts**, each written once (`self/features/shared-hook-rules/`; the hook may import only
  siblings in `hooks/`, so a rule it shared used to be written twice or three times and held
  equal by a mirror test). Constants: `ORCHESTRATIONS_SELF_REL` / `ORCHESTRATIONS_CONSUMER_REL`
  (the two record roots), `RECORD_NAME`, `GIT_ENTRY`, `GITDIR_PREFIX`, `COMMONDIR_NAME`, the
  record fence's keys (`SESSION_KEY`, `KIND_KEY`, `KIND_COORDINATOR`, `FEATURES_KEY`,
  `FEATURE_REPO_KEY`, `FEATURE_BRANCH_KEY`, `ORCHESTRATOR_FEATURE_KEYS` =
  `(session, branch)`, `ORCH_FEATURE_KEYS` = the six of a `features[]` entry), `LEDGER_NAME`,
  `SLUG_PATTERN` / `SLUG_RE`, and the refusal texts `LEGACY_RECORD_MOVE`,
  `LEGACY_RECORD_REFUSAL` and `STANDALONE_REFUSAL` (with `{slug}` placeholders), and
  `ROOTS_CLI_GO_AHEAD` (`ok`: the one line `../analysis/roots.py start-refusal` and
  `self-write` print on the go-ahead, bound there as `CLI_GO_AHEAD`; `../orchestration-start.sh`
  goes on only on exit 0 with exactly that line, so an emptied or stubbed `roots.py` refuses,
  `self/features/orchestrator-move-length-cap/`), and `REPO_URL_SEPARATORS` (`/`, `:`) /
  `REPO_URL_SUFFIX` (bound to `GIT_ENTRY`, `.git`). Two functions, string work only
  (`self/features/orchestration-classifier-gaps/`): `repo_display_name(identity)` — a repo's
  name from an origin url or a path, its last segment without `.git`, the one definition
  `../analysis/capture_planning.py`'s `repo_display_name` returns — and
  `record_repo_key(repo)` — what the record classifier compares a `features[].repo` and a
  home name by: `repo_display_name` of it, whitespace stripped, case-folded; None for a value
  that is no string. Readers:
  `orchestrator_role.py` (imports it, unguarded; so a hooks/ without it leaves the role rule
  silent through the hook's own guarded import, exactly as one without `orchestrator_role.py`
  does, and every other answer is unchanged); `../analysis/roots.py` (appends this directory
  to `sys.path` and imports it, **unguarded** — a missing module is a broken install and an
  analysis tool that errors writes nothing; `manifest.py`, `routing.py`,
  `coordinator_check.py` and `orchestration_capture.py` take it from `roots`);
  `wire-settings.py` (imports it unguarded: it spells the records `ask` rule from the consumer
  root and the retired legacy-records ask it removes from the self root, and a copy that
  cannot read them must stop, not write a settings file that asks for less); `allow-repo-commands.sh` (guarded, for `ORCHESTRATOR_SLUG_RE` and the G9 record
  decision's `record_repo_key`: with no module the pattern matches nothing, so an
  orchestrator's record tool is handed to the human, and no record move is approved);
  `../orchestration-start.sh` runs the CLI `python3 -B hooks/shared_rules.py NAME [NAME ...]`
  — one value per line in the order asked, a tuple space-joined; exit 0, or exit 2 with nothing
  on stdout for an unknown name or none — and **refuses, naming the module, when it cannot
  read them; it never falls back to a literal**. Stdlib only (`re`, `sys`); nothing runs at
  import, so the hook's one extra import costs a parse. A value is here when two files other
  than this one hold it with the same meaning; the pairs left on purpose are listed in
  `self/features/shared-hook-rules/NOTES.md`. On the gate's `py_compile hooks` line; driven by
  `self/tests/shared-rules.sh`.
- `simple_line.py` — the **reader of the simple line**, the one small shell language the
  hook is to read (`../self/DESIGN-2026-11-19-hook-allowlist.md` §1; built by
  `../self/features/hook-simple-reader/`). **The hook's approval reads through it**
  (`../self/features/hook-allowlist-approval/`): `command_allowed` in
  `allow-repo-commands.sh` imports it and approves a line only from what it returned ("What
  is approved silently", below). **So do its denies** (`../self/features/hook-allowlist-deny/`):
  `read_line` is the one call, and the chained-`cd` deny, the git table, the
  unreadable-ledger build-script judge and the orchestrator allowlist judge the commands
  it returns. The import is guarded like the hook's others: with the file missing or
  unreadable every line is outside the grammar, so the hook approves nothing, denies a
  line that names git, and runs no orchestrator command. `simple_line(text)` returns the line's commands, or `None` when
  the line is outside the grammar; `refusal(text)` returns the condition that put it outside
  (one of `CONDITIONS`, each a named constant: `DOLLAR`, `COMMENT`, `REDIRECT_FORM`,
  `OPEN_QUOTE`, `EQUALS_START`, `PATTERN_PLACE`, `RESERVED_WORD`, `HEREDOC_FORM`, … — the
  reasons the hook's grammar rewrites and its outside-grammar git deny name), or `None`;
  `refusal_at(text)` returns `(condition, index)`, the index of the character the reader
  stopped at (everything before it was read), which is how the hook's reason names the
  word. What it returns:
  `Command { env, words, redirects }`, one per command in line order;
  `Assignment { name, value }` for an environment prefix `NAME=value`, the value a literal;
  `Word { value, wild, heredoc, raw, end }` — `value` the literal the shell passes, `wild` the
  indexes into `value` of each unquoted `*` and `?` (the only patterns the grammar has),
  `heredoc` true for the canonical heredoc word, whose `value` is its body with the trailing
  line breaks removed, `raw` the word as the line wrote it, quotes included (the approval
  asks it two things only: was a brace word wholly single-quoted, was `/dev/null` written
  bare; the orchestrator allowlist a third, whether a double-quoted piece holds a
  backslash), `end` the index in the text just past the word (the orchestrator allowlist
  holds the heredoc word's `end` to the line's length);
  `Redirect { operator, target, end }`, `target` a `Word`, or `None` for `2>&1`, `end` the
  index just past the redirect — its target's end, or the `2>&1`'s own (the allowlist takes
  a redirect only where that index is a blank or the end of the line).
  The reader admits characters instead of refusing them — outside quotes a letter, a digit,
  `_ - . / : @ % + , =`, `*`, `?`, and `~` or `^` directly after a letter, a digit or one of
  the two — so whatever no rule names is outside. Beyond the design's words it refuses five
  shapes a shell found reads differently (`../self/features/hook-simple-reader/NOTES.md`):
  a first word `-` or `noglob` (zsh precommand modifiers), a first word with a bare `=`
  that is no `NAME=` (`a+=b` is an assignment in both shells, `1=b` in zsh), an `=` that
  opens a word after empty quotes (`''=ls` runs `ls` in zsh), a redirect before the
  command's first word (the grammar's own shape), and an unquoted `=` in an assignment's
  value (zsh expands `=name` at its start and after each `:`: `V==ls p0` gives
  `V=/usr/bin/ls`). A pattern character in an assignment's
  value is a literal, as in both shells. Constants: `MAX_LINE_CHARS` (20,000, which the hook's
  `ORCHESTRATOR_MAX_LINE_CHARS` is read from), the character sets (`BARE_CHARS`,
  `PATTERN_CHARS`, `SUFFIX_CHARS`, `DQ_REFUSED`, `DQ_ESCAPABLE`), `SEPARATORS`,
  `REDIRECT_RE`, `NOT_FIRST_WORDS` (bash's and zsh's reserved words, the declaration
  commands, the two modifiers). Stdlib only (`collections`, `re`); imports nothing of the
  hook's, runs nothing at import, and reads no file and no environment variable, so the
  same text gives the same answer everywhere. What it does **not** know: the session's
  aliases, functions and shell options, and whether a heredoc body is data under bash 3.2
  (design §2). On the gate's `py_compile hooks` line; held against bash and zsh themselves
  by `self/tests/hook-grammar-differential.sh`.
- `brief_header.py` — the **brief header**, written once (`../self/features/delegate-cost-claims/`;
  the format is specified in `../analysis/README.md` → "The brief header"): the first
  non-empty line of every delegate brief is `feature: <repo>/<slug>` or `feature: none —
  <reason>`. `parse(text)` returns `("feature", repo, slug)`, `("none", reason)` or `None`;
  `feature_of(text)` the `(repo, slug)` pair or `None`; `feature_lines(text)` every pair a
  stripped line of the text names, for the ambiguity check; `first_line(text)`. Constants:
  `HEADER_PREFIX`, `FEATURE_HEADER_RE`, `NONE_HEADER_RE`, `REQUIRED_FEATURE_HEADER`,
  `REQUIRED_NONE_HEADER`, `KIND_FEATURE`, `KIND_NONE`. Two readers: the hook **imports** it
  as a sibling, guarded like `orchestrator_role.py` (a missing module leaves the
  header rule silent); `../analysis/capture_planning.py` **imports it by path**
  (`<its dir>/../hooks`, appended to `sys.path`, unguarded — every copy of agentTooling
  ships both directories), for the unclaimed listing's "brief names" column, the
  auto-claim and the close's claim check. Stdlib only; no I/O; on the gate's `py_compile
  hooks` line; driven by `self/tests/delegate-cost-claims.sh` (B1) and, through the hook,
  `self/tests/hook-brief-header.sh`.
- `wire-settings.py` — `wire-settings.py [--self] --repo <dir> (--check | --write)`.
  Maintains the `PreToolUse` entries for `allow-repo-commands.sh` — one per matcher in
  `HOOK_MATCHERS` (`Bash`, `Agent`; an ordered tuple, since `--self` is compared byte for
  byte), added when no entry with that matcher references the script, so a repo wired
  before the `Agent` entry gets that one appended (`no Agent hook entry`) and keeps its own
  `Bash` entry — the **`SessionStart`
  entry** running agentTooling's own `../session-start.sh` —
  `${CLAUDE_PROJECT_DIR}/agentTooling/session-start.sh` (`SESSION_MARKER`,
  `SESSION_COMMAND`, `SESSION_EVENT`; no matcher, so it runs on every start, resume and
  compaction; **no profile guard in the entry**: the script asks `env-profile.sh` itself —
  the orientation in every profile, the repo's `plans/cloud-setup.sh` in the cloud only —
  so this file spells no profile variable; recognised by the script's name in any
  SessionStart command, so a repo's customised entry is kept and never doubled, and a
  repo's own other SessionStart hooks stay first; a SessionStart that is not a list is
  `INVALID`; under `--self` the guarded `SELF_SESSION_COMMAND`, `test ! -f
  "${CLAUDE_PROJECT_DIR}/session-start.sh" || "${CLAUDE_PROJECT_DIR}/session-start.sh"
  --self`), the `Edit` and `Bash`
  deny rules, the `hooks/` **ask** rule (and, for a consuming repo, the
  orchestration-records one), the **ask** rule on a feature's `rulings.md` in both layouts
  (`RULINGS_ASK_RULES`, `SELF_RULINGS_ASK_RULES`; "The deny rules" → `Edit`, below — the
  file name and the two features directories restate `../plan-runner-roots.sh`'s
  `OWNER_RULINGS_NAME` and `FEATURES_LABEL`s, held together by
  `self/tests/owner-brief-scope.sh` W1) and the OS **`sandbox` block** (below, "The
  sandbox block": `SANDBOX_ENABLED` — off today — `SANDBOX_OWNED_SETTINGS`,
  `SANDBOX_DENY_READ`, `SANDBOX_ALLOWED_DOMAINS`) in `<dir>/.claude/settings.json`, and removes
  any `policy.retired_bash_deny_rules()` it finds there, and any SessionStart hook whose
  command is one of `RETIRED_SESSION_COMMANDS` — exactly
  `${CLAUDE_PROJECT_DIR}/plans/cloud-setup.sh`, the entry it wrote before
  `session-start.sh` existed, which would now run that step twice — dropping the entry
  once it holds no hook (a repo's own spelling of a `cloud-setup.sh` hook is not touched). The Bash
  rules are `policy.bash_deny_rules()`, never a list of its own. Prints one
  `status<TAB>message` line for the
  caller to format and exits 0 when nothing needs attention, 1 otherwise. Statuses:
  `in-sync`, `missing`, `UNWIRED`, `INVALID` for `--check`; `created`, `wired`, `kept`,
  `INVALID` for `--write`. `--self` works on agentTooling's own checkout instead of a
  consuming repo's, and differs in more than the spelling: its one file,
  `<dir>/.claude/settings.json`, is wholly **generated** and **tracked**
  (`self/features/self-cloud-bootstrap/`), its `PreToolUse` command the guarded
  `SELF_HOOK_COMMAND`, `test ! -f "${CLAUDE_PROJECT_DIR}/hooks/allow-repo-commands.sh" ||
  "${CLAUDE_PROJECT_DIR}/hooks/allow-repo-commands.sh"` — a silent exit 0 where the
  script is absent, the script itself (reading the payload the shell hands on) where it
  is not — its `SessionStart` command the guarded `--self` one above, and no
  `settings.local.json` written. `--check` is
  a byte comparison against a fresh write (`INVALID` is a merge status and never reached
  there): `in-sync`, `missing` on an absent file, `UNWIRED` on a drifted one, the message
  naming where it first differs and the exact command that regenerates, `python3 -B
  <abs>/hooks/wire-settings.py --self --repo <abs root> --write`. `--write` restores the
  bytes and reports `created`, `wired` or `kept`. Under `--self` a **vendored** `--repo` —
  no `.git` of its own and one in an ancestor — is compared the same way, the shipped
  copy against the generator's bytes, but `--write` writes nothing there, so a mismatch
  is reported in both modes with the fix **upstream** (`VENDORED_FIX_HINT`: regenerate in
  a standalone checkout, commit, pull) and no local command. Called by `sync-plans.sh`
  (without `--self`); with `--self`, by hand (`--write`, then commit) and by
  `self/gate.sh` (`--check`); tested by `self/tests/hook-wiring.sh` and
  `self/tests/self-settings.sh` (which also runs the guarded command as Claude Code does,
  in each layout). Depends on Claude Code setting `${CLAUDE_PROJECT_DIR}` to the launch
  directory for hook processes, and on a hook inheriting the payload on stdin through
  `sh -c`.

## Why `allow-repo-commands.sh` exists

`permissions.blockReadsOutsideWorkingDirectories` refuses any command whose paths resolve
at run time. That is every `cd X && cmd` chain — including `cd X && ls`, and including
commands an allow rule already covers, since the block is checked before rule matching.
`CONVENTIONS.md` § Shell commands tells agents not to write that shape, but nothing else
enforces the rule, and every miss costs the human a prompt while teaching the model
nothing. So the hook answers a `cd X && cmd` chain with a deny whose reason is the fix,
not with an approval, and approves the rewritten, unchained commands without turning the
fence off.

## The contract

What this hook guarantees is the table below and nothing else on this page. Each row names
the gate test that holds it, and `../self/tests/hook-readme-contract.sh` reads the table
and fails when a "Held by" cell names a test file or a table that does not exist. A
sentence elsewhere here that says what the hook does is a description of the code as it
stands; a guarantee is a row of this table. (In a "Held by" cell a name in backticks is a
test file under `../self/tests/` or a table one of the cell's files assigns, and nothing
else is written in backticks there.)

The hook reads a Bash line through one reader, `simple_line.py`: the **simple line**, a
small shell language that bash and zsh read alike (words, single and double quotes, `*`
and `?`, `&&` `||` `;` `|`, the plain redirects, and the heredoc word `"$(cat <<'EOF' …
EOF⏎)"`; `../self/DESIGN-2026-11-19-hook-allowlist.md` §1). A line is **in the grammar**
when the reader returns its commands, and **outside** it otherwise; nothing here takes a
second reading of a line the reader refused.

| # | Guarantee | Held by |
|---|---|---|
| G1 | A line outside the grammar is never approved silently | `hook-grammar-differential.sh` check 3; `allow-repo-commands.sh` `OUTSIDE_GRAMMAR_NOT_APPROVED`, one row per condition the reader refuses a line for |
| G2 | A line in the grammar is read as bash, and zsh where installed, runs it: the same commands, words and redirect targets | `hook-grammar-differential.sh` checks 1 and 2, per shell |
| G3 | A line is approved only when the system bash parses it; no bash, a timeout or any output approves nothing | `hook-cloud-profile.sh` H20 |
| G4 | An approved line's every command is an allowlisted read confined to the root, or the cloud's own-branch push alone | `allow-repo-commands.sh` `ALLOW`, `PROMPT`, `ENTRY_*`, `RUNNER_*`, `SWEEP_*`, `PLANTED_GITDIR_CASES`; `hook-cloud-profile.sh` for the push |
| G5 | In the grammar, a chained cd and a git command the table lists are denied, behind an environment prefix or a wrapper too | `allow-repo-commands.sh` `DENY`, `GIT_DENY`, `GIT_GRAMMAR_DENY`, `GIT_PUSH_MAIN_DENY`, `GIT_GLOBAL_OPTION_CASES`; `hook-grammar-differential.sh` check 4 |
| G6 | Outside the grammar, a line that names git is denied, and the deny does not decay | `allow-repo-commands.sh` `GIT_OUTSIDE_GRAMMAR_DENY`; `hook-escalation.sh` 10d; `hook-grammar-differential.sh` check 4 |
| G7 | An orchestrator session runs only its allowlist | `hook-orchestrator-role.sh`, its tables as they are |
| G8 | A line that is not approved and names an editable input — a feature's `rulings.md`, anything under the hook's own `hooks/` directory, the vendored `analysis/roots.py`, a git directory's `config`, `config.worktree` or `hooks/`, or the directory that holds one — written out as a word, a redirect's target or a piece of either, is answered `ask`, and `deny` under a headless runner: never silence, in every session and on every repeat. The answer only tightens: a line the hook sends back for a rewrite is still that `deny`, on each attempt the rewrite deny holds for, and gets this answer where it would have decayed. A git command's words are read from the directory its `-C` options leave it in | `hook-editable-inputs.sh` `PROTECTED_WRITES`, `LOCATED_WRITES`, `REWRITE_SHAPES`, `PROTECTED_READS`, `PROTECTED_UNTOUCHED` |
| G9 | An orchestrator's move of its record is decided in the hook's own process, from the record's fences: nothing the vendored `analysis/` holds or answers approves one | `hook-editable-inputs.sh` `CLASSIFIERS`, `NOT_STRANDED`, `CLASSIFIER_AGREES`; `hook-orchestrator-role.sh` H28 |
| G10 | A git command is approved only when every key of the effective config it runs against is on the hook's allowlist, with a value the allowlist takes; a config listing that fails or does not parse approves nothing | `hook-editable-inputs.sh` `SOURCES`, `BAD_KEYS`, `COMMON_KEYS`, `CLOUD_KEYS`; `hook-cloud-profile.sh` Q11 for the push |

**Best-effort, with no guarantee.** The hook's denies are early feedback in front of the
forge's branch protection and `permissions.deny`'s prefix rules, which bind in every
permission mode. Each item below is a prompt when it is missed, never an approval:

- A git command run without its name on the line is not denied: `$CMD push --force`,
  `eval`, a script, an alias, a name `xargs` reads from a pipe, a name built from an
  ANSI-C quote (`gi$'t' push --force origin x`).
- A spelling git accepts and the table does not list is not denied. Two are read (an
  abbreviated long option, `push --force-w`; a short flag inside a cluster on `checkout`
  and `switch`, `checkout -qb x`); a git alias, and whatever git adds next, are not.
- On a checkout whose orchestrator ledger cannot be read, a build script whose name is
  made at run time is not seen: `awk 'BEGIN{system("./run-pl" "ans.sh")}'` is in the
  grammar and prompts.
- Every rewrite reason for a line outside the grammar ("Sent back with a rewrite" in
  `CONVENTIONS.md`, and "The rewritable shapes" and "A file authored through the shell"
  below) is a raw-text test that names a fix. A shape one of them misses is a prompt.
- The session's aliases, functions and shell options (`alias ls=…`, `setopt
  extendedglob`, `shopt -s nocaseglob`) are not seen: an approved `ls` is whatever `ls` is
  in that shell.
- What an approved program does with its arguments is the program lists' business.
- A shell other than bash and zsh with their default options is not covered: the hook is
  not told which shell runs the command, and the grammar is chosen for those two.
- That a heredoc body is data under a bash before 4.0 is not confirmed, which is why a line
  holding the heredoc word is never approvable.
- An editable input the line does not write out is not seen by G8 ("Editable inputs",
  below): a path built at run time (a variable or a substitution for any part of it, a
  name `xargs` reads from a pipe, a brace group the expansion refuses); a program that
  writes the file without being told its name (a script run by name, a scratch script,
  `tar x`, `unzip`, `patch`, `git apply <patch>`, `git stash pop`, `git checkout <ref>` or
  `git merge` with no path); a directory more than one level above the file (`cp -r
  <tree> self/features`, `rsync <tree>/ .`); a git directory that is not named `.git` (a
  bare one, a `--separate-git-dir`); whatever comes after the first
  `PROTECTED_MAX_PIECES` pieces of a line; and, outside the grammar, what a pattern matches
  past its first `PROTECTED_MAX_MATCHES` paths (in the grammar such a pattern is not
  vouched for, and the line is asked about); and a relative path behind a `git -C <dir>`
  that is not a command of the line but text inside one (`bash -c 'git -C <dir> restore
  rulings.md'`: the pieces of a quoted string are read from the payload's cwd; a git
  command of the line itself is read from where it runs, and a line outside the grammar
  that names git is denied whole). Each keeps the verdict it had: a prompt, or a rewrite.
- A git command that writes the config itself (`git config`, `git remote add`, `git branch
  -u`) is not G8's: it is the prompt any write is, and what it wrote is judged by G10 at
  the next git command.
- Under `bypassPermissions`, whether G8's `ask` reaches a human is Claude Code's to say;
  only the headless `deny` binds in every mode. Nor does G8 stop the `git commit` that
  records a change to one of those files.
- G10 judges the config's keys, and a few values. It does not judge the files a key names
  (`core.excludesFile`, `core.attributesFile`, `blame.ignoreRevsFile`), the programs the
  environment names (`GIT_EXTERNAL_DIFF`, `GIT_PAGER`, a `GIT_TRACE*` target), a
  submodule's own config, which `git status` reads from inside the submodule, the hooks in
  a git directory's `hooks/` (the own-branch push looks for its two), or a config changed
  between the hook's listing and the command.
- G9 takes the consuming repo's name from its origin url, or its directory's name with no
  origin, as `analysis/` does: a record listing only a third repository's features is
  stranded to a checkout whose origin is renamed to match.

### The three outcomes

The approval analysis answers a **verdict**, not a bool
(`../self/DESIGN-2026-09-18-hook-rewrite-or-ask.md` §1). Before that, "I could not read
this" and "I read it and it writes" both collapsed into the same silence: the human paid
an approval for each and the model learned from neither.

| Verdict | What it means | What the hook prints |
|---|---|---|
| **ALLOW** | every subcommand read-only and confined to the project root | `permissionDecision: "allow"` |
| **REWRITE** | the analysis could not read the command, and a rewrite exists | `permissionDecision: "deny"`, the reason being the rewrite — and `"ask"` after `OPAQUE_REWRITE_ATTEMPTS` of them in one session |
| **ASK** | the analysis read it and cannot vouch for it: a write (a captured output, a copy, a move — a file authored in the command is a REWRITE), an unknown program, a path outside the root, an environment prefix, a whole-argument `$(…)` | nothing, so the settings' own rules and then the human decide |

Precedence on a line: any REWRITE member makes the line REWRITE — the human is never
handed a line no reader here could split — else any ASK member makes it ASK, else ALLOW.
The shape denies below run first.

**ALLOW is `command_allowed`'s answer and nothing else.** The verdict layer sits on top
of that oracle rather than replacing it, and is reached only once it has declined, so it
can turn a silent prompt into a deny that names the fix and can never turn a prompt into
an approval. Re-deriving approval from per-member verdicts would widen it — `ls ;; ls`
has two approved members and a separator nothing here recognises — and so would dropping
the `UNANALYSABLE` refusal in favour of the per-shape tests: `ls\nls`, `cat ../absent` and
`git diff main...HEAD` would all be approved. That tuple therefore stays exactly where it
was, and what the design replaced is its *judgement*, not its refusal.

**No `ask` decision is emitted for the ASK class**, only for the escalation, with one
exception. An explicit `ask` would override the `permissions.allow` rules a human wrote, and
the prompt already shows a command this hook has read. The exception is a line that names
an editable input (G8; "Editable inputs", below): there the override is the point, since
the mode that would answer in the human's place is what the rule is for.

### The deny side

The deny side takes no reading of its own (design §3). `main()` reads the line once,
through `simple_line`, and answers in this order:

1. **An orchestrator session runs only its allowlist** ("The orchestrator role" below).
2. **In the grammar, the shape denies are exact.** The chained `cd` and the git table
   ("The git shape") judge the reader's commands, the words bash runs, and so does the
   build-script deny of a checkout whose ledger cannot be read. An environment prefix is
   read past, and every word that is `git` starts a git command for the table whatever
   program leads it.
3. **Outside the grammar, a line that names git is denied whole.** "Names git" is
   `names_git`: the word `git` in the raw text with its quote and backslash characters and
   its line continuations deleted (`g""it`, `g\it`). The reason says what put the line
   outside (the reader's own name for the condition, and the word it stopped at) and how to
   write it inside: single quotes, the heredoc word for a message, one line with no
   comment, a substitution run first and its output written in. It names nothing of the
   lifecycle, which is for a ref-moving command the hook has read. The deny does not count
   toward the escalation and does not clear it. A read-only git command outside the grammar
   is denied with the rest: the rule reads no spelling the shell joins from quotes,
   backslashes or continuations (`g""it`, `g\it`, `gi\⏎t` all name git); a name built from
   an ANSI-C quote or a substitution (`gi$'t'`, `gi$(true)t`) takes rule 4.
4. **Outside the grammar, anything else gets the verdict layer**: the authoring, opaque
   and rewritable shapes below, raw-text tests that name a rewrite, and otherwise nothing
   printed. On a checkout whose ledger cannot be read such a line is refused outright.

What changes verdict when a line is rewritten into the grammar is the point of rule 4: `cd
/tmp && cat $HOME/x` is sent back for its `$HOME` (a deny that decays), and once the
literal is inlined the chain is denied as a chain (one that does not).

### The chained `cd`

A `cd` or `pushd` as the first word of a command, on a line in the grammar that holds any
other command: the commands of a line are what `&&`, `||`, `;` and `|` separate. The reason
tells the model to run `cd <absolute path>` as its own call, or to name every path
absolutely. An environment prefix is read past (`X=1 cd /tmp && ls` is a chain).

The check needs neither `CLAUDE_PROJECT_DIR` nor `cwd`: the shape is wrong wherever it
runs. It does not deny a standalone `cd`, nor `cd` as an argument (`echo cd`, `find . -name
cd`). A chain outside the grammar (a subshell, a `$(…)`, a line break, a comment, a `$NAME`
beside it) is not read: it takes rule 3 or rule 4 above, and is never approved.

**The approval analysis never approves a chained `cd` either.** `command_allowed`
approves a `cd` only as the whole command; one sharing the line with anything else is
refused, so a chain outside the grammar reaches the ordinary flow rather than an
`allow`. An `allow` there bought nothing: Claude Code re-checks every path a
hook-approved command reads against the reads fence, which cannot follow a `cd`, and
stopped for the human anyway — with no rewrite told to the model. The analysis
therefore threads no directory from one member to the next.

In a consuming repo the deny also reaches the runners' Bash-enabled executors (verify,
review). That is intended: they are held to the same convention.

The readers this section used to describe (`judged_texts`, `never_judged`, `command_words`,
`brace_words`, the torn-reading and `bash -n` denies) were deleted by `hook-allowlist-deny`.
Their history is in the features' notes: `../self/features/hook-audit-gaps/NOTES.md`,
`../self/features/hook-hash-chained-cd/` and
`../self/features/hook-allowlist-deny/NOTES.md`.

### The git shape

A git command that moves a ref, rewrites history or throws work away, on a line in the
grammar, **wherever it sits among the line's commands and whatever leads it** — after a
`&&`, `||`, `;` or `|`, behind `-C <path>`, `--git-dir=…` or `-c k=v`, behind an
environment prefix (`X=1 git push --force origin x`) or a wrapper (`env git …`, `command
git …`, `sudo git …`, `xargs git …`): every word that is `git` starts a git command for
the table, and the cost is `echo git push --force origin x`, denied. A line outside the
grammar that names git (a `(…)` subshell, a `$(…)`, `!`, `time`, `{ …; }`, a comment, a
brace word) is denied whole by the rule above it ("The deny side"), with a reason of its
own. The reason here names
`LIFECYCLE.md` → "The three rules", rule 2, and **both ends of the sanctioned route**:
`feature-start.sh` is the way in — it makes the branch and the worktree, is run from the
primary checkout by the human or by the session itself (with the command spelled out, and
the instruction to start the feature *before* editing and then edit only inside the
worktree), and its next run prunes away the ones whose work has merged — and `feature-close.sh` is the way out, run from the feature's worktree, on its
branch, after a clean review and *before* the merge. Merging the PR is the last step and
nothing runs after it (`self/DESIGN-2026-09-17-close-and-review-rounds.md`;
`LIFECYCLE.md` → step 6). `self/tests/allow-repo-commands.sh` asserts both names are in
the reason, and nothing in this directory says the close runs after the merge.

The constants behind all of this are `policy.py`'s, not this script's: the same table
`wire-settings.py` renders the `permissions.deny` prefix rules from.

Denied: `push` with `--force`, `-f`, `--force-with-lease[=…]` or a bundle of short flags
holding `f` — `-fu`, `-uf`, `-vfq` (`bundles_push_force`: the letters are read left to right
and stop at `-o`, which takes the rest of the word as its value, so `-ofoo` and `-uq` are no
force), in both profiles; `reset --hard`; `clean`;
`rebase`; `stash` unless its first argument is `list` or `show` — bare `git stash`, a
leading flag or pathspec (`git stash -u`, `git stash -- src`, each a push), `push`,
`save`, `pop`, `apply`, `drop`, `clear`, `branch`, `create`, `store` and an unknown
subcommand; `worktree` with any subcommand but `list` — `add`, `remove`, `prune`,
`move`, `lock`, `unlock`, `repair`, and an unknown one, since a subcommand the table has
not heard of is not one it can vouch for; `checkout -b`/`-B`;
`switch -c`/`-C`; `branch` with a positional argument or `-d`/`-D`/`--delete`/`-m`/`-M`/
`--move`. `clean` and `rebase` are denied whatever follows.

**`git stash list` and `git stash show` are read-only git** (2026-09-26,
`self/features/hook-pipe-redirect/`), approved like `git worktree list`. `stash` used to be
denied whatever followed, on the grounds that `list` is one keystroke from `git stash`;
but `CONVENTIONS.md` tells a worktree session to find its own stash entry by tag, which
that deny made impossible. The first argument decides, not the first positional as for
`worktree`, because a stash's leading flag makes it a push.

Not denied: `git branch --show-current`, `git branch --merged main` (the value of a
listing flag is not a positional), `git branch --list 'feat*'` (after `--list` or `-l` a
positional is a pattern to filter by, not a name to create — the mutating flags are
judged first, so `git branch --list --delete old` is still denied),
`git worktree list`, `git stash list`, `git stash show`, a plain `git push`,
`git checkout -- <file>`, `git reset <file>`. Nor is a `git …` that is an argument rather
than a word (`echo 'git rebase'`, `grep -rn 'git stash' src`): a quoted phrase is one word,
and it is not `git`.

Two spellings git accepts and the table does not list are read as git reads them. A long
option abbreviated to any prefix of at least `GIT_LONG_PREFIX_MIN` characters (`abbreviates`:
`push --force-w`, `push --forc`, `reset --har`, `branch --del`) is the option; git takes a
prefix only when it is unique, which is not known here, so an ambiguous one git would
refuse is denied with the rest. A short flag inside a cluster on `checkout` and `switch`
(`bundles_short_flag`: `checkout -qb x`, `switch -qc x`) is the flag, as `-fu` is a force
on `push`.

A git command whose location is a pattern cannot be read: a `-C`, `--git-dir` or
`--work-tree` value holding an unquoted `*` or `?`, or a subcommand word that is one
(`git_location_is_pattern`). Which directory git runs in is then whatever the pattern
matches, so the command is denied as one that mutates (`GIT_UNREADABLE_ARGS`) in both
profiles, `git -C se?f status` included. A bracket or an extglob in the same place is
outside the grammar, and the line is denied whole. A quoted pattern is a literal and keeps
its prompt.

Known and not denied, each a prompt and never an allow ("The contract", best-effort): a
git alias, a spelling git adds that the table does not list, and a `+<refspec>` push that
names no protected branch (pinned as a prompt by `self/tests/hook-cloud-profile.sh`; its
owner ruling is pending in `self/BACKLOG.md`).

The check runs after the `cd` deny and before the approval analysis, and like the `cd`
deny it needs neither `CLAUDE_PROJECT_DIR` nor `cwd`.

#### The git shape, by profile

`GIT_DENY_REASON` describes the **local** layout — run the start from the primary
checkout, edit inside `.worktrees/<slug>` — which is wrong advice in a Claude Code cloud
container, where the container IS the feature's checkout on its assigned branch. So the
reason is chosen by profile (`self/features/review-base-and-cloud-hook/`), the profile
coming from `env_profile.py`, imported in-process — this file spells neither profile
variable:

- **local** (and an invalid `AGENTTOOLING_PROFILE`, or a missing module, which read as
  local): `GIT_DENY_REASON`, unchanged, and no subprocess is run. The one local change is
  the push to `main` below, refused with `GIT_PUSH_PROTECTED_DENY_REASON` (when the line is
  also a ref-moving shape, `GIT_DENY_REASON` wins); every other case in
  `self/tests/allow-repo-commands.sh` answers as before.
- **cloud**: `GIT_CLOUD_DENY_REASON_TEMPLATE` — still `LIFECYCLE.md` rule 2, then: this
  container is the feature's checkout on `<branch>`, no worktree and no other branch to
  make, switch to or push; commit on `<branch>` and push only it. When a tracked manifest
  under `<features dir>/*/README.md` names the branch as its `branches[0]` (the reading
  `session-start.sh` makes: `git grep` narrows, the fence decides, a fence with no
  branches reads as its slug), it names that feature, its manifest and
  `<prefix>feature-close.sh [--self] <slug>` (`GIT_CLOUD_STARTED_TEMPLATE`); otherwise the
  start to run here, `<prefix>feature-start.sh [--self] <slug>`
  (`GIT_CLOUD_UNSTARTED_TEMPLATE`). `<prefix>` and `--self` come from where this file sits
  (`repo_shape`): at `<root>/hooks/` it is agentTooling's own checkout (`./`, `--self`,
  `self/features`), otherwise a consuming repo (`./agentTooling/`, `plans/features`). It
  never mentions `.worktrees/` or the primary checkout. When the branch cannot be read it
  says "this session's assigned branch" instead; the reason never fails to be emitted.
- **cloud, off the feature's branch**: `GIT_CLOUD_OFF_BRANCH_TEMPLATE`
  (`self/features/cloud-off-branch-remedy/`). A container the platform restarted comes back
  cloned on `main`, so the template above would offer "commit on `main`, push only `main`"
  — the forbidden action — as the remedy. When the checkout is on
  `policy.GIT_PROTECTED_BRANCH` or detached and a refused `git switch`/`git checkout`
  names (`switch_target_names`: positionals before `--`, and a `-b`/`-c` value) a branch
  that a manifest records as `branches[0]` (`off_branch_target`: the name as written, a
  remote-tracking `origin/<x>` as `<x>`, read with `started_feature` over the checkout's
  tracked manifests and then over the target commit's own tree, where feature-start.sh
  committed the manifest), the reason is this one instead: the container is off
  `<target>` (feature `<slug>`, its manifest), a cloud session cannot switch to it, and the
  remedy is a fresh session launched on `<target>` or the human checking it out here; it
  never says to commit or push the base. The refusal itself is unchanged — no carve-out
  allows that switch. The extra probes run only on that refused path.
- **cloud, detached at the branch's tip**: `GIT_CLOUD_ATTACH_TEMPLATE`
  (`self/features/detached-at-branch-tip-attach/`). A session launched to continue a
  feature's branch can come up with HEAD detached exactly at `origin/<branch>`, the local
  `<branch>` a stale ancestor left by a cached clone; a fresh session reproduces it, so
  the off-branch remedy does not cure it. When the checkout is detached and
  `attachable_branch` finds such a branch — `for-each-ref --points-at HEAD
  refs/remotes/origin`, a tracked manifest naming it as `branches[0]` (`started_feature`),
  and the local ref absent or an ancestor of HEAD (`merge-base --is-ancestor`), the
  reading `plan-runner-roots.sh`'s `attachable_branches` makes — **every** cloud refusal
  there (`checkout -B`, `switch -C`, `branch -f`, a plain switch to the stale branch, a
  push) gets this reason instead: the shape, that a fresh session will not cure it, and
  the one command, `<prefix>attach-branch.sh [--self] <branch>`, which checks the same
  conditions and points the branch at HEAD and checks it out, moving nothing. The ref
  movers stay refused — the settings file's prefix rules refuse them whatever this hook
  says — and the script itself is not on the read-only entry-point list: like
  `feature-start.sh` it moves a ref, so it prompts. The probe runs only on a refusal
  from a detached HEAD.

And in the cloud, **two more shapes** are denied with that reason — `policy.py`'s
cloud-only entries, which are hook-only (no prefix can express them, so the settings file
does not change):

- **switching away** (`CLOUD_SWITCH_AWAY`): `git switch <x>` for any `x` but the current
  branch, `git switch -`, `--detach`/`-d`, `--orphan`; `git checkout` with one positional
  that is `-` or that git resolves to a commit (`rev-parse --verify --quiet <x>^{commit}`)
  or that names a remote-tracking branch (`origin/<x>`, which `git checkout <x>` would
  turn into a local branch), unless it is the current branch, `HEAD` or `@`;
  `git checkout --detach`, `--orphan`. A **file checkout is never a switch**: anything
  after `--`, `-p`/`--patch`, `--pathspec-from-file`, two or more positionals, or one git
  cannot resolve (a path) keeps today's answer. On a **detached HEAD**, where there is no
  current branch to leave, the same shapes are refused only when they would move the
  working tree (`detached_switch_moves`): `-`, `--orphan`, or a target that resolves —
  as written, else as `origin/<target>` — to a commit other than HEAD's. A switch landing
  on HEAD's own commit (`git checkout <branch>` whose local ref already IS HEAD,
  `git switch --detach`, `git checkout origin/<branch>` at HEAD) is not refused.
- **pushing elsewhere** (`CLOUD_PUSH_ELSEWHERE`): `git push` with `--all`, `--branches`,
  `--mirror`, `--tags`, `--delete`/`-d` (also inside a short cluster) or `--prune`, or a
  refspec — `[+]<src>[:<dst>]`, after the first positional, which is the remote — whose
  destination (`dst`, else `src`; `HEAD`/`@` the current branch; `refs/heads/` stripped)
  is not the current branch, or whose `src` is empty (`:x`, a deletion). Plain `git push`,
  `git push origin`, `git push origin HEAD` and `git push origin HEAD:<current>` keep
  today's prompt (unless the current branch is `main`, below); `git push [-u] origin
  <current>` is approved in the cloud when the feature is started, next.

**The one cloud approval: the started feature's own push** (`own_push_allowed`,
`self/features/cloud-checkpoint-push/`, narrowed by `self/features/own-push-real-gitdir/`).
A cloud container is reclaimed with whatever it never pushed, so — approval side, after
every deny above has had its say — `git push [-u | --set-upstream] origin <B>` is approved
silently in the cloud when all of these hold, and approves nothing otherwise (the answer is
always the prompt, never a deny; the order below is the order the checks run, cheapest
first):

- the push is the **whole command**: in a sequence with anything, even an approved read
  (`git push origin <B> && cat README.md`, `ls; git push origin <B>`), it is sent back with
  "run the push alone" (`own_push_alone_reason`, `OWN_PUSH_ALONE_REWRITE_REASON`), and in a
  pipeline (`git push origin <B> 2>&1 | tail -3`) or beside a redirect to a file it prompts
  (one write per Bash call, `self/features/hook-silent-allow-sweep/`, item 4);
- the words are exactly that, with **nothing before `push`**: no `-C`, `--git-dir`,
  `--work-tree`, `-c` or any other global option, and no env assignment — each of them moves
  the git directory, and a literal shape is simpler to hold than judging where a location
  resolves. After `push`: at most one of `-u` / `--set-upstream`, the remote word exactly
  `origin` (`OWN_PUSH_REMOTE`), and one branch word `<B>` — a plain name
  (`OWN_PUSH_BRANCH_RE`), never `HEAD`/`@`, `refs/heads/…`, `+<B>`, `<src>:<dst>` or
  `main`. Any other flag (`--no-verify`, `-o`, `--repo`), a second refspec or another
  remote prompts as before; a force push is denied before this is reached. `git -C <root>
  push …` therefore prompts, as `hook-cloud-profile.sh` T pins;
- the profile is `cloud` (`profile_is_cloud()`); the profile is read after the words, so a
  non-push command, and any push locally, runs no git but the config listing of an approved
  read (G10);
- the payload's `cwd`, realpath'd, **is the project root**: a push from a subdirectory of
  the root prompts (Q7);
- git uses **the root checkout's own git directory**. The hook finds that checkout by
  walking the filesystem (`own_checkout`), not by asking git: the nearest directory at or
  above the root holding a `.git` entry, whose git directory is that entry when it is a
  directory, or the path on the `gitdir:` line when it is a regular file (a linked
  worktree); a symlink, an unreadable file or no `.git` at all prompts. Then `git rev-parse
  --absolute-git-dir --show-toplevel`, run in the root with the hook's own environment,
  must report that git directory and that checkout, both compared by realpath. This is the
  audit's gap: a git directory written as plain files under the tree (`plans/evil2/`, with
  `core.worktree` naming the root and `remote.origin.push` aiming at `main`, or with an
  `ssh://` origin and `core.sshCommand`) contains no `.git` in any path, so no write rule
  covers it, and `git -C plans/evil2 push …` used to be approved. With no `-C` the plant is
  never reached; a bare-repo shape (`HEAD`, `objects/`, `refs/`) planted in the root
  itself, a `core.worktree` in the real config and a `GIT_DIR` in the hook's environment
  each give another pair and prompt. A root that is a subdirectory of its checkout (the
  vendored `agentTooling/`, or a `--self` run) and a linked worktree keep the approval
  (`hook-cloud-profile.sh` Q7);
- the **effective config** holds no key outside the hook's allowlist for a push
  (`config_allows`, G10; "Editable inputs", below), and, as before that allowlist, read
  with `git config --list -z` in the root (every scope:
  system, global, the repo's `.git/config`, `config.worktree`, includes, and the command-line
  scope the environment's `GIT_CONFIG_*` build), holds none of these keys
  (`OWN_PUSH_PRESENT_KEYS`, `OWN_PUSH_PRESENT_KEY_RES`; present at all means a prompt):
  `remote.origin.push`, `.pushurl`, `.receivepack`, `.vcs`, `.mirror`, `remote.pushdefault`,
  `branch.<any>.pushremote`, `core.sshcommand`, `core.hookspath`, `core.fsmonitor`,
  `push.recursesubmodules`, `push.gpgsign`, `pager.push` (git runs the pager it names),
  `submodule.recurse` (git reads it as `push.recurseSubmodules=on-demand` when that is
  unset, so the push would run in a submodule's own git directory), `push.followtags` (it
  pushes annotated tags beside `<B>`, and the approval is for one ref), `hook.<any>.event`
  and `hook.<any>.command` (config-based hooks: git 2.43 ignores them, a newer git runs a
  `pre-push` command with no file in `hooks/`), `include.path` and `includeif.<any>.path` (the included file could change between the
  probe and the push), and `credential.helper`, `credential.<any>.helper` and `core.askpass`
  (git runs the program they name when the server asks for credentials, and a `!`-prefixed
  helper is a shell command; `own-push-credential-keys`). Every `<any>` above includes the
  empty subsection: `[credential ""]` lists as `credential..helper`, git honours it for
  every url, and so `branch..pushremote`, `includeif..path` and `hook..command` prompt too
  (`.*` in the regexes, not `.+`; Q8 has the raw-text rows). The **transport** is checked
  too (`own-push-transport-keys`, Q10): `remote.<any>.proxy` prompts, and `http.*` is
  deny-by-default — any `http.<var>` or `http.<url>.<var>` whose variable is outside
  `OWN_PUSH_HTTP_SAFE_VARS` (`proxyauthmethod`, which the cloud's `~/.gitconfig` sets,
  `postbuffer`, `lowspeedlimit`, `lowspeedtime`, `maxrequests`, `minsessions`, `version`)
  prompts, so a proxy, `sslverify`, `curloptresolve`, a CA, certificate, key or cookie file,
  `extraheader`, `emptyauth`, `followredirects`, the `proxyssl*` keys and any variable a newer
  git adds each prompt. The approval also prompts when
  `GIT_ASKPASS` or `SSH_ASKPASS` is **non-empty** in the hook's environment (git runs it the
  same way; an empty one runs nothing, and the cloud container sets `GIT_ASKPASS=` empty, so
  an empty value approves), and when any of `GIT_EXEC_PATH`, `GIT_SSH`, `GIT_SSH_COMMAND` or
  `GIT_PROXY_COMMAND` is **set** at all (`OWN_PUSH_HELPER_ENVS`: git runs `git-remote-https`
  and its other helpers from `GIT_EXEC_PATH`). The probes run with `GIT_CONFIG` removed from
  their environment (`GIT_PROBE_DROPPED_ENVS`): it replaces the file `git config` reads and no
  other git command's, so a url-only `GIT_CONFIG` once hid every key above from the probe
  while the push still read them (`self/features/hook-silent-allow-sweep/`, items 2-3). The
  environment checks read the HOOK's environment: the Bash tool's shell is initialised from
  the user's profile, so a `GIT_ASKPASS` exported only from a shell rc file reaches the push
  but not the hook. `push.default` is absent, `simple` or `current`. `remote.origin.url`
  has exactly one value, an `https://` or `http://` url, and `git remote get-url --push --all
  origin` prints exactly that one line: a `url.*.insteadOf` or `pushInsteadOf` that applies
  to the url changes the line and prompts, one that does not (every cloud container injects
  `url.https://github.com/.insteadof=git@github.com:` and the `ssh://` twin in the
  command-line scope) does not, so the check is not "any `insteadOf`". A non-zero exit, a
  timeout or a record that does not parse prompts. The rest of `credential.*`
  (`credential.interactive`, `credential.username`, ...), `http.proxy*`, `gpg.*`, `user.*`,
  `push.negotiate` and `remote.origin.proxy` are deliberately not read: none names a program
  git runs on a push, the cloud sets some of them itself (`credential.interactive=false`),
  and the proxy keys reroute the transport under TLS and run nothing. Q7 has one row per key
  and per url shape; Q8 has the credential keys, the global-config helper and the askpass
  environment rows;
- neither `pre-push` nor `reference-transaction` exists (as any file type) in
  `<git rev-parse --git-common-dir>/hooks/`: the two hooks a push runs locally
  (`core.hookspath` already prompts, so the default directory is the only one to look in);
- git reads the current branch as `<B>` (`checkout_state`), run from the root;
- a **tracked** manifest names `<B>` as its fence's `branches[0]` (`started_feature`, the
  same reading `session-start.sh` makes): a manifest that lists it second, or only mentions
  it in prose, does not count. The manifest is read **as committed at `HEAD`**
  (`started_feature(..., tree=GIT_HEAD)`), never from the working tree: a commit is a write
  that goes to the human, an uncommitted edit is not, and `HEAD` is what the push sends, so
  editing `branches[0]` to name the current branch approves nothing until it is committed
  (`self/features/hook-audit-gaps/`, B3; `hook-cloud-profile.sh` Q5). The commit is read as
  git stored it, **replace refs ignored**: `own_push_allowed` sets
  `GIT_NO_REPLACE_OBJECTS=1` (`GIT_NO_REPLACE_ENV`/`GIT_NO_REPLACE_ON`) in the hook's own
  environment before its `HEAD` probes, so a `refs/replace/` entry laid over the committed
  manifest's blob — a ref no commit records and no human approved — approves no push
  either (round 2's hardening; Q6, which proves the ref live first).

Every probe that fails (no repo, a detached HEAD, git missing, a timeout) approves nothing:
the answer is today's prompt. It is the hook's alone — `policy.py` and the rendered
`permissions.deny` do not change, so `.claude/settings.json` is unchanged — and it is the
only write the approval side ever vouches for. A line chaining it with a command the
hook does not approve is still the "mixes reads with one write" rewrite
(`self/tests/hook-cloud-profile.sh` T and Q).

A redirect is never read as a refspec: the git rules read the words of the reader's
commands, and a redirect (`2>&1`, `>out`, `2>/dev/null`, `<in`, in any position) is no
word of its command. `git push -u origin <current> 2>&1 | tail -3` is a push of
`<current>` alone, and `git push origin main 2>&1` and `git push origin other > log` are
still refused. A quoted digit or operator is the literal argument it is: `git push -o ';'
origin HEAD:main` is read as the push it is, and `grep ';' README.md` is approved. A
descriptor the grammar does not hold (`3>x`, `{fd}>x`) puts the line outside it.

**Outside the grammar nothing is read finely.** A line holding a `$(…)`, a backtick, a
`<(`/`>(`, a `<<` that is not the heredoc word, or a `case` is outside the simple line. It is
never approved, and when it names git it is denied whole: `echo $(git push origin main)`,
`echo "$(git push origin main)"` and `git push -o >(cat) origin HEAD:main` alike, where the
last two were prompts before `hook-allowlist-deny`. `git commit -m "$(cat <<'EOF' … EOF⏎)"`
keeps working because the heredoc word is in the grammar: the reader returns the message
as one word, and the commit is judged like any commit. (A push names its branch as a
literal, `git push -u origin <branch>`: `git push -u origin "$(git branch
--show-current)"` is outside the grammar and denied in both profiles, with the reason
saying to run the substitution first and write its output in.) On a checkout whose
orchestrator ledger cannot be read, the build-script deny — the one deny every session
there gets — is coarser still: a line outside the grammar, and a raw command holding a
`$(`, a backtick, `<(`/`>(`, a `<<`, `$'…'`, `$"…"` or `${…}` (the heredoc word among them),
is refused outright, before any reading, with `UNREADABLE_LEDGER_REASON` (repair `.git` or
the ledger, or write the command as plain literal words; `unreadable_ledger_refuses` in
`build_script_denial`). A line in the grammar is read for a build script on the reader's
commands (`invokes_build_script`). A finer reading on that path is out of scope by design:
each one met a new spelling
(`self/features/orchestration-record-fixes/NOTES.md`, rounds 12–13). A redirect that writes a file is a write: that push prompts, it is
not denied (`self/tests/hook-cloud-profile.sh` T; `self/features/orchestration-record-fixes/NOTES.md`
→ round 9).

`--repo <r>` / `--repo=<r>` names the remote, so after it **every** positional is a
refspec: `git push --repo origin x` is judged like `git push origin x`, in both judges. A
`--repo` with no value consumes nothing and is never a crash.

And in **both profiles**, a **push to `main`** (`PUSH_TO_PROTECTED`, round 2): a `git
push` with a refspec whose destination, read as above, is `GIT_PROTECTED_BRANCH` —
`origin main`, `-u origin main`, `HEAD:main`, `x:main`, `+main`, `refs/heads/main`,
`--repo origin main`, a deletion (`:main`, `--delete origin main`), any remote, behind git's
global options or inside a chain. Locally it is read from the **words alone, no git
probe**, so `HEAD`/`@` and a push with no refspec are not resolved: a bare `git push` while
on `main` locally stays a prompt. Locally the reason is `GIT_PUSH_PROTECTED_DENY_REASON`
(agents never push `main`; push the feature's branch; work reaches `main` only through the
PR `feature-close.sh` opens and a human merges — `LIFECYCLE.md` rule 2, steps 6–7); in the
cloud it is the cloud reason, and there the current branch resolves `HEAD` and a bare
`git push`, so either on `main` is refused too. `main` as a source only (`main:x`), and
`mainline`, `feature/main`, `main-x`, are not a push to `main`
(`self/features/review-base-and-cloud-hook/NOTES.md` rulings 21–29).

What the hook needs from the repository — the checkout's root and branch (one
`git -C <dir> rev-parse --show-toplevel --symbolic-full-name HEAD`), whether a checkout
argument is a commit (up to two more), the started feature (a `git grep`) — is asked only
on the cloud path of a git command that could be denied: a switch, a checkout or a push,
or an already-denied shape whose reason needs the branch. Never locally, never for a read
(`self/tests/hook-cloud-profile.sh` X1–X3, under a logging `git`). The one git a read runs,
in every profile, is its config listing: two `git config --list -z` probes before a
read-only git is approved ("Editable inputs", below; G10). `<dir>` is the payload's
`cwd` (else `CLAUDE_PROJECT_DIR`), moved by each `-C <path>` among git's global options.
Every probe is bounded (`GIT_PROBE_TIMEOUT_SECONDS`) and any failure — no repo, no git, a
timeout, a detached HEAD for a push — leaves the cloud-only shapes silent: today's answer,
never a crash and never an allow. (A detached HEAD's switch is read as above.) An env prefix (`AGENTTOOLING_PROFILE=local git push …`) is not
read as git by either deny, so it stays an ASK; it changes that command's environment, not
the hook's.

**Both sides read past git's global options now, but not the same ones**
(`self/DESIGN-2026-09-18-minutes-slug-and-quoting.md` §5b). The deny side skips the whole
of `GIT_GLOBAL_VALUE_FLAGS` (`-C`, `-c`, `--git-dir`, `--work-tree`, `--namespace`,
`--exec-path`, `--config-env`) to find the subcommand, because finding a *mutating*
subcommand behind an option is never a risk. The approval side skips only
`GIT_GLOBAL_LOCATION_OPTIONS` — `-C`, `--git-dir`, `--work-tree` — each of which names a
location and nothing else, so confining its value to the project root is the whole of what
it can do. `git -C <a path inside the root> status`, the commonest read a coordinator
makes across its own worktrees, is therefore approved rather than prompting; before this
only the deny side skipped anything, so `-C` read as the subcommand and matched nothing.

The asymmetry is deliberate and the four left out are the reason: `-c` and `--config-env`
set arbitrary config, so `git -c core.pager='sh -c id' log` runs `sh`; `--exec-path` moves
where git looks for its own binaries; `--namespace` names a ref namespace rather than a
path, so nothing needs it and unlisted means prompt. **Nothing else in front of the
subcommand is skipped either**, and a bare flag is not exempt for taking no value —
`--paginate`/`-p` forces the pager config names even when stdout is not a tty, so `git
--paginate log` and `git -p -C <root> log` prompt (as does `git --no-pager -C <root> log`,
the accepted cost of a listing rule). A location option whose value is missing or is
itself a flag (`git -C`, `git -C --git-dir status`) names no location and is not approved.

Confinement is **not** repeated in `git_location_args`: `subcommand_allowed` has already
put every argument through `token_confined`, which covers the attached and separate
spellings and every repetition — `git -C <root> -C /tmp status` fails there on the second
value. Finding the subcommand is not approving it, either: `git -C <root> branch new` and
`git -C <root> worktree add x` are still denied by the deny side, and the forbidden-flag
list still applies to what follows the subcommand (`git -C <root> diff --ext-diff`
prompts).

**Confined is not enough: the read must use the root checkout's own git directory**
(`self/features/hook-planted-gitdir/`). A bare git directory written into the tree as plain
files (`HEAD`, `objects/`, `refs/`, a `config` naming `core.fsmonitor` or `diff.external`)
is a path inside the root, and git discovers it, so `git -C <root>/plans/evil status`,
`git -C … diff --no-index a b`, a `git status` whose cwd is the plant and `git
--git-dir=plans/evil log` used to be approved and ran what it named. Now
`read_uses_own_gitdir` finds the git directory the read would use — the `--git-dir` value,
resolved after every `-C`, or else a walk up from the cwd moved by every `-C`, stopping at
the first directory holding a `.git` entry or a `HEAD` (git stops at no other kind, so it
never stops earlier) — and approves only the root checkout's own (`own_checkout`, the
filesystem walk the cloud push uses), its common directory, or a direct child of
`<common>/worktrees/`, so a real linked worktree under `.worktrees/` stays approved. A
nested repository's `.git` is neither and prompts too. A walk that finds no repository at
all approves as before: git reads no repository config then. **No git runs for this
check** — asking git would read the planted config — so the "never for a read" above
holds. Any failure prompts. A location value (`-C`, `--git-dir`, `--work-tree`) that bash
would expand as a pattern — a `*`, `?` or `[`, or an extglob group, anywhere in it
(`location_is_pattern`) — is never approved: `git -C plans/e?il status` named no directory to the
walk while bash ran git in `plans/evil` (`self/features/hook-silent-allow-sweep/`, item 1).
Since `hook-allowlist-deny` the unquoted ones do not reach this check: a `*` or `?` is
denied by the git shape ("A git command whose location is a pattern", above) and a bracket
or an extglob group puts the line outside the grammar. A quoted one, a literal, prompts here. Out of scope, each in `self/BACKLOG.md`: a writable real
`.git/config` and git variables in the hook's own environment (`GIT_DIR` there moves every
read past this check).

### The run-time-value shape

An assignment whose own `$NAME` is used later on the line (`X=/p; cat $X/f`, `export X=/p
&& ls $X`) had a shape deny of its own until `hook-allowlist-deny`. It went with the
readers it used: such a line is outside the grammar for its `$X`, and the variable rewrite
("The rewritable shapes" below, `VAR_USE_REWRITE_REASON`) gives the same advice, to inline
the literal. What changed is the kind of deny: the rewrite counts toward the escalation
and decays to an `ask`, where the shape deny did not (design §7, decision 2). An
**environment prefix** (`X=1 make`) is in the grammar and is not denied; it is read past
by the shape denies and never approved.

### The rewritable shapes

The rest of the rule — no `$(…)` in a path, no heredoc into an interpreter — used to stay
prose in `CONVENTIONS.md`, on the grounds that a deny must not demand a rewrite
(`self/DESIGN-2026-09-16-lifecycle-restructure.md` §3.7). That was the wrong trade: such a
command fell through to the human's prompt, which cost an approval and taught the model
nothing, and there is a rewrite that always works. **Decided 2026-09-17, superseding
§3.7**: a command the analysis cannot read is denied with the rewrite as its reason, and
the human is only asked once the model has tried.

Seven shapes. Six hide code from anyone reading the command line:

| Shape | Example |
|---|---|
| a heredoc feeding anything but `cat` | `python3 - <<'EOF'`, `bash <<EOF` |
| code as a string at a command position | `python3 -c`, `bash -c`, `node -e`, `perl -ne`, `eval`, and the same behind `xargs` or `find -exec`/`-execdir`/`-ok`/`-okdir`. The scan for the code flag stops at the first non-flag word, so a *script's* own `-c` is the script's business: `python3 tool.py -c config.yaml` is readable and is not denied. |
| a pipe into an interpreter with no script, a redirect after it or not | `… \| sh`, `… \| python3 > out`, `… \| sh 2>&1`. Read by `piped_into_interpreter` over `redirect_members`' members, whose words have every redirect taken out — `opaque_segments` kept `>` and its target as words, so `ls \| sh > out` read as `sh` running a script named `>` and prompted. An input redirect from a file is the script: `ls \| python3 < a.py` stays readable. A pipe whose right-hand side starts on the next line (`ls \|` then `sh`) is still a pipe. |
| a program decided at run time | `$CMD …`, `${CMD} …`, `$(which x) …` |
| a `$(…)` or backtick inside a word that is a path | `ls $(cd dir && pwd)/src`, ``cat `pwd`/README.md`` |
| a one-line compound | `for … do … done`, `while`, `until`, `if`, `case` |

The reason is the same for all six: write the script to the scratchpad with the Write
tool and run it by name; or use the Read/Grep tool instead of a one-liner; or inline the
literal you already have.

**The seventh is the plainest, and has a reason of its own.** A line that does not
tokenize at all — a quote left open (`cat 'x`, `ls 'src`) — is a line no reader here can even split into words, so none of the six checks
above, no shape deny and no part of the approval analysis ever judged
it: it printed nothing and cost the human an approval. `does_not_tokenize` denies it with
`UNREADABLE_DENY_REASON`, which names the quote and says to close it, because "write the
script to the scratchpad" is not the fix for an apostrophe. It counts toward the
escalation like the other six. The test is the reader's own: the line is this shape when
`simple_line` stopped at a quote left open, and at nothing it refuses earlier, so a `#`, a
`<<` or a `$'…'` before the quote is what the line is sent back or prompted for instead
(`cat <<'EOF' … don't … EOF` and `ls src # don't` are not this shape). A line that names
git is never this shape: outside the grammar it is denied whole, by a deny that does not
decay ("The deny side", above). `opaque_deny_reason` is the tri-state the three answers meet in — the six shapes'
reason, the quote's, or `None` for a command the analysis can read.

**Exempt.** A heredoc feeding `cat` is a literal string, not code — `git commit -m
"$(cat <<'EOF' … EOF)"` is the shape Claude Code itself uses for a commit message (its body
ends only at a line holding the delimiter alone, with the `)"` after it, as `simple_line` reads the heredoc word;
`EOF)` is body text, so a body whose line begins `EOF)` is not this shape), and
the operator's owner is read out of the substitution it sits in, so `git` is not mistaken
for the program being fed. A `$(…)` that is a *whole* argument decides a value rather
than a path or a program: `x=$(cd dir && pwd)`, `echo $(pwd)`, `ls $(cat f)` and
`AT="$(cd "$(dirname "$0")/.." && pwd)"` are all left alone. An interpreter named in a
flag's **value** (`rg --pre 'sh -c id'`, `git -c core.pager='sh -c id'`) is one token and
not a command position.

**And a `$`, a backtick or a `<` inside SINGLE QUOTES is a literal, not a substitution**
(`self/DESIGN-2026-09-18-minutes-slug-and-quoting.md` §5a). The path check reads a word
through `path_body`, which strips a leading `NAME=` and one layer of surrounding *double*
quotes and leaves single quotes exactly where they are; `unquoted_index`, which reads what
is left, carries its own single-quote state, so a word quoted only in part (`cat
'$HOME'/x`) is judged character by character. Double quotes still come off, because `$`
and a backtick stay active inside them — `cat "$(pwd)/README.md"` really is a path decided
at run time, and `AT="$(cd … && pwd)"` is the whole-argument exemption above. Before this
the check used `word_body`, which strips either quote, so the backticks in `sed -n
'/```json/,/```/p' <file>` read as a command substitution: the line was **denied** as
unreadable when its file sat outside the root, while the same line with a file inside it
was approved by the read-only rule one branch earlier. A literal in single quotes is a
literal, and the human should have been asked. This is a narrowing only — it feeds
`is_opaque`, which runs only after the approval analysis has declined, so it can turn a
deny into a prompt and can never turn a prompt into an approval. The unquoted forms are
untouched: ``cat `pwd`/README.md`` and `` `which ls` src `` are still denied.

And a line carrying any heredoc is judged on the heredoc alone,
since its body lines read as commands to every scanner here — the same guard the other
three denies keep. **With one exception**: when every heredoc feeds `cat`, the segments
*before the first line break* are still checked for a pipe into an interpreter and for
code as a string, because that first line is a command line and not a body (the pipe on
`redirect_members(…, stop_at_line_break=True)`, so `cat <<'EOF' | python3 > out` is the
same deny). Otherwise `cat <<'EOF' | python3` and `bash -c "$(cat <<'EOF' … EOF)"` — the first two rewrites a
model reaches for once `python3 - <<EOF` is denied — would read as a plain `cat`, fall
through to the human's prompt, and reset the escalation counter on the way. The body
lines are after that break, so they stay unjudged and the `git commit -m "$(cat <<'EOF' …
EOF)"` exemption is untouched.

**The check runs last**, after the shape denies and after the approval analysis has
declined to approve. A command this hook understands well enough to allow is readable by
construction; and a command it refuses for what it *does* — `rm -rf src`, `curl …`, `cat
/etc/passwd` — is *refused*, not *opaque*, and still prints nothing. That is the whole
distinction: opacity is about what the command hides, never about whether it was allowed.
(`ls src # list it` was approved until 2026-11-24; a comment is now outside the line the
approval reads, and that line is sent back to drop it: "Eight shapes outside the simple
line", below.)

**Seven more shapes joined them on 2026-09-18**, judged after the seven above and by the
same test for membership: the analysis could not read the command, and there is a rewrite
that always works. Each has a named reason constant, each names the member as written
(`MEMBER_TEXT_MAX_CHARS`), and a line carrying several gets one line per shape.

| Shape | Example | Reason names |
|---|---|---|
| a `$NAME`/`${NAME}` the shell will expand, anywhere in a word — the special and positional parameters (`$?`, `$$`, `$1`) included | `grep x $FILE`, `ls "$HOME/f"`, `cat $1` | inline the literal |
| a word starting with `~` | `ls ~/x` | write the absolute path |
| a brace group the expansion refuses — a quote or backslash mixed into an unquoted brace group, nesting, past `MAX_BRACE_WORDS` | `cat {a,{b,c}}` | expand it yourself, or write a script |
| a `..` **component** of a path token | `cat ../x`, `ls a/../b`, `--out=../x` | write the path from the project root |
| a bare or relative `cd`/`pushd` | `cd src`, `cd` | `cd <absolute path>` as its own call |
| a line break outside a quote or a heredoc, or a `\` continuation | two commands on two lines | one call per line |
| a sequence (`&&`, `\|\|`, `;`) mixing approved members with members only the human can judge | `grep x f && git commit -m m` | which members to run on their own (approved) and which to run alone |
| a member whose program is `sleep`, bare or by path (`SLEEP_PROGRAM`) — added 2026-10-05 by `self/features/execution-profiles` (`self/DESIGN-2026-10-05-cloud-execution.md` §9) | `sleep 60`, `ls && sleep 5` | nobody polls: run it in the background and wait for the notification (`ORCHESTRATION.md`) |

The `sleep` row only tightens: every such line used to fall through to a silent prompt, and
it is judged in the per-member loop beside the others, so on a sequence it is named ahead
of the mixed-sequence rewrite (`ls && sleep 60` is told about the sleep, not about which
member is approved).

**One write per Bash call** is what the mixed-sequence row is for (design §2). A sequence whose
members are **all** ASK (`git add x && git commit -m m`) is one ASK — one prompt, not two;
the rule takes noise out of the prompt, it does not multiply prompts. A **pipeline** is
one command, judged by its members and never split: `./run-review.sh --self x 2>&1 | tail
-25` is ASK for the runner it starts with, and a pipe into an interpreter is still the
deny it always was. A `&` is a job, not a sequence, and is not eligible either.

**Eight shapes outside the simple line joined them on 2026-11-24**
(`../self/features/hook-allowlist-approval/`, `../self/DESIGN-2026-11-19-hook-allowlist.md`
§1, "What is approved today and falls outside"). The approval now reads a line through
`simple_line.py` alone, and these are the shapes that reader refuses which the old reader
approved. Each is judged **first among the rewrites, straight after the approval declines**
(`grammar_rewrite_lines`), and by one test: the line, with the shape rewritten the way the
reason says, is one `command_allowed` approves. So the reason is only ever given where
following it ends in an approval, and a line the hook would not approve anyway (`rm -rf x
# note`, `curl {a,b}`) keeps the verdict it had. The repair is mechanical, runs at most
`GRAMMAR_REPAIR_MAX_STEPS` (8) times on one line, and the repaired text is never approved
and never run: it only decides whether to speak. A line carrying several shapes gets one
line per shape.

| Shape (the reader's condition) | Example | Reason names |
|---|---|---|
| a comment (`COMMENT` at the start of a word) | `ls src # list it` | drop the comment (the Bash call's `description` carries the note) |
| a `#` inside a word (`COMMENT` elsewhere) | `git log -3 a#b` | single-quote the word, or drop what was meant as a comment |
| a simple brace group (`BRACE`) | `ls {src,tests}` | the expansion, written out: `src tests` |
| a bracket pattern (`BRACKET`) | `cat [R]EADME.md` | name the file, or use `*` / `?` |
| a backslash outside quotes (`UNQUOTED_BACKSLASH`) | `echo a \> b`, `ls a\ b` | single-quote the word |
| a lone `&` (`AMPERSAND`) | `ls src &` | the Bash tool's `run_in_background`, one command per call |
| a separator with no command on one side (`EMPTY_COMMAND`) | `ls src;`, `cd <root>/src;` | drop the separator |
| `**` (`DOUBLE_STAR`) | `ls src/**` | `find <dir> -name '<pattern>'`, or one `*` |
| a word starting with `=` (`EQUALS_START`) | `cat =python3` | quote it, or write the path |

Three limits keep the rule to lines it would approve. **A comment is
repaired only when its text is plain** (`GRAMMAR_COMMENT_PLAIN_CHARS`: letters, digits,
blanks and a little punctuation), so `ls # && cd /x` is not told to drop its comment. **A
brace word is judged both ways**, as its expansion and as the literal it would be
single-quoted, as the old approval judged it. And a line that names git never gets here:
outside the grammar it is denied whole ("The deny side"), so `git status # it's` and `git
stash {list,show}`, prompts before `hook-allowlist-deny`, are that deny. **Only a simple group is repaired**: a brace the
expansion refuses is the older row above, unchanged. An adjacent pair of separators (`ls
;; ls`, `ls ||| cat`) is not an empty command the repair drops, and prompts.

**Not rewritable, and therefore ASK.** A `..` in a token that is not a path
(`git diff main...HEAD` carries no `..` component); a CR or a NUL; an environment prefix
(`X=1 make`); a command's output captured to a file (`pytest > out.log`, `cat a > b`,
`cmd | tee log`); a path outside the root; a whole-argument `$(…)`, the documented
exemption above — there is no literal to inline, so the human judges it. Each prints
nothing, exactly as before.

### A file authored through the shell

**Added 2026-09-21** (`../self/features/shell-write-rewrite/`). `CONVENTIONS.md` →
"Shell commands" (its last table row and the "Handed to the human" paragraph) says to author files with the Write and Edit tools and never by shelling
out, because a write made by a subprocess gets past the repo's `Edit` allow and deny rules
and leaves the generic Bash approval as the only check. Nothing enforced it:
`cat >> tests/test_x.py <<'EOF' … EOF` was read as a write and returned ASK, which printed
nothing, and the model learned nothing. The shape always has a rewrite, so by the
membership test above it is a REWRITE. A member **authors a file through the shell** when
content written in the command itself lands in a file:

| Spelling | Example | Not this |
|---|---|---|
| `echo` or `printf` with its output redirected to a path — `>`, `>>`, `>\|`, `N>`, `&>`, `&>>`, attached or separate, anywhere among the words | `echo x > f`, `echo a>f`, `> f echo x` | `echo x 2>&1`, `echo x >&2`, `echo "a > b"`, `echo x > /dev/null` |
| `cat` or `tee` fed literally — a heredoc or herestring on the member, or for `tee` a pipe from `echo`/`printf` or a heredoc-fed `cat` — with output to a path (a redirect, or a file operand of `tee`) | `cat > f <<'EOF'`, `tee f <<'EOF'`, `cat <<< x > f`, `echo x \| tee f` | `cat a > b`, `cmd \| tee log`, `git commit -m "$(cat <<'EOF' … EOF)"` |
| `sed` editing in place — `-i` in any single-dash spelling (`-i`, `-i.bak`, `-Ei`, `-ni`, `-i ''`) or `--in-place[=…]` | `sed -i 's/a/b/' f` | `sed -n 5p f`, `sed 's/a/b/' f` |

A path is any redirect target except `NON_FILE_TARGETS` (`/dev/null`, `/dev/stdout`,
`/dev/stderr`, `/dev/tty`); an fd duplication and a process substitution (`>(…)`) are not
targets at all. **Where the file is does not matter**: the scratchpad, the root and `/tmp`
are all denied, because the Write tool reaches all three and is checked against the rules
the shell write bypasses. `cp`, `mv`, `touch`, `mkdir`, `rm` and `ln` stay ASK — none has
a Write/Edit rewrite that always works — and so does an interpreter script that writes
files (`python3 gen.py`), which is readable and runs by name.

**The reason** (`SHELL_AUTHORING_REWRITE_REASON`) names the member as written and gives
the rewrite: the Write tool for a new file or a whole rewrite, the Edit tool for a change
to an existing one — an append is an Edit anchored on the file's last lines — with the
*why* in one clause, since the session that prompted this knew the rule and broke it for
speed.

**Its own reader.** `opaque_segments` breaks at every `&` and `|`, so `2>&1`, `&> f` and
`>| f` come apart there; `redirect_members` reads the operators the way bash does, with
the same quote, backslash, backtick and `$(…)` tracking — a `>` inside quotes is text, and
a write inside a substitution is not judged. It hands back each member's words with the
redirects taken out, so `tee`'s file operand is never a heredoc delimiter or a redirect
target.

**Where it is judged.** In `command_verdict`, after `command_allowed` has declined and
**before** `opaque_deny_reason`, so `tee f <<'EOF'` — a heredoc into something other than
`cat`, and so the opaque deny before this — gets the Write reason rather than "write a
script to the scratchpad"; a heredoc into an interpreter (`python3 - <<EOF > f`) is still
the opaque deny. When a line carries a heredoc only the text before its first line break
is judged, the cut `segments_before_line_break` makes for the `cat` exemption: the body is
data, so a Markdown body full of `> quote` lines is never read as redirects. A `#` on the
judged text means the line is not judged, the guard every rewrite keeps, and a line whose
quotes are still open at the end is left to the unreadable shape. Only the members that
author a file are named: whatever else the line carries is judged when the model sends
what is left. It is a narrowing of ASK and never touches ALLOW — every case it fires on
printed nothing, or was the opaque deny, before it — and like every REWRITE it counts
toward `OPAQUE_REWRITE_ATTEMPTS`.

**A line carrying a heredoc is judged on the shapes above alone.** A heredoc's body lines
are data, not a command line, so `cat <<'EOF' … cd x … EOF` is a file being written and
not a relative `cd`. The guard is the raw text's (`HEREDOC_OPERATOR in command`), since a
line with a heredoc that is not the heredoc word is outside the grammar and nothing has
placed its body. No other raw-text guard is kept: a comment is no longer set aside, so `ls
src # X=/p; cat $X` is sent back for its `$X` (or, where it would otherwise be approved,
for its comment), where it used to prompt.

**And the reader every one of them depends on tracks both quotes.** `unquoted_index`
carried single-quote state only, so a `'` inside `"…"` opened a span it thought was
single-quoted and everything after it read as literal: `cat "'"$(pwd)/x` is a `$(…)` in a
path that fell through to a prompt instead of being denied. Both quotes are tracked now,
and only one of them hides anything — a `$`, a backtick and a `<<` stay **active** inside
double quotes, so the needle is still reported there; what the double-quote state is for
is knowing that the `'` inside it is an ordinary character.

### Escalation after N rewrites

A deny must not demand the same rewrite forever. The hook counts opaque commands per
caller: the first `OPAQUE_REWRITE_ATTEMPTS` (2) are denied with the rewrite reason, and
the next returns `permissionDecision: "ask"` with a reason saying the command is still
unreadable after two rewrites and is the human's call. **Any command the analysis can
read resets the count** — approved, merely refused, or denied by one of the
shapes alike — because each of those is the model demonstrating it can write something
this hook reads.

The counter is keyed on the payload's `session_id` **and** its `agent_id`. `agent_id` is
present only when the hook fires inside a subagent call (Claude Code hooks reference), and
a subagent's payload carries its *parent's* `session_id` — so without the pair a
delegate's rewrites would escalate its coordinator. A payload with no `session_id` has no
counter at all and is denied every time rather than ever reaching `ask`.

State is one file per key under `$TMPDIR/agenttooling-hook-state/`, named by a digest of
the key so nothing from the payload reaches the filesystem. A missing, empty, corrupt or
unwritable file counts as **zero**: this state may turn into neither a crash nor a deny,
and the safe direction of every failure here is another deny rather than an `ask`.

### Headless runners and the scratch directory

`plan-runner-lib.sh` exports two variables into the `claude -p` it launches, at that one
site (`RUNNER.md` → "The executor's environment"):

- **`AGENTTOOLING_HEADLESS=1`** — the escalation step prints **nothing** instead of `ask`.
  An `ask` is a question for a human and there is none at a terminal in a batch; falling
  through lets the runner's own non-interactive policy decide. The counter still advances,
  so the state is the same as an interactive session's.
- **`AGENTTOOLING_SCRATCH=<dir>`** — a per-pass directory (inside the run's capture
  directory, so the existing teardown removes it; the same launch passes `--add-dir` for
  it, without which `acceptEdits` would refuse the Write). `bash <scratch>/x.sh` and `python3
  [-B] <scratch>/x.py` are approved from it, like the harness's own entry points and for
  the same reason: it is the place the opaque deny tells the model to write a script.
  Resolved through symlinks, so a link out of the directory is not a script in it; the
  file must exist; and the same basename anywhere else, or any of it with
  the variable unset, is not approved. The script **may take arguments**, and each is
  checked like any other path — `token_confined` against the project root, or inside the
  scratch directory lexically *and* through its symlinks. Existence never decides that
  check, though: a relative, non-flag argument (including the value after `=` in
  `--out=../x`) is judged LEXICALLY first, against the project root or the scratch
  directory, whether or not anything is there yet — an argument may well be the script's
  own OUTPUT path, so "names nothing on disk" cannot be the reason it passes. A bare flag
  (`--flag`, `-v`) carries no path and needs no such check. So `bash <scratch>/x.sh
  src/a.py`, `… <scratch>/helper.sh`, `… new-output.txt` and `… --flag` are approved, and
  `… /etc/passwd`, `… ../x` (whether or not `../x` exists) and `… --out=../x` prompt. A
  flag BEFORE the script is not a script: `bash -x <scratch>/x.sh` prompts, since it
  changes how bash runs the file. This is the only rule in the file that reaches outside
  the project root.

### What is approved silently

A command is approved only when the one reader places it in the simple line ("How a line
is read", at the end of this section) and **every** command it returned (the line split on
`&&`, `||`, `;`, `|`) passes, against the payload's `cwd`:

- `cd` — one argument, absolute, resolving inside the root through symlinks.
- Every argument that is a path must resolve inside the root: absolute ones through
  symlinks; relative ones against the effective cwd, expanded as globs first, so
  `dir/*` is judged by what it will actually name. `--flag=value` and `key=value`
  carry their path in the value. A value that names nothing on disk is not a path.
- The program: a read-only program (`READ_ONLY_PROGRAMS`) with none of its writing,
  executing or symlink-following flags (`FORBIDDEN_FLAGS`, whole token or the part
  before `=`; `FORBIDDEN_SHORT_LETTERS`, any letter of a single-dash token, which also
  catches `-ni` and `-i.bak`); `sed` with only `-n`/`-E`/`-r` and a script matching
  *optional address or range, then `p`*, because `w` inside a script writes a file;
  `git` with a read-only subcommand and no `--output`, where `branch` takes only listing
  flags and `worktree` only `list` — and where the subcommand may sit behind the global
  LOCATION options `-C`, `--git-dir` and `--work-tree` (`git_location_args`; their values
  are path-checked by the rule above like any other argument, and no other flag in front
  of the subcommand is read past — see § The git shape), and only when the git directory
  it would use is the root checkout's own or a linked worktree's, never one planted in the
  tree (`read_uses_own_gitdir`, no git probe — § The git shape); a runner prefix
  (`RUNNER_PREFIXES`) — pytest, ruff and mypy **in their read-only forms**, which are
  exact-word allowlists (below), `npx playwright test`, and `npm run` for the named
  scripts only, since `npm run` executes whatever `package.json` says; or one of the
  harness's own entry points below.

#### The runners' allowlists

ruff, mypy and pytest — bare, as a path (`.venv/bin/ruff`) or as `python[3] -m <runner>` —
are approved only in the words `RUNNER_BARE_FLAGS`, `RUNNER_VALUE_FLAGS`,
`RUNNER_CONFIG_FLAGS` and `RUNNER_SHORT_BUNDLES` name (`runner_words`), matched **exactly,
word by word** (`../self/features/runner-write-allows/`). The first version was a denylist of
the flags known to write, and each of three audits found another: a flag that is not
listed is a flag this hook has not read, so it prompts.

- **Exact match.** No prefix is read as its flag, so an abbreviation prompts. mypy takes
  them (`--inst` runs as `--install-types`); pytest 9.1.1 does not, and an older one did.
- **Value flags** are listed as such: the value is the next word, or the `=` of a long
  flag, and starts with neither `-` nor `@`. An attached short value (`-kfoo`, `-n4`) is
  not a listed word and prompts.
- **Positionals** are files and node ids, already path-checked like every argument.
- **`@`.** Any word that starts with `@` is no approval, positional or value: mypy and
  pytest both read `@file` as a file of further arguments, which hides any flag.
- **A bare `--`, an unknown flag, `-`** prompt.
- **ruff** approves `check [flags] [paths]`, `format --check|--diff [flags] [paths]`,
  `version`, `rule <code>` and `--version`/`-h`; `clean` (deletes the cache), `server`,
  `analyze` and every other word prompt. Global flags come before or after the subcommand.
  `--config <value>` is approved only when the value names an **existing regular file inside
  the root** whose name, as written and as resolved, is one the tool **finds by itself**
  (`runner_config_file_ok`, `RUNNER_CONFIG_NAMES`: `pyproject.toml`, `ruff.toml`,
  `.ruff.toml` for ruff; `mypy.ini`, `.mypy.ini`, `pyproject.toml`, `setup.cfg` for mypy): an
  inline `--config 'fix = true'` is a TOML override that turns `fix` on, and `--config
  fix.toml` holding `fix = true` rewrote the file. mypy's `--config-file` is judged the same
  way (`cfg.ini` with `junit_xml` wrote XML, with `plugins` imported a module)
  (`self/features/hook-silent-allow-sweep/`, item 5).
- **Never listed, and so never approved:** `--fix`, `--fix-only`, `--unsafe-fixes`,
  `--add-noqa`, `--output-file`/`-o`, `--cache-dir`, `--watch` (ruff); `--python-executable`,
  `--junit-xml`, every `--*-report`, `--install-types`, `--cache-dir`, `--sqlite-cache`,
  `-c`/`--command` (mypy); `--basetemp`, `--junitxml`/`--junit-xml`, `--log-file*`,
  `--debug` (it writes a debug log to the next word, overwriting a test file given
  after it), `--resultlog`, `--pastebin`, `-o`/`--override-ini`, `-p`, `-c`, `--rootdir`,
  `--confcutdir`, `--pdb`, `--trace`, `-W`/`--pythonwarnings` (it imports the module named in
  the value's category field, so `-W ignore::antigravity.X` runs that module's import-time
  code) (pytest).
- **pytest's short letters bundle** (`-qx`, `-vv`) and `-r<chars>` over its report set
  are matched by `RUNNER_SHORT_BUNDLES`; the rest of its flags are in the two sets.

`npm run` and `npx playwright test` are as before: named scripts, no flag reading.

#### The harness's own entry points

The commands an executor runs to read the state of its own work. `gate.sh` and
`check-plans.sh` are matched by their **known spellings** relative to the root
(`ENTRY_GATE_SPELLINGS`: `self/gate.sh`, `plans/gate.sh`; `ENTRY_CHECK_PLANS_SPELLINGS`:
`check-plans.sh`, `agentTooling/check-plans.sh`), and only when the script path exists,
resolves inside the root and has **no symlink component below it** (`symlink_free_below`:
`inside` follows links, so a link to another in-root file would otherwise be the script).
A planted `x/gate.sh`, `./gate.sh` at the root or `x/check-plans.sh` carries the basename
and prompts (`self/features/hook-silent-allow-sweep/`, item 6). The
three Python scripts are **pinned** (`pinned_entry_dir`): the lexical path must be exactly
`<root>/<pin>/<script>`, an existing regular file, with no symlink component below the root
and a `realpath` equal to itself, where `<pin>` is the ONE analysis directory beside the
running hook (`hook_analysis_pins`, compared by realpath as `orchestrator_tooling_file`
pins): `analysis/` for a hook at `<root>/hooks/` (agentTooling's own checkout),
`agentTooling/analysis/` for one at `<root>/agentTooling/hooks/` (a consuming repo), and none
for a hook anywhere else. A basename on its own vouches for nothing: `python3
/tmp/report.py`, `python3 ../report.py`, a planted `x/report.py` or `dir/analysis/report.py`
inside the root, a planted copy at the *other* pinned directory (`agentTooling/analysis/` in
the standalone checkout, `analysis/` in a consuming repo), a symlinked `report.py` or one
reached through a symlinked `analysis/` all refuse, and so does one reached through a
symlink that leaves the tree.

**The token must carry a directory component.** `./check-plans.sh` and `self/gate.sh` are
approved; a bare `check-plans.sh` prompts, because bash resolves a word with no `/` along
`$PATH` rather than from the cwd — so the file this analysis found in the repo and the
program bash would run are two different things, and the one bash runs is whichever copy
`$PATH` names first.

| Approved | Held to |
|---|---|
| `gate.sh` | no arguments, or one level label |
| `check-plans.sh` | any arguments (they are `--self` and a slug), no symlink component below the root |
| `bash -n <files>` | only `-n`, at least one file |
| `shellcheck <files>` | no flags, at least one file |
| `python3 [-B] -m py_compile <files>` | at least one file |
| `python3 [-B] <…>/report.py` | at the pinned path, exactly `[--self] <slug>`, `[--self] --all`, `[--self] --rounds-md <slug>` or `[--self] --orchestration <slug>` (`report_shape`); `--arm-root` and `--checkout` prompt. `<root>/analysis/report.py` **requires `--self`**: without it the script writes `<root>/../plans/features/`, outside the root. `<root>/agentTooling/analysis/report.py` writes `<root>/plans/features/` either way |
| `python3 [-B] <…>/capture_planning.py` | at the pinned path, exactly `[--self] --list-sessions [--unclaimed] [--since <date>]` or `[--self] --list-subagents [--unclaimed] [--everywhere] [--since <date>] [--for <repo>/<slug>]` — options in any order, each at most once, a value no word starting `-` (`capture_listing_shape`) |
| `python3 [-B] <…>/manifest.py` | at the pinned path, exactly `[--self] [--orchestration] <slug> get <key>` — a slug matching the lifecycle's pattern, a key no word starting `-` (`manifest_get_shape`) |

Nothing else. `feature-start.sh`, `feature-close.sh`, `stamp-timing.sh`,
`capture_planning.py` in a capturing form, `manifest.py init` and `set-*`, `python3 -c`,
`bash <script>` without `-n` and every other script still prompt: each either freezes a
cost record, rewrites a manifest, moves a ref, or runs whatever it is handed.

**The two flag-reading rows are exact shapes, word by word, not searches**
(`../self/features/python-entry-exact/`). Searching the words for a `--list-` or a `get`
let argparse read something else: the last of a repeated option
(`manifest.py --orchestration A --orchestration get --orchestration=x set-window-to …` ran
`set-window-to`), a unique-prefix abbreviation (`--forc` is `--force`), a decoy value that
looks like a flag (`--since '--list- x'`). So any word the shape does not name, a repeat, a
`--x=y` spelling or a misplaced `--self` is no approval — it prompts — and the hook does not
try to emulate argparse. The three scripts' parsers also set `allow_abbrev=False`, as
defence in depth. `manifest.py get init` is a feature named `get` being initialized, and
fails the shape for its missing key.

This does **not** widen `python3`. The interpreter is approved only in front of
`-m py_compile` or one of those scripts, and every file argument is checked against the
root like any other path.

**How a line is read** (`../self/features/hook-allowlist-approval/`, 2026-11-24;
`../self/DESIGN-2026-11-19-hook-allowlist.md` §1 and §2). `command_allowed` hands the line
to `simple_line.py` and judges **only what the reader returned**: the commands, each a
list of words with their literal values. No `shlex`, no walk over the raw text, no
stripping of redirects by pattern: the three planted-link approvals the design opens with
(`cat 'a >/dev/null b'`, `cat dir/[^i]*`, a double-quoted backslash-backtick path) each
came from a second reader disagreeing with the first, and there is now one. A line outside
the grammar is never approved. On the reader's commands the approval then asks, in order:

1. **The approvable tier** (`approvable`). No environment prefix. No heredoc word. No
   `..`, line break or NUL in any word, quoted or not. The only redirects are `2>&1` and
   an output redirect (`>`, `>>`, `1>`, `2>`, `&>` and their appends) to `/dev/null`
   written bare. Every pattern (`*`, `?` outside quotes) confined: `pattern_confined`
   lists what the word can match from the cwd, component by component, hidden names
   included and an absolute pattern too, and each match must resolve inside the root; a
   pattern matching more than `MAX_PATTERN_MATCHES` (4096) paths approves nothing. A name
   is matched as text and as bytes, so a `?` is confined whether the shell counts
   characters or bytes.
2. **Refusals the old reader made that the tier does not name**, kept so that the
   change only narrows: an empty word (`''`); a word whose value starts with `~`, however
   quoted; and a brace in a word that is not wholly single-quoted (`grep '{a,b}' f` is
   read; `grep "{a,b}" f` prompts, as before).
3. **The per-command rules, unchanged** (`subcommand_allowed`), over each command's
   values: the tables above, the path checks, the older over-approximating check of a
   word that holds a glob character even inside quotes (so `ls '*'` still prompts). A
   `cd` or a `git push` is approved only as the whole line.
4. **One more refusal kept** (`literal_braces_allowed`): a command holding a
   single-quoted brace word must also pass with that word's group expanded, as the old
   reader judged it, so `cat '{a,/etc/passwd}'` prompts as it did. The pass only refuses.
5. **bash** (`bash_refuses`, which no deny asks any more): the line is put to `bash -n`,
   and no bash, a timeout or any output withdraws the approval. A reader that admitted a
   line bash cannot parse costs a prompt, never an approval. The orchestrator's
   record-move approval asks the same question before its ALLOW.

**What that changed.** Three kinds of line the old reader refused whole are read as the
literals they are, and approved when the per-command rules pass them: a `<` or `>` inside
double quotes (`grep "a<b" f`), a quoted operator word (`grep ';' f`, `ls '>' out`), and a
line the fail-closed rule refused for holding `case`, `<<` or `$(` as text (`git log --grep
case -1`, `grep -n '<<' src/a.py`, `echo '$(x)'`; the rule went with the deny side's readers,
`hook-allowlist-deny`).
Everything else only narrowed: the shapes of "Eight shapes outside the simple line" above
are sent back where they were approved, and `ls src &`, `ls src;` and `cat =python3` with
them. **Brace lists are no longer expanded** by the approval; `ls {src,tests}` is sent back
with its expansion written out, and the denies still expand a brace word before judging a
git command ("The git shape"). `self/tests/hook-grammar-differential.sh` check 3 holds the
tier from outside: every line the hook's `main()` approves, over the grammar's corpus, must
pass a second, independent statement of it.

### The orchestrator role

An orchestrator session spawns one implementer session per feature and builds nothing
itself (`../LIFECYCLE.md` → "Orchestrator and implementer sessions"), and its orchestration
record is the role: a session whose id is some record's fence `session` is an orchestrator
(`orchestrator_role.py`, above) — unless the record is a coordinator record (`"kind":
"coordinator"`), which is no role: a subagent's payload carries its parent's `session_id`
(with its own `agent_id`), so a coordinator whose delegates build features would otherwise
have every one of them denied (`self/tests/hook-orchestrator-role.sh` H10). That exemption
is earned by shape (`../self/features/hook-role-hardening/`, F1): a `coordinator` record whose
`features[]` carries a non-null `session` or `branch` — the orchestrator's `add-feature`
shape — is still a role, and every fence of the file is read, so an appended `{}` or
coordinator fence cannot shadow the real one (H11). An in-place rewrite of the one fence
(or deleting the record) is caught by the ledger `orchestration-start.sh` keeps in the git
directory, out of the Edit tool's reach (H13), and in a consuming repo put before a human
first by `wire-settings.py`'s ask rules on `plans/orchestrations/**` and the whole
vendored tree `agentTooling/**` (which covers the legacy `agentTooling/self/orchestrations/`). The scripts that build refuse in it themselves; the hook
is the early feedback, with the **same reason** (`refusal_reason`), and two denies that are
not about the shape of a command:

- **`Bash` — the orchestrator allowlist** (`../self/features/hook-role-hardening/`, security
  audit round 3; owner-approved). For an orchestrator session every Bash command is DENIED
  unless every command on the line — a pipeline, or a `&&` / `||` / `;` list — matches one
  of these shapes (`orchestrator_command_allowed`; the table is the `ORCHESTRATOR_*`
  constants in one block of `allow-repo-commands.sh`):

  | Shape | Allowed | Not allowed |
  |---|---|---|
  | readers | `ls`, `cat`, `head`, `tail`, `wc`, `grep`, `rg`, `find`, `sed -n '<N>p'` / `'<N>,<M>p'`, `stat`, `du`, `jq`, `diff`, `sort`, `uniq`, `cut`, `tr`, `date`, `pwd`, `echo`, `printf` over literal paths | `rg --pre`/`--hostname-bin`/`-z`/`--search-zip`; `find -exec`/`-execdir`/`-ok`/`-okdir`/`-delete`/`-fprint*`/`-fls`; `jq -f`/`--from-file`; `sort -o`/`--output`/`--compress-program`; `printf -v` in any spelling (a subscripted name is evaluated arithmetically, which runs a substitution; round 4); `uniq` with more than one operand (words after `--` counted, and the bare `-` is one); `date -s`/`--set`, or any `date` operand that is not a `+FORMAT` (`MMDDhhmm` sets the clock); `tail -f`/`-F`/`--follow`/`--pid`; `diff -l`/`--paginate` |
  | git reads | `status`, `log`, `diff`, `show`, `rev-parse`, `ls-files`; exactly `branch --show-current`, `remote -v`, `worktree list`, `fetch origin <branch>` | any global option before the subcommand (`-c`, `-C`, `--git-dir`, …) or `NAME=` prefix; `--ext-diff`, `--textconv`, `--output`, `--open-files-in-pager`, `--upload-pack`, `--receive-pack`, `--exec`, `--run`, `--show-signature` by any unique prefix, `-O` in a short cluster, a `%G` format; every other subcommand (`git grep` included) |
  | git writes | `add <files>` — each an existing regular file, no symlink, no leading `:`, no glob character, no `.git` component; `commit -m "<literal>"` or `-m "$(cat <<'EOF' … EOF)"`; `push -u origin <branch>`, the branch's name written out — the push rules below still apply; `mv <tooling>/self/orchestrations/<slug> plans/orchestrations/<slug>` — the move `shared_rules.LEGACY_RECORD_REFUSAL` names, of the session's OWN record (`orchestrator_record_move`): a vendored copy, run from the consuming repo's root, the source the directory holding the record that names the session (the record's path as the role lookup returned it, no symlink on it), the destination not yet there and its parents no symlink; and, read at judgment time (`orchestrator_stranded_own_record`, `../self/features/orchestrator-record-move-guard/`: the role lookup's slug can come from the ledger alone, which reads no record), the source's `README.md` a regular file, no symlink, naming this session as an orchestrator (`orchestrator_role.names_role`, the payload's `session_id` threaded through), and the record stranded — the consuming repo's own, not agentTooling's shipped one nor an ambiguous one — decided in the hook's own process from the record's fences (`orchestrator_record_is_stranded`, G9, `../self/features/hook-editable-inputs/`: `analysis/roots.py`'s `legacy_record_claim` rule, through the same shared functions (`orchestrator_role.record_repo_keys`, `shared_rules.record_repo_key`; `../self/features/orchestration-classifier-gaps/`) — the union of every fence's repos, each name normalized, lists the consuming repo and not agentTooling, no fence fails to parse as a record, and the consuming repo's name is not agentTooling's; the vendored `analysis/roots.py` is no longer run, so an edited one approves nothing, though it must still be a regular file and no symlink, as when it was run; any read that fails is no approval); alone on the line, or after exactly `mkdir -p plans/orchestrations && ` (`shared_rules.LEGACY_RECORD_MKDIR`: the printed remedy, since git tracks no empty directory), it is APPROVED outright (`ORCHESTRATOR_MOVE_REASON`, `../self/features/orchestration-start-branch-v2/`) | options on `add`/`commit`/`push`/`mv`; any other `mv` — another record, another file or destination, a third word, another cwd, a standalone checkout's records, a symlinked `plans` or `plans/orchestrations`, a record README that is a symlink, a folder whose README is missing or names another session, a record that is not stranded; the move itself on any line that is not it alone or behind that one lead (piped, doubled, chained with a read: `orchestrator_git_allowed` denies every `git mv` it is handed, `own-push-transport-keys`'s orchestrator addendum); any other `mkdir`, or that one joined by anything but `&&`; a `<branch>` (push or fetch) outside `^[A-Za-z0-9][A-Za-z0-9._/-]*$` or holding `..` — no `+`, `:`, glob or refspec; an unquoted heredoc delimiter, text after its terminator, a delimiter line inside its body |
  | gh | `pr create --title … --body …` (literal or the quoted heredoc), `pr view`, `pr list`, `pr checks` | every other `gh` command; `--web`, `--watch`, `-R`/`--repo` |
  | entry points | THIS checkout's own `orchestration-start.sh` and `orchestration-capture.sh` (spelled `./…` relative to the cwd), `python3 [-B] <its analysis/manifest.py> [--self] --orchestration <slug> get|set-window-to <one operand>` or `add-feature|set-feature <operands…>`, `<its analysis/report.py> [--self] --orchestration <slug> [--checkout <value>]…` (`--self` only as the first argument, `ORCHESTRATOR_SELF_FLAG`: agentTooling's own records, `../self/features/orchestration-records-in-repo/`), `<its analysis/capture_planning.py>` in the plain session's exact listing shape (`capture_listing_shape`, above) | a word that is itself a symlink, or a script that does not resolve (`realpath` against the cwd) to the hook's own tooling directory — a planted `analysis/report.py` at a consuming repo's root or in a records folder; `orchestration-start.sh --session`; a report slug that is not a slug, `--self` without `--orchestration` or anywhere but first, `--all`; any word starting `-` after the manifest scope's slug or as a `--checkout` value — a repeated `--orchestration`, `--orchestration=…` (`../self/features/python-entry-exact/`); a `--` word, a repeat, an abbreviation or any unlisted option to capture_planning.py |

  The line is read by `simple_line` (`orchestrator_read`; design §3, rule 1), with the
  allowlist's narrower conditions applied to what the reader returns. Every word must be a
  plain literal: single quotes are literal, double quotes may hold no `$`, backtick or
  backslash, and outside quotes a word holds nothing the grammar refuses (no `$`, backtick,
  brace, bracket, backslash, `(`, `)`, `&`, `#`, `!`, no non-ASCII character) and no pattern
  (`*`, `?`); no command starts with a `NAME=` assignment; the only redirects are `2>&1` and
  an output to an unquoted `/dev/null`, and each must end at a blank or at the end of the
  line — a separator glued to one (`ls 2>&1;ls`, `ls >/dev/null|cat`) is refused, as it was
  before the allowlist read through the reader, and the spaced spellings (`ls 2>&1 ; ls`,
  `ls 2>&1 |cat`) are read (`orchestrator_ends_at_blank` over the reader's `Redirect.end`;
  `../self/features/hook-allowlist-deny/escalations/01-audit-opus.md`). One expansion is read, and by the reader itself,
  never by a search of the raw line (security audit round 3, R1: a search was blind to
  quoting, so one could hide inside single quotes or be glued to a word): the heredoc word
  `"$(cat <<'EOF' … EOF⏎)"` under a single-quoted delimiter, as the commit message or the PR
  title or body, once on a line (`ORCHESTRATOR_MAX_HEREDOC_WORDS`) and as the last thing on
  it — its `)"` ends the line, so a blank, a tab, a redirect, a separator with more commands
  or another option after it is refused (the reader's `Word.end` against the line's length;
  the same audit's second finding). A pushed branch is a name
  written out: `"$(git branch --show-current)"`, which the allowlist read until
  `hook-allowlist-deny`, is outside the grammar, as is a heredoc under a double-quoted
  delimiter. The heredoc's body ends only at
  a line holding the delimiter alone with the `)"` on the very next line
  (`heredoc_argument_at(…, strict=True)`; hook-audit-gaps, B1: `EOF)" ; ./feature-start.sh zz ;
  echo "⏎EOF⏎)"` is not a message but a command, and is denied with the role reason) —
  and stand as one per-call random
  token, valid only in those positions. A line past `ORCHESTRATOR_MAX_LINE_CHARS` is refused
  unread. A command that
  matches goes on to every judge below exactly like any command (the git push rules, the
  shape denies, the approval); anything else is denied with the role's reason
  (`refusal_reason`) and the list (`ORCHESTRATOR_ALLOWLIST_TEXT`): an orchestrator hands other
  work to a SEPARATE session (`create_session`, or `send_message` to an implementer) or to the
  human. An in-process subagent is no way out (round 3, R8): its payload carries this
  session's id, so it has the Read, Grep and Edit tools but this same Bash list — and exempting
  a subagent's `agent_id` would reopen a delegated build. This replaces the name matching that rounds 1–2
  hardened and that could not close indirection naming no build script (round 2's N2, N3,
  N5, N6, N7): an allowlist closes those by construction. **Other sessions are unchanged** —
  `self/tests/hook-orchestrator-role.sh` H20 runs round 2's 133-command regression set through
  this hook and `origin/main`'s and requires byte-identical answers.

  **What the name matching still does**: `invokes_build_script` and `build_script_denial`
  are kept for one case — a checkout whose role cannot be read (`LEDGER_UNREADABLE`: a
  `.git` that does not resolve, an unreadable ledger, git unavailable or past its deadline)
  and no source names the session (round 3, R4: every source is asked, and one that names
  the session wins over one that cannot be read). There no session
  can be shown not to be an orchestrator, and every session is refused BUILDING — a line that
  names, or may expand to, a build script — with the unreadable reason, and nothing else; the
  allowlist is not applied, so a broken `.git` never locks a session out of ordinary
  commands. Its reading (literal names in non-exempt commands, patterns where a program
  launches, the exempt readers/git/gh/`sed -n`/`bash -n`, the parked heredoc body) is as
  rounds 1–2 left it, with three closures from hook-audit-gaps (round 14's audit): a comment is
  not read, so an apostrophe in one hides nothing (A); the line is judged with every line
  continuation deleted AND as it was written, a run when either reading is one (round 2:
  bash deletes no continuation inside a comment, so `ls # x \⏎./run-plans.sh` runs the
  script, and deleting first hid it in the comment — the audit's E2; a comment in doubt,
  `a=(x)#b; ./run-plans.sh`, is read both ways as on the git deny — E3), a line that does not
  lex is scanned for patterns as well as names (unless
  it holds a heredoc), and an exempt reader piped into a launcher counts a pattern as a name
  (`ls run-p*.sh | sh`) (B); and, because the launcher denylist can never be complete
  (`unshare`, `setpriv`, `prlimit`, awk's `system()`, sed's `e`, `git -c alias.x=!…`), **a
  pattern for a build script in any blank-separated piece of any argument of a non-exempt
  command is a run** (`mentions_build_script_pattern`) (C). Phase 3 added a fourth and
  closed the neighbours its self-audit found. **A file an input redirect feeds a command**
  (`bash < run-plans.sh`, `<>`, `N<`, glued or quoted, before the program or after it;
  `fed_files`) is read like a name in an exempt reader: text to `cat < run-plans.sh`, and a
  run — with the deny the piped script gets, `cat run-plans.sh | bash` — once the line holds
  a command that may launch. Beside a reader that names a build script, **every command that
  is neither exempt nor a plain filter** counts as that launcher, since the list is no more
  complete after a pipe (`cat run-plans.sh | unshare sh`, `| ash`; the filters are
  `BUILD_SCRIPT_FILTERS` — `sort` without `--compress-program`, `uniq`, `cut`, `tr`, `tee`,
  named bare). A bracket expression is read as `?` (`./run-plans.s[^x]`, `[[:alpha:]]`:
  fnmatch knows neither); the words of a line that does not lex end at operators as well as
  blanks (`true;./run-p*.sh;true # '`); the value of an environment assignment is read for a
  pattern (`GIT_EDITOR='./run-p*.sh' git commit`: the shell git hands it to expands it); and
  git's exec flags are refused abbreviated or clustered too (`git grep --open=…`, `-nO…`,
  `git push --receive=…`). The cost, on this path only: a
  bare glob handed to a non-exempt command (`cp * dest`, `tar -cf x.tar *.sh`, `jq . *`) could
  expand to a build script's name and is refused with the role reason; a glob with a
  directory or a suffix that is no build script's (`*/report.json`, `tests/*.py`) is not; a
  line that names a build script in a reader and also runs any other non-filter command is
  refused (`wc -l run-plans.sh && pytest`: send the two separately); `bash -n <
  run-plans.sh` is refused (`bash -n run-plans.sh`, with the file named, is the exempt form);
  and `VAR=<glob> cmd` is refused when the glob could expand to a build script's name. Each
  of these was a prompt before. `bash -n` is approved only as exactly `-n` and paths for every
  session (`files_only` refuses any `-` or `+` word: `+n`, `+o noexec` run the file; N1).
- **`Agent`** — denied when the session is an orchestrator and `tool_input.prompt` is a
  string whose first non-empty line is a `feature: <repo>/<slug>` header, the first line of
  every implementer brief (`../ORCHESTRATION.md` → Rules). It is read by
  `brief_header.parse`, the same parse the brief-header rule below reads, so a header behind
  leading blank lines is caught and `feature: none — <reason>` — an orchestrator's own
  analysis delegate — is not a build and passes. When `brief_header.py` is missing the
  check falls back to a prompt that **starts with** `BUILD_BRIEF_MARKER` (`feature: `). A
  prompt that mentions it mid-text, has no prompt or has a non-string one is not this deny;
  nor is a session that is no orchestrator. On `Agent` the hook never prints an `allow`.

**What stays allowed in an orchestrator session**: in Bash, the allowlist above and nothing
else (its records commit, push and PR among it; H15); every tool that is not Bash; and a
delegate whose brief is not a feature brief. The record lookup runs once per Bash call — every
Bash call now, for every session, since the allowlist needs the role before anything else
(one `os.listdir` and ONE `git log -m --diff-filter=A -p` per records root, each under a
3 s deadline; round 3, R6) — and
for an `Agent` call only when the prompt carries the marker, and only when the payload has a
`session_id`; it reads THIS checkout's `self/orchestrations/` (the
hook's own grandparent directory) and, when that directory is a vendored copy (no `.git` of its
own), its consuming repo's `plans/orchestrations/` (that directory's parent) — working tree and
history alike — so an orchestrator whose record lives in another
repository's agentTooling copy is not refused here (`../self/BACKLOG.md`) — the scripts in
that copy still refuse. The hook never exits non-zero. **The one rule lives in
`orchestrator_role.py`**; `plan-runner-roots.sh` reads it through the CLI, and
`self/tests/hook-orchestrator-role.sh` holds the cases under both profiles and both shapes
(a consuming repo, agentTooling's own).

### The brief header

On `Agent`, after the orchestrator role's deny and only when it did not fire, the hook
judges the brief itself (`../self/features/delegate-cost-claims/`): a `tool_input.prompt`
string whose first non-empty line is not a brief header (`brief_header.parse` is `None`) is
**denied** — a REWRITE-style send-back whose reason, `BRIEF_HEADER_DENY_TEMPLATE`, names the
line to put first (`feature: <repo>/<slug>`, or `feature: none — <reason>`) and why: cost
attribution claims a delegate by that line (`../CONVENTIONS.md` → "Delegate briefs",
`../analysis/README.md` → "The brief header"). Any session, either profile; a call with no
prompt or a non-string one is not judged, a headed brief prints nothing, and the hook never
prints an `allow` on `Agent`. No escalation counter: the fix is always the one line. It
reaches a session because `wire-settings.py`'s `HOOK_MATCHERS` already wires the hook for
`Agent` (a consuming repo gets the entry on its next `sync-plans.sh`). The orchestrator's
deny goes first and reads the same single parse, so an orchestrator's `feature:
<repo>/<slug>` brief is refused with the role's reason and its `feature: none — <reason>`
brief prints nothing. `self/tests/hook-brief-header.sh` holds the cases under both profiles
and both shapes; `self/tests/hook-orchestrator-role.sh` H9 holds the two orchestrator ones.

### Editable inputs

The hook decides on inputs an agent can change, and three rules keep an edit to one from
becoming an approval (`../self/features/hook-editable-inputs/`; G8 to G10 of "The
contract").

**A Bash line that names one is never left to the permission mode (G8).** The inputs: a
feature's `rulings.md` in either layout (`plans/features/<slug>/`, `self/features/<slug>/`),
which the close trusts; everything under the hook's own `hooks/` directory — the modules
it imports, their bytecode, and a sibling a `cp` could plant there — and the vendored
`analysis/roots.py`; and a git directory's `config`, `config.worktree` and `hooks/`. The
Edit and Write tools are asked or denied on each by the settings' rules ("The deny
rules"); a `cp` is not, and `acceptEdits` approves one by itself. So `main()`, once the
approval has declined a line, looks for one of those files among the line's words
(`names_protected_path`), and answers `ask` when it finds one, and `deny` under
`AGENTTOOLING_HEADLESS`, where nobody can answer. An approved read (`cat`, `grep`, `git
diff`, `bash -n`) is approved before the rule is reached.

The answer only tightens. It stands where the hook would otherwise have printed nothing:
for a line it read and did not vouch for, and for a line the rewrite deny has been spent
on (`OPAQUE_REWRITE_ATTEMPTS`), where an attended session is asked anyway and a headless
one would be left to the runner. A line the hook sends back for a rewrite — `echo x >
<rulings>`, `sed -i … .git/config`, `bash -c '…' hooks/policy.py`, a `..` path — is still
sent back, with the rewrite's reason and its count, on each attempt that deny holds for:
were the rule to outrank it, appending any protected path to a line would turn a deny into
a prompt (security audit round 1, B1). So the answer never decays into silence, and the
count is kept exactly as for a line that names nothing (a named line the hook read clears
it, as the silence it replaces did).

"Names" is read from the reader's commands: every word and every redirect's target, and
each piece of one cut at a blank or at `; | & < > ( ) = : , { } $ ! `` ` `` (so `of=<path>`,
`--target-directory=<path>`, `host:<path>` and the line inside `bash -c '<line>'` are
found, and `-t<path>` by dropping the flag's letter). A piece names an input when, read
from where the command runs, it is the file or the directory that directly holds it — the
payload's cwd, and for a git command's words the directory its `-C` options leave it in,
each value joined onto the last as git joins them (`git -C self/features/<slug> restore
rulings.md` names the file; a redirect's target is the shell's and is read from the cwd;
a `-C` value written as a pattern is the git table's deny before it is this rule's): as
written, with `.`, `..` and doubled slashes folded, through symlinks, case-folded (a
case-insensitive filesystem opens `Rulings.md` as the same file), or as any existing path
its pattern matches, where the reader marked the word as holding an unquoted `*` or `?`.
Outside the grammar the pieces are cut from the raw text with its quotes and backslashes
deleted and its brace groups expanded, the hook's own files are also found by their tail
(`…/hooks/<name>.py`), since the front of a path there may be a variable, and a `*`, `?`
or `[…]` pattern is matched against files alone (a bare `*` there is more often a loop's
than a copy's). In the grammar a pattern that matches more than `PROTECTED_MAX_MATCHES`
paths is not read to its end and is asked about as it stands (`sed -i … <features>/*/*`
reaches every `rulings.md`). Six positions are not names: the program a command runs and the script an
interpreter is handed (`python3 -B hooks/wire-settings.py --write` runs a module and
writes nothing to it); every word of `git add` and `git commit`, which record a change
and make none in the tree; the heredoc word; a `gh` argument holding a blank, which is a
title or a body; a `cd`'s directory; and the value of git's own location options (`-C`,
`--git-dir`, `--work-tree`: where git runs, not what it writes). The costs, accepted: a write to any file under `hooks/` through the
shell is asked about, the hook's README included; a not-approved line that only reads one
of these files into something else (`grep -rn x hooks > /tmp/out`) is asked about too; and
`mkdir self/features/<slug>` is, because the directory is where a `rulings.md` goes.

**The record move is decided in-process (G9).** The orchestrator's one approved write, the
`git mv` of its own stranded record ("The orchestrator role"), used to ask the vendored
`analysis/roots.py` whether the record was stranded, and that file is an ordinary tracked
file: edited to answer "stranded" always, it approved the move of agentTooling's shipped
record. `orchestrator_record_is_stranded` now reads the record's fences itself, in its own
process, and runs nothing from `analysis/`. Since `self/features/orchestration-classifier-gaps/`
it decides through the same two functions `roots.py`'s classifier does —
`orchestrator_role.record_repo_keys` (every fence, both readings; None when any fence is no
record's) and `shared_rules.record_repo_key` (names normalized: last path segment, `.git`
dropped, whitespace stripped, case-folded) — and approves the move exactly when `roots.py`
answers stranded: the union lists the consuming repo and not agentTooling, and the consuming
repo's name is not agentTooling's. `../self/tests/hook-editable-inputs.sh` `CLASSIFIER_AGREES`
and `../self/tests/orchestration-records-in-repo.sh` R15 hold the two equal, case by case.
`../orchestration-start.sh` still asks `roots.py` (`../self/BACKLOG.md`).

**Every approved git command runs against a config the hook allows (G10).** A read-only
`git`, the cloud's own-branch push and the orchestrator's record move (held to the push's
keys) are approved only when every key of the effective
config — `git config --list -z` where the command runs, past each `-C` and with its
`--git-dir`: the system and global files, the repository's, `config.worktree`, every
included file, and the `GIT_CONFIG_COUNT` scope of the environment — is on an allowlist the
hook owns (`config_allows`; the `CONFIG_*` tables). A key is on it when, whatever its
value, no approved command runs a program for it, writes a file for it or contacts another
host because of it: identity, colour, advice, the `core.*` storage and line-ending
settings, `init`, `pull`, `fetch`, `merge`, `rebase`, `diff`, `log`, `status`, `branch`
and `tag` defaults, `branch.<name>.remote|merge|rebase`, `remote.<name>.url|fetch`,
`url.<base>.insteadOf`, `safe.directory`, `gc`, `pack`, `index`, `maintenance`. Four
families are allowed by value: an `alias.<name>` that does not start with `!`,
`pager.<cmd>` as a boolean, and `filter.lfs.*` exactly as `git lfs install` writes it.
`gpg.*` is allowed whole because no approved command signs or verifies: a read carrying
`--show-signature` (by any prefix), a `%G` format, or the ref-filter `signature` atom in a
`--format=` or `--sort=` value in any letter case (`git branch '--format=%(signature:grade)'`
and `--sort=signature` verify each branch tip) is not approved (`verifies_a_signature`),
and `log.showSignature`, `format.pretty` and `push.gpgSign` are on no list. Read-only
commands contact no remote, so they also take every `credential.*` and `http.*` key,
`include.path` and `includeIf.<cond>.path` (the included file's own keys are in the listing
and judged like any other), `core.sshCommand`, `core.askPass`, `remote.pushDefault`,
`branch.<name>.pushRemote` and `push.followTags`; the push takes none of those, and keeps
every refusal `own_push_config_allows` had before the allowlist. Anything else — `core.pager`,
`core.fsmonitor`, `core.hooksPath`, `core.worktree`, `diff.external`, `diff.<driver>.*`,
any other `filter.*`, `trace2.*`, `submodule.*`, a `!` alias, a key a newer git adds — is
no approval, and the command prompts as it would with no hook. The keys are listed a second
time without values (`--name-only`) and each record held to its key, so a key whose
subsection holds a line break cannot pass as a shorter one; a listing that fails, times out
or disagrees approves nothing.

What a developer's own `~/.gitconfig` now prompts on, for every git read: a pager
(`core.pager`, `pager.<cmd>` set to a command: `delta`, `diff-so-fancy`), a `!` alias, a
custom diff or merge driver or a filter other than git-lfs, `format.pretty` and
`pretty.<name>`, `init.templateDir`, `core.hooksPath`, `sendemail.*`, and any key this
table has not met. The remedy is the owner's: add the key to the table if no value of it
can make an approved command run something, else keep the prompt.

## What the audit found and closed

Each of these approved something in the first version. All are now refused and asserted
in `self/tests/allow-repo-commands.sh`:

| Bypass | Was |
|---|---|
| `cat $HOME/.ssh/id_rsa` | `$` never rejected; a relative-looking token skipped the path check |
| `sort --output=~/.zshrc f`, `git log --output=…`, `pytest --junit-xml=/tmp/x` | `--flag=value` never split |
| `sed -i.bak`, `sed -ni`, `sort -o/tmp/x` | short flags matched as whole tokens only |
| `sed 's/a/b/w ~/.zshrc' f` | sed's `w` command writes from inside the script |
| `git branch -D main`, `git branch new` | `branch` allowlisted wholesale |
| `rg --pre 'sh -c …'`, `sort --compress-program=…` | exec-through flags not forbidden |
| `cat {/etc/passwd,}` | brace expansion produced a path the checker never saw; now expanded and each word checked |
| `ls \|& sh` | `\|&` is not a separator, so `sh` hid inside the `ls` group |
| `ls x#; rm -rf src` | shlex starts a comment at any `#`, bash only at a word's start, so the `rm` was never lexed; shlex comments are now off |
| `cat link-out/.zshrc`, `head dir/*` | relative paths and globs never resolved through symlinks |
| `grep -R`, `find -L`, `rg -L` | symlink-following recursion reads outside the tree |
| `tree -o f`, `uniq in out`, `npm run <any>`, `npx playwright install` | allowlist too wide |
| `ls > /dev/nullx` | redirect stripped by substring, not whole word |
| `ls <NUL>` | bash truncates at NUL; the analysis read past it |

### The second audit (2026-09-17)

Run against the analysis as it stood with the three denies in place. Each row was tried
against the real hook with a crafted payload before it was called a bypass; each is now
refused and asserted in `self/tests/allow-repo-commands.sh`, beside the near-miss that
must stay **approved**, so a closure that over-reached fails there.

| Bypass | Was | Guard beside it |
|---|---|---|
| `X=/tmp/e/pytest src/a.py` — an env prefix executes `src/a.py` | `program_name()` took the basename of the *assignment* word, so the hook read the next word as an argument to an allowlisted runner while bash read it as the program. An assignment at command position is now refused outright. | `X=1 make`, `FOO=1 ls` still prompt |
| `grep -f/etc/hosts src`, `file -m/etc/hosts README.md`, `rg -f/etc/hosts src` — a read outside the tree | `value_confined` returns True for any token starting with `-`, and where an attached option value begins is the program's business. A flag with no `=` that carries a `/` is now refused outright. | `ls -- src`, `git log --oneline -5`, `--flag=path` (still split and checked) |
| `ls -RL .`, `du -L .`, `du --dereference .` — lists or sizes every file under whatever an in-tree symlink points at | neither reader had a `FORBIDDEN_SHORT_LETTERS` entry; `find -L` and `grep -R` did | `ls -la src`, `du -sh .venv`, `grep -d recurse` (= `-r`, which does not follow) |
| `rg --hostname-bin=id x src`, `rg -z x src` | both run an external program — a hostname binary, a decompressor off `PATH` — like `--pre`, which was already forbidden | `rg -n pattern src` |
| `git show --textconv`, `git diff --ext-diff`, `git blame --textconv` | run whatever the repo's own config names for them | `git log --format=%x41`, `--pretty=format:%H` (formatting only) |
| `ruff check --fix src`, `ruff format src`, `mypy --install-types` — a write and an install | runner prefixes were matched and never inspected. "Repo code runs" covers a suite executing what the repo contains, not a linter rewriting it. A denylist and the `ruff format` report-flag rule closed it; the denylist was replaced by the runners' allowlists (the runner-write audit below). | `ruff format --check src`, `ruff format --diff src`, `ruff check src`, `python -m ruff check src` |
| `capture_planning.py --list-sessions --force` | not reachable to a write today (a listing mode exits first), but `--force` is what makes a capture overwrite a frozen record and a reader should not have to reason about argparse's ordering. Tightened into `CAPTURE_WRITING_FLAGS` — since replaced by the exact listing shape (below). | the other listing forms |

### The propagation audit (2026-11-16)

humanNetworkMap's audit of agentTooling `df98316` found two silent approvals of a write in
`python_entry_allowed`, both from reading flags by search rather than by shape. Closed by
`../self/features/python-entry-exact/`; asserted in `self/tests/allow-repo-commands.sh`
(both profiles) and `self/tests/hook-orchestrator-role.sh` H27 (the orchestrator role).

| Bypass | Was | Guard beside it |
|---|---|---|
| B1: `manifest.py --orchestration A --orchestration get --orchestration=orch-test set-window-to …` | the second positional was `get`, but argparse keeps the last `--orchestration` and ran `set-window-to` on another record's fence; the orchestrator's allowlist checked only the first word | `manifest.py [--self] [--orchestration] <slug> get <key>`, the record tool's four subcommands |
| B2: `capture_planning.py <slug> --forc --since '--list- x'`, `… --al --recapture --since '--list- x'` | a `--list-` prefix anywhere approved, and `CAPTURE_WRITING_FLAGS` matched whole words only, so an abbreviation of `--force`/`--all` passed beside a decoy value; `--force` overwrites `planning.json` with $0.00 | every documented listing form |

### The runner-write audit (2026-11-16)

An independent audit of #147 found silent approvals of writes in the runner allowlist and
in `python_entry_allowed`; main had the same holes. Each row was reproduced against the real
tool in a throwaway copy before it was called a bypass (ruff 0.16.9, mypy 2.3.1, pytest
9.1.1; the results are in `../self/features/runner-write-allows/NOTES.md` → Build log).
Closed by `../self/features/runner-write-allows/`; asserted in
`self/tests/allow-repo-commands.sh` (both profiles) beside the read forms that must stay
approved (`RUNNER_READ_ALLOW`, `RUNNER_WRITE_PROMPT`).

| Bypass | Was | Guard beside it |
|---|---|---|
| F1: `ruff check --config 'fix = true' f.py`, `--config fix=true`, `ruff --config 'fix = true' check f.py` — rewrites the file | an inline `--config` is a TOML override and `RUNNER_FORBIDDEN_FLAGS` did not list it; `--fix` was forbidden by name, `fix = true` by value was not | `--config`/`--config-file` approved only for an existing regular file inside the root (`runner_config_file_ok`); `ruff check --config pyproject.toml src` |
| F2: `ruff check --add-noqa f.py` — appends `# noqa` to the source | not in the denylist | `--add-noqa`, like `--fix`, is not in `RUNNER_BARE_FLAGS`; `ruff check src` |
| F3: `mypy --python-executable <file>` (space and `=`) — runs the file | not in the denylist | not in the mypy allowlist; `mypy src/a.py` |
| F4: ruff `--output-file X`/`-o X` (with `--show-settings` too); mypy `--junit-xml X` and every `--*-report DIR` — each creates the file | the denylist named three ruff flags and one mypy flag | none of them is an allowlisted word; `ruff check --output-format concise src`, `mypy --show-error-codes src` |
| F5: mypy `--install-type`, `--inst` — abbreviations of `--install-types`; `mypy @args.txt` with `--junit-xml` inside | the denylist matched whole words and `argparse` takes any unique prefix; an `@file` is a file of further arguments | exact words only (no prefix is a flag); any word starting `@` prompts. pytest reads `@file` too |
| F6: pytest `--basetemp`, `--junitxml`/`--junit-xml`, `--log-file`, `--debug` (writes to the **next word** — it overwrote the test file given after it), `--resultlog`, `--pastebin`, `-o`/`--override-ini` (`cache_dir`, `log_file`, `addopts=--junitxml=…`), `-p` and `-c` | pytest had no allowlist and no denylist | the pytest allowlist; `pytest -q tests/x.py`, `-k`, `-m`, `--tb`, `-rA`, `-n 4` |
| F7: `python3 analysis/report.py <slug>` in the standalone checkout — writes `report.md`/`report.json` into `<root>/../plans/features/<slug>/`, outside the root | any arguments were approved, and `--self` is what points the script at `<root>/self/features/` | `<root>/analysis/report.py` needs `--self`; `report_shape` is exact; `<root>/agentTooling/analysis/report.py` (which writes inside the root either way) does not |
| F9: a planted `x/report.py` or `dir/analysis/report.py`, a symlinked `report.py`, a `report.py` reached through a symlinked `analysis/` — approved by basename plus `inside()`, which follows links | `entry_script` matched the basename and resolved with `realpath` | `pinned_entry_dir`: the lexical path equals `<root>/analysis/<script>` or `<root>/agentTooling/analysis/<script>`, no symlink component below the root (`symlink_free_below`, which `gate.sh` and `check-plans.sh` get too). The orchestrator's `orchestrator_tooling_file` already pins to this hook's own tooling file and takes `report.py` only as `[--self] --orchestration <slug>`, so it approves nothing the main path now refuses |
| B1: `pytest -W 'ignore::antigravity.X' tests/x.py`, `python3 -m pytest -W ignore::this.X …` — pytest imports the module named in the category field, so its import-time code runs (`antigravity` starts a browser) | `-W` was in the pytest value-flag allowlist | `-W` (and `--pythonwarnings`) is not an allowlisted word and prompts; no parser for its value; `pytest -q tests/x.py`, `-k`, `-m` |
| F10: `-B` was documented as suppressing `py_compile`'s `.pyc` | a wrong description: the `.pyc` is written either way | the "Considered and not a bypass" row is corrected and the write is listed under "Tool caches" below |

F12 (`capture_planning.py --list-sessions … && make` went from a deny to a prompt) is a
prompt on a form the human must judge anyway, and was recorded only.

### Considered and not a bypass

Each was tried; none is. They are here so the next audit does not re-derive them.

| Candidate | Why it is safe |
|---|---|
| an env prefix that changes behaviour (`PAGER=… git log`, `GIT_DIR=`, `PYTHONPATH=`, `LD_PRELOAD=`, `IFS=`) | `subcommand_allowed` refuses any assignment at command position, whatever the name (asserted by `FOO=1 ls` and the `X=/tmp/e/pytest` cases) |
| `grep -d recurse`, `grep --directories=recurse` | the same as `-r`, which does not follow symlinks; `-R`/`--dereference-recursive` does and is forbidden. `grep -D recurse` is a *devices* action, not recursion. |
| `find -H`, `find -P` | `-H` follows only a **command-line** symlink, and every argument is path-checked through `realpath` already; `-L`/`-follow` are forbidden |
| `du --files0-from=…`, `wc --files0-from=…`, `sort --files0-from=…`, `find -newer …`, `grep --file=…`, `git blame --contents=…`, `git diff --no-index …` | the outside path is a token or a `--flag=value`, and the path check refuses it |
| `git grep --open-files-in-pager` | `grep` is not in `GIT_READ_ONLY_SUBCOMMANDS`, so the flag is unreachable |
| `git -c core.pager=…`, `--exec-path=…`, `--config-env=…`, `--namespace=…` | none names a location this analysis can confine, so none is in `GIT_GLOBAL_LOCATION_OPTIONS`; `git_location_args` stops at the first unlisted flag and `git_allowed` then reads it as the subcommand, which matches nothing. Every spelling prompts. (`--git-dir` and `-C` no longer do when their value is inside the root — see "The git shape".) |
| `sed`'s `e`, `w`, `W`, `r`, `s///w`, a newline in the script, `--expression`, `-s`, `--` | none can match `SED_PRINT_SCRIPT_RE`; a newline anywhere is already `UNANALYSABLE`; the flags are not in `SED_ALLOWED_FLAGS` |
| `python3 -m py_compile <symlink out>` | every file argument is path-checked through `realpath` like any other |
| `python3 [-B] -m py_compile <file>` leaves a `__pycache__` | a write, confined to the root, and the check's own output. `-B` does **not** suppress it (`py_compile` writes the `.pyc` itself, checked on 3.13); it is listed under "Tool caches" in the accepted limits |
| process substitution `<(…)` | `<` is a shell-active character outside single quotes |
| a `\` line continuation | the literal newline it leaves is in `UNANALYSABLE` |
| a token after `--` | `flag_forbidden` still fires on it, conservatively: `grep -- -R x src` prompts |
| a NUL byte, a unicode look-alike for `/` | NUL is `UNANALYSABLE`; a homoglyph is not `os.sep`, so it can only fail to resolve and name nothing |
| `cat {src,link-home}/a.py` | the expansion names nothing on disk, and a file that does not exist cannot be read |
| `cat -`, `tail -F`, `pytest --pdb`, `npx playwright test --ui` | these block rather than escape: the agent's own Bash call hangs, which is a cost to it and not a read, write or exec outside the tree |
| `rg --search-zip`'s decompressor, `git`'s configured `textconv` | both need a planted file or a planted `PATH` entry first, which is the accepted limit below — and both are forbidden anyway |

### The `wire-settings.py` gap

`bash_deny_rules()` renders command **prefixes**, and the hook reads relations and
shapes, so two things the hook denies have no prefix twin and cannot get one:

- **The run-time-value deny** — a relation between two tokens anywhere on the line.
- **The opaque deny** — a shape, not a prefix; `python3 -c` is a prefix but a heredoc,
  a pipe into an interpreter and a `$(…)` inside a path are not.

In each case the hook is the whole of the enforcement, and `permissions.deny` is the
visible half of only what a prefix can say.

What used to be a third entry here — `git worktree move|lock|unlock|repair` and
`git branch --delete|--move`, which a prefix rule *can* express and which
`permissions.deny` did not name — was the drift `policy.py` closed. There is no fixable
half left: the table renders one rule per mutating entry, and
`self/tests/policy-table.sh` fails if it ever stops.

## Accepted limits

- **Repo code runs.** pytest, ruff, playwright and the `npm run` scripts execute what the
  repo contains. That is what "run the tests" means; a change to that code is a write,
  which this hook never approves — the runners' allowlists (`RUNNER_BARE_FLAGS`,
  `RUNNER_VALUE_FLAGS`, `RUNNER_CONFIG_FLAGS`) and the `ruff format` rule are where that
  line is drawn. What the repo's own config asks a run to write (`addopts` with
  `--junitxml`, `[tool.mypy] junit_xml`) is the repo's, and editing that config is a write.
- **Tool caches.** The approved read forms write their own bookkeeping at the tool's
  default place: `.ruff_cache`, `.mypy_cache`, `.pytest_cache`, and `__pycache__/*.pyc`
  from `py_compile` (`-B` does not stop it). Each is confined to the root and is not
  something the command line chose. Every flag that moves a cache (`--cache-dir`,
  `-o cache_dir=`, `--cache-clear`, `ruff clean`) is outside the allowlists and prompts.
- **A command may hang.** `cat -`, `tail -F`, `pytest --pdb` and `npx playwright test
  --ui` are approved and block. The cost is the agent's own Bash call, not a read, a
  write or an exec outside the tree, so they are not the hook's problem.
- **A planted file needs a prior write.** An unquoted glob that expands to `-delete` and a
  look-alike `python` symlink inside the tree each require a file to exist first, and
  creating it prompts. (A `.git/config` that points `diff.external` at a command was the
  third example here; a config is now judged at every approval, G10.)
- **Conservative false negatives.** A grep pattern that looks like an absolute path
  outside the tree (`grep '/usr/lib' src`) prompts. So does `~` anywhere a token starts,
  `..` anywhere at all, and any `$` outside single quotes even when escaped inside double
  quotes. The cost of each is one prompt.
- **`||` short-circuit.** The effective cwd after `cd A || cd B` is taken as `B`. Every
  `cd` target is inside the root regardless, so the approximation only affects which
  inside directory relative arguments are resolved against.

## The deny rules

`wire-settings.py` also maintains two sets of rules in `permissions.deny`, which binds in
every permission mode and cannot be overridden by a mode or an allow rule, and two
in `permissions.ask` — the policy and a feature's owner rulings — which is evaluated before
any allow rule and forces a prompt.

### `Edit`

`--permission-mode acceptEdits` — which the batch runners use — accepts every Edit-tool
write under the working directory, unattended. So:

```
Edit(/.git/**)      Edit(**/.git/**)     Edit(**/.git)
Edit(/.claude/**)   Edit(**/.claude/**)
Edit(**/.venv/**)   Edit(**/venv/**)     Edit(**/node_modules/**)
```

`.git/hooks/*` is executable code; `.claude/` is the permission system itself; and the
dependency trees are code that runs on the next test. The `**/`
forms match at any depth, so a worktree's copies are covered; the two root-anchored forms
are insurance for the two that matter most. Deny rules reach the Edit and Write tools and
`> file` redirects,
not a subprocess that opens a file itself — which is also why `sync-plans.sh` can still
write `.claude/settings.json` through this helper. OS-level enforcement is the sandbox
block (below), which binds the subprocess too once its `SANDBOX_ENABLED` switch is on — it
is off today.

**The policy is an `ask` rule, not a deny**, and with the rulings rule further down it is
one of the two whose spelling depends on the mode:

```
permissions.ask:
Edit(**/agentTooling/**)                             # consumer: the whole vendored tree
Edit(**/plans/orchestrations/**)                     # consumer: the repo's own records
Edit(**/hooks/**)   Edit(/hooks/**)                  # under --self
```

**Why the consumer rule covers the whole vendored tree**
(`../self/features/vendored-edit-ask/`, finding B1 of humanNetworkMap's audit of
agentTooling PR 141): the orchestrator allowlist above runs vendored entry points with no
prompt — `analysis/report.py`, `analysis/manifest.py`, `orchestration-start.sh`,
`orchestration-capture.sh` and the `plan-runner-roots.sh` / `plan-runner-lib.sh` they source
— so an Edit or Write to any of them (an Edit rule covers both tools) is code that then runs
silently, and an ask rule limited to `hooks/` left that hole open under `acceptEdits`. A
per-file rule would have to follow every entry point the allowlist ever gains; the tree-wide
one does not. Vendored code is never edited in a consuming repo: it changes only by
`git subtree pull` (`update.sh`), which writes through git, not the Edit tool, so the rule
never fires on the sanctioned path, and no lifecycle step writes under `agentTooling/` through
the Edit tool (records live in `plans/orchestrations/`, manifests, briefs and notes in
`plans/features/`, seeded files in `plans/`). A subprocess write to a vendored file is not
the Edit rule's business: the hook sends back a shell-authored file, and the sandbox is the
remaining layer. `--self` is unchanged — in agentTooling's own checkout agentTooling IS the repo
and is edited normally, so only `hooks/` is asked.

The orchestration records are asked about for the same reason
(`../self/features/hook-role-hardening/`, F1): a record whose fence names a session IS that
session's orchestrator role, so one Edit to it drops a rule the hook enforces. A consuming
repo's records live in its own `plans/orchestrations/` (`../self/features/
orchestration-records-in-repo/`), outside the vendored tree, so they keep a rule of their own;
one still at the legacy vendored place keeps its role until it is moved and is covered by the
tree-wide rule. Their writers
— `orchestration-start.sh` and `manifest.py --orchestration` — are subprocesses no Edit rule
sees, so they are not prompted. Consumer spelling only: the `--self` pair was dropped by the
owner — the record as first committed holds the role in every clone and the ledger before
that, and an ask would only stall an unattended orchestrator's edits to its own record (that
feature's NOTES.md, "Dropped: the `--self` ask rule (F9)").

This directory is the policy, and an unattended executor must not be able to widen what
the hook approves — but a human editing it should be *asked*, not refused. An ask rule is
evaluated before allow rules and fires even under `acceptEdits`, and in a headless
`claude -p` there is no terminal to answer it, so a matching ask is **denied** there.
That is exactly the split wanted: an attended session prompts, a runner's executor is
refused. **Known limit:** under `bypassPermissions` an ask does not fire at all — only
deny binds in that mode — and the runners launch with `acceptEdits`, never bypass
(`RUNNER.md` → "The executor's environment").

The `**/` spelling is what closed the hole the root-anchored deny left: `Edit(/hooks/**)`
is anchored at the *project root*, so for a session rooted at the primary checkout the
copy in `.worktrees/<slug>/hooks/` was neither denied nor asked about, and that is how
this feature's own predecessor edited the policy. At any depth it is covered from either
root. The cost, stated where a consuming repo will meet it: `Edit(**/hooks/**)` under
`--self` matches any directory named `hooks/` at any depth of *this* checkout, which is
the right trade here and is why the vendored spelling keeps its `agentTooling/` segment.

The two narrower vendored asks this helper wrote before `vendored-edit-ask` —
`Edit(**/agentTooling/hooks/**)` and `Edit(**/agentTooling/self/orchestrations/**)` — are
strictly subsumed by `Edit(**/agentTooling/**)` and are **retired**
(`RETIRED_EDIT_ASK_RULES`): the next `sync-plans.sh` removes both, by exact string, in the
same write that adds the broad rule, so there is no moment with neither and no stale rule
that reads as if it were the boundary. A repo's own spelling of a rule is the repo's and is
left alone. Consumer mode only: `--self` never carried them.

A consuming repo that had the old `Edit(**/agentTooling/hooks/**)` **deny** rule — the
spelling this helper wrote before the ask rule — got the ask rule added beside it, and
deny wins over ask, so editing `hooks/` there stayed refused: every consuming repo
carried both until `claude-md-chain`. That deny is now **retired**
(`RETIRED_EDIT_DENY_RULES`): the next `sync-plans.sh` removes it where it stands, exactly
as a retired `Bash` deny (below), and the ask rule is what remains. A deny a repo wrote
itself under another spelling is the repo's and is not touched.

**A feature's owner rulings are an `ask` rule too, in both layouts**
(`../self/features/owner-brief-scope/`, round 2; the owner's ruling of 2026-11-21, "Visible +
ask rule"):

```
permissions.ask:
Edit(**/plans/features/*/rulings.md)                 # consumer
Edit(**/self/features/*/rulings.md)                  # under --self
```

`<features>/<slug>/rulings.md` records what the owner ruled on an item of the feature's
`OWNER_BRIEF.md` after the start (`../LIFECYCLE.md` → "The owner's brief and the conformance
check", rule 6), and a row in it stops `feature-close.sh` refusing on an owned item the
review or the conformance check found unfinished. So writing it is the owner's act, relayed
by the feature's coordinator, and the rule gives it the same split as the policy: a headless
`claude -p` — every build, verify and review executor — cannot answer an ask and is
**refused**, and an attended session is **prompted**, a delegate's Edit included, so the
human sees the ruling before it is recorded. `*` is one path segment (the slug); the `**/`
form covers a worktree's copy from a session rooted at the primary checkout. The rule is
appended like any other ask rule, last in the list, and a consuming repo's vendored
`agentTooling/self/features/*/rulings.md` is already under the tree-wide rule.

What the rule does **not** do, and why the ruling is not trusted on its strength:

- **Under `bypassPermissions` it does not fire at all** — only deny binds in that mode. The
  runners launch with `acceptEdits`, never bypass; a session a person starts in bypass mode
  can write the file unprompted.
- **A shell-side write that names the file is handed to the human by the hook, not by
  this rule** (`../self/features/hook-editable-inputs/`, item 1; "The contract" G8). An
  Edit rule covers the Edit and Write tools and no subprocess, so where the hook is wired
  a Bash line that names a feature's `rulings.md` and is not an approved read — `cp`,
  `mv`, `tee`, a redirect, `sed -i`, `git restore`, the directory as a copy's destination
  — is answered `ask`, which `acceptEdits` cannot answer for the human, and `deny` under a
  headless runner. What is left is best-effort and listed under "The contract": a path
  built at run time, and a program that writes the file without its name on the line (a
  script, `git apply <patch>`). The sandbox does not help with those: the file is inside
  the working directory, which it leaves writable. Nor does any rule stop the `git
  commit` that records it.

That residue is made **visible, not hidden**: the review and the conformance check judge
every owned item whatever `rulings.md` says, and the close lists each ruled item in the PR's
`## Needs your decision` section — which titles the PR `[deviations]` — with the conformance
check's and the review's own answer for it and the provenance of the commit that last wrote
the file (short sha, subject, author, its `Claude-Session` trailer or that it has none,
labelled self-reported), each before the ruling's own text, whose `<` is escaped so it can
hide none of that. A ruling nobody gave is therefore
on the PR's first screen beside "the check says `partial`", under a title an orchestrator
never merges without the owner's word. A deny was not used: the coordinator records the
owner's ruling through the Edit tool, and a deny would refuse the human it is for.

### `Bash`

`LIFECYCLE.md` rule 2 — agents never create or destroy branches and worktrees, and never
rewrite history — written where `/permissions` will show it:

```
Bash(git push --force:*)   Bash(git push -f:*)   Bash(git push --force-with-lease:*)
Bash(git reset --hard:*)   Bash(git clean:*)     Bash(git rebase:*)
Bash(git stash push:*)     Bash(git stash save:*)     Bash(git stash pop:*)
Bash(git stash apply:*)    Bash(git stash drop:*)     Bash(git stash clear:*)
Bash(git stash branch:*)   Bash(git stash create:*)   Bash(git stash store:*)
Bash(git worktree add:*)   Bash(git worktree remove:*)   Bash(git worktree prune:*)
Bash(git worktree move:*)  Bash(git worktree lock:*)     Bash(git worktree unlock:*)
Bash(git worktree repair:*)
Bash(git checkout -b:*)    Bash(git checkout -B:*)
Bash(git switch -c:*)      Bash(git switch -C:*)
Bash(git branch -d:*)      Bash(git branch -D:*)      Bash(git branch --delete:*)
Bash(git branch -m:*)      Bash(git branch -M:*)      Bash(git branch --move:*)
Bash(git stash)
```

These are **prefix** rules but the last: each matches only a command that begins with the
text it names, so `git -C /repo worktree add x`, `x=$(git rebase main)` and `ls && git
stash` match none of them. `Bash(git stash)` is an **exact** rule, for the bare verb: its
prefix spelling `Bash(git stash:*)` matched `git stash list` too, and a deny rule beats
the hook's allow, so the prefix is retired (`policy.RETIRED_DENIED_GIT_COMMANDS`) and a
consuming repo's merge removes it. A leading-flag push (`git stash -u`) has no rule for
the same reason — any prefix that named it would name the listing — and is the hook's
alone. The enforcement is the hook's git deny above, which reads every
command on the line; these rules are the visible half of the same policy. They are not a
second list any more: `policy.bash_deny_rules()` renders them from the same table the
hook reads, in the order above — push force ×3, `reset --hard`, the always-mutating
verbs, stash ×9, worktree ×7, checkout, switch, branch, then the exact `git stash` — so an
entry added to the table reaches both halves and `self/tests/policy-table.sh` asserts
that it did. A rule here is never an allow rule; nothing this helper writes ever is.

## The sandbox block

**The block is generated, but OFF by default.** `wire-settings.py`'s one switch,
`SANDBOX_ENABLED = False`, writes `"enabled": false`
(`self/features/sandbox-consumer-reads`). The reason: where the user's
`permissions.blockReadsOutsideWorkingDirectories` is on, the sandbox refuses every read
under the home directory, so a consumer's verify pass cannot reach the Playwright browser
cache, and this repo-level file cannot re-open it (see `SANDBOX_DENY_READ` below). **To
turn it on:** first re-open the cache in the machine's *user* settings
(`~/.claude/settings.json` → `sandbox.filesystem.allowRead`), or turn the read block off.
Then set `SANDBOX_ENABLED = True` and run a propagation pull: `sync-plans.sh` sets every
consumer's `enabled` back to the constant, and `--self --write` regenerates this
checkout's file. That is the whole procedure. Everything else below is written either way,
and it binds nothing until the switch is on. Until then the runners execute without the OS
boundary, as they did before `runner-sandbox` (#72).

Every rule above binds a *tool call*. None of them binds what a Bash command does once it
runs: a subprocess that opens `~/.ssh/id_rsa` itself, writes `.git/hooks/pre-commit`, or
posts to an arbitrary host is outside them all — and the verify and review passes run
Bash unattended (`--permission-mode acceptEdits`, `--allowedTools Bash`), where the
realistic threat is prompt injection from something the executor reads. The boundary
under the subprocess is Claude Code's OS sandbox (Seatbelt on macOS), and
`wire-settings.py` writes it into the same file, in both layouts — today with the switch
off:

```json
"sandbox": {
  "enabled": false,
  "failIfUnavailable": true,
  "allowUnsandboxedCommands": false,
  "filesystem": { "denyRead": ["~/.ssh", "~/.aws", "~/.config/gh"] },
  "network": { "allowedDomains": ["registry.npmjs.org", "pypi.org", "files.pythonhosted.org",
               "api.anthropic.com", "github.com", "api.github.com",
               "objects.githubusercontent.com"] }
}
```

- **`SANDBOX_ENABLED`** — the switch above, the source of the owned `enabled` value.
- **`SANDBOX_OWNED_SETTINGS`** — `enabled` (from `SANDBOX_ENABLED`), `failIfUnavailable`
  and `allowUnsandboxedCommands`. The last two are inert while the switch is off and
  correct once it is on: `failIfUnavailable` (a batch never runs unsandboxed without
  saying so: where the sandbox cannot start, the session refuses to) and
  `allowUnsandboxedCommands: false` (no retry outside the sandbox for a command that
  failed inside it). **`autoAllowBashIfSandboxed` is never written**: Bash approval stays
  where it was — the runner's `--allowedTools`, this hook's policy, the human.
- **`SANDBOX_DENY_READ`** — the sandbox's own read default is open, so only the
  credential stores are closed. This block never denies `~/` or `~/.claude`: the
  Playwright browser cache and `analysis/`'s reads of `~/.claude/projects` need them.
  **But another settings layer can close far more.** Where
  `permissions.blockReadsOutsideWorkingDirectories` is on (user settings, or the `dev/`
  folder's), the sandbox enforces that at the OS level too: in the validation run a Bash
  subprocess could not list `~/Library/Caches` (`Operation not permitted`), and the
  session's effective `denyRead` held the home directory with only the worktree and a few
  `~/.claude` subdirectories allowed back. A consumer's verify pass that runs Playwright
  (browsers under `~/Library/Caches/ms-playwright`) or a home-directory toolchain (pyenv,
  nvm, `~/.npm`) may therefore be refused a read this block never asked for — and it will
  look like broken code. **This block cannot re-open it.** While
  `permissions.blockReadsOutsideWorkingDirectories` is on, Claude Code drops
  `sandbox.filesystem.allowRead` (and `allowWrite`) entries that come from *repository*
  settings — "While the block is in force, `allowRead` and `allowWrite` entries from
  repository settings don't count" (Claude Code 2.1.286,
  <https://code.claude.com/docs/en/settings-reference.md> → "Sandboxed commands under the
  block", checked 2026-09-30). A probe confirmed it: with an `allowRead` for
  `~/Library/Caches/ms-playwright` in this generated file, a sandboxed `claude -p` still
  got `Operation not permitted` listing the cache
  (`self/features/sandbox-consumer-reads/NOTES.md`). So `wire-settings.py` writes no
  `allowRead`. The re-allow is a **per-machine user-settings entry**: `allowRead` in
  `~/.claude/settings.json` → `sandbox.filesystem`, naming the cache
  (`~/Library/Caches/ms-playwright` on macOS, `~/.cache/ms-playwright` on Linux) — the doc
  excludes only repository entries, so a user-settings one should count, though no run has
  shown it yet. Nothing in this harness writes it; `self/BACKLOG.md` tracks the consumer
  verify run that would prove it.
- **`SANDBOX_ALLOWED_DOMAINS`** — the package registries, the model API and GitHub,
  extended only by what a real run under the sandbox was refused
  (`self/features/runner-sandbox/NOTES.md` records the run that set this list).
- **No `denyWrite`.** Writes are confined to the working directory (and `--add-dir`
  directories) already, and with `enabled` on Claude Code applies its **built-in write
  denies** with no setting of ours and no exemption: `.git/hooks`, `.git/config`,
  `.git/HEAD`, `objects/`, `refs/`, every `.claude/settings*` file,
  `.claude/{skills,agents,commands,hooks,workflows}/`, `.mcp.json`, `.bashrc`, `.zshrc`,
  `.gitconfig`, `~/.claude/` and `~/.claude.json` (Claude Code 2.1.284,
  <https://code.claude.com/docs/en/sandboxing.md>, checked 2026-09-30). A narrow
  `denyWrite` of our own would only restate that list. A denied write sees `Operation not
  permitted`; a refused host sees a `host-not-allowed` error or a refused connection — and
  a run failing under the sandbox looks exactly like the code broke, so read the stream
  for those first.

**`strictAllowlist` is left off, on purpose.** Project settings govern the user's
*interactive* sessions in the repo too, and there a prompt for a new domain is useful —
the human approves it once and can add it here. In `claude -p` there is nobody to answer
that prompt, so the same setting refuses the domain for a headless executor: attended
sessions prompt, the runners' executors are denied. Turning it on would make interactive
sessions refuse silently for no gain in the runners.

**Once the switch is on, these reach every developer, not just the runners.** Project
settings govern interactive sessions too, so `failIfUnavailable: true` means a machine where the sandbox
cannot start (Linux without bubblewrap, WSL1) cannot run Claude Code in that repo at all,
and `allowUnsandboxedCommands: false` removes the human's own escape hatch for a command
the sandbox breaks. That is the ruling (`self/features/runner-sandbox/NOTES.md`): the
alternative is a batch that runs unsandboxed without saying so, and a repo that needs
the hatch overrides it in its gitignored `.claude/settings.local.json`, which wins over
the project file and which this helper never touches — and which then unsandboxes that
checkout's runners too, since `claude -p` reads it as well.

**Merge semantics** differ from the rules above in one way: the three owned keys are set
to the generator's value *wherever they stand* — a consuming repo that flipped its
`enabled` by hand is set back to `SANDBOX_ENABLED` by its next `sync-plans.sh` (switched
off today, on once the constant is), so the constant is the one place to flip it — while
`denyRead` and `allowedDomains` are **unions**: the repo's own entries stay first and in
place, and the generator's missing ones are appended after them. Every other sandbox key
(`excludedCommands`, `network.allowUnixSockets`, `credentials`, …) is the repo's and is
never touched. A `sandbox`, `sandbox.filesystem` or `sandbox.network` that is not an
object, or a `denyRead` / `allowedDomains` that is not a list, is `INVALID` and the file
is left untouched. Under `--self` the block is generated like the rest of the file, so a
domain hand-added there is drift the gate refuses; add it to `SANDBOX_ALLOWED_DOMAINS`
and regenerate.

**Not covered:** Linux/WSL (bubblewrap) specifics, `credentials` masking, and TLS
termination at the proxy — see `self/BACKLOG.md`.

## What `wire-settings.py` will and won't touch

**In a consuming repo**, `.claude/settings.json` is repo-owned and may hold anything, so
everything is **merged,
not copied**. The hook entry is appended when no hook command anywhere in the file
mentions `allow-repo-commands.sh`, and the `SessionStart` entry when no SessionStart hook
command mentions `session-start.sh` — after any SessionStart hooks the repo has of its own;
each deny and ask rule is appended when its exact string is absent. Otherwise the file is left byte-for-byte alone. It never reorders or
rewrites another entry, and it never adds an allow rule. It removes exactly four kinds of
entry, each one it once wrote itself and has since retired. A `Bash` deny rule the table
dropped (`policy.retired_bash_deny_rules()`, today only `Bash(git stash:*)`), because a
deny rule left behind would go on overriding the hook's approval of what the table now
calls read-only. An `Edit` deny rule its ask rule replaced (`RETIRED_EDIT_DENY_RULES`,
today only `Edit(**/agentTooling/hooks/**)`), because deny wins over ask and leaving it
refused the humans the ask was written to prompt. The two narrow vendored `Edit` ask rules
the tree-wide `Edit(**/agentTooling/**)` subsumes (`RETIRED_EDIT_ASK_RULES`:
`Edit(**/agentTooling/hooks/**)` and `Edit(**/agentTooling/self/orchestrations/**)`),
removed in the same write that adds the broad one. And the SessionStart hook running
`${CLAUDE_PROJECT_DIR}/plans/cloud-setup.sh` directly (`RETIRED_SESSION_COMMANDS`), because
`session-start.sh` now runs that script and leaving it would run it twice; its entry goes
once it holds no other hook, and a repo's own differently-spelled `cloud-setup.sh` hook
stays. `--check` reports such a file `UNWIRED` with "N retired … (…) to remove"; `--write`
takes them out where they stand and reports what it removed.
And it owns three values in the `sandbox` block, which it sets wherever they stand, while
unioning its `denyRead` paths and domains into the repo's own ("The sandbox block" above).

**Under `--self` the file is wholly generated**, because nothing else writes
agentTooling's own: there is no repo to own it but this one. So `--check` compares it
**byte for byte** with what a fresh `--write` into an empty directory produces, and names
where it first differs and which entry one side carries that the other does not; and
`--write` puts those bytes back, reporting `kept` when they were already there. That is
the whole point of the mode: the merge check could only ever see a *missing* entry, so a
hand-added allow rule, a hook command repointed at the vendored path where it would never
run, or a reordered deny list all left `self/gate.sh` green while this file said they
failed it. They fail it now. The corollary is that a hand edit to that file is **lost**
on the next write rather than merged — which is what "generated" means, and why the
`Edit(/.claude/**)` deny rule refuses to let one be made through the Edit tool at all.
Claude Code's own "don't ask again" approvals go to `.claude/settings.local.json`, which
is git-ignored and never generated, so they never touch the policy.

**And under `--self` the file is tracked** (`self/features/self-cloud-bootstrap/`), so a
fresh clone — every new cloud container, and a review, close or router session that never
ran a start — has the hook and the deny rules from its first tool call. Only a file
present at startup gives that: round 1 of that feature committed a `SessionStart` hook
that generated the policy into an untracked file, and the settings watcher's reload
missed the first tool call in 3 of 15 fresh sessions (its `NOTES.md`). A worktree has the
file from its checkout too, so nothing generates it there. `self/gate.sh` fails on a
missing file as on a drifted one, and the message names the command to run. It ships with
the subtree, which is harmless: a session launched at a consuming repo's root loads only
that root's own settings, and one launched inside the vendored `agentTooling/` loads this
file with `${CLAUDE_PROJECT_DIR}` that directory, where every path it names exists — the
self policy is what such a session should have. The guard in `SELF_HOOK_COMMAND` covers
anything left: no `hooks/allow-repo-commands.sh` under the project directory, a silent
exit 0. In a **vendored** agentTooling — `--repo` with no `.git` of its own and one above
it — `--check` holds the shipped copy to the same bytes, and since `--write` writes nothing
there, a failure names the fix upstream rather than a local command. The consuming repo's
own hook, wired at its root by `sync-plans.sh`, is untouched by any of it.

The hook marker is the script's basename, so a repo that hand-edits the entry — a
different path, a narrower `matcher`, an added `if:` — keeps its version and never gets a
duplicate. Deleting an entry or a rule is durable in one direction only: the next
write run re-adds it. To opt out of the hook for good, keep an entry that points it
somewhere harmless rather than deleting it; to opt out of a deny rule, remove it from
`EDIT_DENY_RULES` here or from `policy.py`'s table, which changes it for every consuming
repo.

`--self` changes the hook command (which loses the `agentTooling/` segment), the ask
rules' spelling (`Edit(**/hooks/**)` and `Edit(/hooks/**)`, since here `hooks/` is at the
root, and `Edit(**/self/features/*/rulings.md)`, since here the features are under `self/`),
and how the file is maintained (generated, not merged). The deny rules are the
same list in both modes. The two are not interchangeable: `--self --check` over a
vendored repo's file reports `UNWIRED`, and an ordinary `--check` over this checkout's
reports it too.

A consuming repo's file that does not parse, or whose `hooks`, `hooks.PreToolUse`,
`hooks.SessionStart`, `permissions`, `permissions.deny`, `permissions.ask`, `sandbox`, `sandbox.filesystem`,
`sandbox.filesystem.denyRead`, `sandbox.network` or `sandbox.network.allowedDomains`
values are the wrong type — an explicit `null` included, which is present, not absent —
is reported `INVALID` and left untouched. `--self` never reports `INVALID`: a generated file
that does not parse is drift like any other, and the write replaces it.

## Cross-layer dependencies

- **The approved forms of `../analysis/capture_planning.py`, `manifest.py` and `report.py`
  restate their parsers** — `CAPTURE_LISTING_OPTIONS` and `CAPTURE_VALUE_OPTIONS` name
  `capture_planning.py`'s listing options and which take a value, `MANIFEST_READ_SUBCOMMAND`
  and `ORCHESTRATOR_MANIFEST_*` `manifest.py`'s subcommands and their arity. Renaming an
  option there leaves the shape naming a word the parser no longer has: the hook still
  approves the old word, and the script refuses it with argparse's usage error (exit 2)
  before it reads or writes anything, while the new spelling prompts until it is named
  here — so a rename is a dead approval to remove, never a write let through. A new option
  that writes prompts until it is named here, and is never named. All three parsers set
  `allow_abbrev=False`, so the exact word is the only spelling
  (`../self/features/python-entry-exact/`; asserted at run time by
  `self/tests/manifest-window.sh` M9).
- **`CLAUDE_PROJECT_DIR`** — `allow-repo-commands.sh` reads this for the project root and
  approves nothing when it is unset. Claude Code sets it for hook processes. In a `git
  worktree` it is the worktree root, so a worktree session approves paths inside its own
  tree only — never the main checkout.
- **`cwd` in the hook payload** — must be present and inside the root, or a relative path
  in the command could resolve anywhere. The hook approves nothing without it. The opaque
  check still runs when it is missing: an unreadable command is unreadable wherever it
  runs, as the shape denies already were.
- **`session_id` and `agent_id` in the hook payload** — the escalation counter's key.
  `agent_id` is present only inside a subagent call and a subagent carries its parent's
  `session_id`, so the pair is what keeps a delegate's rewrites off its coordinator's
  count. A payload with no `session_id` never escalates.
- **`$TMPDIR`** — where the escalation state lives
  (`$TMPDIR/agenttooling-hook-state/<digest>.count`, `/tmp` when unset). Nothing else in
  the hook touches the filesystem for state, and every read of it tolerates absence and
  corruption.
- **`AGENTTOOLING_HEADLESS` and `AGENTTOOLING_SCRATCH`** — set by
  `plan-runner-lib.sh`'s `claude -p` launch site and by nothing else (`RUNNER.md` → "The
  executor's environment"). The hook is their only reader. Neither is set in an ordinary
  interactive session, where the escalation asks and no scratch directory is approved.
  The scratch directory is only usable if that same launch also passes `--add-dir` for it:
  `--permission-mode acceptEdits` auto-accepts a Write under the working directory alone,
  and this directory is under `$TMPDIR`. Approving a script the executor could never have
  written is a dead end, so the two belong to one contract — asserted together in
  `self/tests/stream-capture.sh` phase 10.
- **`policy.py` beside both scripts** — neither imports it by package name or from the
  cwd: each inserts its own `os.path.dirname(os.path.realpath(__file__))` on `sys.path`
  first, because the hook is run from wherever the session sits and the writer from
  wherever `--repo` points. Moving either script out of this directory, or vendoring one
  without the other two, is an `ImportError` at the first Bash call rather than a silent
  fallback. Both set `sys.dont_write_bytecode` so the import leaves no `__pycache__` in
  the repo being guarded.
- **`env_profile.py` beside the hook, and `AGENTTOOLING_PROFILE` / `CLAUDE_CODE_REMOTE`
  in its environment** — the hook imports the module the same sibling way, guarded: a
  missing module, an invalid override or any detection failure reads as **local**, i.e.
  today's answers. It reads the two variables only through the module. `../env-profile.sh`
  depends on the module too, at `<its own dir>/hooks/env_profile.py`, so a test fixture
  that copies `env-profile.sh` copies the module beside it.
- **`git` on `PATH`, the session's checkout, and the manifest fence** — the cloud path only
  ("The git shape, by profile"): the current branch from `rev-parse`, the started feature
  from a tracked `<features dir>/<slug>/README.md` whose fence's `branches[0]` is that
  branch (`plan-runner-roots.sh`'s `manifest_branch` contract, written by
  `feature-start.sh`), and the repo's shape from this file's own location (`<root>/hooks/`
  for agentTooling's checkout, `<root>/agentTooling/hooks/` vendored). Any of them missing
  degrades to today's answer or a reason that names less, never a crash.
- **The orchestration record and the `feature: ` first line** — the orchestrator-role
  denies depend on two contracts the hook does not import: a record at
  `<tooling>/self/orchestrations/<slug>/README.md` or the consuming repo's
  `plans/orchestrations/<slug>/README.md` whose last fence carries `session`
  (written by `../orchestration-start.sh`, read by `analysis/manifest.py --orchestration`),
  and the `feature: <repo>/<slug>` first line of every implementer brief
  (`../ORCHESTRATION.md` → Rules, `../templates/plans/ORCHESTRATOR_BRIEF.md`'s header) —
  plus the payload's `session_id`, which a subagent's payload carries as its parent's. A
  changed record location is one edit, to `shared_rules.py`'s `ORCHESTRATIONS_SELF_REL` /
  `ORCHESTRATIONS_CONSUMER_REL`, which the role rule, `analysis/roots.py`,
  `orchestration-start.sh` and `wire-settings.py`'s ask rules all read. The guard is also two-tool:
  `Agent` must be a wired matcher (`wire-settings.py`'s `HOOK_MATCHERS`), or the delegate
  deny never fires.
- **`brief_header.py` beside the hook, and `analysis/capture_planning.py` reading it** —
  the brief-header deny and the capture's reading of a brief's `feature:` line are one
  definition; a change to the grammar there changes what the hook sends back and what the
  capture claims together, which is the point. `capture_planning.py` finds it at
  `<analysis>/../hooks/`, so vendoring `analysis/` without `hooks/` is an ImportError.
- **`shared_rules.py` beside `orchestrator_role.py`, `wire-settings.py` and `analysis/`** —
  the record roots, fence keys, ledger name, slug pattern and refusal texts are read from it
  by the role rule, the settings writer, every analysis tool (through `roots.py`, which finds
  it at `<analysis>/../hooks/`) and `orchestration-start.sh` (by running it). Vendoring
  `analysis/` or `wire-settings.py` without it is an ImportError, `orchestration-start.sh`
  refuses, and the hook alone degrades: the role rule goes silent.
- **A feature's `rulings.md`, by name and place** — `wire-settings.py`'s rulings ask rules
  spell `plans/features/*/rulings.md` and `self/features/*/rulings.md` from its own
  constants (`OWNER_RULINGS_NAME`, `FEATURES_CONSUMER_REL`, `FEATURES_SELF_REL`), which
  restate `../plan-runner-roots.sh`'s `OWNER_RULINGS_NAME` and the `FEATURES_LABEL` its
  `resolve_roots` sets per layout — a shell file this one cannot import. Renaming the file or
  moving the features directory there leaves the rule asking about a path nothing writes,
  silently; `self/tests/owner-brief-scope.sh` W1 reads the name from `plan-runner-roots.sh`
  and fails then. `../feature-close.sh` and `../run-review.sh` read the file from git and
  depend on the rule for nothing: it guards who may write a ruling, not what is read.
- **`python3` on `PATH`** — `sync-plans.sh` skips the wiring with a `SKIPPED` line when it
  is absent. The hook itself is `#!/usr/bin/env python3`.
- **A consuming repo's `.claude/settings.json` must be committed** to reach worktrees. A
  `git worktree` gets no `.claude/` of its own, and `.claude/settings.local.json` is
  ignored globally by Claude Code's default `~/.config/git/ignore` entry. The shared file
  is the only copy a worktree or a fresh clone can inherit. `sync-plans.sh` says so when
  it writes one.
- **This checkout's own `.claude/settings.json` is generated and tracked.**
  `python3 -B hooks/wire-settings.py --self --repo <root> --write` writes it; run it after
  changing the constants here and commit the result. `self/gate.sh` records
  `wire-settings.py --self --repo <root> --check` as a blocking check, which fails on a
  missing file and compares a present one byte for byte, so a hand edit of any kind — an
  added rule as much as a missing one — fails the gate, and the failure names the command
  that regenerates. Do not edit that file directly — the `Edit(/.claude/**)` rule in it
  refuses anyway. Its hook command depends on `${CLAUDE_PROJECT_DIR}`, which Claude Code
  sets to the launch directory for hook processes, for both its guard and its path. It
  ships with the subtree and is loaded only by a session launched inside
  `agentTooling/`; a consuming repo's own wiring is the one at *its* root, written by
  `sync-plans.sh` without `--self`. Why it is tracked rather than generated at session
  start is recorded live in `self/features/self-cloud-bootstrap/NOTES.md`.
  `.claude/settings.local.json` is git-ignored: Claude Code's own per-user file.
- **The hook is trusted code that lives in the repo.** `update.sh` pulls it from the
  agentTooling upstream and re-runs the wiring, so that upstream is the trust root for
  the policy. The `Edit(**/agentTooling/**)` **ask** rule keeps an unattended
  executor from changing it, or any other vendored file, through the Edit tool — a headless session cannot answer an
  ask, so it is refused there, while an attended one is prompted; a subprocess write is
  the remaining path. The sandbox block, once switched on, binds subprocesses, but its
  built-in write denies
  do not name `hooks/` (it is inside the working directory, which the sandbox leaves
  writable), so that path stays open to a Bash command the runner auto-approves.
- **Hooks are read at session start.** A change to the wiring takes effect in the next
  session; `/hooks` shows what the current one loaded.
- **The `SessionStart` entry depends on `agentTooling/session-start.sh` with
  `env-profile.sh` and `plan-runner-roots.sh` beside it**, all three shipped with the
  subtree. In the cloud it then runs the repo's seeded `plans/cloud-setup.sh` with
  `bash`; with that script absent it prints one line saying to run `sync-plans.sh` (which
  re-seeds it, and whose `--check` reports it `missing`) and exits 0.

## Wiring

`sync-plans.sh` does this. By hand, the equivalent is:

```json
{
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "Bash",
        "hooks": [
          { "type": "command", "command": "${CLAUDE_PROJECT_DIR}/agentTooling/hooks/allow-repo-commands.sh" }
        ]
      },
      {
        "matcher": "Agent",
        "hooks": [
          { "type": "command", "command": "${CLAUDE_PROJECT_DIR}/agentTooling/hooks/allow-repo-commands.sh" }
        ]
      }
    ],
    "SessionStart": [
      {
        "hooks": [
          { "type": "command", "command": "${CLAUDE_PROJECT_DIR}/agentTooling/session-start.sh" }
        ]
      }
    ]
  }
}
```

The `SessionStart` entry runs agentTooling's `session-start.sh` on every session start
(`self/DESIGN-2026-10-05-cloud-execution.md` §7): a few read-only lines naming the profile,
the branch and the command that comes next — `feature-start.sh <slug>` run where the
session stands, or the feature already started on this branch and its close — and then, in
the cloud only, the repo's seeded `plans/cloud-setup.sh` for what THIS repo needs (its exit
code is the hook's). The universal part is agentTooling's, so it reaches every repo on its
next `subtree pull`; only the repo's part is seeded and repo-owned. The alternative for
the repo's part — the cloud environment's own setup script — is in `templates/README.md`.

In agentTooling's own checkout the commands are
`test ! -f "${CLAUDE_PROJECT_DIR}/hooks/allow-repo-commands.sh" ||
"${CLAUDE_PROJECT_DIR}/hooks/allow-repo-commands.sh"` and
`test ! -f "${CLAUDE_PROJECT_DIR}/session-start.sh" ||
"${CLAUDE_PROJECT_DIR}/session-start.sh" --self`, which is what
`wire-settings.py --self --write` writes into the tracked `.claude/settings.json`. The
session-start command only reads and prints (that checkout has no `plans/cloud-setup.sh`);
the policy itself is still committed rather than written at startup, so a fresh container
has it before its first tool call (`self/features/self-cloud-bootstrap/`).

## Editing the policy

The allowlists are named constants at the top of `allow-repo-commands.sh`:
`READ_ONLY_PROGRAMS`, `FORBIDDEN_FLAGS`, `FORBIDDEN_SHORT_LETTERS`, the `SED_*` grammar,
`GIT_READ_ONLY_SUBCOMMANDS` / `GIT_BRANCH_ALLOWED_FLAGS` / `GIT_WORKTREE_READ_ONLY`,
`RUNNER_PREFIXES`, `RUNNER_BASENAMES`, `RUNNER_ALIASES`, the runners' allowlists
(`RUNNER_BARE_FLAGS`, `RUNNER_VALUE_FLAGS`, `RUNNER_CONFIG_FLAGS`, `RUNNER_SHORT_BUNDLES`,
`RUNNER_RUFF*`, `RUNNER_INFO_FLAGS`) and `MAX_BRACE_WORDS`, the
`ENTRY_*`, `CAPTURE_*`, `MANIFEST_*`, `SYNTAX_*` and `PYTHON_*` constants for the
harness's own entry points, plus `CHDIR_PROGRAMS` and
`ASSIGNMENT_RE` / `VAR_USE_RE` for the
shape denies and the variable rewrite. **The `GIT_*` mutation constants are not there**: they are
`policy.py`'s, the table `wire-settings.py` renders its prefix rules from, and the hook
binds the same objects under the same names — the cloud-only entries (`GIT_CLOUD_ONLY` and
its flags) included, and the both-profile push-to-`main` entry (`PUSH_TO_PROTECTED`,
`GIT_PROTECTED_BRANCH`, `GIT_HOOK_ONLY_RULE` bound to `policy.hook_only_rule`), whose local
reason `GIT_PUSH_PROTECTED_DENY_REASON` is the hook's own. How the push and cloud paths READ
their arguments stays here, beside the reader:
`GIT_SWITCH_VALUE_FLAGS`, `GIT_CHECKOUT_VALUE_FLAGS`, `GIT_PUSH_REPO_FLAG`, `GIT_PUSH_VALUE_FLAGS`,
`GIT_PUSH_VALUE_LETTER`, `GIT_PUSH_DELETE_LETTER`, `GIT_PATHSPEC_SEPARATOR`,
`GIT_CHECKOUT_PATH_FLAGS`, `GIT_HEAD_NAMES`, `GIT_BRANCH_REF_PREFIX`, the `GIT_REFSPEC_*`
and `GIT_PROBE_*` constants, `GIT_LOCATION_FLAG`, `GIT_PROBE_TIMEOUT_SECONDS`, the
`MANIFEST_*` fence readers, the repo-shape constants (`SELF_TOOL_PREFIX`, `SELF_ARG`,
`SELF_FEATURES_DIR`, `CONSUMER_FEATURES_DIR`, `VENDORED_DIR_DEFAULT`,
`TOOL_PREFIX_TEMPLATE`), the orchestrator role (`AGENT_TOOL`, `BUILD_BRIEF_MARKER`,
`BUILD_SCRIPTS`, `AGENT_PROMPT_FIELD`, `BUILD_SCRIPT_READERS`,
`BUILD_SCRIPT_READER_EXEC_FLAGS`, `BUILD_SCRIPT_LAUNCHERS`, `FIND_LAUNCH_FLAGS`,
`FIND_EXEC_END`, `BUILD_SCRIPT_LEAD_KEYWORDS`, `BUILD_SCRIPT_GIT_EXEMPT`,
`BUILD_SCRIPT_GIT_EXEC_FLAGS`, `BUILD_SCRIPT_GH_EXEMPT`, `SED_PRINT_ONLY_RE`,
`SYNTAX_ONLY_FLAG`, `SYNTAX_ONLY_SHELLS`, `ENV_ASSIGNMENT_RE`, `BUILD_SCRIPT_GLOB_CHARS`,
`BUILD_SCRIPT_WILDCARD`, `BUILD_SCRIPT_EXPANSION_RE`, `ANSI_C_QUOTE_RE`, `EXTGLOB_RE`,
`HEREDOC_ARGUMENT_HEAD_RE`, `HEREDOC_ARGUMENT_TAIL_RE`, `COMMENT_PREDECESSORS`,
`COMMENT_DOUBT_OPENERS`, `MAX_COMMENT_DOUBTS`,
`HEREDOC_RUN_ON_IS_BODY`/`HEREDOC_RUN_ON_ENDS`/`HEREDOC_RUN_ON_BACKTICK`, `MAX_RUN_ON_LINES`,
`PID_PARAMETER`, `HERESTRING_OPERATOR`, `GIT_NO_REPLACE_ENV`/`GIT_NO_REPLACE_ON` (hook-audit-gaps
round 2, which also took `HEREDOC_RUN_ON_CHARS` out), `HEREDOC_ARGUMENT_FILL`, `HEREDOC_WORD_CHAR_RE`,
`HEREDOC_JOINS_PARSER`/`HEREDOC_JOINS_BACKTICK`/`HEREDOC_JOINS_AS_WRITTEN`, `ESCAPED_BACKSLASH`,
`BACKTICK_ESCAPE_CYCLE`, `BACKTICK_CONTINUATION`,
`HEREDOC_JOIN_NEVER`/`HEREDOC_JOIN_ODD`/`HEREDOC_JOIN_BACKTICK` (round 3: how a line continuation is read
in a body and inside backticks), `HEREDOC_DELIMITER_UNREAD_RE`, `HEREDOC_SHIFT_RE`,
`HEREDOC_ARGUMENT_STAND_IN`, `CARRIAGE_RETURN`, `BRACE_OPEN`/`BRACE_CLOSE`, `BRACE_SEQUENCE_RE`,
`BRACE_SEQUENCE_STEP`, `GIT_UNREADABLE_ARGS`, `REDIRECT_INPUT_FILE_OPS`, `BUILD_SCRIPT_BRACKET_RE`,
`BUILD_SCRIPT_ANY_CHARACTER`, `BUILD_SCRIPT_TEXT_SPLIT_RE`, `BUILD_SCRIPT_FILTERS`,
`BUILD_SCRIPT_FILTER_EXEC_FLAGS`, `BUILD_SCRIPT_GIT_EXEC_SHORT` (hook-audit-gaps phase 3),
`HEREDOC_PLACEHOLDER`, `HEREDOC_PLACEHOLDER_RE_TEMPLATE`,
`HEREDOC_TOKEN_BYTES` (a random token per call, round 2 N4), `BUILD_SCRIPT_QUOTING_RE`, `OPTION_PREFIXES`,
the orchestrator allowlist's `ORCHESTRATOR_*` block (readers and their forbidden options,
git's read/exact/forbidden sets, gh's, the entry points, the separators, the heredoc and
branch substitutions, the per-call token, the character sets, `ORCHESTRATOR_ALLOWLIST_TEXT`);
the reason text is `orchestrator_role.py`'s `REASON_TEMPLATE`, and the wired
matchers are `wire-settings.py`'s `HOOK_MATCHERS`, an ordered tuple — a new build script is
an entry in `BUILD_SCRIPTS` and a case in `self/tests/hook-orchestrator-role.sh`), and the
cloud reason (`GIT_CLOUD_DENY_REASON_TEMPLATE`,
`GIT_CLOUD_STARTED_TEMPLATE`, `GIT_CLOUD_UNSTARTED_TEMPLATE`, `BRANCH_QUOTE`,
`BRANCH_UNKNOWN`), and the off-branch reason (`GIT_CLOUD_OFF_BRANCH_TEMPLATE`,
`OFF_BRANCH_DETACHED`, `GIT_REMOTE_REF_PREFIX`, `GIT_REMOTE_SEPARATOR`,
`GIT_TREE_PATH_SEPARATOR`, `GIT_SHOW`, `GIT_PROBE_REMOTE_REFS`), and the attach reason
(`GIT_CLOUD_ATTACH_TEMPLATE`, `ATTACH_SCRIPT`, `GIT_HEAD`, `GIT_ATTACH_REMOTE_PREFIX`,
`GIT_PROBE_IS_ANCESTOR`, `GIT_PROBE_ATTACH_CANDIDATES`); a new cloud-only shape is an entry in `policy.GIT_CLOUD_ONLY`, a branch
in `cloud_refuses`, and a row in `self/tests/hook-cloud-profile.sh`'s table with its local
and its cloud answer. The opaque deny is `OPAQUE_REWRITE_ATTEMPTS`,
`HEREDOC_LITERAL_PROGRAMS`, `INTERPRETER_CODE_LETTER`, `EVAL_PROGRAM`,
`COMMAND_CARRIER_PROGRAMS`, `FIND_EXEC_FLAGS`, `COMPOUND_KEYWORDS`, `SEGMENT_BREAKS` and
`LINE_BREAK_CHARS` (the subset of `SEGMENT_BREAKS` that ends the command's first line,
which is where `segments_before_line_break` stops for a `cat` heredoc);
`UNREADABLE_DENY_REASON` for the seventh shape; the verdicts and the shapes added on
2026-09-18 are `VERDICT_ALLOW` / `VERDICT_REWRITE` / `VERDICT_ASK`, `MEMBER_TEXT_MAX_CHARS`
/ `MEMBER_TEXT_CUT` / `MEMBER_QUOTE`, `REASON_PREFIX` / `REASON_LINE_SEPARATOR`,
`LINE_BREAK_NEWLINE`, `SEQUENCE_SEPARATORS`, `PARENT_COMPONENT`, `BRACE_EMPTY_GROUP` and
one reason constant per shape (`VAR_USE_REWRITE_REASON`, `TILDE_REWRITE_REASON`,
`BRACE_REWRITE_REASON`, `PARENT_PATH_REWRITE_REASON`, `RELATIVE_CHDIR_REWRITE_REASON`,
`LINE_BREAK_REWRITE_REASON`, `MIXED_SEQUENCE_REWRITE_REASON`); the shell-authored file is
`AUTHORING_ECHO_PROGRAMS`, `AUTHORING_LITERAL_PROGRAMS`, `AUTHORING_TEE_PROGRAM`,
`AUTHORING_HEREDOC_FED_PROGRAM`, `AUTHORING_SED_PROGRAM`, `SED_IN_PLACE_LETTER`,
`SED_IN_PLACE_LONG`, `SED_VALUE_LETTERS`, the `REDIRECT_*` operator constants,
`PROCESS_SUBSTITUTION_PREFIXES`, `FD_DUP_TARGET_RE`, `NON_FILE_TARGETS`,
`AUTHORING_SEPARATOR_CHARS`, `PIPE_SEPARATORS` and `SHELL_AUTHORING_REWRITE_REASON` — a new shape is a constant,
a predicate in `rewrite_reason_lines`'s table, a case in `self/tests/allow-repo-commands.sh`
and the row above;
the escalation is `STATE_DIR_NAME` / `STATE_FILE_SUFFIX` / `STATE_KEY_SEPARATOR` under
`TMPDIR_ENV`, with `HEADLESS_ENV`, `SCRATCH_ENV`, `SCRATCH_BASH` and
`SCRATCH_SCRIPT_MIN_ARGS` for the runner-side pair. Every change to the approval
constants is a widening of
what runs without a prompt: add the command to `self/tests/allow-repo-commands.sh` with
the bypass you checked it does not open, and run `bash self/tests/allow-repo-commands.sh`.
A change to `CHDIR_PROGRAMS` adds a `DENY` case and a `NOT_DENIED` case there. A change
to any opaque constant adds an `OPAQUE_DENY` case *and* an `OPAQUE_NOT_DENIED` case, and
anything touching the counter, the `ask`, the headless fall-through or the scratch entry
point belongs in `self/tests/hook-escalation.sh`, which is the only place the state file
is exercised at all (`bash self/tests/hook-escalation.sh`).

**The git policy is one table.** `policy.py` holds `GIT_ALWAYS_MUTATING`, the flag sets
and `GIT_WORKTREE_SUBCOMMANDS`; the hook imports them for `git_mutates`, and
`bash_deny_rules()` renders the `permissions.deny` prefix twin from the same constants.
So a subcommand is added **once**, and what follows is: a `DENY` case and a `NOT_DENIED`
case in `self/tests/allow-repo-commands.sh`, and
`python3 -B hooks/wire-settings.py --self --repo <root> --write` to regenerate this
checkout's tracked `.claude/settings.json`, committed with the change — every other self
checkout takes it with the commit (the gate's byte-for-byte check fails until you do).
`self/tests/hook-wiring.sh` and `self/tests/policy-table.sh` render the list from the
table rather than repeating it, so neither needs editing. Consuming repos pick the new
rule up on their next `sync-plans.sh`.

This is what replaced "two constants move together", which is how the two lists drifted
for as long as they did: `permissions.deny` named neither
`git worktree move|lock|unlock|repair` nor `git branch --delete|--move`, and nothing
failed.

**A change here is closed only behind a security audit** (`../LIFECYCLE.md` → "The
security audit"; `../self/features/hook-role-hardening/`). A feature whose diff against its
base touches this folder, `.claude/`, or a file that enforces the role or the audit (the
list is `../plan-runner-roots.sh`'s `audit_paths` — the hook, `.claude/`, every script that
calls `refuse_orchestrator_session`, the runner library, the stamp writer, the gate, the
record writer, the audit's template, and every file the orchestrator allowlist executes with
what it imports (`orchestration-capture.sh`, `analysis/` whole) — diffed against the manifest's
base and the default branch's merge-base both; under `agentTooling/` in a consuming repo)
gets an `NN-audit-opus.md` rendered by `run-review.sh` beside its review from
`../templates/SECURITY_AUDIT.md` (a queued audit that is not exactly that is refused): a separate executor that attacks a
throwaway copy of the changed rules with concrete inputs and tables each as allowed, asked
or denied. `feature-close.sh` refuses the close until that audit's committed report is clean
on the head the review judged and nothing after that head touches an audit path — except
that after 2 escalated audit rounds it goes on with the blocking findings open and the PR
marked `[deviations]`, for the owner to rule on at the merge (`audit-stopping-rule`). Findings are
classed `blocking` (only a regression against the base, a silent allow the head introduces
included) or `non-blocking` (everything else, a pre-existing silent allow and a pre-existing
capability — a new spelling of what the base already allows by a neighbouring route, or an input whose
writer already gets the same outcome on the base — too, and so are a `stricter overall` finding (the base
refused by accident, the head refuses a superset of what it refused for a reason) and a `late discovery`
(a later round's finding the first round could have made; `../self/features/audit-bar/`), filed in the
BACKLOG before the close, as a `<slug>: backlog` commit touching that file alone, which the
close accepts after the judged head); only a blocking finding escalates, and the close refuses a clean report whose `## Findings` holds anything not classed
non-blocking. The tests above are what the change claims; the audit is someone
trying to prove them incomplete.
