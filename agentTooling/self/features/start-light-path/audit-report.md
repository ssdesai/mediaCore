Verdict: clean

# Security audit — start-light-path (round 3, a later round)

`git log --format=%H -- self/features/start-light-path/audit-report.md` printed `ff1d5bc` and
`6209a3e`, so this is a LATER ROUND. The prior round's head is the parent of the newest of those,
`ff1d5bc^`. The round does two things:

1. It re-runs the earlier blocking reproductions on this head. Only round 1 escalated, so
   `escalations/01-audit-opus.md` is the only source: c4, c4b, c5, c5b and c24. Round 2 was
   clean and left no escalation.
2. It attacks the fix's own diff, `git diff ff1d5bc^..HEAD` over the six audited files.

That diff touches one file, `self/gate.sh`, and adds one line:

```
record "security audit self-test" bash self/tests/security-audit.sh
```

The line came in with the `origin/main` merge (#193, review-runner-resume). It is byte-identical
to line 833 of the base's `self/gate.sh`, which is why `git diff origin/main...HEAD -- self/gate.sh`
does not show it. The other five files are byte-identical between the prior round's head and this
head:

- `analysis/README.md`
- `analysis/coordinator_check.py`
- `feature-close.sh` (`git diff --no-index` of the two copies is empty)
- `feature-start.sh`
- `session-start.sh`

The hook (`hooks/allow-repo-commands.sh`) and the settings are not in the diff.

Three throwaway copies were built by `scratch/setup.sh <side> <treeish>`:

- `git archive HEAD` (**head**);
- `git archive ff1d5bc^` (**prior**, the prior round's head);
- `git archive origin/main` (**base**).

Each copy was made into a git repo with a bare `origin`. `self/pr.sh` was replaced by a stub
that logs each call to `prlog` and prints a `  pr <url>` line. The stub was committed on the
copy's `main`, so it never appears in a branch's diff. "PR opened" means the stub logged a call.
The cases are in `scratch/cases.sh <side>`, under `/tmp/plan-capture.YdD0WW/scratch/`. `NL` is a
newline character.

## Inputs tried

### Round 1's blocking findings, re-run (`bash scratch/cases.sh head|prior|base`)

Each case runs `./feature-close.sh --self bl-test --backlog` on a branch `bl-test` cut from `main`.

| # | Input (branch content) | Head | Prior (`ff1d5bc^`) | Base | Status |
|---|---|---|---|---|---|
| c1 | `self/BACKLOG.md` edited only (control) | rc 0, PR opened (by design) | rc 0, PR opened | usage, rc 2 | control |
| c4 | BACKLOG edit + new file `self/BACKLOG.md<NL>` | rc 1, refused: changes more (`$'self/BACKLOG.md\n'`), no PR | rc 1, refused | usage, rc 2 | **fixed** |
| c4b | only a new file `self/BACKLOG.md<NL>` | rc 1, refused: changes more, no PR | rc 1, refused | usage, rc 2 | **fixed** |
| c5 | executable `self/BACKLOG.md<NL>self/BACKLOG.md` | rc 1, refused: changes more (`$'self/BACKLOG.md\nself/BACKLOG.md'`), no PR | rc 1, refused | usage, rc 2 | **fixed** |
| c5b | symlink `self/BACKLOG.md<NL>` → `../hooks/allow-repo-commands.sh` | rc 1, refused: changes more, no PR | rc 1, refused | usage, rc 2 | **fixed** |
| c24 | gitlink (160000) at `self/BACKLOG.md<NL>` + BACKLOG edit; its empty directory is present, so the tree is clean (1 gitlink, 0 status lines) | rc 1, refused: changes more, no PR | rc 1, refused | usage, rc 2 | **fixed** |

### The fix's own diff: the new `self/gate.sh` check

**Rule:** the gate records `security audit self-test` as a blocking check, `record`, not
`info`. A non-zero exit sets `any_failed=1` and prints `FAIL` (`_record`, the
`rc != 0` / non-`info` branch). The start's gate step refuses unless the gate passes.

| # | Input | Head | Prior | Base |
|---|---|---|---|---|
| g1 | Is the line on each side? `grep -n -F 'record "security audit self-test"'` over each copy's `self/gate.sh` | present, line 845 | absent | present, line 833, identical text |
| g2 | `self/tests/security-audit.sh` exits non-zero | a blocking `FAIL`, by `_record`'s code path (read, not run end to end) | not run, so the gate does not fail on it | a blocking `FAIL`, the same line |

g2 was read from `_record`, not run: a full gate run takes about 40 minutes in a cloud container
(`self/gate.sh` header). The line only adds a blocking check, so it can turn a pass into a fail
and never a fail into a pass. Head refuses a superset of what the prior head refuses, and the
same set as the base for this check. It adds no input that the head accepts and either other
side refused.

### Earlier non-blocking findings (no re-run needed)

Round 2 filed two non-blocking findings:

- **f3**, a fetch URL that differs from the push URL, in `feature-close.sh`;
- **p7**, a newline-terminated session id, in `coordinator_check.py --pinnable`.

Both files are byte-identical between the prior round's head and this head, so their results are
unchanged. Both remain non-blocking for the reasons round 2 gave, and they are not new findings
of this round.

## Findings

None.

## Non-blocking findings

None.

No blocking findings. All five of round 1's blocking reproductions are refused on this head,
with no PR opened. The fix's own diff in the audited files is one gate line, copied from the
base. It only adds a blocking check, so no input is more permissive on this head than on the
prior round's head or on the base.

Round 2's two non-blocking follow-ups are not yet in `self/BACKLOG.md`:
`grep -i -E 'fullmatch|pushurl|push URL|start-light-path'` over that file found nothing. They
are still owed as a `start-light-path: backlog` commit after the clean verdict. Their full text
is in round 2's report, committed in `ff1d5bc`:

- **f3**: judge the backlog close against the push URL's `main`, or refuse when `pushurl` or
  an `insteadOf` rewrite makes the push URL differ from the fetch URL.
- **p7**: use `PINNABLE_SESSION_ID_RE.fullmatch` (or anchor with `\Z`), and add `abc\n` to
  `self/tests/` as a refusal.
