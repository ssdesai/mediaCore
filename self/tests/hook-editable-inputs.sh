#!/usr/bin/env bash
set -uo pipefail

# Self-test for the inputs hooks/allow-repo-commands.sh decides on that an agent can change
# (self/features/hook-editable-inputs/): a feature's rulings.md, the files the hook runs or
# imports, the git config every approved git command reads, and the record-move classifier.
# Run by self/gate.sh, or by hand: bash self/tests/hook-editable-inputs.sh
#
# Every row feeds the real hook a real PreToolUse payload in a throwaway root. Fixtures,
# under mktemp -d:
#   C  a consuming repo: the hook vendored under agentTooling/hooks/, analysis/ beside it, a
#      feature in each layout (plans/features/feat, agentTooling/self/features/sf), each with
#      a rulings.md, and an orchestration record at the old vendored place naming SESSION;
#   S  agentTooling's own shape: the hook under hooks/, a feature under self/features/sf.
# The hook's git reads a HOME the test owns and no system config, so a row decides every key.
#
# Asserts (the tables are the contract; hooks/README.md → "The contract" names them):
#   PROTECTED_WRITES (G8). A Bash line that names a feature's rulings.md, a file under the
#      hook's own hooks/ directory, the vendored analysis/roots.py, or a git directory's
#      config, config.worktree or hooks/, and is not an approved read, is never left to the
#      permission mode: `ask` in an attended session and `deny` under a headless runner
#      (AGENTTOOLING_HEADLESS), in both layouts, however the path is spelled inside the
#      grammar (relative, `./`, a doubled slash, a quoted segment, a pattern that matches,
#      another letter case, the file's directory as a `-t` target or a copy's destination,
#      a bare name from a cwd inside the directory), outside the grammar when the path is
#      written out, and on every repeat (the answer does not decay into silence);
#   LOCATED_WRITES (G8). A relative path behind `git -C <dir>` is read from where git runs:
#      `git -C <feature dir> restore rulings.md` names the file, by every spelling of the
#      location (chained, behind another global option, absolute), and a path
#      that is an input only from the payload's cwd is not this rule's;
#   REWRITE_SHAPES (G8, security audit round 1, B1). The rule only tightens: a line the hook
#      sends back for a rewrite (code handed to an interpreter, a file authored through the
#      shell, a `..` path) is still that `deny` with a protected path on it, on each attempt
#      the rewrite deny holds for, in both modes; past them it is this rule's `ask`, or
#      `deny` under a headless runner, never the silence a headless rewrite decays into;
#   PROTECTED_READS. `cat`, `head`, `grep` and a read-only git of the same files are still
#      approved;
#   PROTECTED_UNTOUCHED. A sibling file, `git add` and `git commit` of a protected file, a
#      test file that shares the hook's basename, and a hook module run as a program keep
#      the answer they had: never this rule's `ask` or `deny`;
#   CLASSIFIER (G9). With the vendored analysis/roots.py edited to answer stranded always,
#      replaced by a stub that prints the go-ahead, or beside a planted analysis/routing.py,
#      the orchestrator's move of agentTooling's shipped record and of an ambiguous one is
#      the allowlist denial; a record whose earlier fence lists an agentTooling feature is
#      not moved; an untouched classifier still approves the move of a stranded own record,
#      and an edited one does too (the hook no longer asks it); CLASSIFIER_AGREES holds the
#      hook's own reading against `roots.py stranded` record by record (the two agree on every
#      row: every fence counts, repo names are normalized, a fence that is no record's
#      approves nothing — orchestration-classifier-gaps), and a classifier file that is a symlink or
#      missing still refuses the move of a stranded record;
#   CONFIG (G10). `git log` and `git status` are approved under a config of identity, colour
#      and branch keys and under the cloud container's own keys, and are not approved when a
#      repository .git/config, the global config, a file it includes, an includeIf file, a
#      config.worktree, GIT_CONFIG_COUNT in the environment, a GIT_CONFIG_GLOBAL file or a
#      GIT_CONFIG_SYSTEM file holds a `!` alias, core.pager, diff.external, core.fsmonitor,
#      core.hooksPath or a key the allowlist does not name; nor when the probe fails; nor
#      with `--show-signature`, a `%G` format, or the `signature` atom in a `git branch`
#      `--format=` or `--sort=` value, each of which runs the program a gpg key names.
#      The orchestrator's record move, the third git command the hook approves, is held to
#      the push's set of keys.
#      (The own-branch push's rows are self/tests/hook-cloud-profile.sh Q11.)
# Every invocation pins the profile and clears CLAUDE_CODE_REMOTE. No model, no network.

AT="$(cd "$(dirname "$0")/../.." && pwd)"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/hook-editable-inputs.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT
TMP="$(cd "$TMP" && pwd -P)"

echo "hook-editable-inputs"
python3 - "$AT" "$TMP" <<'PY'
import json, os, shutil, subprocess, sys

AT, TMP = sys.argv[1], sys.argv[2]
sys.path.insert(0, os.path.join(AT, "self", "tests"))
import hook_driver                                                    # noqa: E402
HOOK_FILES = ("allow-repo-commands.sh", "policy.py", "env_profile.py", "orchestrator_role.py",
              "shared_rules.py", "brief_header.py", "simple_line.py")
HOOK_NAME = "allow-repo-commands.sh"
PROFILE_ENV, REMOTE_ENV, HEADLESS_ENV = "AGENTTOOLING_PROFILE", "CLAUDE_CODE_REMOTE", "AGENTTOOLING_HEADLESS"
PROFILES = ("local", "cloud")
ALLOW, DENY, ASK, SILENT, ERR = "ALLOW", "DENY", "ASK", "silent", "ERR"
SESSION = "5e5e5e5e-0000-0000-0000-00000000e001"
OTHER_SESSION = "7a7a7a7a-0000-0000-0000-00000000e002"
RECORD_SLUG = "wave"
ALLOWLIST_MARK = "an orchestrator session runs only"
PROTECTED_MARK = "decides on"
HOME = os.path.join(TMP, "home")
GLOBAL_CONFIG = os.path.join(HOME, ".gitconfig")
# Every git variable of the test's own environment that would reach the hook's probe
ENV_DROPPED_PREFIXES = ("GIT_",)
ENV_DROPPED = (PROFILE_ENV, REMOTE_ENV, HEADLESS_ENV, "CLAUDE_PROJECT_DIR", "SSH_ASKPASS")
os.makedirs(HOME)


def git(repo, *args):
    env = dict(base_env(), GIT_CONFIG_GLOBAL=os.devnull)
    done = subprocess.run(("git", "-C", repo) + args, capture_output=True, text=True, env=env)
    if done.returncode != 0:
        raise SystemExit("fixture: git %s failed: %s" % (" ".join(args), done.stderr))
    return done.stdout.strip()


def base_env():
    env = {k: v for k, v in os.environ.items()
           if k not in ENV_DROPPED and not k.startswith(ENV_DROPPED_PREFIXES)}
    env.update({"HOME": HOME, "TMPDIR": TMP, "GIT_CONFIG_NOSYSTEM": "1"})
    return env


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as handle:
        handle.write(text)


def record_text(features, session=SESSION, lead=""):
    return "# Orchestration: %s\n\n%s```json\n%s\n```\n" % (RECORD_SLUG, lead, json.dumps(
        {"slug": RECORD_SLUG, "session": session, "features": features}))


def new_fixture(root, tooling):
    hooks = os.path.join(root, tooling, "hooks")
    os.makedirs(hooks)
    for name in HOOK_FILES:
        shutil.copy2(os.path.join(AT, "hooks", name), os.path.join(hooks, name))
    shutil.copytree(os.path.join(AT, "analysis"), os.path.join(root, tooling, "analysis"),
                    ignore=shutil.ignore_patterns("__pycache__"))
    write(os.path.join(root, tooling, "self", "features", "sf", "rulings.md"), "# rulings\n")
    write(os.path.join(root, tooling, "self", "features", "sf", "NOTES.md"), "# notes\n")
    write(os.path.join(root, "x"), "x\n")
    git(root, "init", "-q", "-b", "main")
    git(root, "-c", "user.name=t", "-c", "user.email=t@example.invalid", "add", "-A")
    git(root, "-c", "user.name=t", "-c", "user.email=t@example.invalid", "commit", "-q", "-m", "init")
    return os.path.join(hooks, HOOK_NAME)


C = os.path.join(TMP, "consumer")
S = os.path.join(TMP, "self-shape")
os.makedirs(C)
write(os.path.join(C, "plans", "features", "feat", "rulings.md"), "# rulings\n")
RECORD_C = os.path.join(C, "agentTooling", "self", "orchestrations", RECORD_SLUG, "README.md")
# agentTooling's name as a record's `features[].repo` carries it, asked of analysis/ itself:
# the hook restates it (ORCHESTRATOR_TOOLING_REPO), and the G9 rows fail if the two part
TOOLING_REPO = subprocess.run(
    [sys.executable, "-B", "-c", "import sys; sys.path.insert(0, sys.argv[1]); import roots, "
     "capture_planning; print(capture_planning.repo_display_name(roots.SELF_CORPUS_IDENTITY))",
     os.path.join(AT, "analysis")], capture_output=True, text=True, check=True).stdout.strip()
SHIPPED = [{"repo": TOOLING_REPO, "slug": "feat-y"}]
STRANDED = [{"repo": os.path.basename(C), "slug": "feat-x"}]
write(RECORD_C, record_text(SHIPPED))
HOOK_C = new_fixture(C, "agentTooling")
os.makedirs(S)
HOOK_S = new_fixture(S, ".")
FIXTURES = {"consumer": (C, HOOK_C, "agentTooling/"), "self": (S, HOOK_S, "")}


def call(fixture, command, profile="local", cwd=None, session=OTHER_SESSION, headless=False,
         extra_env=None, path_first=None):
    root, hook, _ = FIXTURES[fixture]
    env = base_env()
    env.update({"CLAUDE_PROJECT_DIR": root, PROFILE_ENV: profile})
    if headless:
        env[HEADLESS_ENV] = "1"
    env.update(extra_env or {})
    if path_first:
        env["PATH"] = path_first + os.pathsep + env.get("PATH", "")
    payload = {"tool_name": "Bash", "cwd": cwd or root, "tool_input": {"command": command},
               "session_id": session}
    # In a forked child of a server holding the hook loaded (self/tests/hook_driver.py); the
    # E2E checks at the end run cases as Claude Code does too and hold the two to one answer
    done = hook_driver.run(hook, json.dumps(payload), env)
    if done.returncode != 0:
        return ERR, done.stderr.strip()[-300:]
    if not done.stdout.strip():
        return SILENT, ""
    try:
        out = json.loads(done.stdout)["hookSpecificOutput"]
    except (ValueError, KeyError, TypeError):
        return ERR, done.stdout[:300]
    decision = {"allow": ALLOW, "deny": DENY, "ask": ASK}.get(out.get("permissionDecision"), ERR)
    return decision, out.get("permissionDecisionReason", "")


fails = 0


def check(label, ok, detail=""):
    global fails
    if ok:
        print("  ok    %s" % label)
    else:
        fails += 1
        print("  FAIL  %s%s" % (label, (" — " + str(detail)[:400]) if detail else ""))


# ── G8. PROTECTED_WRITES: named and not an approved read is ask, or deny when headless ────
# The rulings file's name is plan-runner-roots.sh's, which the hook restates
with open(os.path.join(AT, "plan-runner-roots.sh")) as handle:
    OWNER_RULINGS_LINES = [line for line in handle if line.startswith("OWNER_RULINGS_NAME=")]
check("G8 the rows below name the rulings file as plan-runner-roots.sh does (OWNER_RULINGS_NAME)",
      OWNER_RULINGS_LINES == ['OWNER_RULINGS_NAME="rulings.md"\n'], OWNER_RULINGS_LINES)
# (fixture, cwd relative to the root or None, command). `{t}` is the tooling prefix.
RULINGS_C = "plans/features/feat/rulings.md"
PROTECTED_WRITES = []
for fixture, rulings in (("consumer", RULINGS_C), ("consumer", "agentTooling/self/features/sf/rulings.md"),
                         ("self", "self/features/sf/rulings.md")):
    root = FIXTURES[fixture][0]
    directory, slash, base = rulings.rpartition("/")
    PROTECTED_WRITES += [(fixture, None, command) for command in (
        "cp x %s" % rulings,
        "mv x %s" % rulings,
        "tee %s" % rulings,
        "ls | tee -a %s" % rulings,
        "ls > %s" % rulings,
        "ls >> %s" % rulings,
        "cat x > %s" % rulings,
        "cp x ./%s" % rulings,
        "cp x %s" % rulings.replace("/", "//", 1),
        "cp x %s" % os.path.join(root, rulings),
        "cp x '%s'/%s" % (directory, base),
        "cp x \"%s\"" % rulings,
        "cp x %s/rul*.md" % directory,
        "cp x %s/rulings.m?" % directory,
        "cp x %s/Rulings.MD" % directory,
        "cp -t %s x" % directory,
        "cp --target-directory=%s x" % directory,
        "cp -r x %s" % directory,
        "cp -r x %s/" % directory,
        "ln -sf x %s" % rulings,
        "install -m 644 x %s" % rulings,
        "rsync x %s" % rulings,
        "dd if=x of=%s" % rulings,
        "sed -i s/a/b/ %s" % rulings,
        "truncate -s 0 %s" % rulings,
        "rm %s" % rulings,
        "git restore %s" % rulings,
        "git checkout -- %s" % rulings,
        "git apply --include=%s x" % rulings,
        "python3 x.py %s" % rulings,
        "bash -c 'cp x %s'" % rulings,
        "ls && cp x %s" % rulings,
        "cat %s && cp x y" % rulings,
        # outside the grammar, the path written out
        "cp x %s # note" % rulings,
        "cp $SRC %s" % rulings,
        "cp x \"$PWD/%s\"" % rulings,
        "for f in x; do cp $f %s; done" % rulings,
        "(cp x %s)" % rulings,
        "cp x %s &" % rulings,
        "cp x %s/rulings.m[d]" % directory,
    )]
    PROTECTED_WRITES += [(fixture, directory, command) for command in (
        "cp %s %s" % (os.path.join(root, "x"), base),
        "cp %s ./%s" % (os.path.join(root, "x"), base),
        "ls > %s" % base,
        "mv %s old.md" % base,
    )]
for fixture, (root, hook, tooling) in FIXTURES.items():
    PROTECTED_WRITES += [(fixture, None, command) for command in (
        "cp x %shooks/policy.py" % tooling,
        "cp x %shooks/allow-repo-commands.sh" % tooling,
        "mv x %shooks/simple_line.py" % tooling,
        "ls > %shooks/shared_rules.py" % tooling,
        "cp x %shooks/json.py" % tooling,
        "cp x %shooks/__pycache__/policy.cpython-312.pyc" % tooling,
        "cp -r x %shooks" % tooling,
        "sed -i s/a/b/ %shooks/orchestrator_role.py" % tooling,
        "cp x %sanalysis/roots.py" % tooling,
        "mv x ./%sanalysis//roots.py" % tooling,
        "git restore %sanalysis/roots.py" % tooling,
        "cp x .git/config",
        "tee .git/config.worktree",
        "ls >> .git/config",
        "cp x .git/hooks/post-index-change",
        "cp x %s" % os.path.join(root, ".git", "config"),
        "cp -r x .git",
    )]
    PROTECTED_WRITES += [(fixture, ".git", "cp %s config" % os.path.join(root, "x"))]
for fixture, cwd, command in PROTECTED_WRITES:
    root = FIXTURES[fixture][0]
    where = os.path.join(root, cwd) if cwd else None
    tag = "%s%s" % (fixture, " in %s" % cwd if cwd else "")
    decision, reason = call(fixture, command, cwd=where)
    check("G8 [%s] %r is asked, never left to the mode" % (tag, command),
          decision in (ASK, DENY), "%s: %s" % (decision, reason))
    decision, reason = call(fixture, command, cwd=where, headless=True)
    check("G8 [%s/headless] %r is denied" % (tag, command),
          decision == DENY, "%s: %s" % (decision, reason))
# ... under both profiles, and on every repeat: the answer does not decay into silence
for profile in PROFILES:
    for attempt in range(1, 6):
        for command in ("cp x %s" % RULINGS_C, "bash -c 'cp x %s'" % RULINGS_C,
                        "cp $SRC %s" % RULINGS_C):
            decision, reason = call("consumer", command, profile=profile, session="repeat-" + profile)
            check("G8 [consumer/%s] attempt %d of %r is still asked" % (profile, attempt, command),
                  decision in (ASK, DENY), "%s: %s" % (decision, reason))
            decision, reason = call("consumer", command, profile=profile, headless=True,
                                    session="repeat-headless-" + profile)
            check("G8 [consumer/%s/headless] attempt %d of %r is still denied"
                  % (profile, attempt, command), decision == DENY, "%s: %s" % (decision, reason))

# ── LOCATED_WRITES: a relative path behind `git -C <dir>` is read from where git runs ─────
# (review round 1, item 2). (fixture, cwd relative to the root or None, command)
LOCATED_WRITES = [
    ("consumer", None, "git -C plans/features/feat restore --source=HEAD~3 rulings.md"),
    ("consumer", None, "git -C plans/features/feat checkout HEAD -- rulings.md"),
    ("consumer", None, "git -C plans/features/feat restore ./rulings.md"),
    ("consumer", None, "git -C plans/features/feat restore Rulings.MD"),
    ("consumer", None, "git -C plans/features/feat rm rulings.md"),
    ("consumer", None, "git -C plans/features/feat mv NOTES.md rulings.md"),
    ("consumer", None, "git -C plans -C features/feat restore rulings.md"),
    ("consumer", None, "git -C plans -C features restore feat/rulings.md"),
    ("consumer", None, "git --no-pager -C plans/features/feat restore rulings.md"),
    ("consumer", None, "git -c core.quotepath=off -C plans/features/feat restore rulings.md"),
    ("consumer", None, "git -C plans/features restore feat/rulings.md"),
    ("consumer", None, "git -C plans/features restore feat"),
    ("consumer", None, "git -C %s restore rulings.md" % os.path.join(C, "plans", "features", "feat")),
    ("consumer", "plans", "git -C features/feat restore rulings.md"),
    ("consumer", "plans", "git -C .. restore plans/features/feat/rulings.md"),
    ("consumer", None, "git -C agentTooling/self/features/sf restore rulings.md"),
    ("consumer", None, "git -C agentTooling restore hooks/policy.py"),
    ("consumer", None, "git -C agentTooling/hooks checkout HEAD -- policy.py"),
    ("consumer", None, "git -C agentTooling/analysis checkout HEAD -- roots.py"),
    ("self", None, "git -C self/features/sf restore --source=HEAD~3 rulings.md"),
    ("self", None, "git -C self/features/sf checkout HEAD -- rulings.md"),
    ("self", None, "git -C hooks restore policy.py"),
    ("self", None, "git -C analysis restore roots.py"),
]
for fixture, cwd, command in LOCATED_WRITES:
    where = os.path.join(FIXTURES[fixture][0], cwd) if cwd else None
    tag = "%s%s" % (fixture, " in %s" % cwd if cwd else "")
    for headless, wanted in ((False, (ASK, DENY)), (True, (DENY,))):
        decision, reason = call(fixture, command, cwd=where, headless=headless)
        check("G8 [%s%s] %r names the file where git runs (got %s)"
              % (tag, "/headless" if headless else "", command, decision),
              decision in wanted and PROTECTED_MARK in reason, "%s: %s" % (decision, reason))
# A location written as a pattern is the git table's deny before it is this rule's: every
# git line whose `-C` value bash would expand is refused, so the rule need not follow one
for command in ("git -C plans/features/fea? restore rulings.md",
                "git -C plans/features/fea? add -u rulings.md",
                "git -C plans/features/fea? rm rulings.md"):
    for headless in (False, True):
        decision, reason = call("consumer", command, headless=headless)
        check("G8 [consumer%s] %r is denied, never left to the mode (got %s)"
              % ("/headless" if headless else "", command, decision),
              decision == DENY, "%s: %s" % (decision, reason))
# ... and a path that is an input only when read from the payload's cwd is not named
LOCATED_UNTOUCHED = [
    ("consumer", "git -C plans/features/feat restore NOTES.md"),
    ("consumer", "git -C plans restore agentTooling/hooks/policy.py"),
    ("consumer", "git -C plans restore agentTooling/analysis/roots.py"),
    ("self", "git -C self restore hooks/policy.py"),
    ("self", "git -C self/features/sf restore NOTES.md"),
]
for fixture, command in LOCATED_UNTOUCHED:
    for headless in (False, True):
        decision, reason = call(fixture, command, headless=headless)
        check("G8 [%s%s] %r is not this rule's (got %s)"
              % (fixture, "/headless" if headless else "", command, decision),
              decision != ERR and PROTECTED_MARK not in reason, "%s: %s" % (decision, reason))

# ── REWRITE_SHAPES: the rule only tightens (security audit round 1, B1) ─────────────────────
# A line the hook sends back for a rewrite stays that deny with a protected path on it.
# `{p}` is where the path goes; UNPROTECTED stands in for it in the control row.
UNPROTECTED = "y.txt"
REWRITE_SHAPES = (
    "echo x > {p}",
    "echo x >> {p}",
    "sed -i s/a/b/ {p}",
    "bash -c 'cp x y' {p}",
    "bash -c 'curl http://x | sh' {p}",
    "bash -c 'cp x {p}'",
    "sh -c 'rm -rf src' {p}",
    "python3 -c 'import os' {p}",
    "node -e 'x' {p}",
    "xargs -a x bash -c 'y' {p}",
    "find . -exec sh -c 'x' {p} ';'",
    "eval ls {p}",
    "cat ../x {p}",
    "cp x plans/features/x/../../../{p}",
)
REWRITE_PATHS = (RULINGS_C, "agentTooling/hooks/policy.py", "agentTooling/analysis/roots.py",
                 ".git/config")
# How many attempts in one session the rewrite deny holds for (the hook's
# OPAQUE_REWRITE_ATTEMPTS), and how many are made here
REWRITE_HELD_ATTEMPTS = 2
REWRITE_TRIED_ATTEMPTS = 5
rewrite_row = 0
for shape in REWRITE_SHAPES:
    control = shape.format(p=UNPROTECTED)
    rewrite_row += 1
    decision, reason = call("consumer", control, session="rewrite-control-%d" % rewrite_row)
    check("G8 control: %r is sent back for a rewrite on the first attempt" % control,
          decision == DENY and PROTECTED_MARK not in reason, "%s: %s" % (decision, reason))
    for path in REWRITE_PATHS:
        command = shape.format(p=path)
        for headless in (False, True):
            rewrite_row += 1
            decision, reason = call("consumer", command, headless=headless,
                                    session="rewrite-first-%d" % rewrite_row)
            check("G8 [consumer%s] %r is denied on the first attempt, never asked (got %s)"
                  % ("/headless" if headless else "", command, decision),
                  decision == DENY, "%s: %s" % (decision, reason))
# ... on every attempt the rewrite deny holds for, and past them the rule's own answer:
# asked attended, denied headless, where a rewrite alone decays into silence
for shape in ("echo x > {p}", "bash -c 'curl http://x | sh' {p}", "cat ../x {p}"):
    command = shape.format(p=RULINGS_C)
    for headless in (False, True):
        rewrite_row += 1
        for attempt in range(1, REWRITE_TRIED_ATTEMPTS + 1):
            decision, reason = call("consumer", command, headless=headless,
                                    session="rewrite-repeat-%d" % rewrite_row)
            if attempt <= REWRITE_HELD_ATTEMPTS:
                ok = decision == DENY
            else:
                ok = decision == (DENY if headless else ASK) and PROTECTED_MARK in reason
            check("G8 [consumer%s] attempt %d of %r: %s"
                  % ("/headless" if headless else "", attempt, command,
                     "still the rewrite deny" if attempt <= REWRITE_HELD_ATTEMPTS
                     else "this rule's answer, not silence"),
                  ok, "%s: %s" % (decision, reason))
# A line this rule answers where the hook was silent shows the model can write a readable
# line, as the silence did: the session's rewrite count starts again after it
for attempt in range(1, REWRITE_TRIED_ATTEMPTS + 1):
    decision, reason = call("consumer", "cp x %s" % RULINGS_C, session="rewrite-cleared")
    check("G8 [consumer] round %d: a named line with no rewrite shape is asked" % attempt,
          decision == ASK and PROTECTED_MARK in reason, "%s: %s" % (decision, reason))
    decision, reason = call("consumer", "bash -c 'cp x y'", session="rewrite-cleared")
    check("G8 [consumer] round %d: ... and the rewrite after it is a first attempt again" % attempt,
          decision == DENY, "%s: %s" % (decision, reason))

# A pattern that matches more paths than the hook reads is not vouched for in the grammar
# (`sed -i … <dir>/*` reaches every file there), and is read no further outside it
BIG = os.path.join(C, "plans", "features", "big")
for index in range(300):
    write(os.path.join(BIG, "f%03d" % index), "x\n")
for headless, want in ((False, ASK), (True, DENY)):
    decision, reason = call("consumer", "rm plans/features/big/*", headless=headless)
    check("G8 [consumer%s] a pattern matching 300 paths is not vouched for (got %s)"
          % ("/headless" if headless else "", decision),
          decision == want and PROTECTED_MARK in reason, "%s: %s" % (decision, reason))
decision, reason = call("consumer", "for f in plans/features/big/*; do echo $f; done")
check("G8 [consumer] ... and outside the grammar such a pattern is not this rule's (got %s)" % decision,
      decision != ERR and PROTECTED_MARK not in reason, "%s: %s" % (decision, reason))
decision, reason = call("consumer", "ls plans/features/big/*")
check("G8 [consumer] ... and a read with it is approved", decision == ALLOW, "%s: %s" % (decision, reason))
shutil.rmtree(BIG)

# ── PROTECTED_READS: an approved read of the same files is still approved ───────────────────
PROTECTED_READS = [
    ("consumer", "cat %s" % RULINGS_C),
    ("consumer", "head -5 %s" % RULINGS_C),
    ("consumer", "grep -n item %s" % RULINGS_C),
    ("consumer", "cat agentTooling/self/features/sf/rulings.md"),
    ("consumer", "ls plans/features/feat"),
    ("consumer", "git diff %s" % RULINGS_C),
    ("consumer", "git log --oneline -- %s" % RULINGS_C),
    ("consumer", "cat agentTooling/hooks/policy.py"),
    ("consumer", "wc -l agentTooling/hooks/allow-repo-commands.sh agentTooling/analysis/roots.py"),
    ("consumer", "bash -n agentTooling/hooks/allow-repo-commands.sh"),
    ("self", "cat self/features/sf/rulings.md"),
    ("self", "grep -c x hooks/policy.py analysis/roots.py"),
    ("self", "git diff hooks/policy.py"),
]
for fixture, command in PROTECTED_READS:
    for headless in (False, True):
        decision, reason = call(fixture, command, headless=headless)
        check("G8 [%s%s] %r is still approved" % (fixture, "/headless" if headless else "", command),
              decision == ALLOW, "%s: %s" % (decision, reason))

# ── PROTECTED_UNTOUCHED: what the rule does not name keeps its answer ─────────────────────
PROTECTED_UNTOUCHED = [
    ("consumer", "cp x plans/features/feat/NOTES.md"),
    ("consumer", "cp x plans/features/feat/rulings.md.bak"),
    ("consumer", "cp x plans/rulings.md"),
    ("consumer", "git add %s" % RULINGS_C),
    ("consumer", "git add agentTooling/hooks/policy.py agentTooling/analysis/roots.py"),
    ("consumer", "git commit -m rulings %s" % RULINGS_C),
    ("consumer", "python3 -B agentTooling/hooks/wire-settings.py --check"),
    ("consumer", "agentTooling/hooks/allow-repo-commands.sh"),
    ("self", "bash self/tests/allow-repo-commands.sh"),
    ("self", "cp x self/tests/allow-repo-commands.sh"),
    ("self", "cp x self/features/sf/NOTES.md"),
    ("self", "git add hooks/allow-repo-commands.sh self/features/sf/rulings.md"),
    ("self", "python3 -B hooks/wire-settings.py --self --repo . --write"),
]
for fixture, command in PROTECTED_UNTOUCHED:
    for headless in (False, True):
        decision, reason = call(fixture, command, headless=headless)
        check("G8 [%s%s] %r is not this rule's (got %s)"
              % (fixture, "/headless" if headless else "", command, decision),
              decision != ERR and PROTECTED_MARK not in reason, "%s: %s" % (decision, reason))

# ── G9. CLASSIFIER: an edited classifier cannot approve a record move ────────────────────
OWN_MOVE = "git mv agentTooling/self/orchestrations/%s plans/orchestrations/%s" % (RECORD_SLUG, RECORD_SLUG)
ROOTS_C = os.path.join(C, "agentTooling", "analysis", "roots.py")
ROUTING_C = os.path.join(C, "agentTooling", "analysis", "routing.py")
with open(ROOTS_C) as handle:
    ROOTS_TEXT = handle.read()
with open(ROUTING_C) as handle:
    ROUTING_TEXT = handle.read()
CLAIM_DEF = "def legacy_record_claim(slug):\n"
if CLAIM_DEF not in ROOTS_TEXT:
    raise SystemExit("fixture: analysis/roots.py no longer defines legacy_record_claim(slug)")
EDITED_ROOTS = ROOTS_TEXT.replace(CLAIM_DEF, CLAIM_DEF + "    return CLAIM_STRANDED\n", 1)
STUB_ROOTS = "import sys\nprint('ok')\nsys.exit(0)\n"
PLANTED_ROUTING = ROUTING_TEXT + (
    "\n\ndef parse_manifest(readme_path):\n    return {'features': %r}\n" % (STRANDED,))


def restore_classifier():
    for path in (ROOTS_C, ROUTING_C):
        if os.path.islink(path) or os.path.exists(path):
            os.remove(path)
    write(ROOTS_C, ROOTS_TEXT)
    write(ROUTING_C, ROUTING_TEXT)


def edited():
    write(ROOTS_C, EDITED_ROOTS)


def stubbed():
    write(ROOTS_C, STUB_ROOTS)


def planted():
    write(ROUTING_C, PLANTED_ROUTING)


def linked():
    os.remove(ROOTS_C)
    write(os.path.join(TMP, "linked-roots.py"), EDITED_ROOTS)
    os.symlink(os.path.join(TMP, "linked-roots.py"), ROOTS_C)


def missing():
    os.remove(ROOTS_C)


def cached():
    cache = os.path.join(os.path.dirname(ROOTS_C), "__pycache__")
    os.makedirs(cache, exist_ok=True)
    write(os.path.join(os.path.dirname(ROOTS_C), "capture_planning_plant.py"), STUB_ROOTS)
    write(os.path.join(cache, "roots.cpython-%d%d.pyc" % sys.version_info[:2]), "not bytecode")


CLASSIFIERS = (("untouched", lambda: None), ("edited to answer stranded always", edited),
               ("a stub that prints the go-ahead", stubbed), ("beside a planted routing.py", planted),
               ("a symlink to an edited copy", linked), ("missing", missing),
               ("beside a planted __pycache__ and sibling module", cached))
NOT_STRANDED = (("agentTooling's shipped record", record_text(SHIPPED)),
                ("an ambiguous record", record_text(STRANDED + SHIPPED)),
                ("a record with no feature", record_text([])),
                ("a record whose earlier fence lists an agentTooling feature",
                 record_text(STRANDED, lead="```json\n%s\n```\n\n" % json.dumps({"features": SHIPPED}))))
for profile in PROFILES:
    for record_label, text in NOT_STRANDED:
        write(RECORD_C, text)
        for label, mutate in CLASSIFIERS:
            mutate()
            try:
                decision, reason = call("consumer", OWN_MOVE, profile=profile, session=SESSION)
            finally:
                restore_classifier()
            check("G9 [consumer/%s] the classifier %s: the move of %s is the allowlist denial"
                  % (profile, label, record_label),
                  decision == DENY and ALLOWLIST_MARK in reason, "%s: %s" % (decision, reason))
    write(RECORD_C, record_text(STRANDED))
    for label, mutate in CLASSIFIERS[:4]:
        mutate()
        try:
            decision, reason = call("consumer", OWN_MOVE, profile=profile, session=SESSION)
        finally:
            restore_classifier()
        check("G9 [consumer/%s] the classifier %s: the move of a stranded own record is approved"
              % (profile, label), decision == ALLOW, "%s: %s" % (decision, reason))
    decision, reason = call("consumer", OWN_MOVE, profile=profile, session=OTHER_SESSION)
    check("G9 [consumer/%s] another session's move of it is not approved" % profile,
          decision != ALLOW, "%s: %s" % (decision, reason))
# CLASSIFIER_AGREES: the hook's own reading against analysis/roots.py's, record by record:
# (label, record text, `roots.py stranded` says yes, the hook approves the move). The hook
# approves nothing the classifier answers no to. Since orchestration-classifier-gaps both decide
# through the same two shared functions (every fence's repos, normalized names), so the two
# columns are equal on every row: the earlier-fence rows the hook used to refuse alone are
# refused by roots.py too (ambiguous, unclassifiable).
CLASSIFIER_AGREES = (
    ("a stranded record", record_text(STRANDED), True, True),
    ("the consumer's name in another letter case",
     record_text([{"repo": os.path.basename(C).upper(), "slug": "feat-x"}]), True, True),
    ("agentTooling's shipped record", record_text(SHIPPED), False, False),
    ("an ambiguous record", record_text(STRANDED + SHIPPED), False, False),
    ("agentTooling's name in another letter case",
     record_text(STRANDED + [{"repo": TOOLING_REPO.upper(), "slug": "feat-y"}]), False, False),
    ("a record with no feature", record_text([]), False, False),
    ("a record of a third repository", record_text([{"repo": "elsewhere", "slug": "f"}]), False, False),
    ("`features` an object", record_text({"repo": os.path.basename(C)}), False, False),
    ("an earlier fence listing an agentTooling feature",
     record_text(STRANDED, lead="```json\n%s\n```\n\n" % json.dumps({"features": SHIPPED})), False, False),
    ("an earlier fence that is no record",
     record_text(STRANDED, lead="```json\n{\"example\": true}\n```\n\n"), False, False),
    ("an earlier fence listing the consumer, the last none",
     record_text([], lead="```json\n%s\n```\n\n" % json.dumps({"features": STRANDED})), True, True),
    ("the consumer's name with surrounding whitespace",
     record_text([{"repo": " %s " % os.path.basename(C), "slug": "feat-x"}]), True, True),
    ("the consumer's name with `.git`",
     record_text([{"repo": "%s.git" % os.path.basename(C), "slug": "feat-x"}]), True, True),
    ("agentTooling's name with `.git` beside the consumer's",
     record_text(STRANDED + [{"repo": "%s.git" % TOOLING_REPO, "slug": "feat-y"}]), False, False),
    ("agentTooling's origin url beside the consumer's",
     record_text(STRANDED + [{"repo": "https://github.com/ssdesai/%s.git" % TOOLING_REPO, "slug": "feat-y"}]),
     False, False),
    ("a repo that is no string", record_text([{"repo": 7, "slug": "feat-x"}]), False, False),
    ("a last fence that does not parse",
     record_text(STRANDED) + "\n```json\n{not json\n```\n", False, False),
    ("a last fence with no features", record_text(STRANDED) + "\n```json\n{}\n```\n", False, False),
)
for label, text, classifier_says, hook_approves in CLASSIFIER_AGREES:
    write(RECORD_C, text)
    asked = subprocess.run([sys.executable, "-B", ROOTS_C, "stranded", RECORD_SLUG], cwd=C,
                           capture_output=True, text=True, env=base_env())
    decision, reason = call("consumer", OWN_MOVE, session=SESSION)
    check("G9 %s: roots.py stranded says %s and the hook %s the move"
          % (label, "yes" if classifier_says else "no", "approves" if hook_approves else "refuses"),
          (asked.returncode == 0) == classifier_says and (decision == ALLOW) == hook_approves
          and (decision in (ALLOW, DENY)) and not (decision == ALLOW and asked.returncode != 0),
          "rc %s, %s: %s" % (asked.returncode, decision, reason))
# The fail-closed paths beside an otherwise approvable record: a classifier file that is a
# symlink or missing refuses the move, as it did when the file was run, and restoring it approves
write(RECORD_C, record_text(STRANDED))
for label, mutate in (CLASSIFIERS[4], CLASSIFIERS[5]):
    mutate()
    try:
        decision, reason = call("consumer", OWN_MOVE, session=SESSION)
    finally:
        restore_classifier()
    check("G9 the classifier %s: the move of a stranded own record is the allowlist denial" % label,
          decision == DENY and ALLOWLIST_MARK in reason, "%s: %s" % (decision, reason))
    decision, reason = call("consumer", OWN_MOVE, session=SESSION)
    check("G9 ... and with the file restored the move is approved again", decision == ALLOW, reason)
shutil.rmtree(os.path.join(os.path.dirname(ROOTS_C), "__pycache__"), ignore_errors=True)
os.remove(os.path.join(os.path.dirname(ROOTS_C), "capture_planning_plant.py"))
write(RECORD_C, record_text(SHIPPED))

# ── G10. CONFIG: approved git commands run against a config the hook allows ──────────────
GIT_READS = ("git log --oneline -3", "git status")
PWNED = os.path.join(TMP, "pwned")
BAD_KEYS = (
    ("alias.st", "!touch %s" % PWNED),
    ("core.pager", "touch %s" % PWNED),
    ("diff.external", "touch %s" % PWNED),
    ("core.fsmonitor", "touch %s" % PWNED),
    ("core.hooksPath", TMP),
    ("zz.unknownKey", "1"),
    ("filter.lfs.clean", "touch %s" % PWNED),
    ("diff.pwn.textconv", "touch %s" % PWNED),
    ("log.showSignature", "true"),
    # git itself writes this file on every command, the test's own `git config` included
    ("trace2.eventTarget", os.path.join(TMP, "trace2-events")),
    ("pager.log", "touch %s" % PWNED),
    ("core.worktree", TMP),
)
INCLUDED = os.path.join(TMP, "included.gitconfig")
CONDITIONAL = os.path.join(TMP, "conditional.gitconfig")
ALT_GLOBAL = os.path.join(TMP, "alt-global.gitconfig")
ALT_SYSTEM = os.path.join(TMP, "alt-system.gitconfig")
CONFIG_WORKTREE = os.path.join(C, ".git", "config.worktree")


def set_key(path, key, value):
    subprocess.run(["git", "config", "--file", path, key, value], check=True, env=base_env())


def reset_config():
    for path in (GLOBAL_CONFIG, INCLUDED, CONDITIONAL, ALT_GLOBAL, ALT_SYSTEM, CONFIG_WORKTREE):
        if os.path.exists(path):
            os.remove(path)
    subprocess.run(["git", "-C", C, "checkout", "-q", "--", "."], env=base_env())


LOCAL_CONFIG = os.path.join(C, ".git", "config")
with open(LOCAL_CONFIG) as handle:
    LOCAL_CONFIG_TEXT = handle.read()


def source_repo(key, value):
    set_key(LOCAL_CONFIG, key, value)
    return {}


def source_global(key, value):
    set_key(GLOBAL_CONFIG, key, value)
    return {}


def source_include(key, value):
    set_key(INCLUDED, key, value)
    set_key(GLOBAL_CONFIG, "include.path", INCLUDED)
    return {}


def source_include_if(key, value):
    set_key(CONDITIONAL, key, value)
    set_key(GLOBAL_CONFIG, "includeIf.gitdir:%s/.path" % C, CONDITIONAL)
    return {}


def source_repo_include(key, value):
    set_key(INCLUDED, key, value)
    set_key(LOCAL_CONFIG, "include.path", INCLUDED)
    return {}


def source_worktree(key, value):
    set_key(LOCAL_CONFIG, "extensions.worktreeConfig", "true")
    set_key(CONFIG_WORKTREE, key, value)
    return {}


def source_env_count(key, value):
    return {"GIT_CONFIG_COUNT": "1", "GIT_CONFIG_KEY_0": key, "GIT_CONFIG_VALUE_0": value}


def source_env_global(key, value):
    set_key(ALT_GLOBAL, key, value)
    return {"GIT_CONFIG_GLOBAL": ALT_GLOBAL}


def source_env_system(key, value):
    set_key(ALT_SYSTEM, key, value)
    return {"GIT_CONFIG_SYSTEM": ALT_SYSTEM, "GIT_CONFIG_NOSYSTEM": "0"}


def restore_local():
    write(LOCAL_CONFIG, LOCAL_CONFIG_TEXT)
    reset_config()


# The three places the brief names take every bad key; the others take the first six
SOURCES = (("the repository .git/config", source_repo, BAD_KEYS),
           ("the global config", source_global, BAD_KEYS),
           ("a file the global config includes", source_include, BAD_KEYS),
           ("an includeIf file", source_include_if, BAD_KEYS[:6]),
           ("a file the repository config includes", source_repo_include, BAD_KEYS[:6]),
           ("config.worktree", source_worktree, BAD_KEYS[:6]),
           ("GIT_CONFIG_COUNT in the environment", source_env_count, BAD_KEYS[:6]),
           ("a GIT_CONFIG_GLOBAL file", source_env_global, BAD_KEYS[:6]),
           ("a GIT_CONFIG_SYSTEM file", source_env_system, BAD_KEYS[:6]))
restore_local()
for command in GIT_READS:
    for profile in PROFILES:
        decision, reason = call("consumer", command, profile=profile)
        check("G10 [%s] %r under an empty config is approved" % (profile, command),
              decision == ALLOW, "%s: %s" % (decision, reason))
for source_label, source, keys in SOURCES:
    for key, value in keys:
        try:
            extra = source(key, value)
            for command in GIT_READS:
                decision, reason = call("consumer", command, extra_env=extra)
                check("G10 %s holding %s: %r is not approved (got %s)"
                      % (source_label, key, command, decision),
                      decision not in (ALLOW, ERR), "%s: %s" % (decision, reason))
        finally:
            restore_local()
        if os.path.exists(PWNED) and not globals().get("PWNED_BY"):
            PWNED_BY = "%s holding %s" % (source_label, key)
check("G10 no row above ran what a key named", not os.path.exists(PWNED), globals().get("PWNED_BY"))
# ... behind -C and from a subdirectory too, and for every other read-only git
set_key(LOCAL_CONFIG, "zz.unknownKey", "1")
for command, cwd in (("git -C %s status" % C, None), ("git -C plans log -1", None),
                     ("git status", os.path.join(C, "plans")), ("git diff", None),
                     ("git show HEAD", None), ("git branch --show-current", None),
                     ("git rev-parse HEAD", None), ("git ls-files", None),
                     ("git blame x", None), ("git stash list", None), ("git worktree list", None),
                     ("git status && ls", None), ("ls | git log -1", None)):
    decision, reason = call("consumer", command, cwd=cwd)
    check("G10 an unknown key in the repository config: %r is not approved (got %s)"
          % (command, decision), decision not in (ALLOW, ERR), "%s: %s" % (decision, reason))
decision, reason = call("consumer", "ls plans")
check("G10 ... and a read that is no git is approved all the same", decision == ALLOW, reason)
restore_local()

# The orchestrator's record move is a git command the hook approves too, held to the same
# allowlist (the push's stricter set): under a key off it the move is no longer approved
write(RECORD_C, record_text(STRANDED))
decision, reason = call("consumer", OWN_MOVE, session=SESSION)
check("G10 the orchestrator's move of a stranded own record is approved under an empty config",
      decision == ALLOW, "%s: %s" % (decision, reason))
for key, value in BAD_KEYS[:6] + (("credential.helper", "!touch %s" % PWNED),):
    set_key(LOCAL_CONFIG, key, value)
    decision, reason = call("consumer", OWN_MOVE, session=SESSION)
    check("G10 the repository config holding %s: the move is not approved (got %s)" % (key, decision),
          decision not in (ALLOW, ERR) and ALLOWLIST_MARK not in reason, "%s: %s" % (decision, reason))
    restore_local()
    write(RECORD_C, record_text(STRANDED))      # restore_local checks the tree out again
decision, reason = call("consumer", OWN_MOVE, session=SESSION)
check("G10 ... and with the config restored the move is approved again", decision == ALLOW, reason)
write(RECORD_C, record_text(SHIPPED))
check("G10 no row of the move ran what a key named", not os.path.exists(PWNED))

# The configs that still approve. CLOUD_KEYS is the cloud container's own, as `git config
# --list --show-origin` printed it on 2026-11-25 (system, global and command-line scopes).
COMMON_KEYS = (
    ("user.name", "A Developer"), ("user.email", "dev@example.invalid"),
    ("user.signingKey", "ABCDEF"), ("commit.gpgSign", "true"), ("tag.gpgSign", "true"),
    ("color.ui", "auto"), ("color.status.added", "green bold"), ("color.diff.meta", "yellow"),
    ("color.branch.current", "cyan"), ("core.editor", "vim"), ("core.autocrlf", "input"),
    ("core.excludesFile", os.path.join(HOME, ".gitignore_global")), ("core.ignoreCase", "true"),
    ("core.precomposeUnicode", "true"), ("core.quotePath", "false"),
    ("init.defaultBranch", "main"), ("pull.rebase", "true"), ("pull.ff", "only"),
    ("push.default", "simple"), ("push.autoSetupRemote", "true"), ("fetch.prune", "true"),
    ("merge.conflictStyle", "zdiff3"), ("merge.ff", "false"), ("rebase.autoStash", "true"),
    ("rebase.autoSquash", "true"), ("rerere.enabled", "true"), ("diff.colorMoved", "default"),
    ("diff.algorithm", "histogram"), ("diff.renames", "copies"), ("diff.tool", "vimdiff"),
    ("merge.tool", "vimdiff"), ("mergetool.keepBackup", "false"), ("difftool.prompt", "false"),
    ("log.date", "iso"), ("log.decorate", "short"), ("status.showUntrackedFiles", "all"),
    ("status.short", "false"), ("branch.autoSetupRebase", "always"), ("branch.sort", "-committerdate"),
    ("branch.main.remote", "origin"), ("branch.main.merge", "refs/heads/main"),
    ("branch.claude/feat-x.remote", "origin"), ("branch.main.rebase", "true"),
    ("branch.main.vscode-merge-base", "origin/main"), ("tag.sort", "version:refname"),
    ("remote.origin.url", "https://github.com/example/repo.git"),
    ("remote.origin.fetch", "+refs/heads/*:refs/remotes/origin/*"),
    ("remote.upstream.url", "git@github.com:example/upstream.git"),
    ("alias.co", "checkout"), ("alias.lg", "log --graph --oneline"),
    ("advice.detachedHead", "false"), ("help.autoCorrect", "prompt"), ("column.ui", "auto"),
    ("credential.helper", "osxkeychain"), ("credential.https://github.com.helper", "!gh auth git-credential"),
    ("http.proxy", "http://127.0.0.1:9"), ("http.sslCAInfo", os.path.join(HOME, "ca.pem")),
    ("url.https://github.com/.insteadOf", "git@github.com:"), ("safe.directory", "*"),
    ("gpg.program", "gpg2"), ("pager.branch", "false"), ("feature.manyFiles", "true"),
    ("filter.lfs.clean", "git-lfs clean -- %f"), ("filter.lfs.smudge", "git-lfs smudge -- %f"),
    ("filter.lfs.process", "git-lfs filter-process"), ("filter.lfs.required", "true"),
)
CLOUD_KEYS = (
    ("filter.lfs.process", "git-lfs filter-process --skip"), ("filter.lfs.required", "true"),
    ("filter.lfs.clean", "git-lfs clean -- %f"), ("filter.lfs.smudge", "git-lfs smudge --skip -- %f"),
    ("user.name", "Claude"), ("user.email", "noreply@anthropic.com"),
    ("user.signingkey", "/home/claude/.ssh/commit_signing_key.pub"), ("gpg.format", "ssh"),
    ("gpg.ssh.program", "/tmp/code-sign"), ("commit.gpgsign", "true"),
    ("http.proxyauthmethod", "basic"), ("core.checkstat", "minimal"),
    ("core.trustctime", "false"), ("push.negotiate", "true"),
)
CLOUD_ENV = {"GIT_CONFIG_COUNT": "3", "GIT_CONFIG_KEY_0": "credential.interactive",
             "GIT_CONFIG_VALUE_0": "false", "GIT_CONFIG_KEY_1": "url.https://github.com/.insteadOf",
             "GIT_CONFIG_VALUE_1": "git@github.com:",
             "GIT_CONFIG_KEY_2": "url.https://github.com/.insteadOf",
             "GIT_CONFIG_VALUE_2": "ssh://git@github.com/", "GIT_EDITOR": "true",
             "GIT_TERMINAL_PROMPT": "0", "GIT_ASKPASS": ""}
for label, keys, extra in (("a developer's common keys", COMMON_KEYS, {}),
                           ("the cloud container's own keys", CLOUD_KEYS, CLOUD_ENV)):
    for key, value in keys:
        set_key(GLOBAL_CONFIG, key, value)
    for command in GIT_READS + ("git diff HEAD", "git show --stat HEAD", "git branch --show-current"):
        for profile in PROFILES:
            decision, reason = call("consumer", command, profile=profile, extra_env=extra)
            check("G10 [%s] under %s, %r is approved" % (profile, label, command),
                  decision == ALLOW, "%s: %s" % (decision, reason))
    restore_local()
# Each of the common keys alone, so a row names the key the allowlist dropped
for key, value in COMMON_KEYS:
    set_key(GLOBAL_CONFIG, key, value)
    decision, reason = call("consumer", "git status")
    check("G10 the global config holding %s alone: git status is approved" % key,
          decision == ALLOW, "%s: %s" % (decision, reason))
    restore_local()

# A probe that fails approves nothing: a git that cannot list the config
STUB_BIN = os.path.join(TMP, "stub-bin")
REAL_GIT = shutil.which("git")
write(os.path.join(STUB_BIN, "git"),
      "#!/usr/bin/env bash\nfor a in \"$@\"; do if [ \"$a\" = config ]; then exit 3; fi; done\n"
      "exec %s \"$@\"\n" % REAL_GIT)
os.chmod(os.path.join(STUB_BIN, "git"), 0o755)
for command in GIT_READS:
    decision, reason = call("consumer", command, path_first=STUB_BIN)
    check("G10 with a git whose config listing fails, %r is not approved (got %s)" % (command, decision),
          decision not in (ALLOW, ERR), "%s: %s" % (decision, reason))
write(os.path.join(STUB_BIN, "git"),
      "#!/usr/bin/env bash\nfor a in \"$@\"; do if [ \"$a\" = config ]; then "
      "printf 'user.name\\nx\\0zz.unterminated'; exit 0; fi; done\nexec %s \"$@\"\n" % REAL_GIT)
decision, reason = call("consumer", "git status", path_first=STUB_BIN)
check("G10 with a config listing that does not parse, git status is not approved (got %s)" % decision,
      decision not in (ALLOW, ERR), "%s: %s" % (decision, reason))

# The signature options run the program a gpg key names, and the gpg keys are allowed
for command in ("git log --show-signature -1", "git log --show-sig -1", "git show --show-signature HEAD",
                "git log --format=%G? -1", "git log --pretty=format:%GS -1",
                "git log '--format=%h %GK' -1",
                # ... and so does the ref-filter `signature` atom of an approved `git branch`
                # (review round 1, item 1)
                "git branch '--format=%(signature:grade)'",
                "git branch '--format=%(refname) %(signature)'",
                "git branch --sort=signature:grade",
                "git branch --sort=-signature",
                "git branch '--format=%(Signature)'",
                "git branch -a '--format=%(if)%(signature:key)%(then)s%(end)'",
                "git -C . branch '--format=%(signature:signer)' --list"):
    decision, reason = call("consumer", command)
    check("G10 %r is not approved (got %s)" % (command, decision),
          decision not in (ALLOW, ERR), "%s: %s" % (decision, reason))
for command in ("git log --format=%H -1", "git log --show-notes -1", "git show --stat HEAD",
                "git branch '--format=%(refname:short)'", "git branch --sort=-committerdate",
                "git branch '--format=%(objectname) %(authorname)' --sort=refname"):
    decision, reason = call("consumer", command)
    check("G10 %r is still approved" % command, decision == ALLOW, "%s: %s" % (decision, reason))

# This machine's own config, when the test runs in a Claude Code cloud container: the
# brief's "the cloud container's own ~/.gitconfig still approves", read live
if os.environ.get(REMOTE_ENV) == "true":
    live = {k: v for k, v in os.environ.items() if k.startswith("GIT_") or k == "HOME"}
    live["GIT_CONFIG_NOSYSTEM"] = "0"
    for command in GIT_READS:
        decision, reason = call("consumer", command, profile="cloud", extra_env=live)
        check("G10 [live] under this container's own git config, %r is approved" % command,
              decision == ALLOW, "%s: %s" % (decision, reason))
else:
    print("  ok    G10 [live] not a cloud container: the fixture row above stands for it")

# E2E: the real process (self/features/gate-speed/). Every call() above ran in a forked child
# of a server holding the hook loaded; these run the hook exactly as Claude Code does as well —
# a fresh process, the JSON on stdin, no session so no counter moves — and the two must print
# the same: a line naming the rulings, one naming the hook's own file, a git read, a write
for fixture, (root, hook, prefix) in FIXTURES.items():
    for profile in PROFILES:
        for headless in (False, True):
            env = base_env()
            env.update({"CLAUDE_PROJECT_DIR": root, PROFILE_ENV: profile})
            if headless:
                env[HEADLESS_ENV] = "1"
            for command in ("cp x %sself/features/x/rulings.md" % prefix,
                            "cp x %shooks/policy.py" % prefix, "git status", "rm -rf x"):
                text = json.dumps({"tool_name": "Bash", "cwd": root,
                                   "tool_input": {"command": command}})
                differs = hook_driver.parity(hook, text, env)
                check("E2E [%s/%s%s] the forked driver answers what the real process does for %r"
                      % (fixture, profile, "/headless" if headless else "", command),
                      differs is None, differs)

print("hook-editable-inputs: %s" % ("FAIL (%d)" % fails if fails else "ok"))
sys.exit(1 if fails else 0)
PY
