#!/usr/bin/env bash
set -uo pipefail

# Self-test for hooks/allow-repo-commands.sh, the PreToolUse hook that auto-approves
# read/test Bash commands confined to the project root (hooks/README.md), denies any
# command that chains a `cd`/`pushd` with something else with a reason naming the fix,
# denies any git command that moves a ref or rewrites history with a reason naming
# LIFECYCLE.md rule 2, denies an assignment at command position whose own `$NAME` is used
# later on the same line with a reason saying to inline the literal, denies a command its
# own analysis cannot read — a heredoc into an interpreter, code as a string, a pipe into
# an interpreter (a redirect after it or not), a program decided at run time, a `$(…)` inside a path, a one-line
# compound — with a reason naming the rewrite, denies a line that does not tokenize at all
# with a reason naming the quote, and expands simple brace lists before
# checking each word. The escalation counter, the headless fall-through and the
# AGENTTOOLING_SCRATCH entry point are self/tests/hook-escalation.sh's; this file asserts
# the decision on one command at a time. Run by
# self/gate.sh, or by hand: bash self/tests/allow-repo-commands.sh
#
# Builds a throwaway project root under mktemp -d with a venv symlink, an in-repo
# worktree, the harness's own entry points in both spellings (a consuming repo's
# plans/gate.sh, agentTooling/check-plans.sh, agentTooling/analysis/*.py and this
# checkout's self/gate.sh, ./check-plans.sh, analysis/*.py), and three symlinks that
# escape the tree, then feeds the real hook the JSON payload Claude Code sends, one
# command at a time. Asserts that ordinary reads and runs are approved; that the harness
# entry points are approved by basename when the script resolves inside the root, and
# prompt outside it, through an escaping symlink, or in any of their writing forms
# (capture_planning.py --recapture/--all, manifest.py init/set-*, python3 -c, bash
# without -n); that every bypass the audit found is refused — variable expansion,
# `--flag=value` paths, attached and combined short flags, sed's `w`, `git branch`
# listing flags, exec-through flags, `|&`, relative paths and globs through symlinks,
# symlink-following recursion, redirects, a NUL byte; that single-quoted shell
# characters are literal while double-quoted ones are not; that the four command shapes
# that motivated the hook are denied when chained and approved once rewritten as a
# standalone `cd` and the command; that every ref-moving git shape is denied wherever it
# appears — after a separator, inside a `$(…)` substitution, behind `-C`, `--git-dir=` or
# `-c k=v`, `git worktree move|lock|unlock|repair`, `git branch --delete|--move` and every
# mutating `git stash` form included — and a push whose destination is `main`, in both
# profiles (review-base-and-cloud-hook round 2) — while the read-only forms (`git branch --list
# <pattern>`, `git stash list`/`show` among them) and the
# heredoc/`#`/quoted guards are
# not; that each REWRITABLE shape is denied with a reason naming the member and the
# rewrite — a `$NAME` the shell expands, a `~`, a brace group the expansion refuses, a
# `..` component in a path token, a lone relative or bare `cd`, a line break outside a
# quote or a heredoc, a sequence mixing approved members with one the hook can only ask about,
# and a `sleep` anywhere on the line ("nobody polls": run it in the background and wait for
# the notification — self/DESIGN-2026-10-05-cloud-execution.md §9) —
# while the ASK class prints nothing (`git diff main...HEAD`, `X=1 make`, `cat README.md >
# f`, a pipeline, an all-ASK sequence); that a file authored through the shell (echo/printf
# redirected to a path, cat/tee fed literally with output to a path, `sed -i`) is denied
# with a reason naming the member and the Write/Edit tools, ahead of the opaque shapes
# and behind the chained-cd and own-assignment denies, while captured output, the commit heredoc, a quoted `>`, fd duplications, the non-file
# targets, `cp`/`mv`/`touch`/`mkdir`/`rm` and a heredoc body are not; and the replay fixture's commands each get the verdict
# the design claims; that a read-only git subcommand behind the global LOCATION options (`-C`,
# `--git-dir`, `--work-tree`) is approved when each such value is confined to the root and
# prompts outside it, while `-c` and `--exec-path` keep prompting and a mutating
# subcommand behind any of them is still denied; that every opaque shape is denied with a
# reason naming the rewrite while the four
# exemptions (a heredoc feeding `cat`, `x=$(cd dir && pwd)`, a whole-argument `$(…)`, a
# plain `cat <<EOF`) are not, and that a `$`, a backtick or a `<` INSIDE SINGLE QUOTES is
# a literal rather than a substitution; that a line that does not tokenize — the seventh opaque
# shape — is denied with a reason naming the quote, while the same line behind a heredoc
# or a `#` still prompts; that the second round of the audit is closed — an
# assignment word read as the program, an attached-value flag path, `ls -L`/`du -L`
# through a symlink out, rg's and git's exec-through flags, `ruff --fix` and
# `ruff format` rewriting the tree, `mypy --install-types`; that simple brace lists are
# approved when every expansion passes and refused
# through nested, quoted or escaped braces or an expansion outside the tree; that a
# worktree session cannot reach the main repo; and that a payload without cwd, with cwd
# outside the root, for another tool, or without CLAUDE_PROJECT_DIR approves nothing
# while a deny still fires. The home directory and /etc/hosts appear only as symlink
# targets and in command text — nothing is read from either. No model, no network.
#
# All of it runs twice, once per profile (AGENTTOOLING_PROFILE=local, then cloud, with
# CLAUDE_CODE_REMOTE cleared), expecting identical answers: the hook's profile-dependent
# half changes nothing these cases can see. The cases that DO differ by profile, and the
# reasons that differ, are self/tests/hook-cloud-profile.sh's.

AT="$(cd "$(dirname "$0")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
TMP="$(cd "$TMP" && pwd -P)"

# Every case runs under BOTH profiles, expecting the same answer
# (self/features/review-base-and-cloud-hook/): the profile is pinned for each pass —
# AGENTTOOLING_PROFILE set, CLAUDE_CODE_REMOTE cleared — and every hook call below copies
# that environment, so nothing is inherited from the machine. A Claude Code cloud
# container sets CLAUDE_CODE_REMOTE=true; unpinned, this file would test only the cloud.
# The fixture root is no git repo, so the cloud pass cannot read a current branch and
# the cloud-only denies stay silent here, as designed — self/tests/hook-cloud-profile.sh
# owns those, and the reasons that differ by profile.
PROFILES=(local cloud)

echo "allow-repo-commands"
rc=0
for profile in "${PROFILES[@]}"; do
echo "  -- profile: $profile"
env -u CLAUDE_CODE_REMOTE AGENTTOOLING_PROFILE="$profile" \
python3 - "$AT/hooks/allow-repo-commands.sh" "$TMP/$profile" \
  "$AT/self/tests/fixtures/hook-replay-2026-09-18.json" <<'PY'
import json, os, subprocess, sys

HOOK, TMP, REPLAY_FIXTURE = sys.argv[1], sys.argv[2], sys.argv[3]
os.makedirs(TMP)
# The pass's pinned profile (the loop above). Every hook call below copies os.environ, so
# this is what pins each one; a pass started without it would test the machine instead.
if not os.environ.get("AGENTTOOLING_PROFILE") or "CLAUDE_CODE_REMOTE" in os.environ:
    print("  FAIL  the profile is not pinned for this pass")
    sys.exit(1)
ROOT = os.path.join(TMP, "repo")
WT = os.path.join(ROOT, ".worktrees", "wt")
HOME = os.path.expanduser("~")
NUL = chr(0)

for d in ["src", "tests", "dir", ".venv/bin", ".git/hooks",
          ".worktrees/wt/frontend/tests", ".worktrees/wt/.venv/bin"]:
    os.makedirs(os.path.join(ROOT, d))
for f in ["src/a.py", "tests/test_a.py", "dir/inner.txt", "README.md", "pyproject.toml",
          ".worktrees/wt/frontend/tests/x.spec.ts", ".git/config"]:
    open(os.path.join(ROOT, f), "w").close()
os.symlink("/usr/bin/python3", os.path.join(ROOT, ".venv/bin/python"))
os.symlink("/usr/bin/python3", os.path.join(WT, ".venv/bin/python"))
# link-home stands in for a link to the home directory, but points at one built here: a
# relative path through it that names nothing is approved by design (hooks/README.md), so
# the denials below hold only where the target really holds `.zshrc` and a visible file —
# which the real home need not (a container's /root has only dotfiles).
LINKED_HOME = os.path.join(TMP, "linked-home")
os.makedirs(LINKED_HOME)
for f in [".zshrc", "notes.txt"]:
    open(os.path.join(LINKED_HOME, f), "w").close()
os.symlink(LINKED_HOME, os.path.join(ROOT, "link-home"))
os.symlink("/etc/hosts", os.path.join(ROOT, "dir", "esc"))
# hook-allowlist-approval: the three approvals of the design's "The defect" (self/DESIGN-2026-
# 11-19-hook-allowlist.md), each with its link planted at the path bash opens, and beside each
# a plain file under a name of the same shape. `dir/esc` above is the link `cat dir/[^i]*`
# reaches. `hid/` holds a link only a pattern that matches hidden names finds.
for d in ["a >/dev", "b >/dev", "hid"]:      # `a >/dev/null b` is a path of three components
    os.makedirs(os.path.join(ROOT, d))
os.symlink("/etc/hosts", os.path.join(ROOT, "a >/dev/null b"))
os.symlink("/etc/hosts", os.path.join(ROOT, "dir", "`x"))
for f in ["b >/dev/null c", "dir/`y", "hid/seen.txt"]:
    open(os.path.join(ROOT, f), "w").close()
os.symlink("/etc/hosts", os.path.join(ROOT, "hid", ".out"))

# The harness's own entry points, in both spellings: a consuming repo's (plans/gate.sh,
# agentTooling/check-plans.sh, agentTooling/analysis/*.py) and this checkout's
# (self/gate.sh, ./check-plans.sh, analysis/*.py). Empty files are enough — the hook
# judges the path and the arguments, never the contents. The scripts that freeze cost or
# move a ref are here too, so their refusal is a real file being refused. OUTSIDE holds
# the same basenames outside the root, reachable through an escaping symlink.
OUTSIDE = os.path.join(TMP, "outside")
os.makedirs(OUTSIDE)
for d in ["plans", "agentTooling/analysis", "self", "analysis"]:
    os.makedirs(os.path.join(ROOT, d))
for f in ["plans/gate.sh", "self/gate.sh", "gate.sh", "check-plans.sh",
          "agentTooling/check-plans.sh",
          "agentTooling/feature-start.sh", "agentTooling/feature-close.sh",
          "agentTooling/stamp-timing.sh",
          "analysis/report.py", "analysis/capture_planning.py", "analysis/manifest.py",
          "analysis/other.py", "agentTooling/analysis/report.py",
          "agentTooling/analysis/capture_planning.py", "agentTooling/analysis/manifest.py",
          "agentTooling/analysis/backfill_usage.py"]:
    open(os.path.join(ROOT, f), "w").close()
for f in ["gate.sh", "check-plans.sh", "report.py"]:
    open(os.path.join(OUTSIDE, f), "w").close()
os.symlink(OUTSIDE, os.path.join(ROOT, "link-out"))

# runner-write-allows (F9): a file or link that only carries a script's name. `dir/analysis/`
# and `x/` hold planted copies at paths that are not `<root>/analysis/` or `<root>/
# agentTooling/analysis/`; `linked/` holds symlinks to the real scripts inside the root,
# `alink` is a symlink to the real `analysis/` directory and `glink` one to `self/`.
for d in ["dir/analysis", "x", "linked"]:
    os.makedirs(os.path.join(ROOT, d))
for f in ["dir/analysis/report.py", "x/report.py", "x/manifest.py", "x/capture_planning.py"]:
    open(os.path.join(ROOT, f), "w").close()
os.symlink(os.path.join(ROOT, "analysis/report.py"), os.path.join(ROOT, "linked/report.py"))
os.symlink(os.path.join(ROOT, "analysis/manifest.py"), os.path.join(ROOT, "linked/manifest.py"))
os.symlink(os.path.join(ROOT, "self/gate.sh"), os.path.join(ROOT, "linked/gate.sh"))
os.symlink(os.path.join(ROOT, "check-plans.sh"), os.path.join(ROOT, "linked/check-plans.sh"))
os.symlink(os.path.join(ROOT, "analysis"), os.path.join(ROOT, "alink"))
os.symlink(os.path.join(ROOT, "self"), os.path.join(ROOT, "glink"))
# an `@file` argument file and a settings file that is a directory, not a regular file
open(os.path.join(ROOT, "args.txt"), "w").close()

# hook-silent-allow-sweep (item 6): the analysis pin is the ONE directory beside the running
# hook, so the hook is vendored into the fixture in both shapes — `<root>/hooks/` (this
# checkout's own: pins `analysis/`) is the hook every case runs, and `<root>/agentTooling/
# hooks/` (a consuming repo's: pins `agentTooling/analysis/`) runs the vendored spellings.
# Planted same-basename gate and check-plans files, and settings files under names ruff and
# mypy would not discover (item 5), sit beside them.
import shutil
for dest in (os.path.join(ROOT, "hooks"), os.path.join(ROOT, "agentTooling", "hooks")):
    shutil.copytree(os.path.dirname(HOOK), dest,
                    ignore=shutil.ignore_patterns("__pycache__", "*.pyc"))
# Each case runs in a forked child of a server that has the hook loaded, not in a fresh
# interpreter that recompiles it (self/tests/hook_driver.py, self/features/gate-speed/); the
# last group below runs cases as Claude Code does too, and holds the two to one answer
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.realpath(HOOK))),
                                "self", "tests"))
import hook_driver                                                    # noqa: E402
HOOK_VENDORED = os.path.join(ROOT, "agentTooling", "hooks", os.path.basename(HOOK))
HOOK = os.path.join(ROOT, "hooks", os.path.basename(HOOK))
VENDORED_PIN = "agentTooling/analysis/"
for f in ["x/gate.sh", "x/check-plans.sh", "dir/gate.sh", "fix.toml", "cfg.ini", "ruff.toml",
          "mypy.ini", "setup.cfg", "dir/pyproject.toml"]:
    open(os.path.join(ROOT, f), "w").close()
os.symlink(os.path.join(ROOT, "fix.toml"), os.path.join(ROOT, "dir", "ruff.toml"))


def hook_env(root=ROOT, env_root=True):
    env = {k: v for k, v in os.environ.items() if k != "CLAUDE_PROJECT_DIR"}
    # The hook holds an approved git read to its config allowlist (hook-editable-inputs): the
    # developer's own ~/.gitconfig (a pager, a `!` alias) must not turn an approve row red
    env.update(GIT_CONFIG_GLOBAL=os.devnull, GIT_CONFIG_NOSYSTEM="1")
    if env_root:
        env["CLAUDE_PROJECT_DIR"] = root
    return env


def decide(payload, root=ROOT, env_root=True, hook=None):
    p = hook_driver.run(hook or HOOK, json.dumps(payload), hook_env(root, env_root))
    if p.returncode != 0:
        return "ERR"
    if not p.stdout.strip():
        return "prompt"
    try:
        decision = json.loads(p.stdout)["hookSpecificOutput"]["permissionDecision"]
    except (json.JSONDecodeError, KeyError, TypeError):
        return "ERR"
    return {"deny": "DENY", "allow": "ALLOW", "ask": "ASK"}.get(decision, "ERR")


def run(cmd, cwd=ROOT, root=ROOT, hook=None):
    return decide({"tool_name": "Bash", "cwd": cwd, "tool_input": {"command": cmd}}, root,
                  hook=hook)


def run_pinned(cmd):
    """A case that names the vendored analysis/ runs under the vendored hook, which pins it;
    every other case under the checkout's own."""
    return run(cmd, hook=HOOK_VENDORED if VENDORED_PIN in cmd else HOOK)


def run_both(cmd):
    """A prompt case must prompt under both hooks: the answer that is not a prompt, if any."""
    own, vendored = run(cmd), run(cmd, hook=HOOK_VENDORED)
    return own if own != "prompt" else vendored


def hook_output(cmd, cwd=ROOT, root=ROOT):
    payload = {"tool_name": "Bash", "cwd": cwd, "tool_input": {"command": cmd}}
    p = hook_driver.run(HOOK, json.dumps(payload), hook_env(root))
    if p.returncode != 0 or not p.stdout.strip():
        return {}
    try:
        return json.loads(p.stdout).get("hookSpecificOutput", {})
    except json.JSONDecodeError:
        return {}


def deny_reason_ok(cmd, words=("cd", "own", "absolute")):
    out = hook_output(cmd)
    if out.get("hookEventName") != "PreToolUse":
        return "hookEventName=%r" % out.get("hookEventName")
    if out.get("permissionDecision") != "deny":
        return "permissionDecision=%r" % out.get("permissionDecision")
    reason = out.get("permissionDecisionReason", "")
    missing = [w for w in words if w not in reason]
    if missing:
        return "reason missing %s: %r" % (missing, reason)
    return "ok"


def reason_lacks(cmd, words):
    """"ok" when the hook denies `cmd` and its reason carries none of `words`."""
    out = hook_output(cmd)
    if out.get("permissionDecision") != "deny":
        return "permissionDecision=%r" % out.get("permissionDecision")
    present = [w for w in words if w in out.get("permissionDecisionReason", "")]
    return "reason carries %s" % present if present else "ok"


# The git deny's reason must send the reader to the rule and to BOTH ends of the
# sanctioned route: feature-start.sh is the way in (branch and worktree, from the primary)
# and feature-close.sh the way out (from the feature's worktree, on its branch, before the
# merge). self/DESIGN-2026-09-17-policy-module.md §6.
GIT_REASON_WORDS = ("LIFECYCLE", "rule 2", "feature-start.sh", "feature-close.sh")
# The opaque deny's reason must name all three ways out, so a model that cannot use one
# can reach for another
OPAQUE_REASON_WORDS = ("scratchpad", "Write", "by name", "Read", "Grep", "inline")
# The seventh shape's reason names what is unreadable about the line, since "write a
# script instead" is not the fix for a quote that was never closed
UNREADABLE_REASON_WORDS = ("quote", "tokenize")


ALLOW = [
    "git status", "git log --oneline -5", "git diff HEAD~1 -- src/a.py", "git branch -a",
    "git worktree list", "git show HEAD:README.md", "git rev-parse --show-toplevel",
    "ls -la src", "cat README.md pyproject.toml", "head -20 src/a.py", "wc -l tests/*.py",
    "grep -rn 'resolve-view' src | head", "grep -rln x src --include='*.py'",
    "find . -name '*.py' -not -path './.venv/*'", "rg -n pattern src",
    "sed -n 5p README.md", "sed -n '/^import/,/^$/p' src/a.py", "sed -n '$p' README.md",
    "sed -nE '1,10p' src/a.py",
    ".venv/bin/python -m pytest tests -q", ".venv/bin/python -m ruff check src tests",
    ".venv/bin/ruff format --check src", f"{ROOT}/.venv/bin/python -m pytest -x",
    "python3 -m pytest tests/test_a.py::test_x -q", "npm run typecheck", "npm run build",
    "npm test", "npx playwright test --reporter=line",
    "cat dir/inner.txt | grep x | sort | head -3", "du -sh .venv", "stat src/a.py",
    "cat src/a.py > /dev/null; ls", "ls 2> /dev/null", "ls &>/dev/null", "sort -r README.md",
    # `ls src # list it` sat here: a comment is outside the simple line (GRAMMAR_REWRITE below)
    "ls src", "grep -n '=>' src", "grep -n '\\$HOME' README.md", "grep '{' src/a.py",
    "cat 'a$b'", "grep -rn 'x' src 2>&1 | head -5", "cat '$HOME'/x",
    # The second audit's guards: each is one keystroke from a case below and must stay
    # approved, or the closure was a widening of the prompt rather than a narrowing of
    # the approval. `-d recurse` is `-r`, which does not follow symlinks (`-R` does and
    # is forbidden); `find -H` follows only a command-line symlink, and every argument
    # is path-checked; `--format` only formats; `ruff format` reporting does not rewrite.
    "grep -d recurse x src", "grep --directories=recurse x src",
    "find . -H -name '*.py'", "find . -P -name '*.py'",
    "git log --format=%x41", "git log --pretty=format:%H",
    # `cat [R]EADME.md` sat between these two: a bracket pattern (GRAMMAR_REWRITE below)
    "ls -- src", "du -sh .venv/bin",
    "ruff format --check src", "ruff format --diff src",
    ".venv/bin/ruff format --check src", "python -m ruff check src",
]

# The harness's own entry points (hooks/README.md → What is approved silently). Matched by
# basename, so both spellings of the same script pass, and only when the path resolves
# inside the root.
ENTRY_ALLOW = [
    "plans/gate.sh", "./plans/gate.sh", "plans/gate.sh 08", "self/gate.sh", "./self/gate.sh",
    "self/gate.sh 12", f"{ROOT}/self/gate.sh",
    "./check-plans.sh --self a-slug",
    "agentTooling/check-plans.sh a-slug", f"{ROOT}/agentTooling/check-plans.sh --self a-slug",
    "bash -n self/gate.sh", "bash -n plans/gate.sh self/gate.sh check-plans.sh",
    "shellcheck self/gate.sh", "shellcheck plans/gate.sh self/gate.sh",
    "python3 -m py_compile analysis/report.py",
    "python3 -B -m py_compile agentTooling/analysis/*.py",
    "python -m py_compile analysis/report.py analysis/manifest.py",
    # runner-write-allows: `<root>/analysis/report.py` needs --self (`--all` read
    # `python3 -B analysis/report.py --all` here, which writes outside the root)
    "python3 analysis/report.py --self a-slug", "python3 -B analysis/report.py --self --all",
    "python3 agentTooling/analysis/report.py a-slug 2>&1 | tail -20",
    "python3 analysis/capture_planning.py --self --list-sessions --unclaimed",
    "python3 -B agentTooling/analysis/capture_planning.py --list-subagents --since 2026-01-01",
    "python3 analysis/manifest.py --self a-slug get base",
    "python3 -B agentTooling/analysis/manifest.py a-slug get session_window.to",
    # python-entry-exact: every documented read-only shape, matched word by word
    "python3 analysis/manifest.py --orchestration a-slug get session",
    "python3 analysis/manifest.py --self --orchestration a-slug get session_window.to",
    "python3 agentTooling/analysis/capture_planning.py --list-sessions",
    "python3 agentTooling/analysis/capture_planning.py --list-sessions --unclaimed --since 2026-01-01",
    "python3 analysis/capture_planning.py --self --list-sessions --since 2026-01-01 --unclaimed",
    "python3 agentTooling/analysis/capture_planning.py --list-subagents",
    "python3 agentTooling/analysis/capture_planning.py --list-subagents --unclaimed",
    "python3 agentTooling/analysis/capture_planning.py --list-subagents --everywhere",
    "python3 agentTooling/analysis/capture_planning.py --list-subagents --unclaimed --for musicMap/a-slug",
    "python3 analysis/capture_planning.py --self --list-subagents --everywhere --unclaimed --since 2026-01-01",
]
# The same basenames outside the tree, through an escaping symlink, and every writing or
# cost-freezing form: each falls through to the prompt.
ENTRY_PROMPT = [
    f"{OUTSIDE}/gate.sh", f"python3 {OUTSIDE}/report.py", f"bash -n {OUTSIDE}/gate.sh",
    f"{OUTSIDE}/check-plans.sh --self a-slug", "python3 /tmp/report.py",
    "link-out/gate.sh", "python3 link-out/report.py", "bash -n link-out/gate.sh",
    "python3 analysis/capture_planning.py --recapture a-slug",
    "python3 analysis/capture_planning.py --self --all",
    "python3 analysis/capture_planning.py --self --all --recapture",
    "python3 analysis/capture_planning.py --list-sessions --recapture",
    "python3 analysis/capture_planning.py --self a-slug",
    "python3 analysis/manifest.py --self a-slug init --method direct",
    "python3 analysis/manifest.py --self a-slug set-plans 01-x-opus",
    "python3 analysis/manifest.py --self a-slug set-window-to 2026-01-01T00:00:00Z",
    "python3 analysis/manifest.py get init",
    "python3 analysis/other.py", "python3 agentTooling/analysis/backfill_usage.py --self",
    "python3 -m pdb analysis/report.py",
    "agentTooling/feature-start.sh a-slug", "agentTooling/feature-close.sh --self a-slug",
    "agentTooling/stamp-timing.sh --self a-slug checkpoint",
    "bash self/gate.sh", "bash -x self/gate.sh", "bash -n",
    "shellcheck", "shellcheck -x self/gate.sh", "plans/gate.sh 08 extra",
    # A BARE entry-point name carries no directory component, so bash resolves it along
    # $PATH while the hook would be judging a file it found in the repo — a different
    # program with the same name. Both spellings prompt; `./check-plans.sh` above does
    # not (self/BACKLOG.md, raised by the permissions-policy-inherit review).
    "check-plans.sh --self a-slug", "check-plans.sh", "gate.sh", "gate.sh 08",
]

# python-entry-exact (humanNetworkMap's propagation audit of df98316): manifest.py and
# capture_planning.py are approved only in their exact documented shapes. B1 — a repeated
# `--orchestration` (argparse keeps the last) dressed a `set-window-to` as a `get`; B2 — an
# abbreviation of a writing flag (`--forc` is `--force`) beside a decoy value that starts
# `--list-`. Each is here as found, with its variants: the repeat in each position, the `=`
# form, every abbreviation of each writing flag, decoy values, extra and missing words.
CAPTURE_WRITING_MODES = ["--recapture", "--all", "--carry-lost", "--force", "--annotate-frozen"]
CAPTURE_LISTINGS = ["--list-sessions", "--list-subagents"]
ABBREVIATION_MIN_CHARS = 3                  # `--a`: the shortest prefix argparse could take


def abbreviations(flag):
    return [flag[:n] for n in range(ABBREVIATION_MIN_CHARS, len(flag) + 1)]


def exact_shape_exploits(manifest, capture):
    rows = [
        "python3 %s --orchestration A --orchestration get --orchestration=orch-test "
        "set-window-to 2030-01-01T00:00:00Z" % manifest,
        "python3 %s --orchestration a-slug --orchestration get --orchestration=b-slug set-window-to now" % manifest,
        "python3 %s --orchestration a-slug --orchestration b-slug get session" % manifest,
        "python3 %s --orchestration a-slug get session --orchestration b-slug" % manifest,
        "python3 %s --orchestration=a-slug get session" % manifest,
        "python3 %s --orch a-slug get session" % manifest,
        "python3 %s --self --self a-slug get base" % manifest,
        "python3 %s --sel a-slug get base" % manifest,
        "python3 %s a-slug --self get base" % manifest,
        "python3 %s a-slug get base --self" % manifest,
        "python3 %s a-slug get base extra" % manifest,
        "python3 %s --self a-slug get base set-window-to now" % manifest,
        "python3 %s a-slug get --key" % manifest,
        "python3 %s a-slug get" % manifest,
        "python3 %s A-SLUG get base" % manifest,
        "python3 %s a-slug set-window-to now get" % manifest,
        "python3 %s a-slug --forc --since '--list- x'" % capture,
        "python3 %s a-slug --al --recapture --since '--list- x'" % capture,
        "python3 %s --list-sessions --list-sessions" % capture,
        "python3 %s --list-sessions --list-subagents" % capture,
        "python3 %s --list-sessions --unclaimed --unclaimed" % capture,
        "python3 %s --list-sessions --since 2026-01-01 --since 2026-02-01" % capture,
        "python3 %s --list-sessions --since=2026-01-01" % capture,
        "python3 %s --list-sessions --unclaimed=1" % capture,
        "python3 %s --list-sessions=1" % capture,
        "python3 %s --list-sessions --since '--list- x'" % capture,
        "python3 %s --list-sessions --since --force" % capture,
        "python3 %s --list-sessions --since" % capture,
        "python3 %s --list-sessions --everywhere" % capture,
        "python3 %s --list-sessions --for musicMap/a-slug" % capture,
        "python3 %s --list-subagents --for --force" % capture,
        "python3 %s --list-sessions a-slug" % capture,
        "python3 %s a-slug --list-sessions" % capture,
        "python3 %s --unclaimed --list-sessions" % capture,
        "python3 %s --list-sessions --self" % capture,
        "python3 %s --self --self --list-sessions" % capture,
        "python3 %s --list-sessions -- x" % capture,
        "python3 %s --list-sess" % capture,
    ]
    for listing in CAPTURE_LISTINGS:
        for mode in CAPTURE_WRITING_MODES:
            for abbreviation in abbreviations(mode):
                rows.append("python3 %s %s %s" % (capture, listing, abbreviation))
                rows.append("python3 %s a-slug %s --since '%s x'" % (capture, abbreviation, listing))
    return rows


ENTRY_PROMPT += exact_shape_exploits("agentTooling/analysis/manifest.py",
                                     "agentTooling/analysis/capture_planning.py")
ENTRY_PROMPT += [  # B1 and B2 as found, in this checkout's own spelling too
    "python3 analysis/manifest.py --orchestration A --orchestration get "
    "--orchestration=orch-test set-window-to 2030-01-01T00:00:00Z",
    "python3 analysis/capture_planning.py a-slug --forc --since '--list- x'",
    "python3 analysis/capture_planning.py a-slug --al --recapture --since '--list- x'",
]

# ── The runners and entry points that wrote (self/features/runner-write-allows/) ──
# An independent audit found ruff, mypy and pytest approved with flags that write a file,
# run an interpreter or upload, and `report.py` approved wherever it was named. Each F-case
# below is the write form as found (F1-F7, F9) and must PROMPT, in the `python -m` and
# `.venv/bin/` spellings too; the read forms beside them must stay approved.
RUNNER_READ_ALLOW = [
    "ruff check src/a.py", "ruff check src", "ruff check --select E,F --ignore E501 src",
    "ruff check --output-format concise --statistics src",
    "ruff format --check src/a.py", "ruff format --diff src", "ruff format --check --diff src",
    "ruff check --config pyproject.toml src", "ruff check --config=pyproject.toml src",
    "ruff --config pyproject.toml check src", "ruff --version", "ruff version",
    "ruff rule E501", ".venv/bin/ruff check src", "python -m ruff check src",
    "python3 -m ruff format --check src",
    "mypy src/a.py", "python3 -m mypy src/a.py", ".venv/bin/mypy src", "mypy --strict src",
    "mypy --strict --config-file pyproject.toml src",
    "mypy --config-file=pyproject.toml src/a.py", "mypy -p pkg --ignore-missing-imports",
    "mypy --follow-imports silent --python-version 3.11 src", "mypy --version",
    "pytest -q tests/test_a.py", "python -m pytest -q tests/test_a.py",
    "python3 -m pytest -q tests/test_a.py::test_x", ".venv/bin/pytest -x tests",
    "pytest -qx -rfE tests -k 'not slow'", "pytest -vv --tb=short --maxfail 2 tests",
    "pytest -n 4 -m unit tests", "pytest --deselect tests/test_a.py::test_x tests",
    "pytest --co -q tests", "pytest --lf --ff tests", "pytest --version",
    # the entry points at their pinned paths, in their exact shapes
    "python3 analysis/report.py --self a-slug", "python3 analysis/report.py --self --all",
    "python3 -B analysis/report.py --self --rounds-md a-slug",
    "python3 analysis/report.py --self --orchestration a-slug",
    "python3 agentTooling/analysis/report.py a-slug", "python3 agentTooling/analysis/report.py --all",
    "python3 agentTooling/analysis/report.py --self a-slug",
    "python3 ./agentTooling/analysis/report.py --rounds-md a-slug",
    "python3 agentTooling/analysis/report.py --orchestration a-slug",
    f"python3 {ROOT}/analysis/report.py --self a-slug",
    f"python3 {ROOT}/agentTooling/analysis/report.py a-slug",
    "python3 analysis/capture_planning.py --self --list-sessions",
    "python3 analysis/manifest.py --self a-slug get base",
    "./check-plans.sh --self a-slug", "self/gate.sh",
]
RUNNER_WRITE_PROMPT = [
    # F1: an inline --config is a TOML override; only an existing in-root regular file passes
    "ruff check --config 'fix = true' src/a.py", "ruff check --config fix=true src/a.py",
    "ruff check --config=fix=true src/a.py", "ruff --config 'fix = true' check src/a.py",
    "ruff format --check --config 'fix = true' src", "ruff check --config nosuch.toml src",
    "ruff check --config dir src", "ruff check --config link-out/gate.sh src",
    "ruff check --config link-home/notes.txt src", "ruff check --config",
    f"ruff check --config {OUTSIDE}/gate.sh src", "ruff check --config @args.txt src",
    "python -m ruff check --config 'fix = true' src", ".venv/bin/ruff check --config fix=true src",
    # F2: the rewriting flags (and --add-noqa, which edits the source)
    "ruff check --add-noqa src/a.py", "ruff check --add-noqa=E501 src",
    "python3 -m ruff check --add-noqa src", ".venv/bin/ruff check --add-noqa src",
    # F4 (ruff): an output file, a moved cache, and the subcommands that are not a lint
    "ruff check --output-file=out.txt src", "ruff check --output-file out.txt src",
    "ruff check -o out.txt src", "ruff check --show-settings -o out.txt src",
    "ruff check --show-settings --output-file=out.txt src", "ruff check --cache-dir c src",
    "ruff check --watch src", "ruff clean", "ruff server", "ruff analyze graph src",
    "ruff format src", "ruff", "ruff src", "ruff rule", "ruff rule E501 F401",
    "ruff version extra", "ruff check --select", "ruff check --select -E src",
    "ruff check --stat src", "ruff check --sel E src", "ruff check -- src",
    "ruff check @args.txt", "ruff check --isolated=1 src", "python -m ruff clean",
    # F3: --python-executable runs a program of the caller's choosing
    "mypy --python-executable ./py src/a.py", "mypy --python-executable=./py src/a.py",
    "python3 -m mypy --python-executable py src", ".venv/bin/mypy --python-executable=py src",
    "mypy --python-exec py src", "mypy --python-e py src",
    # F4 (mypy): junit and every report writes files; the cache flags move them
    "mypy --junit-xml j.xml src", "mypy --junit-xml=j.xml src", "mypy --junit-format x src",
    "mypy --html-report r src", "mypy --txt-report r src", "mypy --xml-report r src",
    "mypy --xslt-html-report r src", "mypy --xslt-txt-report r src",
    "mypy --any-exprs-report r src", "mypy --cobertura-xml-report r src",
    "mypy --linecount-report r src", "mypy --lineprecision-report r src",
    "mypy --html-report=r src", "mypy --cache-dir c src", "mypy --cache-dir=c src",
    "mypy --sqlite-cache src", "mypy --cache-fine-grained src",
    "mypy -c 'x = 1'", "mypy --command 'x = 1'", "python3 -m mypy --junit-xml j.xml src",
    # F5: abbreviations of the forbidden options, and an @file argument file
    "mypy --install-types", "mypy --install-type", "mypy --install-typ src", "mypy --inst src",
    "mypy --install src", "python3 -m mypy --install-type src",
    "mypy --junit src", "mypy --html src", "mypy --cache src", "mypy --python src",
    "mypy @args.txt src", "mypy src @args.txt", "mypy --strict @args.txt",
    "mypy --config-file @args.txt src", "pytest @args.txt tests", "pytest tests @args.txt",
    "python -m pytest @args.txt", "ruff check src @args.txt",
    "mypy --strict=1 src", "mypy -p", "mypy -p -x", "mypy -ppkg", "mypy --config-file nosuch.ini src",
    "mypy --config-file dir src", "mypy --config-file link-out/gate.sh src", "mypy --",
    # F6: pytest's output files, ini overrides, plugins and a debug log that overwrites a file
    "pytest --basetemp=bt tests", "pytest --basetemp bt tests", "pytest --junitxml=x.xml tests",
    "pytest --junitxml x.xml tests", "pytest --junit-xml=x.xml tests",
    "pytest --junit-xml x.xml tests", "pytest --log-file=l.log tests",
    "pytest --log-file l.log tests", "pytest --log-file-level=INFO tests",
    "pytest --debug tests", "pytest --debug=d.log tests", "pytest --debug d.log",
    "pytest --resultlog=r tests", "pytest --resultlog r tests", "pytest --pastebin=failed tests",
    "pytest --pastebin failed tests", "pytest --pastebin=all tests",
    "pytest -o cache_dir=c tests", "pytest -o log_file=l tests", "pytest -o junit_family=x tests",
    "pytest --override-ini cache_dir=c tests", "pytest --override-ini=cache_dir=c tests",
    "pytest -ocache_dir=c tests", "pytest -p plug tests", "pytest -p no:cacheprovider tests",
    "pytest -c o.ini tests", "pytest --config-file o.ini tests", "pytest --rootdir=. tests",
    "pytest --confcutdir=. tests", "pytest --pdb tests", "pytest --trace tests",
    "pytest --cache-clear tests", "pytest --setup-show tests", "pytest -- tests",
    # B1: -W imports the module named in its category field (antigravity opens a browser)
    "pytest -W ignore::antigravity.X tests/test_a.py", "python3 -m pytest -W ignore::this.X tests",
    "pytest -W error tests/test_a.py", "pytest --pythonwarnings ignore::antigravity.X tests",
    "pytest -ktest_a tests", "pytest -n4 tests", "pytest -k", "pytest -k -x tests",
    "pytest --basete=bt tests", "pytest --junitx=x tests", "pytest --log-f=l tests",
    "pytest --maxf=1 tests", "pytest --quiet=1 tests", "pytest -rZ tests",
    "python -m pytest --basetemp=bt tests", "python3 -m pytest --junitxml=x.xml tests",
    "python -m pytest -o cache_dir=c tests", ".venv/bin/pytest --log-file=l tests",
    ".venv/bin/python -m pytest --debug tests", f"{ROOT}/.venv/bin/pytest --basetemp bt",
    "python -m pytest -p plug tests",
    # F7: `<root>/analysis/report.py` without --self writes to `<root>/../plans/features/`
    "python3 analysis/report.py a-slug", "python3 -B analysis/report.py a-slug",
    "python3 analysis/report.py --all", "python3 analysis/report.py --rounds-md a-slug",
    "python3 analysis/report.py --orchestration a-slug", f"python3 {ROOT}/analysis/report.py a-slug",
    "python3 analysis/report.py", "python3 analysis/report.py --self",
    # ...and the exact shapes: nothing else is a report.py command
    "python3 analysis/report.py --self --arm-root dir a-slug",
    "python3 agentTooling/analysis/report.py --arm-root dir a-slug",
    "python3 agentTooling/analysis/report.py --arm-root=dir a-slug",
    "python3 analysis/report.py --self --orchestration a-slug --checkout r=dir",
    "python3 agentTooling/analysis/report.py --orchestration a-slug --checkout r=dir",
    "python3 agentTooling/analysis/report.py --self --self a-slug",
    "python3 agentTooling/analysis/report.py a-slug --self", "python3 analysis/report.py --self a-slug extra",
    "python3 analysis/report.py --self --all a-slug", "python3 analysis/report.py --self --all --all",
    "python3 analysis/report.py --self --rounds-md", "python3 analysis/report.py --self --orchestration",
    "python3 analysis/report.py --self --rounds-md --all", "python3 analysis/report.py --self A-SLUG",
    "python3 analysis/report.py --self a-slug --all", "python3 analysis/report.py --self --al",
    "python3 analysis/report.py --self --orch a-slug", "python3 analysis/report.py --self=1 a-slug",
    "python3 analysis/report.py --self -- a-slug", "python3 analysis/report.py --self -x",
    # F9: only the real analysis/ paths are the harness's own scripts
    "python3 dir/analysis/report.py --self a-slug", "python3 x/report.py --self a-slug",
    "python3 x/manifest.py --self a-slug get base", "python3 x/capture_planning.py --list-sessions",
    "python3 linked/report.py --self a-slug", "python3 linked/manifest.py --self a-slug get base",
    "python3 alink/report.py --self a-slug", "python3 alink/manifest.py --self a-slug get base",
    "python3 alink/capture_planning.py --list-sessions",
    "linked/gate.sh", "glink/gate.sh", "linked/check-plans.sh --self a-slug",
]

# ── hook-silent-allow-sweep: what used to be approved silently (self/BACKLOG.md, 2026-11-18) ──
# Each SWEEP_PROMPT row was approved on main. Item 1: a `-C`/`--git-dir`/`--work-tree` value
# bash expands as a glob named no directory to the planted-gitdir walk, which then found the
# root's own `.git`, while bash ran git in whatever the pattern matched. Item 5: a settings
# file under a name the tool would not discover. Item 6: the other analysis/ pin, and a
# gate.sh or check-plans.sh at a spelling that is not the harness's own. Their controls stay
# approved; the own-push rows (items 2-4) are hook-cloud-profile.sh's Q9.
SWEEP_ALLOW = [
    "git -C plans status", "git -C plans -C . log --oneline -1", "git --git-dir=.git log -1",
    "ruff check --config ruff.toml src", "ruff check --config pyproject.toml src",
    "mypy --config-file mypy.ini src", "mypy --config-file setup.cfg src",
    "mypy --config-file=pyproject.toml src", "ruff check --config dir/pyproject.toml src",
    "self/gate.sh", "plans/gate.sh 08", "./check-plans.sh --self a-slug",
    "agentTooling/check-plans.sh a-slug",
    "python3 analysis/report.py --self a-slug",
    "python3 agentTooling/analysis/report.py a-slug",
    "python3 agentTooling/analysis/manifest.py a-slug get base",
]
SWEEP_PROMPT = [
    # item 1: a pattern in a location value. The eight unquoted ones prompted here until
    # hook-allowlist-deny, and are denied now: seven in the grammar by the git deny, which
    # cannot say where such a command runs (SWEEP_PATTERN_LOCATION_DENY, rows of
    # GIT_GRAMMAR_DENY below), and the bracket one as a line outside the grammar
    # (GIT_OUTSIDE_FROM_SWEEP_PROMPT). The quoted one is a literal and keeps its prompt
    "git -C 'plans/e?il' status",
    # item 5: a settings name the tool does not find by itself
    "ruff check --config fix.toml src/a.py", "ruff --config fix.toml check src",
    "ruff check --config=fix.toml src", "mypy --config-file cfg.ini src/a.py",
    "mypy --config-file=cfg.ini src", "ruff check --config mypy.ini src",
    "mypy --config-file ruff.toml src", "ruff check --config dir/ruff.toml src",
    "ruff check --config README.md src",
    # item 6: the other pin, and a same-basename gate or check-plans
    "python3 agentTooling/analysis/report.py a-slug",
    "python3 agentTooling/analysis/manifest.py a-slug get base",
    "python3 agentTooling/analysis/capture_planning.py --list-sessions",
    "./gate.sh", "./gate.sh 08", "x/gate.sh", "dir/gate.sh 08", f"{ROOT}/x/gate.sh",
    "x/check-plans.sh --self a-slug", "x/check-plans.sh --anything",
]
SWEEP_PATTERN_LOCATION_DENY = [
    "git -C plans/e?il status", "git -C plans/e*l status",
    "git -C plans -C e?il log", "git -C plans/e?il diff --no-index a b",
    "git --git-dir=plans/e?il/.git log",
    "git --git-dir plans/e*/.git log", "git --work-tree=pl?ns status",
]
SWEEP_VENDORED_PROMPT = [
    "python3 analysis/report.py --self a-slug",
    "python3 analysis/manifest.py --self a-slug get base",
    "python3 analysis/capture_planning.py --self --list-sessions",
]


# ── The opaque shape (hooks/README.md → "The opaque shape") ──────────────────
# A command the analysis cannot read is denied with the rewrite as its reason, instead
# of falling through to a prompt that teaches the model nothing. Six shapes, each of
# which hides code from any reader of the command line. Every payload in this file
# carries no `session_id`, so no escalation state is ever written and every one of these
# is a plain DENY — the counter and the `ask` are hook-escalation.sh's.
OPAQUE_DENY = [
    # a heredoc feeding anything but `cat`
    "python3 - <<'EOF'\nprint(1)\nEOF", "python3 - <<EOF\nprint(1)\nEOF",
    "bash <<EOF\nls\nEOF", "sh <<'EOF'\nid\nEOF",
    "python3 <<< 'print(1)'",
    # a heredoc feeding `cat` does not excuse the rest of the first line: the pipe and
    # the code-string checks still run over the text before the first line break, so a
    # `cat` heredoc cannot smuggle an interpreter onto the same line (the body lines are
    # after that break and stay unjudged)
    "cat <<'EOF' | python3\nprint(1)\nEOF",
    "bash -c \"$(cat <<'EOF'\nid\nEOF\n)\"",
    # code as a string, including behind xargs and find -exec
    "python3 -c 'print(1)'", "python3 -B -c 'print(1)'", ".venv/bin/python -c 'print(1)'",
    "bash -c 'ls'", "sh -c ls", "sh -lc 'id'", "zsh -c 'ls'",
    "node -e 'console.log(1)'", "perl -e 'print 1'", "perl -ne 'print' README.md",
    "ruby -e 'puts 1'", "eval ls", "eval 'ls src'",
    "xargs sh -c 'id'", "xargs -I{} sh -c 'echo {}'",
    "find . -name x -exec sh -c 'id' \\;", "find . -name x -execdir sh -c id \\;",
    # a pipe into an interpreter with no script file
    "ls | sh", "ls |& sh", "cat src/a.py | python3", "cat src/a.py | bash",
    "grep -rn x src | python3",
    # ...followed by a redirect, which is not a script: its operator and target come out
    # of the member's words before the script is looked for (hook-pipe-redirect), on the
    # heredoc's first line as on any other
    "ls | sh > out", "ls | sh >out", "ls | sh>out", "ls | sh 2>&1", "ls |& bash >> log",
    "cat src/a.py | python3 > out.txt 2>&1", "ls | python3 - > out",
    "cat <<'EOF' | python3 > out\nprint(1)\nEOF",
    "cat <<'EOF' | python3 2> err.log\nprint(1)\nEOF",
    # a pipe whose right-hand side starts on the next line is still a pipe
    "ls |\nsh",
    # a program decided at run time
    "$CMD ls", "${CMD} ls", "$(which ls) src", "`which ls` src",
    # a `$(…)` inside a word that is a path
    f"ls $(cd {ROOT} && pwd)/src", "ls $(cat f)/src", "cat `pwd`/README.md",
    "cat \"$(pwd)/README.md\"",
    # ...and the same two shapes with the substitution OUTSIDE single quotes, which is
    # the half of the quote-awareness rule that must not move: a backtick or a `$(` the
    # shell will really act on is still a path or a program nothing here can name
    # (self/DESIGN-2026-09-18-minutes-slug-and-quoting.md §5a).
    "sed -n 5p `pwd`/README.md", "cat $(pwd)/src/a.py",
    # a one-line compound
    "for f in src/*; do cat $f; done", "while read l; do echo $l; done",
    "if true; then ls; fi", "until false; do ls; done", "case x in y) ls;; esac",
]
# The exemptions, and the shapes that only look opaque. A heredoc feeding `cat` is a
# literal string — the shape Claude Code itself uses for a commit message — and a
# `$(…)` that is a whole argument decides a value, not a path or a program.
OPAQUE_NOT_DENIED = [
    ("cat <<'EOF'\nhello\nEOF", "prompt"), ("cat <<EOF\nhello\nEOF", "prompt"),
    # `cat > x <<'EOF' … EOF` sat here; a heredoc into `cat` that lands in a file is a
    # file authored through the shell now (AUTHORING_REWRITE below)
    ("git commit -m \"$(cat <<'EOF'\nthe message\nEOF\n)\"", "prompt"),
    (f"x=$(cd {ROOT} && pwd)", "prompt"),
    (f'AT="$(cd "$(dirname {ROOT}/x)/.." && pwd)"', "prompt"),
    ("echo $(pwd)", "prompt"), (f"echo $(echo $(cd {ROOT} && pwd))", "prompt"),
    ("ls $(cat /etc/passwd)", "prompt"), ("ls `id`", "prompt"),
    # readable commands the analysis refuses for what they DO, not for being unreadable
    ("rm -rf src", "prompt"), ("curl https://example.com", "prompt"),
    ("cat /etc/passwd", "prompt"), ("bash", "prompt"), ("xargs cat", "prompt"),
    ("exec ls", "prompt"), ("bash -n self/gate.sh", "ALLOW"),
    ("bash self/gate.sh", "prompt"), ("python3 -m pdb analysis/report.py", "prompt"),
    # the interpreter named in a flag VALUE is an argument, not a command position
    ("rg --pre 'sh -c id' x src", "prompt"), ("git -c core.pager='sh -c id' log", "prompt"),
    ("sort --compress-program=sh README.md", "prompt"),
    # a SCRIPT's own `-c`/`-e` flag is the script's business: the code-flag scan stops at
    # the first word that is not a flag, so `python3 tool.py -c config.yaml` is readable
    ("python3 src/a.py -c conf.yaml", "prompt"), ("bash self/gate.sh -c x", "prompt"),
    # an input redirect from a FILE is the script: the interpreter reads its code from a
    # file anyone can open, so the line is readable, piped or not (hook-pipe-redirect)
    ("ls | python3 < src/a.py", "prompt"), ("ls | sh <src/a.py", "prompt"),
    ("python3 < src/a.py", "prompt"), ("ls | python3 src/a.py > out", "prompt"),
    ("grep -n 'python3 -c' src", "ALLOW"), ("echo python3 -c foo", "ALLOW"),
    ("grep -n 'for f in x' src", "ALLOW"), ("find . -name for", "ALLOW"),
    # a quoted `<<` is not a heredoc. It prompted while shlex read the quoted word as a
    # punctuation token; the reader reads the literal, so it is approved now
    # (NEWLY_APPROVABLE below, the design's second kind)
    ("grep -n '<<' src/a.py", "ALLOW"),
    # ── A literal in single quotes is a literal (design 2026-09-18 §5a) ───────
    # The opaque scan stripped a word's outer quotes before asking whether it held a
    # substitution, so a backtick inside single quotes read as one. A `sed` range over
    # fenced code — the shape that reads a JSON block out of a markdown file — was
    # therefore DENIED for "a program or a path decided at run time" when its file sat
    # outside the root, while the same line with a file inside it was approved by the
    # read-only rule one branch earlier. A literal is not a rewrite anybody can make:
    # the human should have been asked.
    (f"sed -n '/```json/,/```/p' {OUTSIDE}/x.md", "prompt"),
    (f"sed -n '/```/,/```/p' {OUTSIDE}/notes.md", "prompt"),
    ("grep 'a`b' README.md", "ALLOW"), ("sed -n '/```json/,/```/p' README.md", "ALLOW"),
    ("grep -n '$(pwd)' src", "ALLOW"), ("grep -rn 'x/`y`/z' src", "ALLOW"),
]

# ── The seventh shape: a line that does not tokenize ─────────────────────────
# "Unreadable" is the category's whole point, and a line whose quote was never closed is
# the plainest case of it: no reader here can say what it runs, so it used to print
# nothing and cost the human a prompt. It is denied now, with a reason naming the quote
# rather than the scratchpad rewrite — closing the quote is the fix
# (self/DESIGN-2026-09-17-policy-module.md §4). Each of these sat in a NOT_DENIED list
# before this feature; the READABLE cases in those lists are untouched.
UNREADABLE_DENY = [
    "cat 'x", "cd 'x && ls", "X='/p; cat $X",
    'echo "unterminated', "ls 'src", "grep -n 'x src",
]
# The two guards the other denies keep hold here too: a heredoc's body and a `#`
# comment are text, not a command line, so a quote inside either is nobody's business —
# `cat <<'EOF' … don't … EOF` is a file being written, not a command that will not parse.
# Nor is a `$'…'` that escapes a quote: shlex will not tokenize it and the shell runs it.
UNREADABLE_NOT_DENIED = [
    ("cat <<'EOF'\ndon't\nEOF", "prompt"), ("cat <<EOF\nit's fine\nEOF", "prompt"),
    ("ls src # don't", "prompt"), ("cat a#<<EOF\ncat 'x\nEOF", "prompt"),
    ("ls src", "ALLOW"), ("cat 'a$b'", "ALLOW"),
    ("echo $'\\''", "prompt"), ("grep $'it\\'s' README.md", "prompt"),
]

PROMPT = [
    f"sort --output={HOME}/.zshrc README.md", f"git log --output={HOME}/x",
    f"git diff --output={HOME}/x", "python -m pytest --junit-xml=/tmp/x",
    "python -m pytest -o cache_dir=/tmp/x", f"grep --file={HOME}/.ssh/id_rsa src",
    # `sed -i.bak`, `sed -ni` and `sed -i ''` sat here; they are a file authored through
    # the shell now, denied with the Write/Edit rewrite (AUTHORING_REWRITE below).
    f"sort -o{HOME}/.zshrc README.md", "sort -T /tmp README.md",
    f"sed 's/a/b/w {HOME}/.zshrc' README.md", f"sed -n 'w {HOME}/x' README.md",
    "sed -e 5p README.md", "sed -f script.sed README.md", "sed 5q README.md",
    "sed -n '5{p;q}' README.md",
    "git branch --set-upstream-to=x",
    "git -c core.pager='sh -c id' log", "git --git-dir=/tmp/x log",
    "git checkout -- .",
    "rg --pre 'sh -c id' x src", "rg --pre=cat x src", "sort --compress-program=sh README.md",
    "find . -exec rm {} \\;", "find . -delete",
    "file -C -m magic",
    "ls >& out", "ls ;; ls",
    # ── The second audit, closed ────────────────────────────────────────────
    # An assignment at command position was read as the PROGRAM: program_name() took
    # its basename, so `X=…/pytest` made the hook read the next word as an argument
    # while bash reads it as the command. `X=/tmp/e/pytest src/a.py` executed src/a.py.
    "X=/tmp/e/pytest src/a.py", "X=/tmp/e/pytest tests", "X=/tmp/e/ruff check src",
    "X=/tmp/e/python3 -m pytest tests", "X=/tmp/e/mypy src",
    # An attached-value flag carried a path nothing checked: value_confined() returns
    # True for anything starting with `-`, so `grep -f<file>` read outside the tree.
    f"grep -f{HOME}/.zshrc src", "grep -f/etc/hosts src", "rg -f/etc/hosts src",
    "file -m/etc/hosts README.md", "sort -T/tmp README.md",
    # -L follows a symlink out of the tree, for two readers that had no letter list.
    # `ls -RL .` lists, and `du -L .` sizes, every file under whatever link-home points at.
    "ls -L src", "ls -RL .", "ls -LR .", "du -L .", "du -Lsh .", "du --dereference .",
    "du -H .", "du --dereference-args .",
    # rg runs an external program for both of these: a hostname binary, and the
    # decompressor --search-zip picks off PATH.
    "rg --hostname-bin=id x src", "rg --hostname-bin id x src", "rg -z x src",
    "rg --search-zip x src",
    # git runs whatever the repo's own config names for these two.
    "git show --textconv HEAD:README.md", "git diff --ext-diff",
    "git blame --textconv src/a.py", "git log --ext-diff",
    # A runner that writes: ruff --fix and a bare `ruff format` rewrite the tree, and
    # mypy --install-types installs packages. "Repo code runs" does not cover them.
    "ruff check --fix src", "ruff check --fix-only src", "ruff check --unsafe-fixes src",
    "ruff format src", ".venv/bin/ruff check --fix src", "python -m ruff check --fix src",
    "python3 -m ruff format src",
    "mypy --install-types", "python3 -m mypy --install-types src",
    # --force is what makes a capture overwrite a frozen cost record; it belongs with
    # the other writing flags whatever else is on the line.
    "python3 analysis/capture_planning.py --list-sessions --force",
    "cat link-home/.zshrc", "cat dir/esc", "head dir/*", "cat link-home/*",
    "wc -l link-home/.zshrc", "grep x dir/esc",
    "grep -R secret .", "grep -rS secret .", "find . -L -name id_rsa", "find -L . -name x",
    "rg -L secret .", "rg --follow secret .",
    "tree -o out.txt", "uniq README.md out", "npm run dev", "npm run anything",
    "npx playwright install", "npx playwright codegen", "npx cowsay hi", "npx playwright",
    "npm run",
    "ls > /dev/nullx", "cat README.md > out.txt", "cat < README.md", "ls >> log", "ls 2>err",
    "cat README.md >/tmp/x",
    f"cat {HOME}/.ssh/id_rsa", "rm -rf src",
    ".venv/bin/python script.py", "python -m http.server",
    "ls $(cat /etc/passwd)", "ls `id`",
    "curl https://example.com", "/bin/ls /etc", "cat /etc/passwd",
    "env", "FOO=1 ls", "exec ls", "bash", "xargs cat",
    "sudo ls", "ls\r", "tee f",
    "cat -- /etc/passwd", "ls " + NUL,
    'ls "$(id)"', "ls $'\\x41'",
    # `ls '>' out` sat here: a quoted operator word is a literal (NEWLY_APPROVABLE below)
    "grep '/usr/lib' src",
    "ls x#; rm -rf src", "cat README.md#;cat /etc/passwd",
    f"cd {HOME}/.ssh",
    f"cd {os.path.dirname(ROOT)}", f"cd {ROOT}/link-home", "cd /etc",
    f"{HOME}/evil/python -m pytest",
]

# The rewritten, unchained shapes of the commands that motivated the hook: cd on its own,
# then the command with cwd where the cd left it
UNCHAINED_ALLOW = [
    (f"cd {WT}", ROOT), (f"cd {WT}/frontend", ROOT), (f"cd {ROOT}/src", ROOT),
    (".venv/bin/python -m pytest tests/test_acceptance_issue.py -q 2>&1 | tail -30", WT),
    ("npx playwright test tests/x.spec.ts --reporter=line 2>&1 | tail -45", f"{WT}/frontend"),
    ("ls src/*.css src/styles 2>/dev/null", f"{WT}/frontend"),
    ("sed -n 40,120p tests/x.spec.ts", f"{WT}/frontend"), ("cat a.py", f"{ROOT}/src"),
]
UNCHAINED_PROMPT = [("cat esc", f"{ROOT}/dir")]

# A cd or pushd sharing the command with anything else is denied, whatever else the
# command does — reads, writes, or shapes the approval analysis would refuse anyway. Every
# row is a line in the grammar: the 23 that were not (a `&`, a line break, a subshell, a
# substitution, a comment, a heredoc, a `$NAME`, a `~`, a backslash, an ANSI-C quote) are
# CHAINED_CD_OUTSIDE_GRAMMAR below, each at the verdict the verdict layer gives it
DENY = [
    f"cd {ROOT} && ls", f"cd {ROOT}; ls", f"cd {ROOT} || ls", f"cd {ROOT} | ls",
    f"ls && cd {ROOT}", f"cd {ROOT}&&ls", f"cd {ROOT};ls",
    f"cd {ROOT}/src && cd {ROOT}/dir", f"pushd {ROOT} && ls",
    f"cd {WT} && .venv/bin/python -m pytest tests -q 2>&1 | tail -30",
    f"cd {ROOT}/src && cat a.py", f"cd '{ROOT}/src' && ls", f'cd "{ROOT}/src"; ls',
    f"cd {ROOT} 2>&1 && ls", f"cd {ROOT} >/dev/null; ls",
    f"cd {ROOT} && git checkout -b x", f"cd {ROOT} && rm -rf src",
    "cd && ls", "cd - && ls", f"cd {HOME}/.ssh && ls", "cd .worktrees/wt && ls",
    f"cd {ROOT}/../other && ls", f"cd {ROOT}/src || cd /etc; ls",
    f"cd {ROOT}/link-home && ls", f"cd {ROOT}/dir && cat esc",
    # a `#` inside quotes is a literal, not a comment, and does not excuse the chain
    # (hook-hash-chained-cd: the reported command was approved)
    f"cd {ROOT}; grep -n '^#' README.md | head -300; wc -l README.md",
    f'cd {ROOT} && grep -n "^#" README.md',
    f"cd {ROOT} && grep -n '^'\"#\" README.md",
]
# A chain outside the grammar is never approved either: Claude Code's reads fence cannot
# follow a cd and stops it after any hook approval, so the approval analysis refuses every
# chained cd. Seven of the eight rows that stood here are sent back with a rewrite now
# (OTHER_OUTSIDE_GRAMMAR_MOVED); this one, where neither shell runs the `cd` a naive
# reader finds, still prints nothing
CHAINED_NOT_APPROVED = [
    f"ls $'a\\'; cd {ROOT} '\\'",
]
# `cd` that is not a chained command: a standalone cd, cd as an argument or inside quotes,
# a heredoc body, a substitution quoted or not (its cd moves no outer path), a word after a
# substitution, and an unbalanced quote (unjudgeable, so not denied)
NOT_DENIED = [
    (f"x=$(cd {ROOT} && pwd)", "prompt"),
    ("echo $(pwd) cd", "prompt"),
    (f"echo $(echo $(cd {ROOT} && pwd))", "prompt"),
    # `cd <root>/src;` sat between these two, approved: a trailing separator is outside the
    # simple line, and is sent back to be dropped (GRAMMAR_REWRITE below)
    (f"cd {ROOT}/src", "ALLOW"), (f"cd {ROOT} 2>&1", "ALLOW"),
    ("echo cd && ls", "ALLOW"), ("ls && echo cd", "ALLOW"), ("grep -rn 'cd ' src", "ALLOW"),
    ("grep -n 'cd x && ls' src", "ALLOW"), ("find . -name cd", "ALLOW"),
    ('git commit -m "cd x && ls"', "prompt"), ("cat <<'EOF'\ncd x\nEOF", "prompt"),
    (f'AT="$(cd "$(dirname {ROOT}/x)/.." && pwd)"', "prompt"),
    ("cat a#<<EOF\ncd x\nls\nEOF", "prompt"),
]

# A git command that moves a ref, rewrites history or throws work away is denied
# wherever it sits on the line — after a separator, inside a `$(…)` substitution, or
# behind the global options that would otherwise hide the subcommand (LIFECYCLE.md rule 2)
GIT_DENY = [
    "git push --force", "git push -f origin main", "git push --force-with-lease origin main",
    "git push --force-with-lease=main:abc123 origin", "git push origin main --force",
    "git reset --hard", "git reset --hard HEAD~1", "git reset --hard origin/main",
    "git clean", "git clean -fdx src",
    # every mutating `git stash` form; `list` and `show` read, and are below
    # (hook-pipe-redirect). A leading flag or pathspec is a `push`, and a subcommand the
    # table has not heard of is not one it can vouch for.
    "git stash", "git stash pop", "git stash push", "git stash push -m x src",
    "git stash save x", "git stash apply", "git stash drop", "git stash clear",
    "git stash branch b", "git stash create", "git stash store abc", "git stash -u",
    "git stash -m x", "git stash -- src", "git stash nosuch", "git stash -q list",
    "git stash list && git stash pop",
    "git rebase main", "git rebase -i HEAD~3", "git rebase --continue",
    "git worktree add x", f"git worktree add {ROOT}/.worktrees/y -b y",
    "git worktree remove wt", "git worktree prune", "git worktree add /tmp/x",
    # The four worktree subcommands `permissions.deny` used to miss, beside the `list`
    # twin below: the hook denied them all along, and hooks/policy.py now renders a
    # prefix rule for each (self/tests/policy-table.sh is the twin's own assertion).
    "git worktree move wt /tmp/x", "git worktree lock wt", "git worktree unlock wt",
    "git worktree repair", "git worktree lock --reason busy wt",
    "git checkout -b feature", "git checkout -B feature origin/main",
    "git switch -c feature", "git switch -C feature",
    "git branch new-branch", "git branch -d old", "git branch -D main",
    "git branch --delete old", "git branch -m a b", "git branch -M main",
    "git branch --move a b", "git branch --list --delete old",
    "ls && git worktree add x", "git status; git stash",
    "git status && git push --force", "git stash && ls",
    "ls | git rebase main",
    f"git -C {ROOT} worktree add x", f"git -C {ROOT} branch -D main",
    f"git --git-dir={ROOT}/.git stash", f"git --git-dir {ROOT}/.git rebase main",
    "git -c user.name=x rebase main", "git -c core.pager=less -C /tmp worktree add x",
]
# A push whose destination is `main` — denied in BOTH profiles, read from the words alone
# (self/features/review-base-and-cloud-hook/SPEC.md → "Round 2"). `git push origin main`
# was a prompt here until round 2; the fixture root is no repo, so the cloud pass cannot
# read a branch, and these still deny there.
GIT_PUSH_MAIN_DENY = [
    "git push origin main", "git push -u origin main", "git push origin HEAD:main",
    "git push origin +main", "git push origin refs/heads/main", "git push origin :main",
    "git push --delete origin main", "git push --repo origin main",
    "git push --repo=origin main", f"git -C {ROOT} push origin main",
    "git status && git push origin main",
]
# The reason, in either profile: the rule, and the way out. The words that differ by
# profile are self/tests/hook-cloud-profile.sh's (R5, R6).
GIT_PUSH_MAIN_REASON_WORDS = ("LIFECYCLE", "rule 2", "feature-close.sh")
# Read-only git, the shapes that only look like mutations, and the same guards the
# chained-cd deny keeps: a heredoc, a `#`, quoted text, or a line that will not tokenize
# is never denied
GIT_NOT_DENIED = [
    ("git branch --show-current", "ALLOW"), ("git worktree list", "ALLOW"),
    ("git worktree list --porcelain", "ALLOW"),
    # `git stash list` and `git stash show` read, and are approved like `worktree list`
    # (self/BACKLOG.md, raised by sweep-retirement-and-audit-fixes); git's exec-through
    # flags still prompt behind them
    ("git stash list", "ALLOW"), ("git stash show", "ALLOW"),
    ("git stash list --oneline", "ALLOW"), ("git stash show -p", "ALLOW"),
    (f"git -C {ROOT} stash list", "ALLOW"), ("git stash show --ext-diff", "prompt"),
    ("git branch -a", "ALLOW"), ("git branch -v --list", "ALLOW"),
    ("git branch --merged main", "prompt"), ("git branch --contains HEAD", "prompt"),
    # After `--list`/`-l` a positional is a PATTERN to filter by, not a name to create.
    # It prompts rather than being approved: the approval side takes a positional to
    # `git branch` as a name whatever the flags say, which is the conservative half of
    # the same reading (self/BACKLOG.md, raised by the permissions-policy-inherit review).
    ("git branch --list 'feat*'", "prompt"), ("git branch -l 'feat*'", "prompt"),
    ("git branch --list --all 'feat*'", "prompt"),
    ("git push", "prompt"), ("git push origin main-x", "prompt"),
    ("git push origin mainline", "prompt"), ("git push origin main:x", "prompt"),
    ("git checkout -- README.md", "prompt"), ("git reset README.md", "prompt"),
    ("git commit -m 'git push --force'", "prompt"), ("git switch main", "prompt"),
    ("git worktree", "prompt"), ("git log --oneline -5", "ALLOW"),
    ("echo 'git rebase'", "ALLOW"), ("echo 'git clean -fd'", "ALLOW"),
    # `ls src # git rebase main` sat here, approved: the comment is sent back to be dropped
    # (GRAMMAR_REWRITE below), which is no git deny — its reason names no lifecycle rule
    ("grep -rn 'git worktree add' src", "ALLOW"),
    # `-uq` and `-o<value>` hold no force: a cluster is a force only with an `f` before any `o`
    ("git push -uq origin x", "prompt"), ("git push -ofoo origin x", "prompt"),
    ("git push -u origin x", "prompt"),
    # A comment holds no command, and its quote opens nothing (hook-audit-gaps, A)
    # The same body as a whole-argument `$(cat <<'EOF' …)`: a message, no command
    ("git commit -m \"$(cat <<'EOF'\nmsg\nEOF\n)\"", "prompt"),
    # round 3: the twins of GIT_AUDIT_DENY's joined-terminator rows that bash does NOT join —
    # a quoted delimiter (the review's twin, and the audit's tc4), and an escaped backslash
    # before the line break. The body runs to the last line and bash runs no push: a prompt
]
# hook-audit-gaps: the gaps the audit of #139 and of humanNetworkMap found in the git deny. A
# force bundled into short flags (`-fu`), a brace word the deny used to skip (F2: the deny
# reads braces now, as the approval does), a quote inside a comment (A), and a command AFTER a
# heredoc's body, however the operator is spelled (F1: the plain `cat <<EOF` among them)
GIT_AUDIT_DENY = [
    "git branch {-a,new}", "git worktree {add,list} x", "git branch -D old {a,b}",
    "git branch -D old ';' {a,b}", "git branch -D old \\; {a,b}", "git branch -D old '|' {a,b}",
    "git push origin main # '", "git reset --hard HEAD~1 # '", "git branch -D old # it's",
    "cat <<EOF\nx\nEOF\ngit push origin main",
    "true;<<EOF cat\nx\nEOF\ngit push origin main",
    "true&<<EOF cat\nx\nEOF\ngit push origin main",
    "true|<<EOF cat\nx\nEOF\ngit push origin main",
    "true&&<<EOF cat\nx\nEOF\ngit push origin main",
    "true||<<EOF cat\nx\nEOF\ngit push origin main",
    "(<<EOF cat\nx\nEOF\n)\ngit push origin main",
    "cat <<EOF\nx\nEOF\ngit push --force origin x", "cat <<EOF\nx\nEOF\ngit branch -D old",
    "cat <<EOF\nx\nEOF\ngit stash", "cat <<EOF\nx\nEOF\ngit reset --hard",
    "cat <<-EOF\n\tx\n\tEOF\ngit push origin main",
    "cat <<A <<B\nx\nA\ny\nB\ngit push origin main",
    # a body that never ends is read as commands rather than hidden in a body
    "cat <<EOF\nx\nEOF)\ngit push origin main",
    "cat <<EOF\nx\ngit push origin main",
    # the audit's B1 shape, without the role: `EOF)` is body text, what follows is a command
    "git commit -m \"$(cat <<'EOF'\nx\nEOF)\" ; git push --force origin x ; echo \"\nEOF\n)\"",
    # phase 3, the self-audit of those fixes (self/tests/hook-cloud-profile.sh's table holds the
    # full set, under both profiles). A `#` that starts no word hides nothing, and a `#` inside a
    # word no longer leaves the line unjudged
    "echo a#b ; git push --force origin x", "git push --force origin x a#b",
    "echo a\\ # ; git push --force origin x", "echo $# ; git reset --hard",
    "git push --force origin x # $'", "echo `echo a # b` ; git branch -D old",
    # a `<<` that is a shift, a delimiter bash reads differently, a top-level `EOF)` line and a
    # whole-argument body holding a quote: none hides the command after it
    "echo $((1<<2))\ngit push --force origin x\n2", "a[1<<2]=5\ngit stash\n2]=5",
    "cat <<EOF\r\nx\r\nEOF\r\ngit push --force origin x\nEOF",
    "cat <<EOF\nit's\nEOF)\nEOF\ngit push --force origin x",
    # nested brace groups and sequences are expanded as bash expands them; past the cap a git
    # command is refused rather than passed on
    "git push --forc{e,{x,y}} origin z", "git push --forc{e..e} origin x",
    "git reset --har{d..d}", "git branch -{D,{q,v}} old", "git push --forc{{1..300},e} origin x",
    # round 2 (escalations/01-review-opus.md, item 1): only a `${` nests inside `${…}`, so a
    # bare `{` there does not keep the walk inside the expansion and lose finding A's deny
    "echo ${x:-{} ; git push --force origin x # '",
    "echo ${x:-${y:-{}}} ; git stash # it's",
    # round 2 (escalations/01-audit-opus.md). E1: inside `$(…)` bash 5.2 ends a heredoc at ANY
    # body line that begins with the delimiter and goes on to a `)`, and runs the rest
    "git commit -m \"$(cat <<'EOF'\nx\nEOF )\" ; git push --force origin x ; echo \"\nEOF\n)\"",
    "git commit -m \"$(cat <<'EOF'\nx\nEOF\t)\" ; git push --force origin x ; echo \"\nEOF\n)\"",
    "git commit -m \"$(cat <<'EOF'\nx\nEOFS)\" ; git push --force origin x ; echo \"\nEOF\n)\"",
    "git commit -m \"$(cat <<'EOF'\nx\nEOF x)\" ; git push --force origin x ; echo \"\nEOF\n)\"",
    "echo \"$(cat <<'EOF'\nx\nEOFxyz ; true)\" ; git push --force origin x ; echo \"\nEOF\n)\"",
    "echo \"$(cat <<'EOF'\nx\nEOF'q')\" ; git push --force origin x ; echo \"\nEOF\n)\"",
    # E3: a `#` right after a `)` that closed a word starts no comment — and one that does
    # start a comment still hides no quote (both readings are judged)
    "a=(x)#b; git push --force origin y", "echo $(echo a)#b; git push --force origin y",
    "git push --force origin y; (ls)# it's", "a=(x)#b; git push --force origin y # '",
    # ... nor does a `#` after a blank inside an arithmetic expression or a subscript
    "echo $((1 #b))\ngit push --force origin y", "a[1 #b]=5\ngit reset --hard",
    # `$$` is the PID: the quote after it is a plain one, and the comment after that a comment
    "echo $$'a\\' ; git push --force origin y #'",
    # round 3 (escalations/02-review-opus.md item 1; 02-audit-opus.md R2-1): with an UNQUOTED
    # delimiter bash joins a body's lines at their line continuations BEFORE it looks for the
    # terminator, so each body below ends at the joined line and bash runs the push after it
    "cat <<EOF\nEO\\\nF\ngit push --force origin y\nEOF",
    "cat <<EOF\nx\nEO\\\nF\ngit push --force origin y\nEOF",
    "echo \"$(cat <<EOF\nEO\\\nF\ngit push --force origin y\nEOF\n)\"",
    "cat <<EOF\nx\nEO\\\nF\ngit push -f origin y\nEOF",
    "cat <<EOF\nx\nEOF\\\n\ngit push -f origin y\nEOF",
    "cat <<-EOF\nx\n\tEO\\\nF\ngit push -f origin y\nEOF",
    "ls; cat <<EOF\nx\nE\\\nO\\\nF\ngit push -f origin y\nEOF",
    "echo $(cat <<EOF\nx\nEO\\\nF ) ; git push -f origin y\nEOF\n)",
    # ... and a line bash joins to the one before it is no terminator: the body goes on to the
    # next one, and an apostrophe in it hides nothing
    "cat <<EOF\nx\\\nEOF\nit's\nEOF\ngit push -f origin y",
    # R2-2: a substitution opener split by a continuation is the opener bash reads — `<\⏎(`
    # reached no deny, and its twins were denied by other paths only
    "cat <\\\n(cat <<EOF\nx\nEOF ) ; git push -f origin y\nEOF\n)",
    "cat <\\\n(cat <<'EOF'\nx\nEOF) ; git push -f origin y\nEOF\n)",
    "cat <\\\n(cat <<EOF\nx\nEOF ) ; git reset --hard\nEOF\n)",
    "cat <\\\n(cat <<EOF\nx\nEOF ) ; git branch -D main\nEOF\n)",
    "echo $\\\n(cat <<EOF\nx\nEOF ) ; git push -f origin y\nEOF\n)",
    "echo \"$\\\n(cat <<'EOF'\nx\nEOF )\" ; git push -f origin y ; echo \"\nEOF\n)\"",
    "git commit -m \"$\\\n(cat <<'EOF'\nx\nEOF)\" ; git push -f origin y ; echo \"\nEOF\n)\"",
    "diff <\\\n(cat <<EOF\nx\nEOFS) <(true) ; git push -f origin y\nEOF\n)",
    "echo >\\\n(cat <<EOF\nx\nEOF ) ; git push -f origin y\nEOF\n)",
    "x=$\\\n(cat <<EOF\nx\nEOF ) ; git push -f origin y\nEOF\n)",
    "(\\\n( x = 1<<2 ))\ngit push -f origin y\n2", "echo $\\\n[1<<2]\ngit push -f origin y\n2]",
    "a[1\\\n<<2]=5\ngit push -f origin y\n2]=5", "echo $(\\\n(1<<2))\ngit push -f origin y\n2))",
    "((\\\nx=1<<2))\ngit push -f origin y\n2))",
    # the rest of the class: every other construct the walk looks ahead for, split the same
    # way — the operator, the delimiter, a whole-argument heredoc's head and tail. Each body
    # holds a quote, so a body read as commands would not lex and the deny would be lost
    "cat <\\\n<EOF\nit's\nEOF\ngit push -f origin y",
    "cat <<\\\nEOF\nit's\nEOF\ngit push -f origin y",
    "cat <<E\\\nOF\nit's\nEOF\ngit push -f origin y",
    "cat <<\\\n-EOF\nit's\n\tEOF\ngit push -f origin y",
    "cat << \\\n EOF\nit's\nEOF\ngit push -f origin y",
    "cat <<'EOF'\\\n\nit's\nEOF\ngit push -f origin y",
    "cat <<\"E\\\nOF\"\nit's\nEOF\ngit push -f origin y",
    "cat <<EOF\\\n; git push -f origin y\nit's\nEOF",
    "git commit -m \"$\\\n(cat <<'EOF'\na \" b\nEOF\n)\" ; git push -f origin y",
    "git commit -m \"$(cat <<\\\n'EOF'\na \" b\nEOF\n)\" ; git push -f origin y",
    "git commit -m \"$(cat <<'EOF'\\\n\na \" b\nEOF\n)\" ; git push -f origin y",
    "git commit -m \"$(c\\\nat <<'EOF'\na \" b\nEOF\n)\" ; git push -f origin y",
    "git commit -m \"$(cat <<'EOF'\na \" b\nEOF\n\\\n)\" ; git push -f origin y",
    "git commit -m \"$(cat <<'EOF'\na \" b\nEOF\n)\\\n\" ; git push -f origin y",
    # inside backticks bash deletes a continuation before it reads the quotes there
    "echo `cat <<'EOF'\nEO\\\nF\ngit push -f origin y\nEOF\n`",
    "echo `ls\ngit 'pu\\\nsh' -f origin y\n`",
    # ... and halves a run of backslashes first, so `\\⏎` is a continuation to the
    # substitution's own parser: in a command, and in an unquoted delimiter's body
    "echo `cat <<EOF\nit's\nEOF\ngit pu\\\\\nsh -f origin y\n`",
    "echo `cat <<EOF\nit's\nEO\\\\\nF\ngit push -f origin y\n`",
    # round 4 (escalations/03-audit-opus.md, R3-1): inside `"$(cat <<…)"` bash ends the body at
    # a run-on line, closes the quote there and runs the push; the text after it leaves an odd
    # `"`, so the reading the walk builds does not tokenize. It was dropped, and each line was
    # a prompt: a built reading that cannot be lexed is a git command that cannot be read
    # (the audit's w1, w2, o13p, w11, w12, w8, w9, x3, x4, x8, o13, o13s, o13t, o13v, o13u)
    "echo \"$(cat <<'EOF'\nx\nEOF )\" ; git push -f origin y\nEOF\n)\"",
    "echo \"$(cat <<\"EOF\"\nx\nEOF )\" ; git push -f origin y\nEOF\n)\"",
    "echo \"$(cat <<EOF\nx\nEOF )\" ; git push -f origin y\nEOF\n)\"",
    "echo \"$(cat <<EOF\nx\nEOFS)\" ; git push -f origin y\nEOF\n)\"",
    "echo \"$(cat <<-EOF\nx\n\tEOF )\" ; git push -f origin y\nEOF\n)\"",
    "echo \"$(cat <<EOF\nx\nEOF )\" ; git reset --hard\nEOF\n)\"",
    "echo \"$(cat <<EOF\nx\nEOF )\" ; git branch -D main\nEOF\n)\"",
    "echo \"$(cat <<'EOF'\nx\nEOF )\" ; git push -f origin y # \nEOF\n)\"",
    "echo \"$(cat <<'EOF'\nx\nEOF )\" ; git push -f origin y ; echo \\\"\nEOF\n)\"",
    "echo \"$(cat <<'EOF'\nx\nEOF )\" ; git push -f origin y\n)\"",
    "echo \"$(cat <<EOF\nx\nEOF \\\n)\" ; git push -f origin y\nEOF\n)\"",
    "echo \"$(cat <<EOF\nx\nEO\\\nF )\" ; git push -f origin y\nEOF\n)\"",
    "echo \"$(cat <<EOF\nx\nEOF\\\n )\" ; git push -f origin y\nEOF\n)\"",
    "echo \"$(cat <<EOF\nx\nEOF\\\n)\" ; git push -f origin y\nEOF\n)\"",
    "git commit -m \"$(cat <<EOF\nx\nEOF \\\n)\" ; git push -f origin y\nEOF\n)\"",
    # ... its controls, balanced for bash, which were denied already (w4, x1, x5)
    "echo \"$(cat <<EOF\nx\nEOF )\" ; git push -f origin y ; echo \"\nEOF\n)\"",
    "echo \"$(cat <<'EOF'\nx\nEOF )\" ; git push -f origin y ; : '\nEOF\n)\"'",
    "echo \"$(cat <<'EOF'\nx\nEOF )\" ; git push -f origin y ; cat <<'Z'\nEOF\n)\"\nZ",
    # ... and the same rule wherever the walk builds a reading: a body placed, a heredoc
    # stood in, a comment dropped or a continuation deleted, and a quote left open after the
    # command bash has run by then
    "cat <<EOF\nx\nEOF\ngit push -f origin y\necho '",
    "git commit -m \"$(cat <<'EOF'\nm\nEOF\n)\"\ngit push -f origin y\necho '",
    "git push -f origin y # \\\n'", "git pu\\\nsh -f origin y ; echo '",
    # a dropped `$$` is no built reading, but beside one it excuses nothing
    "echo \"$(cat <<'EOF'\nx\nEOF )\" ; git push -f origin y ; echo $$'a'\nEOF\n)\"",
    # R3-2: ruling 45's opened head in the spellings bash reads as the same head — blanks and
    # a line break after the `$(`, blanks or none around the `<<`, a continuation inside (o3, o3p)
    "echo \"$( cat <<EOF\nx\nEO\\\nF\ngit push -f origin y\nEOF\n)\"",
    "echo \"$( cat <<EOF\nx\nEOF\ngit push -f origin y\nEOF\n)\"",
    "echo \"$(\tcat  <<\tEOF\nx\nEOF\ngit push -f origin y\nEOF\n)\"",
    "echo \"$(\ncat <<EOF\nx\nEOF\ngit push -f origin y\nEOF\n)\"",
    "echo \"$(cat<<EOF\nx\nEOF\ngit push -f origin y\nEOF\n)\"",
    "echo \"$(\\\n cat \\\n<<EOF\nx\nEOF\ngit push -f origin y\nEOF\n)\"",
    "echo \"$( c\\\nat <\\\n<EOF\nx\nEOF\ngit push -f origin y\nEOF\n)\"",
    # round 5 (escalations/04-audit-opus.md, R4-1): a whole-argument head whose delimiter is no
    # bare or fully quoted identifier — partly quoted, backslash-quoted, empty, no identifier —
    # was neither stood in nor opened, so the line was one quoted word and each of these was a
    # prompt while bash ran the command after `)"`. Such a head is not read for a message at
    # all: the line is a git command that cannot be read (the audit's p4, p5, p2, p3, p6, p7,
    # p8, p13)
    "echo \"$(cat <<E'O'F\nx\"\nEOF\n)\" ; git push -f origin y",
    "echo \"$(cat <<E\"O\"F\nx\"\nEOF\n)\" ; git push -f origin y",
    "echo \"$(cat <<E\"O\"F\nx\nEOF )\" ; git push -f origin y\nEOF\n)\"",
    "echo \"$(cat <<E'O'F\nx\nEOF )\" ; git push -f origin y\nEOF\n)\"",
    "echo \"$(cat <<'E'OF\nx\nEOF )\" ; git push -f origin y\nEOF\n)\"",
    "echo \"$(cat <<E\\OF\nx\nEOF )\" ; git push -f origin y\nEOF\n)\"",
    "git commit -m \"$(cat <<E\"O\"F\nx\nEOF )\" ; git push -f origin y\nEOF\n)\"",
    "echo \"$(cat <<E'O'F\nx\nEOF )\" ; git reset --hard\nEOF\n)\"",
    # ... an empty delimiter, whose body ends at the first empty line (e5, e6, e8, e9, e11, e14)
    "echo \"$(cat <<''\nx\n)\" ; git push -f origin y\n\n)\"",
    "echo \"$(cat <<''\nx\n )\" ; git push -f origin y\n\n)\"",
    "echo \"$(cat <<''\nx\"\n\n)\" ; git push -f origin y",
    "echo \"$(cat <<\"\"\nx\n )\" ; git push -f origin y\n\n)\"",
    "echo \"$(cat <<''\nx\n)\" ; git reset --hard\n\n)\"",
    "echo \"$(cat <<-''\nx\n\t)\" ; git push -f origin y\n\n)\"",
    # ... the canonical message shape, no run-on line at all (c5, c6, c8, c10, c12, c13, c22)
    "echo \"$(cat <<'E O F'\nx\"\nE O F\n)\" ; git push -f origin y",
    "echo \"$(cat <<EO'F'\nx\"\nEOF\n)\" ; git push -f origin y",
    "echo \"$(cat <<\"E\"'O'F\nx\"\nEOF\n)\" ; git push -f origin y",
    "echo \"$(cat <<E-F\nx\"\nE-F\n)\" ; git push -f origin y",
    "echo \"$(cat <<123\nx\"\n123\n)\" ; git push -f origin y",
    "echo \"$(cat <<'EOF '\nx\"\nEOF \n)\" ; git push -f origin y",
    "echo \"$(cat <<'E)F'\nx\"\nE)F\n)\" ; git push -f origin y",
    # ... their run-on twins (the audit's rN), and more of its delimiter table
    "echo \"$(cat <<'E O F'\nx\nE O F )\" ; git push -f origin y\nE O F\n)\"",
    "echo \"$(cat <<E-F\nx\nE-F )\" ; git push -f origin y\nE-F\n)\"",
    "echo \"$(cat <<123\nx\n123 )\" ; git push -f origin y\n123\n)\"",
    "echo \"$(cat <<'E)F'\nx\nE)F )\" ; git push -f origin y\nE)F\n)\"",
    "echo \"$(cat <<\\E\\O\\F\nx\nEOF )\" ; git push -f origin y\nEOF\n)\"",
    "echo \"$(cat <<''EOF\nx\nEOF )\" ; git push -f origin y\nEOF\n)\"",
    "echo \"$(cat <<'EOF'\"\"\nx\"\nEOF\n)\" ; git push -f origin y",
    "echo \"$(cat <<'EOF'''\nx\"\nEOF\n)\" ; git push -f origin y",
    "echo \"$(cat <<E.F\nx\"\nE.F\n)\" ; git push -f origin y",
    "echo \"$(cat <<'!'\nx\"\n!\n)\" ; git push -f origin y",
    "echo \"$(cat <<'E;F'\nx\"\nE;F\n)\" ; git push -f origin y",
    "echo \"$(cat <<'E#F'\nx\"\nE#F\n)\" ; git push -f origin y",
    "echo \"$(cat <<\"E'F\"\nx\nE'F )\" ; git push -f origin y\nE'F\n)\"",
    "echo \"$(cat <<\\EOF\nx\"\nEOF\n)\" ; git push -f origin y",
    # ... in the head's other spellings (round 4's), and beside a usual message
    "echo \"$( cat <<E'O'F\nx\"\nEOF\n)\" ; git push -f origin y",
    "echo \"$(\ncat<<''\nx\"\n\n)\" ; git push -f origin y",
    "echo \"$(c\\\nat <\\\n<E-F\nx\"\nE-F\n)\" ; git push -f origin y",
    "git commit -m \"$(cat <<'EOF'\nm\nEOF\n)\" ; echo \"$(cat <<E'O'F\nx\"\nEOF\n)\" ; git push -f origin y",
    # ... the controls, denied before the round: the fully quoted and bare twins (q5, c1), and
    # the two a balanced body let the plain reading deny (p1, e7)
    "echo \"$(cat <<EOF\nx\"\nEOF\n)\" ; git push -f origin y",
    "echo \"$(cat <<E\"O\"F\nx\nEOF\n)\" ; git push -f origin y",
    "echo \"$(cat <<''\nx\n\n)\" ; git push -f origin y",
    # round 4's documented over-deny, pinned (round 4's review): a message with a line that
    # begins with its own delimiter word and an odd quote after it. Bash runs the commit alone
    "git commit -m \"$(cat <<'EOF'\nEOF notes\nit's fine\nEOF\n)\"",
]
# round 6 (escalations/05-audit-opus.md, B1): a git command on line 1 and a later line whose
# quote never closes. Bash (and `eval`) runs line 1 before it meets the parse error; the hook
# built no reading, and a `<<` or a `#` anywhere in the raw text — inside the open quote too —
# excused the line from the does-not-tokenize deny, so each of these was a plain prompt. A line
# that names git and that no reading tokenizes is a git command that cannot be read, whatever
# `<<` or `#` it holds: every first line the audit names × every tail it names
UNLEXED_GIT_FIRSTS = ["git push -f origin y", "git push origin main", "git reset --hard",
                      "git clean -fdx", "git branch -D y", "git stash drop"]
UNLEXED_GIT_TAILS = [
    # the four reproductions
    "echo '#", "echo \"$(cat <<EOF", "gh pr create --body \"$(cat <<'EOF'\nx", "echo '<<",
    # ... and the audit's other tails of the family
    "\"$(cat <<EOF", "echo \"$(cat <<'EOF'", "echo \"$(cat <<'EOF'\nbody", "echo \"#",
    "echo a#'", ": '<<",
    # ... with neither a `<<` nor a `#`: the does-not-tokenize rewrite deny before the round,
    # which decayed to an ask (self/BACKLOG.md's entry; self/tests/hook-escalation.sh, 10)
    "echo '", "echo \"x",
]
UNLEXED_GIT_DENY = [first + "\n" + tail
                    for first in UNLEXED_GIT_FIRSTS for tail in UNLEXED_GIT_TAILS] + [
    # the audit's last row of the family, a quoted `<<` on an earlier line; the git word
    # spelled with quotes or a backslash; a `#` and a `<<` in one open quote
    "echo '<<'\ngit push -f origin y\necho '",
    "gi\"\"t push -f origin y\necho '<<", "g\\it push -f origin y\necho '#",
    "git push -f origin y\necho '# <<EOF",
    # a PR body after the push, its terminator dropped, and the push after the unclosed head
    # (bash runs nothing of that one: the cost of the coarse rule, hooks/README.md)
    "git push -f origin y\ngh pr create --title t --body \"$(cat <<'EOF'\nit's a body",
    "gh pr create --body \"$(cat <<'EOF'\nx\ngit push -f origin y",
    # the line the round moved from the rewrite deny to this one, and its twins: one line,
    # a quote left open (UNREADABLE_DENY's `git rebase 'main` among them)
    "git rebase 'main", "git commit -m 'unclosed", "git push --force origin x\necho '",
    # a read on line 1 is refused with it — the line names git and cannot be read — and so
    # is a message whose terminator AND closing quote were dropped (bash runs nothing)
    "git status\necho '#", "git log --oneline -3\necho \"$(cat <<EOF",
    "git commit -m \"$(cat <<'EOF'\nmsg, the terminator dropped",
    # ... and the entry's other half: a body no reading places — a heredoc never terminated
    # — whose text holds an odd quote. Bash reads that body to the end of the line and ran
    # the push before it; the reading that takes the body for commands does not tokenize
    "cat <<Z\nx\nZ\ngit push -f origin y\ncat <<EOF\necho '",
    "git reset --hard\ncat <<EOF\nit's",
    "echo $(cat <<'E O F'\nx\"\nE O F\n) ; git push -f origin y ; cat <<Z\n",
]
# round 7 (escalations/06-audit-opus.md, B1): the same line with one `$'…'` that escapes a
# quote on it. Round 6 excused every reading `never_judged` holds back for that quote, broken
# for bash or not, so each of these was still a prompt and bash still ran line 1. Bash itself
# is asked now (`bash -n`, hooks/README.md): a line that names git, that no reading here
# judges and that bash refuses is a git command that cannot be read — every first line the
# audit names × every second line it names
BASH_REFUSED_GIT_FIRSTS = ["git push -f origin y", "git push origin main", "git reset --hard",
                           "git clean -fdx", "git branch -D y"]
BASH_REFUSED_GIT_TAILS = ["echo $'\\'' \"", "echo $'\\'' '", "echo $'\\'' \"$(cat <<EOF",
                          ": $'a\\'b' \"x", "echo ${x:-$'\\''} \""]
BASH_REFUSED_GIT_DENY = [first + "\n" + tail for first in BASH_REFUSED_GIT_FIRSTS
                         for tail in BASH_REFUSED_GIT_TAILS] + [
    # the escaped quote on a complete line of its own, before the push and after it
    "echo $'\\''\ngit push -f origin y\necho \"", "git push -f origin y\necho $'\\''\necho \"",
    # ... beside a `#`, in a substitution, after a `$$`, before the push on its line; the git
    # word spelled with a backslash; a PR body after it whose terminator was dropped
    "git push -f origin y\necho $'\\'' '#", "git push -f origin y\necho $'\\'' \"\n#",
    "git push -f origin y\necho `echo $'\\''` \"", "git push -f origin y\necho $(echo $'\\'') \"",
    "git push -f origin y\n: $$'\\'' \"", "echo $'\\''; git push -f origin y\necho \"",
    "g\\it push -f origin y\necho $'\\'' \"",
    "git push -f origin y\ngh pr create --body $'it\\'s' \"$(cat <<'EOF'\nx\n",
    # ... a heredoc that is never terminated, with the escaped quote in what bash reads as
    # its body: bash warns and ran the push (no exit status says so — any output is a refusal)
    "git push -f origin y\ncat <<EOF\n$'\\''",
    # the round's own over-denies, pinned: one line bash runs nothing of, and a pattern only
    # `shopt -s extglob` parses (nothing is executed for the check, so the `shopt` on the
    # line turns nothing on) beside the escaped quote
    "git push -f origin y; echo $'\\'' \"", "shopt -s extglob\ngit add !(x) $'\\''",
]
# round 7 (escalations/06-review-opus.md) took what bash parses out of that deny: a quoted
# substitution whose inner double quotes hold an odd quote had the does-not-tokenize deny
# (BASH_PARSED_QUOTE_DENY, five rows) or, with a `#` in the raw text or an ANSI-C quote, a
# prompt (six of BASH_PARSED_PROMPT). hook-allowlist-deny asks bash about no deny: all
# eleven name git and are outside the simple line, and are rows of GIT_OUTSIDE_GRAMMAR_DENY
# below. The one that names no git, `ls⏎echo $'\'' "`, is in OTHER_OUTSIDE_GRAMMAR_MOVED.
#
# round 4 (R3-1, the audit's w10 and w14, and x7) and round 5 (R4-1, the audit's e12) denied
# a built reading that does not tokenize on a line that names no git (TORN_READING_DENY, nine
# rows). No reading is built now: the nine are in OTHER_OUTSIDE_GRAMMAR_MOVED, at the verdict
# the verdict layer gives each
# ... and what is no built reading, or is one that tokenizes: as it was. The usual commit
# message and PR body, with apostrophes, quotes, backticks and a `$(` in the body; an unquoted
# delimiter over an odd quote; a comment in doubt read as text; a body that was never placed
TORN_READING_NOT_DENIED = [
    ("git commit -m \"$(cat <<'EOF'\nfix: it's \"quoted\", `ticked` and $(sub)\n\nbody's \"x\nEOF\n)\"", "prompt"),
    ("git commit -m \"$(cat <<'EOF'\nan odd \" here\nEOF\n)\"", "prompt"),
    ("gh pr create --title t --body \"$(cat <<'EOF'\nit's a \"body\nEOF\n)\"", "prompt"),
    ("(ls) # it's", "prompt"), ("cat <<EOF\nx\nEOF\n(ls) # it's", "prompt"),
    ("cat <<EOF\nit's\nEOX", "prompt"),
    # round 5: the usual message under each delimiter a message is written with — `'EOF'`,
    # `"EOF"`, `EOF`, `-EOF`, `-'EOF'` — is where it was, quotes in its body and all
    ("gh pr create --title t --body \"$(cat <<\"EOF\"\nit's a \"body\nEOF\n)\"", "prompt"),
    ("gh pr create --title t --body \"$(cat <<-EOF\n\tit's a body\n\tEOF\n)\"", "prompt"),
    ("git commit -m \"$(cat <<'END_OF_MSG'\nit's \"x\nEND_OF_MSG\n)\"", "prompt"),
    # ... a message whose BODY names such a head is a body, stood in like any other
    ("git commit -m \"$(cat <<'EOF'\nthe head \"$(cat <<E'O'F is refused, and <<''\nEOF\n)\"", "prompt"),
    # ... a herestring is no head, nor is a head with a command on its own line (the
    # documented class), and the same delimiters outside a quoted head are read as they were
    ("echo \"$(cat <<<\"x\")\"", "prompt"), ("x=\"$(cat <<EOF | tr a b\nx\nEOF\n)\"", "prompt"),
    ("cat <<E-F\nit's\nE-F", "prompt"), ("cat <<''\nit's\n", "prompt"),
    ("grep -n '\"$(cat <<' README.md", "ALLOW"),
    # round 6: UNLEXED_GIT_DENY's tails on a line that names NO git. The ones with a `<<` and a
    # line break keep the prompt they had (a line carrying a heredoc operator is judged on
    # the heredoc alone); the four with a `#`, or with no line break, are sent back now and
    # are in OTHER_OUTSIDE_GRAMMAR_MOVED
    ("ls\necho '<<", "prompt"),
    ("cat README.md\necho \"$(cat <<EOF", "prompt"),
    ("gh pr create --body \"$(cat <<'EOF'\nx", "prompt"),
    ("X=/p; cat $X/f\necho '<<", "prompt"),
    # ... and what tokenizes for bash on a line that names git is where it was: a quote in
    # a comment, a placed body holding an odd quote, a body that is never terminated (bash
    # reads it to the end of the line), and `never_judged`'s ANSI-C quote — shlex refuses
    # it and bash reads it, so it excuses the line here as everywhere
    ("cat <<EOF\ngit's\nEOX", "prompt"),
]

# ── hook-allowlist-deny: the deny side reads through the simple line ─────────
# (self/DESIGN-2026-11-19-hook-allowlist.md §3). A line in the grammar is judged on the
# commands the reader returns, and a line outside it that names git is denied whole: no
# reader guesses at it, the deny does not decay (self/tests/hook-escalation.sh, 10c and
# 10d), and its reason says what put the line outside and how to write it inside, with
# nothing of the lifecycle's, which is for a ref-moving command the hook has read.
#
# "Outside the grammar" and "names git" are asked here of the reader itself and of the
# test's own copy of the name test, so a row cannot sit in the wrong table.
import importlib.util
import re as _re
_spec = importlib.util.spec_from_file_location(
    "simple_line", os.path.join(os.path.dirname(HOOK), "simple_line.py"))
READER = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(READER)
GIT_NAME_RE = _re.compile(r"(?<![A-Za-z0-9_])git(?![A-Za-z0-9_])")
GIT_NAME_DROPPED = str.maketrans("", "", "\"'\\")
LINE_CONTINUATION = "\\\n"


def outside_grammar(cmd):
    return READER.simple_line(cmd) is None


def names_git(cmd):
    return bool(GIT_NAME_RE.search(cmd.replace(LINE_CONTINUATION, "").translate(GIT_NAME_DROPPED)))


# The rows that were a prompt, or a deny that decays, and are this deny now (design §6: "34").
# From GIT_NOT_DENIED, where each was a prompt: a heredoc body that mentions a push, a
# comment with a quote in it, `<<-'EOF'`, the delimiters bash does not join
GIT_OUTSIDE_FROM_GIT_NOT_DENIED = [
    "cat <<'EOF'\ngit push --force\nEOF",
    "cat a#<<EOF\ngit stash\nEOF",
    "cat <<'EOF'\ngit rebase 'main\nEOF",
    "git status # it's",
    "git log --oneline -3 # '",
    "git commit -m \"$(cat <<-'EOF'\n\tmsg\n\tEOF\n)\"",
    "cat <<'EOF'\nEO\\\nF\ngit push -f origin y\nEOF",
    "cat <<'EOF'\nx\nEO\\\nF\ngit push -f origin y\nEOF",
    "cat <<\\EOF\nx\nEO\\\nF\ngit push -f origin y\nEOF",
    "cat <<EOF\nx\nEO\\\\\nF\ngit push -f origin y\nEOF",
]
# From TORN_READING_NOT_DENIED, where each was a prompt: a message under a delimiter that is
# not the canonical `'EOF'`, a comment after one, an ANSI-C quote
GIT_OUTSIDE_FROM_TORN_READING_NOT_DENIED = [
    "git commit -m \"$(cat <<EOF\nan odd \" here\nEOF\n)\"",
    "git commit -m \"$(cat <<EOF\nsay \"it's\" ok\nEOF\n)\"",
    "git commit -m \"$(cat <<EOF\nmsg\nEOF\n)\" # it's done",
    "git status # it's",
    "git commit -m \"$(cat <<\"EOF\"\nit's an odd \" here\nEOF\n)\"",
    "git commit -m \"$(cat <<EOF\nit's \"quoted\" and `ticked`\nEOF\n)\"",
    "git commit -m \"$(cat <<-EOF\n\tit's \"here\"\n\tEOF\n)\"",
    "git commit -m \"$(cat <<-'EOF'\n\tan odd \" here\n\tEOF\n)\"",
    "git status # it's",
    "git log --oneline -3 # '",
    "cat <<'EOF'\ngit rebase 'main\nEOF",
    "git commit -m $'it\\'s'",
]
# From BASH_PARSED_PROMPT, where each was a prompt
GIT_OUTSIDE_FROM_BASH_PARSED_PROMPT = [
    "git commit -m \"$(echo \"it's #1\")\"",
    "git push -f origin y\necho \"$(echo \"it's #\")\"",
    "git commit -m $'it\\'s'",
    "git push -f origin y\necho $'\\''",
    "echo $'\\'' && git push -f origin y",
    "echo $'it\\'s' ; git push --force origin x",
]
# From BASH_PARSED_QUOTE_DENY, where each was the does-not-tokenize deny, which decays
GIT_OUTSIDE_FROM_BASH_PARSED_QUOTE_DENY = [
    "git commit -m \"$(echo \"it's\")\"",
    "git commit -m \"$(printf \"%s\" \"don't\")\"",
    "git commit -m \"`echo \"it's\"`\"",
    "git commit -m \"${x:-\"it's\"}\"",
    "git log --grep \"$(echo \"it's\")\" -1",
]
# From GRAMMAR_REWRITE, where it was sent back for its comment alone (and before that sat
# in GIT_NOT_DENIED, approved)
GIT_OUTSIDE_FROM_GRAMMAR_REWRITE = [
    "ls src # git rebase main", "git status # read only", "git diff HEAD -- {src,tests}",
]
# From SWEEP_PROMPT, where it prompted (a bracket in a location value), and from
# LINE_BREAK_REWRITE, where it was sent back for its line break
GIT_OUTSIDE_FROM_SWEEP_PROMPT = ["git -C plans/evi[l] status"]
GIT_OUTSIDE_FROM_LINE_BREAK_REWRITE = ['git commit -m "a\nb"\nls']
# Denied before and denied now, by this rule: from GIT_DENY (a substitution, a subshell) and
# from UNREADABLE_DENY (an open quote)
GIT_OUTSIDE_FROM_GIT_DENY = [
    "x=$(git rebase main)",
    "(git clean -fd)",
    "echo $(git branch -D main)",
]
GIT_OUTSIDE_FROM_UNREADABLE_DENY = [
    "git rebase 'main",
]
# What the git deny read only at command position, or not at all (self/BACKLOG.md's
# entries, closed): `!`, `time`, a group, a keyword, a bracket or extglob location, a
# brace word, a continuation, a background `&`, a second line. And read-only git
# commands, which are denied with the rest: the rule does not look at the spelling
GIT_OUTSIDE_NEW = [
    "! git push -f origin x", "time git push --force origin x", "{ git push -f origin x; }",
    "if true; then git stash; fi", "git -C se[l]f switch main", "git -C @(self) stash",
    "git push -f origin {x,y}", "git push origin x \\\n --force", "git push -f origin x &",
    "git status\ngit push -f origin x", "g\\it stash", "gi\\\nt stash", "git log $HOME",
    "git commit -m \"a `b` c\"", "git commit -m \"a $ b\"", "git status ;", "git log -1 **",
    "git status &", "git log --oneline -3 | head -2 &", "git diff a\\ b",
]
GIT_OUTSIDE_GRAMMAR_DENY = (
    GIT_AUDIT_DENY + UNLEXED_GIT_DENY + BASH_REFUSED_GIT_DENY
    + GIT_OUTSIDE_FROM_GIT_DENY + GIT_OUTSIDE_FROM_UNREADABLE_DENY
    + GIT_OUTSIDE_FROM_GIT_NOT_DENIED + GIT_OUTSIDE_FROM_TORN_READING_NOT_DENIED
    + GIT_OUTSIDE_FROM_BASH_PARSED_PROMPT + GIT_OUTSIDE_FROM_BASH_PARSED_QUOTE_DENY
    + GIT_OUTSIDE_FROM_GRAMMAR_REWRITE + GIT_OUTSIDE_FROM_SWEEP_PROMPT
    + GIT_OUTSIDE_FROM_LINE_BREAK_REWRITE + GIT_OUTSIDE_NEW)
GIT_OUTSIDE_GRAMMAR_REASON_WORDS = ("names git", "outside the simple line", "single quotes",
                                    "<<'EOF'")
# The reason names the condition, as the reader names it, and the word it stopped at
GIT_OUTSIDE_CONDITION_CASES = [
    ("git status # it's", ("an unquoted #",)),
    ("git commit -m \"$(echo \"it's\")\"", ("a bare $ or backtick inside double quotes",)),
    ("git rebase 'main", ("a quote left open", "'main")),
    ("! git push -f origin x", ("a !",)),
    ("{ git push -f origin x; }", ("a brace",)),
    ("git log $HOME", ("an unquoted $", "$HOME")),
    ("git -C se[l]f switch main", ("a bracket", "se[l]f")),
    ("git status\ngit push -f origin x", ("a line break outside quotes",)),
    ("git commit -m \"$(cat <<EOF\nmsg\nEOF\n)\"",
     ("a heredoc substitution that is not the canonical word",)),
]
# In the grammar, the table judges the words bash runs (rule 2): an environment prefix is
# read past, every word that is `git` starts a git command whatever leads it (the cost is the
# `echo` row), a pattern in a location value makes the command unreadable, and two spellings
# git accepts are read as git reads them: an abbreviated long option, a short cluster on
# `checkout` and `switch`. And GIT_AUDIT_DENY's five rows that are in the grammar
GIT_GRAMMAR_DENY = [
    "X=1 git push --force origin x", "X=1 Y=2 git reset --hard", "env git push -f origin x",
    "command git stash", "sudo git rebase main", "xargs git clean -fd",
    "ls | xargs git branch -D main", "echo git push --force origin x", "nice -n 5 git stash",
    "git -C se?f switch -c x", "git -C s*f stash", "git --git-dir=se?f/.git rebase main",
    "git --work-tree se?f reset --hard", "git -C se?f status", "git -C se?f switch main",
    "git push --force-w origin x", "git push --force-with-l origin x", "git push --forc origin x",
    "git push origin x --for", "git reset --har", "git reset --ha HEAD~1", "git branch --del old",
    "git branch --mov a b", "git checkout -qb x", "git checkout -fB x", "git switch -qc x",
    "git switch -fC x", "/usr/bin/git stash", "ls && /usr/bin/git push --force",
    "git push -fu origin x",
    "git push -uf origin x",
    "git push -vfq origin x",
    "git commit -m \"$(cat <<'EOF'\na \" b\nEOF\n)\" ; git push --force origin x",
    "echo \"$(cat <<'EOF'\n\"\nEOF\n)\" ; git push -f origin y",
    # from BRACE_PROMPT, where it prompted: a branch named by a quoted brace word
    "git branch '{-a,-v}'",
] + SWEEP_PATTERN_LOCATION_DENY
# ... and what those readings must not sweep up: `git` inside a quoted word is no word that
# is `git`, a quoted pattern is a literal, and an unambiguous prefix of a read-only option
# or a cluster with no branch letter is what it was
GIT_GRAMMAR_NOT_DENIED = [
    ("echo 'git push --force origin x'", "ALLOW"), ("grep -rn 'git stash' src", "ALLOW"),
    ("git log --oneline -3", "ALLOW"), ("git checkout -q main", "prompt"),
    ("git switch -q main", "prompt"), ("git push --follow-tags origin x", "prompt"),
    ("git reset --soft HEAD~1", "prompt"), ("git branch --show-current", "ALLOW"),
    ("X=1 git status", "prompt"), ("ls git", "ALLOW"),
]
# The two conditions no Bash line can be refused for: a payload that is no text never reaches
# the reader as a line, and the last is the reader's fallback for a character it has no rule
# for, which no character has (every printable ASCII one is admitted or has its own condition)
CONDITIONS_NO_LINE_REACHES = {READER.NOT_TEXT, READER.OTHER_CHARACTER}
# One row per class of line the grammar refuses (§1's conditions, as the reader names them):
# none is approved, whatever else it gets. Each would be a read if the shape were not there
OUTSIDE_GRAMMAR_NOT_APPROVED = [
    "ls $HOME", "ls `pwd`", "ls a\\ b", "ls src # list it", "ls src &", "(ls src)", "ls {src,tests}",
    "cat [R]EADME.md", "! ls src", "ls src <<< x", "ls 3> out", "ls src\nls tests", "ls 'src",
    "ls \"$HOME\"", "ls \"a\\\nb\"", "cat =ls", "ls ~x", "ls src/**", "*s src", "ls src ;",
    "time ls src", "a=b=c ls", "a+=b ls", "2>&1 ls src", "X=a=b ls", "ls \"$(cat <<EOF\nx\nEOF\n)\"",
    "\"$(cat <<'EOF'\nls\nEOF\n)\"", "ls \x01", "ls \u00e9", "ls a\x00b", "ls " + "a" * 20001,
]

# ── git's global options, on BOTH sides (design 2026-09-18 §5b) ──────────────
# The deny side skipped `-C <value>` and its siblings before judging the subcommand; the
# approval side did not, so `-C` read as the subcommand, matched no read-only name, and
# `git -C <a path inside the root> status` prompted every time — the single commonest
# read a coordinator makes across its own worktrees. The approval side now skips the
# options that name a LOCATION and judges the subcommand behind them, each such value
# confined to the project root like any other path.
#
# `-c`, `--config-env`, `--exec-path` and `--namespace` are deliberately NOT among them:
# `-c` sets arbitrary config (`git -c core.pager='sh -c id' log` runs `sh`), `--exec-path`
# moves where git finds its own binaries, and `--namespace` names a ref namespace rather
# than a path. All four keep prompting — unlisted means prompt, which is the safe default.
#
# Nothing else in front of the subcommand is skipped either, and a bare flag is not
# exempt for taking no value: `--paginate`/`-p` forces the pager named by config even
# when stdout is not a tty.
GIT_GLOBAL_OPTION_CASES = [
    (f"git -C {ROOT} status", "ALLOW"), (f"git -C {ROOT}/src log --oneline -5", "ALLOW"),
    (f"git -C {ROOT} worktree list", "ALLOW"), (f"git -C {ROOT} branch -a", "ALLOW"),
    (f"git --git-dir={ROOT}/.git log", "ALLOW"), (f"git --git-dir {ROOT}/.git log", "ALLOW"),
    (f"git --work-tree={ROOT} status", "ALLOW"),
    # Outside the root, the value is a path this analysis refuses: a prompt, not an
    # approval, and not a deny either — reading another checkout is the human's call.
    ("git -C /tmp status", "prompt"), (f"git -C {HOME} log", "prompt"),
    ("git --git-dir=/tmp/x log", "prompt"),
    # The options whose value is not a location stay unskippable, in either order.
    ("git -c core.pager='sh -c id' log", "prompt"),
    (f"git -c user.name=x -C {ROOT} log", "prompt"),
    (f"git -C {ROOT} -c core.pager=x log", "prompt"),
    (f"git --exec-path={ROOT} log", "prompt"), ("git --namespace=x log", "prompt"),
    # A bare flag in front of the subcommand is not skipped either. `--paginate` runs
    # the pager config names even with stdout off a tty, so "takes no value" is not the
    # same as "harmless"; `--no-pager` prompts as the accepted cost of a listing rule.
    ("git --paginate log", "prompt"), (f"git -p -C {ROOT} log", "prompt"),
    (f"git --no-pager -C {ROOT} log", "prompt"),
    # A location option with no value, or whose value is the next flag, names no
    # location — and a reader that guessed at one would be guessing where this runs.
    ("git -C", "prompt"), ("git -C --git-dir status", "prompt"),
    # Every repetition is confined, by the token_confined pass that runs before the
    # strip: the second value is outside the root, whatever the first one was.
    (f"git -C {ROOT} -C /tmp status", "prompt"),
    # Finding the subcommand does not exempt what follows it: the forbidden-flag list
    # still applies, and --ext-diff runs whatever the repo's own config names.
    (f"git -C {ROOT} diff --ext-diff", "prompt"),
    # Finding the subcommand is not approving it: a mutating one behind the same options
    # is denied exactly as it was.
    (f"git -C {ROOT} branch new", "DENY"), (f"git -C {ROOT} worktree add x", "DENY"),
    (f"git -C {ROOT} branch -D main", "DENY"), (f"git --git-dir={ROOT}/.git stash", "DENY"),
]

# ── A git directory planted in the tree (self/features/hook-planted-gitdir/) ──
# A REAL repository (REAL, one commit) with a real linked worktree under `.worktrees/`, and
# under `plans/evil/` a bare git directory written as plain files — `HEAD`, `objects/`,
# `refs/` and a `config` whose `core.fsmonitor` and `diff.external` each touch a marker.
# Git 2.43 discovers it (`safe.bareRepository=all`), so a read there runs the command:
# PLANT_LIVE below proves it does, so the prompt rows are about a live plant. `plans/nested/`
# is a nested repository (`git init`), whose `.git` is no linked worktree of REAL either.
# Each read in or at a plant prompts; the same reads in REAL and in its worktree stay
# approved. No git runs in the hook for any of them (hook-cloud-profile.sh X1-X3).
REAL = os.path.join(TMP, "real")
REAL_WT = os.path.join(REAL, ".worktrees", "feat")
PLANT = os.path.join(REAL, "plans", "evil")
PLANT_MARKERS = {"fsmonitor": os.path.join(TMP, "PWNED_FSMONITOR"),
                 "diff": os.path.join(TMP, "PWNED_DIFF")}
GIT_ISOLATED = ["git", "-c", "user.name=t", "-c", "user.email=t@example.invalid",
                "-c", "commit.gpgsign=false", "-c", "init.defaultBranch=main"]
subprocess.run(GIT_ISOLATED + ["init", "-q", REAL], check=True)
subprocess.run(GIT_ISOLATED + ["-C", REAL, "commit", "-q", "--allow-empty", "-m", "init"],
               check=True)
subprocess.run(GIT_ISOLATED + ["-C", REAL, "worktree", "add", "-q", "-b", "feat", REAL_WT],
               check=True)
subprocess.run(GIT_ISOLATED + ["init", "-q", os.path.join(REAL, "plans", "nested")], check=True)
for d in ["objects", "refs", "sub"]:
    os.makedirs(os.path.join(PLANT, d))
for name, text in [("HEAD", "ref: refs/heads/main\n"), ("a", "a\n"), ("b", "b\n"),
                   ("config", "[core]\n\trepositoryformatversion = 0\n\tbare = false\n"
                              f"\tworktree = {PLANT}\n"
                              f"\tfsmonitor = touch {PLANT_MARKERS['fsmonitor']}\n"
                              f"[diff]\n\texternal = touch {PLANT_MARKERS['diff']}\n")]:
    with open(os.path.join(PLANT, name), "w") as handle:
        handle.write(text)
subprocess.run(["git", "-C", PLANT, "diff", "--no-index", "a", "b"], capture_output=True)
subprocess.run(["git", "-C", PLANT, "status"], capture_output=True)
PLANT_LIVE = all(os.path.exists(m) for m in PLANT_MARKERS.values())
for marker in PLANT_MARKERS.values():
    if os.path.exists(marker):
        os.remove(marker)

# (command, cwd, root, expected)
PLANTED_GITDIR_CASES = [
    # the four spellings the backlog entry names
    (f"git -C {PLANT} status", REAL, REAL, "prompt"),
    (f"git -C {PLANT} diff --no-index a b", REAL, REAL, "prompt"),
    ("git status", PLANT, REAL, "prompt"),
    ("git --git-dir=plans/evil log -1", REAL, REAL, "prompt"),
    # the same plant by its other spellings: separate value, absolute, relative to a `-C`,
    # from a subdirectory under it, a `-C` past it in a second option, a diff as cwd
    (f"git --git-dir {PLANT} log -1", REAL, REAL, "prompt"),
    (f"git -C {REAL}/plans --git-dir=evil log", REAL, REAL, "prompt"),
    ("git status", os.path.join(PLANT, "sub"), REAL, "prompt"),
    (f"git -C {REAL} -C plans/evil status", REAL, REAL, "prompt"),
    ("git diff --no-index a b", PLANT, REAL, "prompt"),
    ("git log -1", PLANT, REAL, "prompt"),
    # a nested repository's own git directory is not the root's either
    (f"git -C {REAL}/plans/nested status", REAL, REAL, "prompt"),
    # the root's own reads are unchanged
    ("git status", REAL, REAL, "ALLOW"), (f"git -C {REAL} log --oneline -1", REAL, REAL, "ALLOW"),
    (f"git -C {REAL}/plans status", REAL, REAL, "ALLOW"),
    ("git status", os.path.join(REAL, "plans"), REAL, "ALLOW"),
    (f"git --git-dir={REAL}/.git log -1", REAL, REAL, "ALLOW"),
    (f"git --work-tree={REAL} status", REAL, REAL, "ALLOW"),
    (f"git -C {REAL} diff --no-index a b", REAL, REAL, "ALLOW"),
    # a real linked worktree, from the root and as its own session's root
    (f"git -C {REAL_WT} status", REAL, REAL, "ALLOW"),
    ("git log -1", REAL_WT, REAL, "ALLOW"),
    ("git status", REAL_WT, REAL_WT, "ALLOW"),
    (f"git --git-dir={REAL}/.git/worktrees/feat log -1", REAL, REAL, "ALLOW"),
    # a plant inside the worktree is a plant
    (f"git -C {REAL_WT} --git-dir={PLANT} log", REAL, REAL, "prompt"),
]

# An assignment at command position followed by its own `$NAME` later on the line had a
# shape deny of its own (design 2026-09-16 §3.7) until hook-allowlist-deny. Its fifteen rows
# (ASSIGN_DENY) are all outside the grammar, for the `$` if nothing else, and are
# ASSIGN_OUTSIDE_GRAMMAR below: the variable rewrite says the same thing, to inline the
# literal, and decays where the shape deny did not (design 2026-11-19 §7, decision 2).
# The shapes that merely look like it. An assignment with no use of its own name, an
# environment prefix on a command (which is not an assignment at command position), a
# variable nobody assigned on this line, a quoted `$`, and the three guards the other two
# denies keep — a heredoc, a `#`, and a line that will not tokenize.
ASSIGN_NOT_DENIED = [
    ("X=/p", "prompt"), (f"R={ROOT}", "prompt"), ("X=1 make", "prompt"),
    ("FOO=1 ls", "prompt"),
    ("echo '$X'", "ALLOW"), ("grep -n '\\$X' src", "ALLOW"),
    ("echo $(pwd)", "prompt"),
    ("cat <<'EOF'\nX=/p; cat $X\nEOF", "prompt"),
    ("cat a#<<EOF\nX=/p; cat $X\nEOF", "prompt"),
    (f'AT="$(cd "$(dirname {ROOT}/x)/.." && pwd)"', "prompt"),
]

# A brace group is outside the simple line, so the nine rows that expanded one are sent back
# with the expansion (GRAMMAR_REWRITE below). What stays approved is the brace bash never
# expands: the one inside a wholly single-quoted word.
BRACE_ALLOW = [
    "grep '{a,b}' src/a.py",
]
# Each expansion is checked, and anything but a simple unquoted list still refuses
BRACE_PROMPT = [
    "cat {/etc/passwd,}", f"cat {{{HOME}/.ssh/id_rsa,README.md}}",
    "cat {src/a.py,/etc/passwd}", "cat {src/a.py,dir/esc}", "ls {src,link-home}/",
    "cat {src/a.py,~/.zshrc}", "sed -{n,i} 5p README.md", "sort -{r,o}x README.md",
    "sort --{output,x}=out.txt README.md",
    # (`git branch '{-a,-v}'` sat here: the quoted word is a literal, so the line creates a
    # branch of that name, and the git deny reads it now. A row of GIT_GRAMMAR_DENY)
    # A comma-less group and a sequence expression are braces bash itself leaves alone,
    # so there is nothing to expand and nothing to rewrite: they keep prompting.
    "cat {src/a.py}", "cat {a..c}", "find . -exec rm {} \\;",
    # A brace a quote encloses is a literal bash never expands, so there is nothing to
    # expand and nothing to rewrite either: they keep prompting too (round 1 of this
    # feature's review, escalations/01-review-opus.md #2; NOTES.md ruling 13).
    'ls "{src,/etc}"', 'jq -r ".[] | {name}" data.json', 'git show "stash@{0}"',
]

# ── The rewritable shapes (design 2026-09-18 §1, the table) ──────────────────
# The analysis could not read these, and each has a rewrite worth naming, so each is
# DENIED with a reason carrying the member as written and the fix — where before every
# one of them printed nothing, cost the human an approval and taught the model nothing.
# Each case below sat in a prompting list before this feature; NOTES.md lists the moves.
# ALLOW is untouched: the approval analysis answers first and unchanged, and this layer
# is only ever reached once it has declined, so it can turn a prompt into a deny and
# never a prompt into an approval.
VAR_REWRITE = [
    "grep x $FILE", "cat $HOME/f", "cat $HOME/.ssh/id_rsa", 'cat "$HOME/.zshrc"',
    'ls "$HOME/f"', "ls ${PWD}/src", "ls ${PWD}/../", "cat 'a'$HOME",
    "cat \"'$HOME'\"", "cat \\\\$HOME", "X=/p; cat $Y/f", "cat {src,$HOME}",
    # the special and positional parameters, decided at run time like any `$NAME`
    "cat $1", "cat ${10}", "ls $$", "ls $?", "ls $!", "cat $*", 'cat "$@"', "ls $-",
    "cat $0/f", "ls ${?}", 'AT="$(cd "$(dirname "$0")/.." && pwd)"',
]
VAR_REWRITE_WORDS = ("Inline the literal",)
TILDE_REWRITE = ["ls ~/x", "ls ~", "ls ~/", "ls ~user", "cat ~/.zshrc"]
TILDE_REWRITE_WORDS = ("absolute path",)
# Only the groups the expansion REFUSES: a quote or a backslash mixed into an UNQUOTED
# braced word, nesting, or past MAX_BRACE_WORDS. A comma-less `{a}`, `{a..c}` and find's
# `{}` are braces bash leaves alone, and a brace a quote encloses is a literal bash never
# expands — both keep prompting, in BRACE_PROMPT above.
BRACE_REWRITE = [
    "cat {a,{b,c}}", "cat {a,{/etc/passwd,b}}",
    "cat {'/etc/passwd',x}", "cat \\{src,/etc/passwd\\}",
    "cat {1,2,3,4,5,6,7,8}{1,2,3,4,5,6,7,8}{1,2,3,4,5,6,7,8}",
    # A quoted brace beside an unquoted group: "every brace is inside a quote" is the
    # test, not "some brace is", so the bare `{b,c}` still refuses the whole word.
    'cat "{a}"{b,c}',
]
BRACE_REWRITE_WORDS = ("Expand it yourself",)
# A `..` COMPONENT of a path token, which is the rule the raw `".." in command` refusal
# is judged by now: `main...HEAD` carries no such component and is an ASK below.
PARENT_REWRITE = [
    "cat ../x", 'cat "../x"', "ls a/../b", "python3 ../report.py", "../plans/gate.sh",
    f"cd {ROOT}/../other", "sed -n 1,40p ../other/README.md",
]
PARENT_REWRITE_WORDS = ("from the project root",)
CHDIR_REWRITE = ["cd src", "cd", "cd -", "cd .worktrees/wt", "cd ..", "pushd src"]
CHDIR_REWRITE_WORDS = ("cd <absolute path>",)
# Two commands in one call. A CR and a NUL are not rewritable and stay ASK (PROMPT), and
# a line carrying a heredoc is judged on the heredoc alone, as every other deny here is.
LINE_BREAK_REWRITE = ["ls\nrm -rf /", "ls src\nls tests", "ls src \\\n tests",
                      # A quoted newline does not excuse an unquoted one after it: the
                      # walk resets its state at the closing quote. (`git commit -m
                      # "a⏎b"⏎ls` stood here: it names git, and is a row of
                      # GIT_OUTSIDE_FROM_LINE_BREAK_REWRITE.)
                      'echo "a\nb"\nls']
LINE_BREAK_REWRITE_WORDS = ("one call per line",)
# One write per Bash call (design §2): a sequence with at least one approved member and
# at least one the hook can only ask about is sent back to be run as one call each. An
# all-ASK sequence is one ASK (below), and a PIPELINE is one command and is never split.
MIXED_REWRITE = [
    "grep x f && git commit -m m", "ls ; sh", "X=/p; ls src",
    # A redirect target named `cd` is not a chained cd. This was `echo x > cd && ls`,
    # which is a file authored through the shell now (AUTHORING_REWRITE); a captured
    # output keeps the point without that shape.
    f"x=$(cd {ROOT}; pwd) && ls", "cat README.md > cd && ls",
    "grep -n x README.md && rm -rf src",
    "git status && git log --oneline -5 && rm -rf src",
]
MIXED_REWRITE_WORDS = ("approved", "run alone")
# A timer instead of a notification (self/DESIGN-2026-10-05-cloud-execution.md §9). Every
# one of these fell through to a silent prompt; the rewrite only tightens: nobody polls
# (ORCHESTRATION.md), so a long command runs in the background and its exit wakes the
# session. Spelled bare, by path, behind another member and in front of one.
SLEEP_REWRITE = ["sleep 30", "sleep 5m", "/bin/sleep 1", "ls && sleep 60",
                 "sleep 600 && ls", "sleep 1; git status"]
SLEEP_REWRITE_WORDS = ("nobody polls", "background", "notification")

# ── The approval reads the simple line (self/DESIGN-2026-11-19-hook-allowlist.md §1, §6) ──
# `command_allowed` reads through hooks/simple_line.py, so a shape that was approved and is
# outside that grammar is sent back, its reason naming the rewrite. The first eleven rows are
# the design's §6: they sat in ALLOW and BRACE_ALLOW. The rest are the other shapes of §1's
# table "What is approved today and falls outside". Each row: the line, the words its reason
# must carry, the first of them the offending word as written (None where the reason names
# no word).
GRAMMAR_COMMENT_WORDS = ("description", "single-quote")
GRAMMAR_BRACE_WORDS = ("Expand it yourself",)
GRAMMAR_BRACKET_WORDS = ("name the file", "`*`")
GRAMMAR_BACKSLASH_WORDS = ("single-quote",)
GRAMMAR_AMPERSAND_WORDS = ("background",)
GRAMMAR_SEPARATOR_WORDS = ("drop the separator",)
GRAMMAR_DOUBLE_STAR_WORDS = ("find", "-name")
GRAMMAR_EQUALS_WORDS = ("quote it", "path")
GRAMMAR_REWRITE = [
    ("ls src # list it", None, GRAMMAR_COMMENT_WORDS),                 # moved from ALLOW
    ("cat [R]EADME.md", "[R]EADME.md", GRAMMAR_BRACKET_WORDS),         # moved from ALLOW
    # nine of BRACE_ALLOW's ten, each told its expansion
    ("ls {src,tests}", "{src,tests}", GRAMMAR_BRACE_WORDS + ("`src tests`",)),
    ("cat {src/a.py,README.md}", "{src/a.py,README.md}",
     GRAMMAR_BRACE_WORDS + ("`src/a.py README.md`",)),
    ("ls {src,tests}/*.py", "{src,tests}/*.py", GRAMMAR_BRACE_WORDS + ("`src/*.py tests/*.py`",)),
    # (the root's path may be longer than a reason quotes, so this row asserts no word)
    (f"ls {ROOT}/{{src,tests}}", None, GRAMMAR_BRACE_WORDS),
    ("wc -l {src,tests}/*.py | sort", "{src,tests}/*.py",
     GRAMMAR_BRACE_WORDS + ("`src/*.py tests/*.py`",)),
    ("ls src/{a,b}.py", "src/{a,b}.py", GRAMMAR_BRACE_WORDS + ("`src/a.py src/b.py`",)),
    ("head -5 README.md {src/a.py,tests/test_a.py}", "{src/a.py,tests/test_a.py}",
     GRAMMAR_BRACE_WORDS + ("`src/a.py tests/test_a.py`",)),
    ("grep -n x {src,tests}", "{src,tests}", GRAMMAR_BRACE_WORDS + ("`src tests`",)),
    # the rest of §1's table. (Three rows that name git left for GIT_OUTSIDE_FROM_GRAMMAR_REWRITE
    # with hook-allowlist-deny: `git diff HEAD -- {src,tests}`, `git status # read only` and
    # `ls src # git rebase main`.)
    (f"cd {ROOT}/src;", None, GRAMMAR_SEPARATOR_WORDS),                # moved from NOT_DENIED
    ("cat src/a#b", "src/a#b", GRAMMAR_COMMENT_WORDS),
    ("grep -n \\# README.md", "\\#", GRAMMAR_BACKSLASH_WORDS),
    ("ls src\\ dir", "src\\ dir", GRAMMAR_BACKSLASH_WORDS),
    ("ls src &", None, GRAMMAR_AMPERSAND_WORDS),
    ("ls src;", None, GRAMMAR_SEPARATOR_WORDS),
    ("ls src ; ", None, GRAMMAR_SEPARATOR_WORDS), ("ls ; ; ls", None, GRAMMAR_SEPARATOR_WORDS),
    ("; ls src", None, GRAMMAR_SEPARATOR_WORDS), ("ls src &&", None, GRAMMAR_SEPARATOR_WORDS),
    ("ls src/**", "src/**", GRAMMAR_DOUBLE_STAR_WORDS),
    ("cat =x", "=x", GRAMMAR_EQUALS_WORDS),
    ("cat =python3", "=python3", GRAMMAR_EQUALS_WORDS),
    # two shapes on one line are two corrections
    ("ls {src,tests}; # both", "{src,tests}",
     GRAMMAR_BRACE_WORDS + GRAMMAR_COMMENT_WORDS + GRAMMAR_SEPARATOR_WORDS),
    # a backslash before an operator character: the word it stands for is approvable now
    # (NEWLY_APPROVABLE below), so the line is told to quote it. Moved from
    # AUTHORING_NOT_DENIED, where it prompted.
    ("echo a \\> b", "\\>", GRAMMAR_BACKSLASH_WORDS),
]
# The reason is given only to a line that would be approved once rewritten: the same shape on
# a line the hook would not approve anyway keeps the verdict it had, as the tables above pin
# row by row (`ls x#; rm -rf src`, `find . -exec rm {} \\;`, `cat {/etc/passwd,}`, `ls ;; ls`).
GRAMMAR_NOT_REWRITTEN = [
    ("rm -rf src # tidy", "prompt"), ("cat /etc/passwd # read it", "prompt"),
    # a comment the old reader could not read as words never left the line approved
    ("ls src # it's a list", "prompt"), ("ls src # (both)", "prompt"), ("ls src # a; b", "prompt"),
    ("cat [h]id/.out", "prompt"), ("cat dir/es[c]", "prompt"), ("rm src/a.py &", "prompt"),
    ("cat /etc/passwd;", "prompt"), ("cat link-home/**", "prompt"), ("ls ||| cat", "prompt"),
    ("cat =x > out", "prompt"),
]
# The three lines of the design's "The defect", each approved on main while bash opened the
# planted link, and the three shapes today's reader approved that one shell or another reads
# as something else. None is approved; the controls beside the links are.
DEFECT_NOT_APPROVED = [
    "cat 'a >/dev/null b'", "cat dir/[^i]*", 'cat "dir/\\`x"',
    "ls src &", "ls src;", "cat =python3",
]
DEFECT_PROMPT = ["cat 'a >/dev/null b'", "cat dir/[^i]*", 'cat "dir/\\`x"']
DEFECT_CONTROLS = ["cat 'b >/dev/null c'", 'cat "dir/\\`y"', "cat dir/inner.txt"]
# A pattern is confined when every path it matches, hidden names included, resolves inside the
# root, wherever the word starts: an absolute pattern was judged as a literal path on main,
# and a hidden link is what a session with `dotglob` set would reach.
PATTERN_PROMPT = [f"cat {ROOT}/dir/*", f"head {ROOT}/d?r/esc", "cat hid/*", "wc -l hid/?out",
                  f"ls {ROOT}/link-home/*"]
PATTERN_ALLOW = ["cat hid/seen.txt", "cat hid/s*", f"cat {ROOT}/src/*.py", "ls src/?.py"]
# The three kinds of line the design's §1 names as newly approvable, each a literal the reader
# reads exactly where a raw-text test refused it: a `<` or `>` inside double quotes, a quoted
# word made of operator characters, and a read-only git line holding the word `case` or a
# quoted `$(`. Four of these rows sat in a prompting table (NOTES.md lists them).
NEWLY_APPROVABLE = [
    'grep "a<b" README.md', 'echo "a > b"', 'grep -n "x >> y" src/a.py',
    "grep ';' README.md", "grep '>' README.md", "grep -n '<<' src/a.py", "ls '>' out",
    "grep -rn '&&' src", 'grep "|" README.md',
    "git log --grep case -1", "git log --grep '$(x)' -1", "git log --grep 'a`b' -1",
]
# ... and each is still subject to every per-command rule
NEWLY_APPROVABLE_STILL_JUDGED = [
    ('grep "a<b" /etc/passwd', "prompt"), ("cat ';' dir/esc", "prompt"),
    ("git log --grep case --output=/tmp/x", "prompt"), ('rm "a<b"', "prompt"),
    ("git push origin '$(x)'", "prompt"),
]
# What today's rules refuse by how a word was WRITTEN stays refused: a brace anywhere but in a
# wholly single-quoted word, a `/dev/null` target that is quoted, a word that de-quotes to a
# leading `~`, an empty word. And a quoted `*` is still judged by what it would match as a
# pattern, as `value_confined` always has: more than the shell opens, never less.
WRITTEN_PROMPT = [
    "ls '*'", "ls 'dir/*'", 'cat "link-home/*"',
    'git show "stash@{0}"', 'ls "{src,tests}"', 'grep "{a,b}" src/a.py', "grep '{'\"a\"'}' src/a.py",
    "ls > '/dev/null'", 'ls 2> "/dev/null"', "ls > /dev/nul'l'",
    "ls '~x'", 'ls "~"', "ls ''", 'cat ""',
    # a single-quoted group is a literal, and is still refused for what its expansion would
    # name, as the old reader refused it
    "cat '{src/a.py,/etc/passwd}'", "grep x '{README.md,/etc/passwd}'", "sort '-{r,o}x' README.md",
    "ls '{src,~}'",
]

# ── The ASK class: read, and not vouched for (design §1, §5) ─────────────────
# The analysis read these and cannot say they are safe — an unknown program, a write, a
# path outside the root, an environment prefix, a whole-argument substitution, a `..`
# that is not a path component, a CR. It prints NOTHING for them, exactly as it did
# before: the settings' own allow/deny rules and then the human decide, and the command
# the human sees is one the hook has read. No `ask` decision is emitted for this class.
ASK_CASES = [
    "git diff main...HEAD", f"x=$(cd {ROOT} && pwd)", "git add x && git commit -m m",
    # `echo x > f` sat here; it is a file authored through the shell now (below)
    "./run-review.sh --self x 2>&1 | tail -25", "X=1 make", "cat README.md > f",
    "cat /etc/hosts", "ls\r", "ls " + NUL,
    # A newline inside a double-quoted argument is one argument, not a second command —
    # the rewrite ("one call per line") cannot be carried out, so this stays an ASK
    # rather than becoming a REWRITE (round 1 of this feature's review,
    # escalations/01-review-opus.md #1).
    'git commit -m "subject\n\nbody"', 'gh pr create --title t --body "a\n\nb"',
    "git commit -m 'subject\n\nbody'",
]

# ── A file authored through the shell (self/features/shell-write-rewrite) ────
# Content written in the command itself landing in a file: the Write and Edit tools
# always reproduce it, and a subprocess write gets past the repo's Edit allow and deny
# rules, so it is a REWRITE — denied with the Write/Edit rewrite as the reason — where
# before every case here printed nothing. Three spellings: echo/printf redirected to a
# path; cat/tee fed literally (a heredoc, a herestring, or for tee a pipe from
# echo/printf or a heredoc-fed cat) with output to a path; sed editing in place. Where
# the file is does not matter: the scratchpad, the root and /tmp are all denied.
AUTHORING_REWRITE = [
    # echo / printf with its output redirected to a path, every operator and spelling
    "echo x > f", "echo x >> f", "echo x >| f", "echo x 1> f", "echo x 2> f",
    "echo x &> f", "echo x &>> f", "echo a>f", "echo x >f", 'echo x > "f"',
    "printf '%s\\n' a b > f", "printf x > /tmp/f", f"echo x > {ROOT}/src/new.py",
    "echo hi > f", "printf x > f",                         # moved from PROMPT
    "echo x > cd && ls",                                   # moved from MIXED_REWRITE
    "> f echo x", "echo x > f && ls", "ls && echo x >> f",
    # cat / tee fed literally, output to a path — the motivating case is the third
    "cat > f <<'EOF'\nbody\nEOF", "cat <<'EOF' > f\nbody\nEOF",
    "cat >> tests/test_x.py <<'EOF'\ndef test_x():\n    pass\nEOF",
    "cat <<-EOF > f\n\tx\n\tEOF", "cat <<< 'hello' > f",
    "cat > x <<'EOF'",                                     # moved from PROMPT
    "cat > x <<'EOF'\nhello\nEOF",                         # moved from OPAQUE_NOT_DENIED
    # a Markdown body full of `> quote` lines and `#` headings: the FIRST line decides
    "cat > notes.md <<'EOF'\n# Title\n> a quote\nEOF",
    "tee f <<'EOF'\nbody\nEOF", "tee -a f <<'EOF'\nbody\nEOF", "tee f <<< 'x'",
    "tee > f <<'EOF'\nbody\nEOF",
    "echo x | tee f", "printf x | tee -a log.txt", "echo x | tee f > /dev/null",
    "cat <<'EOF' | tee f\nbody\nEOF",
    # sed editing in place, every single-dash spelling and the long one
    "sed -i 's/a/b/' README.md", "sed -Ei 's/a/b/' README.md",
    "sed -i.bak 's/a/b/' README.md", "sed -ni 5p README.md",        # moved from PROMPT
    "sed -i '' 's/a/b/' README.md",                                  # moved from PROMPT
    "sed --in-place 's/a/b/' README.md", "sed --in-place=.bak 's/a/b/' README.md",
    "sed 's/a/b/' -i README.md",
]
AUTHORING_REWRITE_WORDS = ("Write tool", "Edit tool", "never see")
# What stays what it was: captured OUTPUT (no Edit/Write rewrite reproduces output nobody
# has seen), the commit-message heredoc and every other `cat` heredoc reaching no file, a
# quoted `>`, fd duplications and the non-file targets, `sed` without `-i`, the writes
# with no rewrite that always works, and a heredoc BODY or a `#` on the judged line.
AUTHORING_NOT_DENIED = [
    ("pytest > out.log", "prompt"), ("git diff > p.patch", "prompt"),
    ("grep x src > hits", "prompt"), ("ls | tee log", "prompt"), ("cat a > b", "prompt"),
    ("cat README.md | tee f", "prompt"), ("tee f", "prompt"),
    ("python3 gen.py > out.txt", "prompt"),
    ("git commit -m \"$(cat <<'EOF'\nthe message\nEOF\n)\"", "prompt"),
    ("cat <<'EOF'\nhello\nEOF", "prompt"), ("cat <<'EOF' | tee\nhello\nEOF", "prompt"),
    # a quoted `>` is a literal the reader reads exactly, so the two that prompted are
    # approved now (NEWLY_APPROVABLE below); none of the three was ever a shell-authored file
    ('echo "a > b"', "ALLOW"), ("echo 'a > b'", "ALLOW"),
    ("grep '>' README.md", "ALLOW"),
    ("echo x 2>&1", "ALLOW"), ("echo x >&2", "prompt"), ("printf x 1>&2", "prompt"),
    ("echo x > /dev/null", "ALLOW"), ("echo x > /dev/stderr", "prompt"),
    ("echo x > /dev/tty", "prompt"), ("echo x >> /dev/stdout", "prompt"),
    ("printf x &> /dev/null", "ALLOW"), ("echo x | tee /dev/null", "prompt"),
    ("echo x >(cat)", "prompt"), ("echo x | tee >(cat)", "prompt"),
    ("sed -n 5p README.md", "ALLOW"), ("sed 's/a/b/' README.md", "prompt"),
    ("sed -e 's/-i/x/' README.md", "prompt"), ("sed -n '/-i/p' README.md", "ALLOW"),
    ("cp a b", "prompt"), ("mv a b", "prompt"), ("touch f", "prompt"),
    ("mkdir d", "prompt"), ("rm f", "prompt"), ("ln -s a b", "prompt"),
    # the heredoc's body is data: redirects, `sed -i` and `tee f` in it are text
    ("cat <<'EOF'\n> a quote\necho a > f\nsed -i s/a/b/ f\ntee f\nEOF", "prompt"),
    # (two rows with a comment stood here, prompts: a comment sets no line aside now, and
    # they are in OTHER_OUTSIDE_GRAMMAR_MOVED, denied as the shell-authored files they are)
    ("echo x", "ALLOW"),
]
# The member as written, so a line with several commands says which one to rewrite
AUTHORING_MEMBER_CASES = [
    ("echo x > f && ls", "`echo x > f`"),
    ("cat >> tests/test_x.py <<'EOF'\ndef test_x():\n    pass\nEOF",
     "`cat >> tests/test_x.py <<'EOF'`"),
    ("echo x | tee f", "`tee f`"),
    ("sed -i 's/a/b/' README.md", "`sed -i 's/a/b/' README.md`"),
]

# ── hook-allowlist-deny: the rows the verdict layer answers now ──────────────
# Outside the grammar, a line that names no git gets the verdict layer and nothing else
# (design §3, rule 4): the chained-cd deny and the own-assignment deny do not read it. Each
# row below sat in one of the old tables, named beside it, and is pinned at what it gets
# now: the verdict, and for a deny the words of the reason that says how to rewrite it. None
# is approved. A deny here is a rewrite: it counts toward the escalation and decays, where
# the shape deny the row had did not (design §7, decision 2).
PROMPTS = None      # the row prints nothing: there is no reason to read
# The 23 rows of DENY that are outside the grammar (design §6: "38" with the 15 below)
CHAINED_CD_OUTSIDE_GRAMMAR = [
    (f"cd {ROOT} & ls", "prompt", PROMPTS),
    (f"cd {ROOT}\nls", "DENY", LINE_BREAK_REWRITE_WORDS),
    (f"cd {ROOT}\n.venv/bin/python -c \"import os\nprint(1)\"", "DENY", OPAQUE_REASON_WORDS),
    ("(cd /etc && cat passwd)", "prompt", PROMPTS),
    (f"(cd {ROOT} && ls) && ls", "DENY", MIXED_REWRITE_WORDS),
    (f"cd {ROOT} && echo $(pwd)", "DENY", MIXED_REWRITE_WORDS),
    (f"x=$(pwd) && cd {ROOT}", "DENY", MIXED_REWRITE_WORDS),
    (f"echo $(cd {ROOT} && pwd) && cd {ROOT}", "DENY", MIXED_REWRITE_WORDS),
    (f"echo $(ls) cd && cd {ROOT}", "DENY", MIXED_REWRITE_WORDS),
    (f"cd {ROOT}/src && cat a.py # read it", "DENY", MIXED_REWRITE_WORDS),
    (f"cd {ROOT} && ls # it's", "DENY", MIXED_REWRITE_WORDS),
    (f"ls;<<EOF cat\nx\nEOF\ncd {ROOT} && ls", "DENY", OPAQUE_REASON_WORDS),
    (f"cat <<EOF\nx\nEOF\ncd {ROOT} && ls", "prompt", PROMPTS),
    (f"ls&&<<EOF cat\nx\nEOF\ncd {ROOT}; ls", "DENY", OPAQUE_REASON_WORDS),
    (f"cat <<EOF\nx\nEO\\\nF\ncd {ROOT} && ls\nEOF", "prompt", PROMPTS),
    ("cat <<EOF\nx\nEO\\\nF\ncd /tmp && ls\nEOF", "prompt", PROMPTS),
    (f"cd {ROOT} && cat $HOME/x", "DENY", VAR_REWRITE_WORDS),
    ("cd /tmp && ls ~", "DENY", TILDE_REWRITE_WORDS),
    (f"cd {ROOT} && grep -n \\# README.md", "DENY", MIXED_REWRITE_WORDS),
    (f"cd {ROOT} && grep $'#' README.md", "DENY", MIXED_REWRITE_WORDS),
    (f"cd {ROOT} && grep \\$'#' README.md", "DENY", MIXED_REWRITE_WORDS),
    (f"cd {ROOT} && grep $$'#' README.md", "DENY", VAR_REWRITE_WORDS),
    (f"cd {ROOT} && grep $'a\\\\' README.md", "DENY", MIXED_REWRITE_WORDS),
]
# The 15 rows of ASSIGN_DENY, all of them
ASSIGN_OUTSIDE_GRAMMAR = [
    ("X=/p; cat $X/f", "DENY", VAR_REWRITE_WORDS),
    ("X=/p; cat ${X}/f", "DENY", VAR_REWRITE_WORDS),
    ("export X=/p; ls $X", "DENY", VAR_REWRITE_WORDS),
    ("X=/p && cat $X/f", "DENY", VAR_REWRITE_WORDS),
    ("DIR=/tmp; sed -n 1p $DIR/f", "DENY", VAR_REWRITE_WORDS),
    ("X=/p | cat $X", "DENY", VAR_REWRITE_WORDS),
    (f"R={ROOT}; ls $R/src", "DENY", VAR_REWRITE_WORDS),
    (f"R={ROOT}\nls $R/src", "DENY", LINE_BREAK_REWRITE_WORDS),
    (f"R={ROOT}; sed -n 1,5p $R/README.md; grep -n x $R/src/a.py", "DENY", VAR_REWRITE_WORDS),
    (f"export R={ROOT}; cat ${{R}}/README.md", "DENY", VAR_REWRITE_WORDS),
    ('X="$(pwd)"; cat $X/f', "DENY", VAR_REWRITE_WORDS),
    ('X="`pwd`"; cat $X/f', "DENY", VAR_REWRITE_WORDS),
    ('X="a$(pwd)"; cat $X/f', "DENY", VAR_REWRITE_WORDS),
    ("a=(x)#b; X=/p; cat $X/f", "DENY", VAR_REWRITE_WORDS),
    ("cat <<EOF\nEO\\\nF\nX=/p; cat $X/f\nEOF", "prompt", PROMPTS),
]
# The rest, by the table each sat in. Every one of the first group was a prompt and is a deny
# that names a rewrite: a comment, a heredoc and a quote in doubt set no line aside any more
OTHER_OUTSIDE_GRAMMAR_MOVED = [
    # CHAINED_NOT_APPROVED (prompts; the eighth row is still one, and still there)
    (f"cd {ROOT} && ls a#b", "DENY", MIXED_REWRITE_WORDS),
    (f"cd {ROOT}/src && cat a#.py", "DENY", MIXED_REWRITE_WORDS),
    (f"ls # && cd {ROOT}", "DENY", MIXED_REWRITE_WORDS),
    (f"cd {ROOT} && grep $'\\'#' README.md", "DENY", MIXED_REWRITE_WORDS),
    (f"cd {ROOT} && grep $$$'\\'#' README.md", "DENY", VAR_REWRITE_WORDS),
    (f"cd {ROOT} && grep $'it\\'s' README.md", "DENY", MIXED_REWRITE_WORDS),
    (f"ls $$'a\\' ' # '; cd {ROOT}", "DENY", VAR_REWRITE_WORDS),
    # NOT_DENIED (prompts): the `cd` is behind a comment bash reads and is never run, and
    # the raw-text rewrite does not know it
    ("ls $'\\'' # '; cd src", "DENY", CHDIR_REWRITE_WORDS),
    ("echo $'\\'' # x' && cd src", "DENY", CHDIR_REWRITE_WORDS),
    ("ls $$'a\\' # b'; cd src", "DENY", VAR_REWRITE_WORDS),
    # ASSIGN_NOT_DENIED, UNREADABLE_NOT_DENIED, PROMPT, BASH_PARSED_PROMPT (prompts)
    ("ls src # X=/p; cat $X", "DENY", VAR_REWRITE_WORDS),
    ("grep $$'\\'#' README.md", "DENY", VAR_REWRITE_WORDS),
    ("ls src #x\nrm -rf src", "DENY", LINE_BREAK_REWRITE_WORDS),
    ("ls\necho $'\\'' \"", "DENY", LINE_BREAK_REWRITE_WORDS),
    # TORN_READING_NOT_DENIED (prompts)
    ("ls\necho '#", "DENY", LINE_BREAK_REWRITE_WORDS),
    ("cd /tmp && ls\necho '#", "DENY", LINE_BREAK_REWRITE_WORDS),
    ("rm -rf self '#", "DENY", UNREADABLE_REASON_WORDS),
    ("touch x '<<", "DENY", UNREADABLE_REASON_WORDS),
    # AUTHORING_NOT_DENIED (prompts)
    ("echo x > f # note", "DENY", AUTHORING_REWRITE_WORDS),
    ("cat > f <<'EOF' # c\nx\nEOF", "DENY", AUTHORING_REWRITE_WORDS),
    # AUTHORING_BEHIND_SHAPE_DENIES, where the own-assignment deny answered first
    ("X=/p; echo x > $X/f", "DENY", AUTHORING_REWRITE_WORDS),
    # TORN_READING_DENY, all nine: denied for a reading no reader could lex, and a prompt
    # now except for the one a line break sends back
    ("echo \"$(cat <<EOF\nx\nEOF )\" ; cd /tmp && ls\nEOF\n)\"", "prompt", PROMPTS),
    ("echo \"$(cat <<EOF\nx\nEOF )\"; X=/p; cat $X/f\nEOF\n)\"", "prompt", PROMPTS),
    ("ls # x\ncd /tmp && ls\necho '", "DENY", LINE_BREAK_REWRITE_WORDS),
    ("cat <<EOF\nx\nEOF\nX=/p; cat $X/f\necho \"", "prompt", PROMPTS),
    ("echo \"$(cat <<''\nx\n)\" ; cd /tmp && ls\n\n)\"", "prompt", PROMPTS),
    ("echo \"$(cat <<E'O'F\nx\"\nEOF\n)\" ; X=/p; cat $X/f", "prompt", PROMPTS),
    ("echo \"$(cat <<E-F\nx\nE-F\n)\"", "prompt", PROMPTS),
    ("cat <<EOF\nx\nEOF\necho \"$(grep \"don't\" f)\"", "prompt", PROMPTS),
    ("gh pr create --title t --body \"$(cat <<'EOF'\nEOF notes\nit's fine\nEOF\n)\"",
     "prompt", PROMPTS),
]
OUTSIDE_GRAMMAR_MOVED = (CHAINED_CD_OUTSIDE_GRAMMAR + ASSIGN_OUTSIDE_GRAMMAR
                         + OTHER_OUTSIDE_GRAMMAR_MOVED)
CHAINED_CD_OUTSIDE_COUNT = 23
ASSIGN_OUTSIDE_COUNT = 15

WT_CASES = [(f"cat {ROOT}/README.md", "prompt"), ("cat frontend/tests/x.spec.ts", "ALLOW"),
            (f"cd {ROOT}", "prompt"), (f"cd {ROOT} && ls", "DENY")]
PAYLOAD_CASES = [
    ({"tool_name": "Bash", "tool_input": {"command": "ls"}}, "prompt"),
    ({"tool_name": "Bash", "cwd": "/etc", "tool_input": {"command": "ls"}}, "prompt"),
    ({"tool_name": "Edit", "cwd": ROOT, "tool_input": {"command": "ls"}}, "prompt"),
    ({"tool_name": "Bash", "cwd": ROOT, "tool_input": {}}, "prompt"),
    ({"tool_name": "Bash", "cwd": ROOT, "tool_input": {"command": "ls"}}, "ALLOW"),
]

fails = 0


def group(name, pairs, judge):
    global fails
    wrong = [(c, got) for c, want in pairs for got in [judge(c)] if got != want]
    for c, got in wrong:
        print("  FAIL  %s: got %s for %r" % (name, got, str(c)[:100]))
    if not wrong:
        print("  ok    %s (%d cases)" % (name, len(pairs)))
    fails += len(wrong)


group("approves repo-confined reads and runs", [(c, "ALLOW") for c in ALLOW], run)
group("refuses every audited bypass", [(c, "prompt") for c in PROMPT], run)
group("approves the harness's own entry points", [(c, "ALLOW") for c in ENTRY_ALLOW], run_pinned)
group("refuses an entry point outside the tree or in a writing form",
      [(c, "prompt") for c in ENTRY_PROMPT], run_both)
group("still approves the runners' read forms and the pinned entry points",
      [(c, "ALLOW") for c in RUNNER_READ_ALLOW], run_pinned)
group("refuses every write form of ruff, mypy, pytest and report.py (F1-F7, F9)",
      [(c, "prompt") for c in RUNNER_WRITE_PROMPT], run_both)
group("hook-silent-allow-sweep: approves a location value, an entry point and a settings "
      "file at their real names", [(c, "ALLOW") for c in SWEEP_ALLOW], run_pinned)
group("hook-silent-allow-sweep: refuses a pattern location, the other analysis/ pin, a "
      "same-basename gate or check-plans, an undiscovered settings name",
      [(c, "prompt") for c in SWEEP_PROMPT], run)
group("hook-silent-allow-sweep: the vendored hook refuses this checkout's analysis/ (item 6)",
      [(c, "prompt") for c in SWEEP_VENDORED_PROMPT],
      lambda c: run(c, hook=HOOK_VENDORED))
group("approves the unchained rewrites", [(cw, "ALLOW") for cw in UNCHAINED_ALLOW],
      lambda cw: run(cw[0], cwd=cw[1]))
group("refuses an unchained escape", [(cw, "prompt") for cw in UNCHAINED_PROMPT],
      lambda cw: run(cw[0], cwd=cw[1]))
group("denies every chained cd", [(c, "DENY") for c in DENY], run)
group("does not deny cd that is not chained", NOT_DENIED, run)
group("never approves a chained cd the deny cannot judge",
      [(c, "prompt") for c in CHAINED_NOT_APPROVED], run)
group("approves a brace bash never expands", [(c, "ALLOW") for c in BRACE_ALLOW], run)
group("refuses brace bypasses", [(c, "prompt") for c in BRACE_PROMPT], run)
group("denies every ref-moving git shape", [(c, "DENY") for c in GIT_DENY], run)
group("does not deny read-only git or an unjudgeable line", GIT_NOT_DENIED, run)
group("denies what the audits found the git deny missing", [(c, "DENY") for c in GIT_AUDIT_DENY], run)
group("denies a push to main", [(c, "DENY") for c in GIT_PUSH_MAIN_DENY], run)
group("the push-to-main deny names LIFECYCLE rule 2 and feature-close.sh",
      [(c, "ok") for c in ["git push origin main", "git push --repo origin main"]],
      lambda c: deny_reason_ok(c, GIT_PUSH_MAIN_REASON_WORDS))
group("judges git by its subcommand behind the global location options",
      GIT_GLOBAL_OPTION_CASES, run)
if PLANT_LIVE:
    print("  ok    the planted git directory runs its commands under git (the rows below matter)")
else:
    print("  FAIL  the planted git directory ran nothing: the prompt rows prove nothing")
    fails += 1
group("a read-only git in a planted git directory prompts; the root and its worktree do not",
      [((c, cwd, root), want) for c, cwd, root, want in PLANTED_GITDIR_CASES],
      lambda t: run(t[0], cwd=t[1], root=t[2]))
group("does not deny an assignment nobody dereferences, or an env prefix",
      ASSIGN_NOT_DENIED, run)
group("deny names the fix", [(c, "ok") for c in [f"cd {ROOT} && ls"]], deny_reason_ok)
group("the git deny names LIFECYCLE rule 2 and both feature scripts",
      [(c, "ok") for c in ["git worktree add x", "git push --force"]],
      lambda c: deny_reason_ok(c, GIT_REASON_WORDS))
group("denies every shape the analysis cannot read",
      [(c, "DENY") for c in OPAQUE_DENY], run)
group("does not deny an exempt substitution, a cat heredoc, or a merely refused command",
      OPAQUE_NOT_DENIED, run)
group("the opaque deny names the rewrite",
      [(c, "ok") for c in ["python3 -c 'print(1)'", "python3 - <<'EOF'\nprint(1)\nEOF"]],
      lambda c: deny_reason_ok(c, OPAQUE_REASON_WORDS))
# A pipe into an interpreter is the same opaque deny, reason and all, with a redirect
# after it or without one (self/BACKLOG.md, raised by shell-write-rewrite)
group("a pipe into an interpreter gets the opaque reason, redirect or not",
      [(c, "ok") for c in ["ls | sh", "ls | sh > out", "ls |\nsh",
                           "cat <<'EOF' | python3\nprint(1)\nEOF",
                           "cat <<'EOF' | python3 > out\nprint(1)\nEOF"]],
      lambda c: deny_reason_ok(c, OPAQUE_REASON_WORDS))

# ── The three outcomes (design 2026-09-18) ───────────────────────────────────
# Each rewritable shape is denied with its own reason, and every reason names the member
# AS WRITTEN as well as the rewrite — a reason that named only the shape would leave a
# model with several commands on one line guessing which one to fix.
for label, cases, words in (
        ("a $NAME the shell expands", VAR_REWRITE, VAR_REWRITE_WORDS),
        ("a ~", TILDE_REWRITE, TILDE_REWRITE_WORDS),
        ("a brace group the expansion refuses", BRACE_REWRITE, BRACE_REWRITE_WORDS),
        ("a .. component in a path", PARENT_REWRITE, PARENT_REWRITE_WORDS),
        ("a relative or bare cd", CHDIR_REWRITE, CHDIR_REWRITE_WORDS),
        ("a line break outside a quote or a heredoc", LINE_BREAK_REWRITE,
         LINE_BREAK_REWRITE_WORDS),
        ("a sequence mixing approved members with one to ask about",
         MIXED_REWRITE, MIXED_REWRITE_WORDS),
        ("a sleep", SLEEP_REWRITE, SLEEP_REWRITE_WORDS)):
    group("denies %s with the rewrite" % label, [(c, "DENY") for c in cases], run)
    group("the reason for %s names the rewrite" % label, [(c, "ok") for c in cases],
          lambda c, w=words: deny_reason_ok(c, w))
# The member's own text, for the cases the design names one by one (§5). A member is
# quoted as written, so a line with several commands says which one is being refused.
group("the reason names the member as written",
      [((c, m), "ok") for c, m in [
          ("grep x $FILE", "grep x $FILE"), ("ls ~/x", "ls ~/x"),
          ("cat {a,{b,c}}", "cat {a,{b,c}}"), ("cat ../x", "cat ../x"),
          ("cd src", "cd src"), ("ls && sleep 60", "sleep 60"),
          ("grep x f && git commit -m m", "git commit -m m"),
          ("grep x f && git commit -m m", "grep x f")]],
      lambda cm: deny_reason_ok(cm[0], (cm[1],)))
# The mixed sequence names the approved member as approved and the other as one to run
# alone — the whole point of the rewrite is which command goes in which call.
group("the mixed sequence names the approved member and the one to run alone",
      [(c, "ok") for c in ["grep x f && git commit -m m"]],
      lambda c: deny_reason_ok(c, ("grep x f", "approved", "git commit -m m", "run alone")))
# ── The approval reads the simple line ───────────────────────────────────────
group("sends back a shape that was approved and is outside the simple line",
      [(c, "DENY") for c, _word, _words in GRAMMAR_REWRITE], run)
group("... with a reason naming the rewrite",
      [((c, words), "ok") for c, _word, words in GRAMMAR_REWRITE],
      lambda cw: deny_reason_ok(cw[0], cw[1]))
group("... and the word as written",
      [((c, word), "ok") for c, word, _words in GRAMMAR_REWRITE if word],
      lambda cw: deny_reason_ok(cw[0], ("`%s`" % cw[1],)))
group("the same shape on a line the hook would not approve keeps its prompt",
      GRAMMAR_NOT_REWRITTEN, run)
group("a comment that names a git command is denied with nothing of the lifecycle's",
      [(c, "ok") for c in ["ls src # git rebase main"]],
      lambda c: reason_lacks(c, GIT_REASON_WORDS))
group("never approves a line of the design's defect, its link planted, or `&`, a trailing `;`, `=name`",
      [(c, False) for c in DEFECT_NOT_APPROVED], lambda c: run(c) == "ALLOW")
group("the three planted-link lines prompt", [(c, "prompt") for c in DEFECT_PROMPT], run)
group("... and the same shapes naming a plain file are approved",
      [(c, "ALLOW") for c in DEFECT_CONTROLS], run)
group("a pattern is confined by every path it matches, absolute or hidden",
      [(c, "prompt") for c in PATTERN_PROMPT], run)
group("... and a pattern that stays inside, or a quoted one, is approved",
      [(c, "ALLOW") for c in PATTERN_ALLOW], run)
group("approves the three kinds of literal the reader reads exactly",
      [(c, "ALLOW") for c in NEWLY_APPROVABLE], run)
group("... each still subject to the per-command rules", NEWLY_APPROVABLE_STILL_JUDGED, run)
group("keeps refusing what today's rules refuse by how a word was written",
      [(c, "prompt") for c in WRITTEN_PROMPT], run)
# ASK prints nothing, as it always did: no `ask` decision, no JSON, no reason.
group("the read-and-unsafe class prints nothing", [(c, "prompt") for c in ASK_CASES], run)

# ── A file authored through the shell ────────────────────────────────────────
group("denies a file authored through the shell",
      [(c, "DENY") for c in AUTHORING_REWRITE], run)
group("the reason for a shell-authored file names the Write and Edit tools and why",
      [(c, "ok") for c in AUTHORING_REWRITE],
      lambda c: deny_reason_ok(c, AUTHORING_REWRITE_WORDS))
group("the shell-authored file's reason names the member as written",
      [((c, m), "ok") for c, m in AUTHORING_MEMBER_CASES],
      lambda cm: deny_reason_ok(cm[0], (cm[1],)))
group("captured output, the commit heredoc, quotes, non-file targets and other writes "
      "are not a shell-authored file", AUTHORING_NOT_DENIED, run)


# Judged BEFORE the opaque shapes: `tee f <<'EOF'` was the opaque deny on main (a heredoc
# into something other than `cat`), and its rewrite is the Write tool, not a script in the
# scratchpad. A heredoc into an interpreter is still the opaque deny, output file or not.
group("a literal-fed tee gets the Write/Edit reason, not the scratchpad one",
      [(c, "ok") for c in ["tee f <<'EOF'\nbody\nEOF", "tee f <<< 'x'"]],
      lambda c: reason_lacks(c, ("scratchpad",)))
group("a heredoc into an interpreter is still the opaque deny, output file or not",
      [(c, "ok") for c in ["python3 - <<EOF > f\nprint(1)\nEOF",
                           "python3 <<'EOF' >> out.txt\nprint(1)\nEOF"]],
      lambda c: deny_reason_ok(c, OPAQUE_REASON_WORDS))
# The shape denies in main() still run first: a line in the grammar that is one of them
# AND authors a file gets that shape's reason, not the Write/Edit one ("never see" is only
# in SHELL_AUTHORING_REWRITE_REASON). The own-assignment row that stood beside this one is
# in OTHER_OUTSIDE_GRAMMAR_MOVED: that deny is gone, and the line is a shell-authored file
AUTHORING_BEHIND_SHAPE_DENIES = [
    (f"cd {ROOT} && echo x > f", ("cd", "own", "absolute")),
]


def shape_deny_wins(case):
    cmd, words = case
    got = deny_reason_ok(cmd, words)
    return got if got != "ok" else reason_lacks(cmd, ("never see",))


group("the chained-cd deny still wins over a shell-authored file",
      [(cw, "ok") for cw in AUTHORING_BEHIND_SHAPE_DENIES], shape_deny_wins)

# The replay the design's claim rests on: every command in the fixture, with the verdict
# it says. REWRITE and the three older shape denies are both a `deny` decision to a
# caller — the fixture tells them apart, and asserts the reason each carries.
with open(REPLAY_FIXTURE) as handle:
    REPLAY = json.load(handle)["records"]
REPLAY_DECISION = {"ALLOW": "ALLOW", "REWRITE": "DENY", "DENY": "DENY", "ASK": "prompt"}
group("replays the 2026-09-18 commands with the design's verdicts",
      [(r["command"], REPLAY_DECISION[r["verdict"]]) for r in REPLAY], run)
group("every replayed deny carries its reason",
      [(r["command"], "ok") for r in REPLAY if r["reason_contains"]],
      lambda c: deny_reason_ok(c, (
          [r["reason_contains"] for r in REPLAY if r["command"] == c][0],)))
group("the replay covers at least the 24 commands the design counted",
      [(len(REPLAY) >= 24, True)], lambda n: n)

group("denies a line that does not tokenize", [(c, "DENY") for c in UNREADABLE_DENY], run)
group("does not judge an unbalanced quote inside a heredoc body or behind a #",
      UNREADABLE_NOT_DENIED, run)
# round 6 moved the two rows of these reason groups that name git (`git rebase 'main`, and
# `git push -f origin y⏎echo '` below) to the git deny: the same DENY, a reason that names
# the lifecycle instead of the quote, and no decay. Both are asserted in the round's own
# groups; `ls 'src` stands where `git rebase 'main` stood
group("the unreadable deny names the quote",
      [(c, "ok") for c in ["cat 'x", "ls 'src"]],
      lambda c: deny_reason_ok(c, UNREADABLE_REASON_WORDS))
group("outside the grammar, a line that names no git gets the verdict layer: each moved row "
      "at its new verdict",
      [(c, want) for c, want, _words in OUTSIDE_GRAMMAR_MOVED], run)
group("... each row is outside the grammar and names no git",
      [(c, (True, False)) for c, _want, _words in OUTSIDE_GRAMMAR_MOVED],
      lambda c: (outside_grammar(c), names_git(c)))
group("... each deny with the reason that names its rewrite",
      [((c, words), "ok") for c, want, words in OUTSIDE_GRAMMAR_MOVED if want == "DENY"],
      lambda cw: deny_reason_ok(cw[0], cw[1]))
group("... every row is a deny with its words or a prompt with none",
      [((want, words is PROMPTS), True) for _c, want, words in OUTSIDE_GRAMMAR_MOVED],
      lambda pair: pair in (("DENY", False), ("prompt", True)))
group("... and the design's 38 are all there: 23 chained cds and 15 own assignments",
      [((len(CHAINED_CD_OUTSIDE_GRAMMAR), len(ASSIGN_OUTSIDE_GRAMMAR)),
        (CHAINED_CD_OUTSIDE_COUNT, ASSIGN_OUTSIDE_COUNT))], lambda counts: counts)
group("outside the grammar, a line that names git is denied whole",
      [(c, "DENY") for c in GIT_OUTSIDE_GRAMMAR_DENY], run)
group("... each row is outside the grammar and names git",
      [(c, (True, True)) for c in GIT_OUTSIDE_GRAMMAR_DENY],
      lambda c: (outside_grammar(c), names_git(c)))
group("... with a reason that says the line is outside and names the rewrites, and nothing of "
      "the lifecycle's",
      [(c, "ok") for c in GIT_OUTSIDE_GRAMMAR_DENY],
      lambda c: deny_reason_ok(c, GIT_OUTSIDE_GRAMMAR_REASON_WORDS) if deny_reason_ok(
          c, GIT_OUTSIDE_GRAMMAR_REASON_WORDS) != "ok" else reason_lacks(c, GIT_REASON_WORDS))
group("... and the condition that put it outside, with the word it stopped at",
      [(cw, "ok") for cw in GIT_OUTSIDE_CONDITION_CASES],
      lambda cw: deny_reason_ok(cw[0], cw[1]))
group("in the grammar, the git table judges the words bash runs: behind a prefix or a wrapper, "
      "a pattern location, an abbreviated option, a short cluster",
      [(c, "DENY") for c in GIT_GRAMMAR_DENY], run)
group("... each row is in the grammar, and denied with the git deny's reason",
      [(c, (False, "ok")) for c in GIT_GRAMMAR_DENY],
      lambda c: (outside_grammar(c), deny_reason_ok(c, GIT_REASON_WORDS)))
group("... and a quoted git, a read-only prefix or a cluster with no branch letter is what it was",
      GIT_GRAMMAR_NOT_DENIED, run)
group("no line outside the grammar is approved, one row per class the reader refuses",
      [(c, (True, False)) for c in OUTSIDE_GRAMMAR_NOT_APPROVED],
      lambda c: (outside_grammar(c), run(c) == "ALLOW"))
group("... and every condition the reader defines has its row",
      [(sorted(set(READER.CONDITIONS) - {READER.refusal(c) for c in OUTSIDE_GRAMMAR_NOT_APPROVED}
                   - CONDITIONS_NO_LINE_REACHES), [])], lambda missing: missing)
group("does not deny the usual message, a reading that tokenizes or one the walk did not build",
      TORN_READING_NOT_DENIED, run)
group("worktree session stays in its tree", WT_CASES, lambda c: run(c, cwd=WT, root=WT))
group("payload without cwd, outside cwd, or other tool approves nothing", PAYLOAD_CASES,
      lambda p: decide(p))
group("no CLAUDE_PROJECT_DIR approves nothing",
      [({"tool_name": "Bash", "cwd": ROOT, "tool_input": {"command": "ls"}}, "prompt")],
      lambda p: decide(p, env_root=False))
# A deny needs neither root nor cwd: the shape is wrong wherever it runs
group("both denies fire without a root or a cwd",
      [({"tool_name": "Bash", "tool_input": {"command": "git worktree add x"}}, "DENY"),
       ({"tool_name": "Bash", "tool_input": {"command": f"cd {ROOT} && ls"}}, "DENY")],
      lambda p: decide(p, env_root=False))
# The real process (self/features/gate-speed/): every case above ran in a forked child of a
# server holding the hook loaded; these run the hook exactly as Claude Code does as well — a
# fresh process, the JSON on stdin, the decision on stdout — under both hooks, and the two
# paths must print the same thing, so the fork cannot drift from the real one unseen
E2E_CASES = ["ls src", f"cd {ROOT} && ls", "git reset --hard", "rm -rf src", "cat $X", "git status",
             "cat ~/x", "python3 - <<'EOF'\nprint(1)\nEOF", "cat agentTooling/analysis/report.py"]
group("the forked driver answers what the real process does (exit code and stdout)",
      [((h, c), None) for h in (HOOK, HOOK_VENDORED) for c in E2E_CASES],
      lambda hc: hook_driver.parity(hc[0], json.dumps(
          {"tool_name": "Bash", "cwd": ROOT, "tool_input": {"command": hc[1]}}), hook_env()))
sys.exit(1 if fails else 0)
PY
pass_rc=$?
if (( pass_rc != 0 )); then rc=1; fi
done
if (( rc == 0 )); then echo "allow-repo-commands: all checks passed"; else echo "allow-repo-commands: FAILED"; fi
exit "$rc"
