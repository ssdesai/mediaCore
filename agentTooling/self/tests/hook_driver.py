"""Run a PreToolUse hook script for a self-test case without paying for a fresh interpreter
and a recompile of the hook on every case (self/features/gate-speed/).

`run(hook, stdin_text, env, cwd=None)` answers what `subprocess.run([hook], input=stdin_text,
capture_output=True, text=True, env=env, cwd=cwd)` answers — a CompletedProcess with the
exit code, stdout and stderr — and is a drop-in for that call in the hook tests.

How: one server process per hook file loads the hook once (compile, the module-level
tables, its sibling imports: about 70 ms of the 77 ms a call costs), then answers each case
by forking a child. The child takes the case's environment (os.environ replaced whole, so
every subprocess the hook runs inherits it), its cwd, the payload on fd 0 and fresh files
on fds 1 and 2, calls the hook's `main()`, and exits with the code the interpreter would
have: 0 on return, a SystemExit's code, 1 with the traceback on stderr for an uncaught
exception, 120 when stdout cannot be flushed. Every case still runs in its own process,
so nothing one case does to the hook's module state, its environment or its cwd reaches
the next — the fork is the fresh process, minus the start-up work, which reads no
environment (every env, cwd and file read in hooks/ is inside a function).

The real process is run instead — exactly the subprocess call above — whenever the driver
cannot vouch for the fork being the same thing:
  - HOOK_DRIVER=process in the test's environment (the whole suite, the old way);
  - `python3` on the case's PATH is not this interpreter (the hook's shebang is
    `#!/usr/bin/env python3`);
  - the file is not executable, or its first line is not that shebang;
  - the hook fails to load (a broken sibling, a syntax error): the real process shows how.
A server is keyed by the hook's path, the (name, size, mtime, inode) of every entry in its
directory, so a test that edits or removes a sibling between cases gets a fresh load, and
the case's PYTHON* variables, which change the interpreter's own start-up: the server is
started with exactly those, as the real process would be.

The forked path cannot drift from the real one unseen: each test that uses this runs some
cases both ways and asserts the answers identical (`parity`), and HOOK_DRIVER=process runs
every case the real way.
"""

import collections
import io
import json
import os
import shutil
import subprocess
import sys
import tempfile
import traceback
import types

# The switch to the real process for every case
MODE_ENV = "HOOK_DRIVER"
MODE_PROCESS = "process"
# What the hook's first line must be for the fork to stand in for its exec
HOOK_SHEBANG = "#!/usr/bin/env python3"
INTERPRETER_NAME = "python3"
# Environment variables that change the interpreter's own start-up
PYTHON_ENV_PREFIX = "PYTHON"
# The interpreter's exit codes the child reproduces
EXIT_OK = 0
EXIT_UNCAUGHT = 1
EXIT_FLUSH_FAILED = 120
# The name the hook's module is loaded under: not __main__, so its `if __name__ ==
# "__main__": main()` stays for the child to call
HOOK_MODULE_NAME = "__hook_under_test__"
HOOK_ENTRY = "main"
# Live servers kept at once; the least recently used is stopped past this
MAX_SERVERS = 12
# The server's argv mode
SERVE_ARG = "--serve"
# Encoding of the protocol lines and of the child's stdio (the hook's payload is JSON text)
TEXT_ENCODING = "utf-8"
STDERR_ERRORS = "backslashreplace"


# ── the client ────────────────────────────────────────────────────────────────

class _Server:
    def __init__(self, hook, python_env):
        env = {k: v for k, v in os.environ.items() if not k.startswith(PYTHON_ENV_PREFIX)}
        env.update(python_env)
        self.proc = subprocess.Popen([sys.executable, os.path.abspath(__file__), SERVE_ARG, hook],
                                     stdin=subprocess.PIPE, stdout=subprocess.PIPE, env=env)
        ready = self.proc.stdout.readline()
        self.ok = bool(ready) and json.loads(ready).get("ready") is True

    def ask(self, request):
        self.proc.stdin.write(json.dumps(request).encode(TEXT_ENCODING) + b"\n")
        self.proc.stdin.flush()
        line = self.proc.stdout.readline()
        if not line:
            raise RuntimeError("hook driver server exited")
        return json.loads(line)

    def stop(self):
        try:
            self.proc.stdin.close()
            self.proc.wait()
        except OSError:
            pass


_servers = collections.OrderedDict()
_interpreter_on_path = {}


def _stop_all():
    while _servers:
        _servers.popitem(last=False)[1].stop()


import atexit  # noqa: E402
atexit.register(_stop_all)


def _dir_state(hook):
    folder = os.path.dirname(os.path.abspath(hook))
    state = []
    for name in sorted(os.listdir(folder)):
        try:
            st = os.stat(os.path.join(folder, name))
        except OSError:
            continue
        state.append((name, st.st_size, st.st_mtime_ns, st.st_ino))
    return (os.path.abspath(hook), tuple(state))


def _forkable(hook, env):
    if os.environ.get(MODE_ENV) == MODE_PROCESS:
        return False
    path = env.get("PATH")
    if path not in _interpreter_on_path:
        found = shutil.which(INTERPRETER_NAME, path=path)
        _interpreter_on_path[path] = bool(found) and \
            os.path.realpath(found) == os.path.realpath(sys.executable)
    if not _interpreter_on_path[path]:
        return False
    try:
        if not os.access(hook, os.X_OK):
            return False
        with open(hook, encoding=TEXT_ENCODING) as f:
            return f.readline().rstrip("\n") == HOOK_SHEBANG
    except (OSError, UnicodeDecodeError):
        return False


def run_process(hook, stdin_text, env, cwd=None):
    """The hook exactly as Claude Code runs it: a fresh process, the JSON on stdin."""
    return subprocess.run([hook], input=stdin_text, capture_output=True, text=True, env=env,
                          cwd=cwd)


def run(hook, stdin_text, env, cwd=None):
    """subprocess.run([hook], input=stdin_text, capture_output=True, text=True, env=env, cwd=cwd),
    answered from a forked child of a server that has the hook loaded (module docstring)."""
    if not _forkable(hook, env):
        return run_process(hook, stdin_text, env, cwd)
    python_env = tuple(sorted((k, v) for k, v in env.items() if k.startswith(PYTHON_ENV_PREFIX)))
    key = _dir_state(hook) + (python_env,)
    server = _servers.get(key)
    if server is None:
        for stale in [k for k in _servers if k[0] == key[0] and k[1] != key[1]]:
            _servers.pop(stale).stop()
        server = _Server(hook, dict(python_env))
        _servers[key] = server
        while len(_servers) > MAX_SERVERS:
            _servers.popitem(last=False)[1].stop()
    _servers.move_to_end(key)
    if not server.ok:
        return run_process(hook, stdin_text, env, cwd)
    # cwd=None is the caller's cwd now, as for the real process — not the server's from its start
    reply = server.ask({"env": dict(env), "stdin": stdin_text, "cwd": cwd or os.getcwd()})
    return subprocess.CompletedProcess([hook], reply["rc"], _universal(reply["stdout"]),
                                       _universal(reply["stderr"]))


def _universal(text):
    """The newline translation text=True applies to a real process's output."""
    return text.replace("\r\n", "\n").replace("\r", "\n")


def parity(hook, stdin_text, env, cwd=None):
    """None when the forked child and the real process answer one case identically (exit
    code and stdout), else a line saying how they differ."""
    forked = run(hook, stdin_text, env, cwd)
    real = run_process(hook, stdin_text, env, cwd)
    if (forked.returncode, forked.stdout) == (real.returncode, real.stdout):
        return None
    return "forked (%r, %r) != real (%r, %r)" % (forked.returncode, forked.stdout[:200],
                                                  real.returncode, real.stdout[:200])


# ── the server ────────────────────────────────────────────────────────────────

def _child(hook_main, request, fds):
    """In the forked child: become the case's process, run the hook, exit as python3 would."""
    os.dup2(fds[0], 0)
    os.dup2(fds[1], 1)
    os.dup2(fds[2], 2)
    os.environ.clear()
    os.environ.update(request["env"])
    # The server's own mkdtemp cached its TMPDIR in tempfile; the case's must decide instead
    tempfile.tempdir = None
    sys.stdin = io.TextIOWrapper(io.FileIO(0, "r", closefd=False), encoding=TEXT_ENCODING)
    sys.stdout = io.TextIOWrapper(io.FileIO(1, "w", closefd=False), encoding=TEXT_ENCODING)
    sys.stderr = io.TextIOWrapper(io.FileIO(2, "w", closefd=False), encoding=TEXT_ENCODING,
                                  errors=STDERR_ERRORS, line_buffering=True)
    code = EXIT_OK
    try:
        if request.get("cwd"):
            os.chdir(request["cwd"])
        hook_main()
    except SystemExit as stop:
        if stop.code is None:
            code = EXIT_OK
        elif isinstance(stop.code, int):
            code = stop.code
        else:
            print(stop.code, file=sys.stderr)
            code = EXIT_UNCAUGHT
    except BaseException:  # the interpreter's own answer to an uncaught exception
        traceback.print_exc()
        code = EXIT_UNCAUGHT
    try:
        sys.stdout.flush()
    except Exception:
        code = EXIT_FLUSH_FAILED
    try:
        sys.stderr.flush()
    except Exception:
        pass
    os._exit(code & 0xFF)


def serve(hook):
    proto_in = os.fdopen(os.dup(0), "rb")
    proto_out = os.fdopen(os.dup(1), "wb")
    # Nothing the hook does may write into the protocol: fds 0 and 1 go to /dev/null here,
    # and each child points them at its own files
    null = os.open(os.devnull, os.O_RDWR)
    os.dup2(null, 0)
    os.dup2(null, 1)
    # As `python3 <hook>` sets them: argv[0] the script, sys.path[0] its real directory
    sys.argv = [hook]
    sys.path[0] = os.path.dirname(os.path.realpath(hook))
    module = types.ModuleType(HOOK_MODULE_NAME)
    module.__file__ = hook
    sys.modules[HOOK_MODULE_NAME] = module
    try:
        with open(hook, encoding=TEXT_ENCODING) as f:
            exec(compile(f.read(), hook, "exec"), module.__dict__)
        hook_main = getattr(module, HOOK_ENTRY)
        ready = True
    except BaseException:
        hook_main, ready = None, False
    proto_out.write(json.dumps({"ready": ready}).encode(TEXT_ENCODING) + b"\n")
    proto_out.flush()
    if not ready:
        return
    work = tempfile.mkdtemp(prefix="hook-driver-")
    paths = [os.path.join(work, name) for name in ("stdin", "stdout", "stderr")]
    try:
        for line in proto_in:
            request = json.loads(line)
            with open(paths[0], "w", encoding=TEXT_ENCODING) as f:
                f.write(request["stdin"])
            fds = [os.open(paths[0], os.O_RDONLY)] + \
                  [os.open(p, os.O_WRONLY | os.O_CREAT | os.O_TRUNC) for p in paths[1:]]
            pid = os.fork()
            if pid == 0:
                _child(hook_main, request, fds)
            for fd in fds:
                os.close(fd)
            _, status = os.waitpid(pid, 0)
            rc = os.waitstatus_to_exitcode(status)
            out = []
            for p in paths[1:]:
                with open(p, "rb") as f:
                    out.append(f.read().decode(TEXT_ENCODING, errors=STDERR_ERRORS))
            proto_out.write(json.dumps({"rc": rc, "stdout": out[0], "stderr": out[1]})
                            .encode(TEXT_ENCODING) + b"\n")
            proto_out.flush()
    finally:
        shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__" and len(sys.argv) == 3 and sys.argv[1] == SERVE_ARG:
    serve(sys.argv[2])
