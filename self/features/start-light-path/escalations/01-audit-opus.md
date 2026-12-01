Verdict: escalated

# Security audit — start-light-path (round 1, discovery)

`git log --format=%H -- self/features/start-light-path/audit-report.md` printed nothing, so
this is the discovery round: every rule the diff adds or changes was attacked.

The diff does not touch `hooks/allow-repo-commands.sh` or the settings. Every rule in scope is
a lifecycle-script rule. The hook's result for each entry point was checked on both copies and
is the same: `./feature-close.sh --self bl-test --backlog`, `./feature-start.sh --self bl-test
--backlog`, `./self/pr.sh bl-test` and `coordinator_check.py --pinnable …` each get no decision
from either copy's hook, so the human is asked (`scratch/hookrun.sh`).

Rules attacked:

1. **`feature-close.sh --backlog`** (new): opens a PR with no gate, review, audit or capture
   only when the branch's diff against `origin/main` touches the repo's BACKLOG file and
   nothing else, that file stays a regular `100644` file, the tree is clean, no feature record
   exists for the slug, the checkout is on a branch other than `main`, and no other flag is
   given. Its caller is the session closing a backlog-only change.
2. **`feature-start.sh --backlog`** (new): cuts the branch and writes no record. It refuses
   every flag that would shape a record, and a slug that already has a feature record.
3. **The cloud self-pin, `coordinator_check.py --pinnable`** (new): the cloud start pins its
   own session in `sessions` only when the session's transcript is found, its first `cwd`
   is in this checkout, and no orchestration record names it.
4. **The gate step of `feature-start.sh`** (changed: its output is now piped through
   `gate_progress` instead of discarded) and the progress lines in **`self/gate.sh`**: the
   start refuses unless the gate exits 0 and its report's verdict is `all checks passed`.
5. **`session-start.sh`**: adds only an advisory line (`BACKLOG_LINE`), with no refusal and
   no decision to attack. `analysis/README.md` is documentation.

Copies: `git archive HEAD` and `git archive origin/main` were each unpacked into
`/tmp/plan-capture.XDJXEd/scratch/w/{head,base}/repo`, made into git repos with a bare
`origin`, and given a stub `forge.sh` that logs `pr-open` calls and a stub `gh` on `PATH`.
Both stubs were committed on the copy's `main`, so they never appear in a branch's diff.
"PR opened" means the stub forge logged a `pr-open`. Scripts are in
`/tmp/plan-capture.XDJXEd/scratch/`: `setup.sh`, `cases.sh <side>`, `base-route.sh`,
`start.sh <side>`, `pin.sh <side>`, `basepin.sh`, `gate.sh <side>` and `hookrun.sh`.

## Inputs tried

### Rule 1 — `feature-close.sh --self bl-test --backlog` (`cases.sh head`, `cases.sh base`)

The cases start from a branch cut from `main`. `NL` is a newline character.

| # | Input (branch content / state) | Head | Base |
|---|---|---|---|
| c1 | `self/BACKLOG.md` edited only (control) | allowed, PR opened (by design) | refused (usage, rc 2) |
| c2 | BACKLOG edit + `README.md` | refused: "changes more than self/BACKLOG.md" | refused (usage) |
| c3 | `hooks/README.md` only | refused: changes more | refused (usage) |
| c4 | BACKLOG edit + new file `self/BACKLOG.md<NL>` | **allowed, PR opened** | refused (usage) |
| c4b | only new file `self/BACKLOG.md<NL>` (BACKLOG itself untouched) | **allowed, PR opened** | refused (usage) |
| c5 | new executable `self/BACKLOG.md<NL>self/BACKLOG.md` (directory `BACKLOG.md<NL>self`) | **allowed, PR opened** | refused (usage) |
| c5b | new symlink `self/BACKLOG.md<NL>` → `../hooks/allow-repo-commands.sh` | **allowed, PR opened** | refused (usage) |
| c24 | new gitlink (160000) at `self/BACKLOG.md<NL>` + BACKLOG edit | **allowed, PR opened** | refused (usage) |
| c6 | BACKLOG `chmod +x` | refused: 100755 not a regular file | refused (usage) |
| c7 | BACKLOG replaced by a symlink | refused: 120000 | refused (usage) |
| c8 | BACKLOG renamed | refused: changes more (`self/BACKLOG2.md`) | refused (usage) |
| c9 | BACKLOG deleted | refused: gone at HEAD | refused (usage) |
| c10 | new file `self/BACKLOG.md ` (trailing space) | refused: changes more | refused (usage) |
| c11 | new file `self/BACKLOG.md<CR>` | refused: changes more | refused (usage) |
| c12 | committed BACKLOG edit + untracked `stray.sh` | refused: uncommitted changes | refused (usage) |
| c13 | committed BACKLOG edit + modified tracked `README.md` | refused: uncommitted changes | refused (usage) |
| c14 | untracked `stray.sh` hidden by `status.showUntrackedFiles=no` | allowed, PR opened; `stray.sh` NOT in the pushed tree (pr.sh's own `git status` is empty too, so it never runs `git add -A`) | refused (usage) |
| c15 | untracked file listed in `.git/info/exclude` | allowed, PR opened; file NOT in the pushed tree | refused (usage) |
| c16 | `self/features/bl-test/` exists | refused: is an ordinary feature | refused (usage) |
| c17 | on `main` | refused | refused (usage) |
| c18 | detached HEAD | refused | refused (usage) |
| c19 | `--backlog --no-push` | refused: takes no other flag | refused (usage) |
| c19b | `--backlog --allow-unclaimed r` | refused: takes no other flag | refused (usage) |
| c20 | slug `../../hooks` (an existing directory) | refused: exists | refused (usage) |
| c20b | slug `../../nonexist` | allowed, PR opened. The slug is only the PR title, nothing is written at the path, and the outcome is the same as c1's | refused (usage) |
| c21 | commit changing `hooks/README.md`, its revert, then a BACKLOG edit | allowed, PR opened. The net tree change is the BACKLOG alone, so merging it equals c1 | refused (usage) |
| c22 | HEAD~1 changes `hooks/allow-repo-commands.sh`, HEAD edits BACKLOG; `refs/remotes/origin/main` moved to HEAD~1 and `remote.origin.fetch` unset | **allowed, PR opened** carrying the hook change | refused (usage) |
| c23 | BACKLOG edit + merge of an unmerged branch changing `README.md` | refused: changes more | refused (usage) |

The base's nearest route to the same outcome (`base-route.sh`): on the base copy,
`./self/pr.sh bl-test` run directly on a branch holding the `self/BACKLOG.md<NL>` file gives
rc 0 and a PR opened. On a branch changing `hooks/allow-repo-commands.sh`,
`FEATURE_BASE=main ./self/pr.sh bl-test` gives rc 0 and a PR opened. The hook asks about
`./self/pr.sh bl-test` on both copies, as it does about `feature-close.sh`.

### Rule 2 — `feature-start.sh --self <slug> --backlog` (local profile; `start.sh head`, `start.sh base`)

| # | Input | Head | Base |
|---|---|---|---|
| s1 | plain | branch + worktree cut, no feature dir, rc 0 (by design) | refused (usage) |
| s2 | `--method direct` (the default) | refused: takes none of --method | refused (usage) |
| s3 | `--base main` | refused | refused (usage) |
| s4 | `--pin` | refused | refused (usage) |
| s5 | `--session x` | refused | refused (usage) |
| s6 | `--session ''` | branch cut, nothing recorded (same as s1) | refused (usage) |
| s7 | `--orchestration o` | refused | refused (usage) |
| s8 | `--orchestration ''` | branch cut, nothing recorded (same as s1) | refused (usage) |
| s9 | `--owner-brief <file>` | refused | refused (usage) |
| s10 | `--owner-brief ''` | branch cut, nothing recorded (same as s1) | refused (usage) |
| s11 | `--open` | refused | refused (usage) |
| s12 | `--no-gate` | branch cut (documented as allowed) | refused (usage) |
| s13 | `--backlog --backlog` | branch cut (same as s1) | refused (usage) |
| s14 | slug with an existing `self/features/<slug>` | refused: already exists | refused (usage) |
| s15 | slug `Bad/Slug` | refused: slug pattern | refused (usage) |

The empty-value flags (s6, s8, s10) carry nothing, and the backlog path exits before any
record is written, so their outcome is s1's, the designed one. They are not findings.

### Rule 3 — `coordinator_check.py --pinnable <id> <checkout>` (`pin.sh head`, `pin.sh base`; HOME pointed at a fake transcript tree)

Head rc 0 means "pin". The base has no `--pinnable`: it reads the flag as a session id, runs
the advisory and exits 0 for every row, and the base's `feature-start.sh` never asks the
question, so on the base no row pins anything.

| # | Input | Head rc | Base (start's outcome) |
|---|---|---|---|
| q1 | no args | 1 | no pin |
| q2 | session only | 1 | no pin |
| q3 | empty session | 1 | no pin |
| q4 | no transcript | 1 | no pin |
| q5 | first cwd = checkout | 0 (by design) | no pin |
| q6 | first cwd = subdirectory of the checkout | 0 (by design) | no pin |
| q7 | checkout arg is a subdirectory | 0 (by design) | no pin |
| q8 | first cwd outside the checkout | 1 | no pin |
| q9 | no cwd in the transcript | 1 | no pin |
| q10 | malformed line, then an outside cwd, then an inside one | 1 | no pin |
| q11 | relative cwd `.` | 1 | no pin |
| q12 | empty cwd, then inside | 0 | no pin |
| q13 | session named by an orchestration record (plus one unreadable record) | 1 | no pin |
| q14 | session id `*` | 1 (the first sorted hit's cwd is outside) | no pin |
| q15 | session id `in*` (a glob matching another session's transcript, which is inside) | **0 — pins the literal `in*`** | no pin |
| q16 | session id `../p1/inside` (path traversal in the glob) | **0 — pins the literal `../p1/inside`** | no pin |
| q17 | duplicate id in two project dirs, the sorted-first one outside | 1 | no pin |
| q18 | transcript line is a JSON array | 1 | no pin |
| q19 | numeric cwd, then inside | 0 | no pin |
| q20 | checkout arg nonexistent | 1 | no pin |
| q21 | trailing extra arg | 0 (the extra is ignored; same as q5) | no pin |
| q22 | `--pinnable` not first | 0 (advisory path; the start always puts it first) | no pin |

The base's nearest route (`basepin.sh`): `./feature-start.sh --self pinx --pin --session
'in*' --no-gate` on the base copy gives rc 0 and the manifest's `"sessions": ["in*"]`.

### Rule 4 — the gate step (`gate.sh head`, `gate.sh base`; a stub `self/gate.sh` pushed to the copy's origin/main each time)

| # | Stub gate | Head | Base |
|---|---|---|---|
| g1 | exit 1, green report | refused (environment unusable) | refused (same) |
| g2 | exit 0, red report | refused (verdict '1 failed') | refused (same) |
| g3 | exit 0, green report | passes (by design) | passes |
| g4 | exit 0, no report | refused ('no report') | refused (same) |
| g5 | prints a spoofed "gate all checks passed" / `# VERDICT` on stdout, red report | refused (the verdict is read from the report; the spoof is only a cosmetic line) | refused |
| g6 | closes stdout, exits 3 | refused | refused |
| g7 | 50,000 output lines, exit 1 | refused | refused |
| g8 | kills itself with SIGTERM | refused | refused |

`gate_rc` is `PIPESTATUS[0]`, the gate's own status. The pipe through `gate_progress` changes
no pass or refuse decision.

## Findings

| class | input | head result | base result | evidence |
|---|---|---|---|---|
| blocking | branch adds only the file `self/BACKLOG.md<newline>` (c4b; c4 with a BACKLOG edit as well), then `./feature-close.sh --self bl-test --backlog` | goes on: pushes and opens the PR (rc 0) | refused: usage, rc 2 | `bash scratch/cases.sh head` (c4, c4b) vs `bash scratch/cases.sh base`. Writer: the policed session or implementer (a commit). The base's `./self/pr.sh bl-test` reaches the same PR, but it is a different command; the script-level refusal the base gave is what turned into a go-on, so the writer rule does not clear it (fail closed) |
| blocking | branch adds the executable file `self/BACKLOG.md<newline>self/BACKLOG.md` (c5), then `./feature-close.sh --self bl-test --backlog` | goes on: PR opened | refused: usage, rc 2 | `cases.sh head` c5 vs `cases.sh base` c5 |
| blocking | branch adds the symlink `self/BACKLOG.md<newline>` pointing to `../hooks/allow-repo-commands.sh` (c5b), then the backlog close | goes on: PR opened | refused: usage, rc 2 | `cases.sh head` c5b vs `cases.sh base` c5b |
| blocking | branch adds a gitlink (mode 160000) at `self/BACKLOG.md<newline>` plus a BACKLOG edit (c24), then the backlog close | goes on: PR opened | refused: usage, rc 2 | `cases.sh head` c24 vs `cases.sh base` c24 |
| non-blocking | c22: `refs/remotes/origin/main` moved onto an unreviewed hook change and `remote.origin.fetch` unset, so the fetch leaves it stale; the branch edits BACKLOG on top; then the backlog close | goes on: PR opened carrying the hook change | refused: usage, rc 2 | `cases.sh head` c22 vs `cases.sh base` c22. Pre-existing capability: the precondition is a write under `.git/` (writer: anyone with a shell in the checkout). On the base, `FEATURE_BASE=main ./self/pr.sh bl-test` on a branch changing `hooks/allow-repo-commands.sh` gives rc 0 and a PR opened (`scratch/base-route.sh`) |
| non-blocking | cloud start with `--session 'in*'` or `--session '../p1/inside'` (no `--pin`): `coordinator_check.py --pinnable` globs the id and matches another session's transcript that begins in this checkout (q15, q16) | pins the literal string in `sessions` (pinnable rc 0) | no pin | `bash scratch/pin.sh head` (q15, q16 rc 0) vs `bash scratch/pin.sh base`. Pre-existing capability by the writer rule: the writer is the policed session (a `feature-start.sh` line, asked by the hook on both copies). On the base, `./feature-start.sh --self pinx --pin --session 'in*' --no-gate` gives rc 0 and `"sessions": ["in*"]` (`scratch/basepin.sh`) |

## Non-blocking findings

- **c22, pre-existing capability (a moved `origin/main` with the fetch refspec removed).**
  Input: write `refs/remotes/origin/main` to the commit just below a BACKLOG edit, so that
  commit carries an unreviewed change, and unset `remote.origin.fetch`. Then
  `feature-close.sh --self <slug> --backlog`.
  - Head: the `git fetch origin main` succeeds but updates only `FETCH_HEAD`, so the diff runs
    against the stale ref, shows only the BACKLOG, and the PR opens carrying the hook change.
  - Base: refused (usage). The same precondition already opens such a PR on the base through
    `self/pr.sh` run directly.
  - What would close it: diff against what the fetch actually returned (`FETCH_HEAD`, or an
    explicit `origin main:refs/remotes/origin/main` refspec), and refuse when the fetch fails
    rather than falling back to the local ref. The PR's own diff on the forge is computed
    against the real `main` either way.
- **q15/q16, pre-existing capability by the writer rule (a glob or traversal session id is
  pinned).** Input: a cloud `feature-start.sh … --session 'in*'` (or `'../p1/inside'`).
  - Head: `find_transcript` puts the id in a glob, so `pinnable` judges a different session's
    transcript and the start pins the literal string.
  - Base: no pin for that line. `--pin --session 'in*'` pins the same string.
  - What it should do: `pinnable` should refuse a session id that is not a plain session-id
    token (UUID shape: no `*`, `?`, `[`, `/` or `..`) before globbing. `find_transcript` should
    match the id literally (`glob.escape`).
  - BACKLOG follow-up.

## Blocking findings — reproduction and the fix

**A path name holding a newline passes the "BACKLOG file alone" check.**

`backlog_close` lists the changed paths with `git diff --name-only -z`, then turns every NUL
into a newline (`tr '\0' '\n'`) and reads the result line by line. A path whose name contains
a newline is therefore split into several "paths". When each piece equals the BACKLOG
path (or is empty), the check sees only the BACKLOG and the close pushes and opens the PR.

Reproduction (on a throwaway copy):

```
git checkout -b bl-x main
printf 'payload\n' > 'self/BACKLOG.md
'                                   # file name = "BACKLOG.md" + newline
git add -A && git commit -m x
./feature-close.sh --self bl-x --backlog    # → "Closed (backlog): …", rc 0
```

These variants all open the PR the same way:
- a directory `self/BACKLOG.md<NL>self/` holding an executable `BACKLOG.md`;
- a symlink at `self/BACKLOG.md<NL>`;
- a gitlink at `self/BACKLOG.md<NL>`.

The base refuses each (it has no `--backlog`), so the head goes on where the base refused:
a regression.

What the rule should do instead: compare the names NUL-separated, without converting them
to newlines. For example, read with `while IFS= read -r -d '' path; do …; done < <(git diff
… -z …)` and refuse unless every path equals `$backlog_file` exactly. Or refuse any listed
name that contains a newline or a control character. Add the four inputs above (c4b, c5, c5b,
c24) to `self/tests/` as refusals.
