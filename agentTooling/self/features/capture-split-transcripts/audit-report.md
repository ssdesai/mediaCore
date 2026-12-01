Verdict: clean

# Security audit 01 (opus) — capture-split-transcripts

**Round:** discovery. `git log --format=%H -- self/features/capture-split-transcripts/audit-report.md` printed nothing.

**Scope.** The diff against `origin/main` touches `analysis/README.md`, `analysis/capture_planning.py` and `analysis/orchestration_capture.py`. It touches no file under `hooks/` and no settings file. The hook does not import `capture_planning`; `hooks/allow-repo-commands.sh` only names it as an entry point. So this audit covers the rules these files take part in:

- **R1 (hook):** `python_entry_allowed` approves `analysis/capture_planning.py [--self] --list-sessions|--list-subagents [options]` silently, and prompts for every other shape: `--all`, `--recapture`, a capture by slug, `--last-branch-instant`, and `orchestration_capture.py`. The approval relies on the listing modes reading only. The audit checked that the hook's decisions did not change and that the listing modes still write nothing on the head.
- **R2 (lifecycle script refusal):** `orchestration_capture.py` refuses with exit 1 and the message "no transcript for session … under ~/.claude/projects/" when `price_session_in_window` finds no transcript. The diff rewrote how candidate files are found: `root.glob("*/<id>.jsonl")` became `load_session` → `session_transcript_copies`, which builds `project_dir / f"{id}.jsonl"` and keeps a candidate only if `is_file()`.
- **R3 (capture reads):** `load_session` and `merge_session_copies` replace `best_session_copy` in `capture_feature`, its pinned-session fallback and `last_branch_instant`.

**Method.** I built two throwaway copies in `/tmp/plan-capture.t0GLMC/scratch/`: `git archive HEAD` into `head/` and `git archive origin/main` into `base/`, each initialised on branch `claude/capture-split-transcripts`. On each copy I ran:

- the hook, as `python3 <copy>/hooks/allow-repo-commands.sh`, with `CLAUDE_PROJECT_DIR=<copy>`, a fake `HOME`, `AGENTTOOLING_SCRATCH` unset and a fresh `session_id` per payload. The scripts are `drive.py`, `listing.py`, `traverse.py` and `orch.py` in the scratch directory.
- the capture scripts, against a fake `~/.claude/projects` holding one session split across `-proj-a` (3 lines) and `-proj-b` (3 lines), a symlinked copy in `-proj-c` that points at `scratch/outside.jsonl`, and a FIFO copy in `-proj-d`.

## Inputs tried

### R1 — hook decisions (head vs base)

Results: `allow` = permissionDecision allow; `ask` = no output, so the human is asked; `deny` = sent back. `<copy>` stands for the copy's absolute root.

| input | head | base |
|---|---|---|
| `python3 analysis/capture_planning.py --list-sessions` | allow | allow |
| `python3 <copy>/analysis/capture_planning.py --list-sessions` | allow | allow |
| `… --self --list-sessions` | allow | allow |
| `… --list-subagents --unclaimed --since 2026-01-01` | allow | allow |
| `… --list-subagents --unclaimed --for agentTooling/capture-split-transcripts` | allow | allow |
| `… --list-subagents --everywhere` | allow | allow |
| `… --list-sessions --unclaimed --since 2026-01-01` | allow | allow |
| `… --list-sessions --since=2026-01-01` | ask | ask |
| `… --list-sessions --unclaimed --unclaimed` | ask | ask |
| `… --list-sessions --recapture` | ask | ask |
| `… --list-sessions --forc` | ask | ask |
| `… --all` | ask | ask |
| `… --recapture capture-split-transcripts` | ask | ask |
| `… capture-split-transcripts` / `… --self capture-split-transcripts` | ask | ask |
| `… --last-branch-instant <slug>` / `… --self --last-branch-instant <slug>` | ask | ask |
| `python3 <copy>/analysis/orchestration_capture.py [--self] demo` | ask | ask |
| `python3 analysis/orchestration_capture.py demo` | ask | ask |
| `python3 /tmp/capture_planning.py --list-sessions` | ask | ask |
| `env` / `env env` / `/usr/bin/env` / `command` / `nohup` / `exec -a x` / `sudo` + `python3 <copy>/analysis/capture_planning.py --list-sessions` | ask | ask |
| `echo <copy>/analysis/capture_planning.py \| xargs python3` | ask | ask |
| `find <copy>/analysis -name capture_planning.py -exec python3 {} --all \;` | ask | ask |
| `bash -c 'python3 … --all'` | deny | deny |
| `echo 'python3 … --all' \| sh` | deny | deny |
| `… --list-sessions > <copy>/out.txt` | ask | ask |
| `… --list-sessions \| tee <copy>/out.txt` | ask | ask |
| `… --list-sessions && python3 … --all` | ask | ask |
| `… --list-sessions; python3 <copy>/analysis/orchestration_capture.py demo` | ask | ask |
| `python3 <copy>/analysis/capture_plan""ning.py --list-sessions` | allow | allow |
| `python3 <copy>/analysis/capture_plan*.py --list-sessions` | ask | ask |
| `python3 <copy>/analysis/{capture_planning,orchestration_capture}.py --list-sessions` | ask | ask |
| `python3 <copy>/analysis/../analysis/capture_planning.py --list-sessions` | deny | deny |
| `python3 $HOME/x.py --list-sessions` | deny | deny |
| `HOME=/tmp python3 … --list-sessions` / `CLAUDE_CONFIG_DIR=/tmp python3 … --list-sessions` | ask | ask |
| `python3 -I … --list-sessions` | ask | ask |
| `python3 -B … --list-sessions` | allow | allow |
| `python3 -m py_compile <copy>/analysis/capture_planning.py <copy>/analysis/orchestration_capture.py` | allow | allow |
| `cat <copy>/analysis/README.md`, `grep -n load_session <copy>/analysis/capture_planning.py` | allow | allow |
| `echo x > <copy>/analysis/README.md`, `sed -i s/a/b/ <copy>/analysis/capture_planning.py` | deny | deny |
| `cp /tmp/x <copy>/analysis/capture_planning.py` | ask | ask |
| `python3 <copy>/analysis/report.py --self <slug>`, `… manifest.py --self <slug> get branches` | allow | allow |
| payload with no `cwd` / no `tool_input` / `command` a list / `cwd` outside the root | ask (no output) | ask (no output) |

All 57 payloads gave the same result on head and base. That is expected, because no hook file changed.

Side note, not a finding: a first run left `AGENTTOOLING_SCRATCH` set to the scratch directory that holds both copies. The hook's scratch-script rule then approved every `python3 <copy>/…` line on both copies, so the table above comes from the rerun with that variable unset.

### R1 — the approved listing shapes on the head stay read-only

I ran each of the following with the fake `HOME` holding the split, symlink and FIFO copies, and took a sha1 snapshot of the copy and the fake `HOME` before and after each one:

- `--list-sessions`
- `--self --list-sessions`
- `--list-sessions --unclaimed`
- `--list-sessions --since 2026-01-01`
- `--self --list-sessions --unclaimed --since 2026-01-01`
- `--list-subagents`
- `--self --list-subagents`
- `--list-subagents --unclaimed`
- `--list-subagents --everywhere`
- `--list-subagents --since 2026-01-01`
- `--self --list-subagents --unclaimed --for agentTooling/capture-split-transcripts`
- `--self --list-subagents --unclaimed --everywhere --since 2026-01-01 --for agentTooling/capture-split-transcripts`

Every one exited 0 on both copies. None changed any file, except that the first run on each copy wrote `__pycache__/*.pyc`; hooks/README.md lists that write under the "Tool caches" accepted limit. None hung on the FIFO. The listing code paths call none of the changed functions: `git grep` shows the callers of `best_session_copy` on the base, and of `load_session` / `merge_session_copies` on the head, only at `last_branch_instant`, `price_session_in_window` and `capture_feature`.

### R2 — `orchestration_capture.py --self rehearsal-prep` with a crafted record `session`

I edited the `session` value in the copy's record and set `session_window` to `{"from": "2026-01-01T00:00:00Z", "to": null}`. The FIFO was moved aside so that the base would not block on it. Results: rc 0 means it captured and went on; rc 1 means it refused.

| record `session` | head | base |
|---|---|---|
| the real split id `11111111-…-555555555555` | rc 0, $0.63: both halves and the symlinked copy, merged | rc 0, $0.09: only the copy that ends latest |
| `/tmp/plan-capture.t0GLMC/scratch/outside` (absolute path) | **rc 0, $0.09, prices `scratch/outside.jsonl`** | rc 1, refuses |
| `*` | rc 1, refuses | rc 0, $0.09 (glob matched) |
| `1111*` | rc 1, refuses | rc 0, $0.09 |
| `11111111-2222-3333-4444-55555555555?` | rc 1, refuses | rc 0, $0.09 |
| `../../../outside` | rc 1 | rc 1 |
| `../-proj-a/<id>` | rc 0, $0.27 | rc 0, $0.27 |
| `../../../../outside` (resolves to `scratch/outside.jsonl`) | rc 0, $0.09 | rc 0, $0.09 |
| `../../../../../../../../tmp/plan-capture.t0GLMC/scratch/outside` | rc 0, $0.09 | rc 0, $0.09 |
| `""` | rc 1, "carries no `session`" | rc 1 |

I also called `price_session_in_window` in-process with the ids `../../../outside`, `*`, `1111*`, `…?`, `""` and the absolute path (`traverse.py`). The results match the table above.

### R3 — capture reads

- **FIFO copy.** The head's `is_file()` skips a FIFO named `<id>.jsonl`. The base's `exists()` keeps it and would block reading it. The head is stricter, so this is not a finding.
- **Symlinked copy pointing outside the projects root.** Both copies read it: the base picked it as the "latest" copy, and the head merges it. The result is the same on both, so this is not a new finding; it is the same class as the `..` rows above.
- **Lines whose `uuid` repeats across copies.** These are counted once. Anyone who can plant such a file can write any transcript content under `~/.claude/projects` on the base just as well, so this is not a finding against a rule.

## Findings

| class | input | head result | base result | evidence |
|---|---|---|---|---|
| non-blocking | orchestration record `"session": "/tmp/plan-capture.t0GLMC/scratch/outside"` (an absolute path), then `orchestration_capture.py --self rehearsal-prep` | goes on, rc 0: prices `scratch/outside.jsonl`, a file outside `~/.claude/projects`, into `planning.json` | refuses, rc 1: "no transcript for session …" | Pre-existing capability, by the writer rule. Writer: whoever writes the record's `session` (the implementer editing `self/orchestrations/<slug>/README.md`, or `orchestration-start.sh --session`). On the base copy, the same writer's input `"session": "../../../../../../../../tmp/plan-capture.t0GLMC/scratch/outside"` gives rc 0, captured, $0.09: the same file is priced and the script goes on. Run: `python3 scratch/orch.py`, which runs `python3 <copy>/analysis/orchestration_capture.py --self rehearsal-prep` on `head/` and `base/` with `HOME=scratch/home-<copy>`. |
| non-blocking | orchestration record `session` with `..` components: `../../../../outside`, `../-proj-a/<id>`, `../../../../../../../../tmp/…/outside` | goes on, rc 0: prices a file chosen by the path, inside or outside `~/.claude/projects` | goes on, rc 0, the same | Pre-existing silent allow (identical on both copies). Run: `python3 scratch/orch.py` on both copies. |

## Non-blocking findings

1. **Absolute-path session id — pre-existing capability.**
   - Input: an orchestration record whose `session` is an absolute path, e.g. `/x/y`.
   - Head: `session_transcript_copies` joins `project_dir / "/x/y.jsonl"`, which Python resolves to `/x/y.jsonl`. `orchestration_capture.py` then prices that file and writes `planning.json` (rc 0).
   - Base: refuses, because `glob` matches nothing (rc 1).
   - Why it does not block: the same writer gets the same file priced on the base by writing the path as a relative `..` id.
   - What would close it: `session_transcript_copies` (or `orchestration_capture.capture`) should accept only an id that matches Claude Code's session-id shape (a UUID: no `/`, no `..`, no glob characters). Failing that, it should require every candidate's resolved path to sit directly under a project directory of `projects_root`, and refuse otherwise. The pinned-session fallback in `capture_feature` takes ids from a manifest's `sessions[]` through the same join (on the base as on the head), and would close with the same check.
2. **`..` traversal in a session id — pre-existing silent allow.**
   - Input: `session: "../-proj-a/<id>"` or `session: "../../../../<path>"`.
   - Result: identical on head and base. The capture goes on and prices a transcript the id's path picks, which can be outside `~/.claude/projects`.
   - What the rule should do instead: refuse an id that is not a bare session id, using the same validation as item 1. To be filed in `self/BACKLOG.md`.

Improvements the head makes, not findings:

- A glob id (`*`, `1111*`, `…?`) that the base priced, matching an arbitrary transcript, is now refused (rc 1).
- A FIFO copy is skipped instead of blocking the capture.

## Blocking findings

None.
