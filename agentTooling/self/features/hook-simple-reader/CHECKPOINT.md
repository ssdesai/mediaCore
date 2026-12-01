# Checkpoint: hook-simple-reader

status: committed
updated: 2026-11-24T02:00:45Z
gate: === gate: done — all checks passed === (the coordinator's run, GATE_RESUME=1)

## Slices
- [x] acceptance tests — `self/tests/hook-grammar-differential.sh` (red, expected: no
      `hooks/simple_line.py` yet), wired into `self/gate.sh`
- [x] 1. `hooks/simple_line.py`: the reader, its conditions and `refusal`
- [x] 2. `self/gate.sh`: `py_compile hooks` line
- [x] READMEs: `hooks/README.md` row, `self/tests/README.md` entry, `self/README.md`,
      the feature's `README.md` and `NOTES.md`

## Learned
- zsh was installed by hand in this container (`apt-get install zsh`) so the harness runs
  under both shells; a fresh container has bash only and the harness prints `skip  zsh`.
- The start's gate resumes from recorded passes; a whole gate is about 34 minutes.

## Resume
- `bash self/tests/hook-grammar-differential.sh` (about 45 seconds), then
  `./self/gate.sh` (coordinator, background, `GATE_RESUME=1`).
