Verdict: escalated

# Review — hook-allowlist-approval (round 1)

## What the batch was supposed to do

The second of the three build features in `self/DESIGN-2026-11-19-hook-allowlist.md` §8. `command_allowed` approves only from what `hooks/simple_line.py` returns, applying §1's "Approvable" tier before the per-command rules, which stay as they were. bash is asked before every ALLOW. The shapes that fall outside the simple line are sent back with reasons that name their rewrites. The three planted-link approvals from "The defect" are removed. Differential check 3 is added, and the conventions and READMEs are updated.

## Does it do it

Mostly, yes. The code does what was asked:

- **Reading through the reader.** `command_allowed` (`hooks/allow-repo-commands.sh:5293`) calls `simple_line.simple_line`, then `approvable`, `subcommand_allowed`, `literal_braces_allowed` and finally `bash_refuses`. Every word, redirect and separator it judges comes from the reader. The only raw-text test on the path is `bash_refuses`, and it can only refuse. `shlex`, `shell_active_outside_quotes`, `braces_simple`, `quoted_separator_word`, `HARMLESS_REDIRECT_RE` and `fails_closed` are no longer on the approval path. `expanded_argv` stays on it as a refusal only, which is recorded as a `[decide]` below.
- **The tier.** `harmless_redirect` accepts only `2>&1` and an output operator whose raw target is exactly `/dev/null`, so a quoted `/dev/null`, an input redirect, `>&2` and other targets all prompt. An environment prefix or a heredoc word refuses the line. `..`, CR, LF or NUL refuse it wherever they appear in a value. `pattern_confined` lists directories one component at a time and includes hidden names, absolute patterns and both byte and text readings of `?`.
- **Narrowing.** Before deciding what to try myself, I read every line in `NOTES.md` → "Rows that changed verdict". Every move towards an approval is one of §1's three kinds:
  - a `<` or `>` inside double quotes
  - a quoted operator word
  - a quoted line that `fails_closed` refused

  Each of these is still held to the per-command rules (`NEWLY_APPROVABLE_STILL_JUDGED`). I checked by hand the cases the brief asked for:
  - `> /dev/null` spelled several ways
  - `2>/dev/null`, `&>/dev/null`, a quoted `/dev/null`, an input redirect
  - an environment prefix, `..` inside quotes, a quoted line break
  - a link reached through a pattern, a hidden link, and a quoted `*`

  All of them narrow or keep their verdict.
- **Deny side.** `never_judged` through `judged_tokens` are untouched, and `policy.py` and `.claude/settings.json` are not in the diff.
- **Tests.** The planted-link rows do plant their links, and main's hook approves each of them, so the rows would fail there:
  - `HARMLESS_REDIRECT_RE` stripped the text out of the quote in `cat 'a >/dev/null b'`.
  - Python's `fnmatch` reads `[^i]` as the set `{^, i}`.
  - shlex kept the backslash in `"dir/\`x"`.

  No row was deleted, and every moved row asserts its reason. Check 3 approved 8,698 of 170,755 lines in the gate run. It has positive rows (`APPROVED_BY_MAIN`) and negative rows (`NEVER_APPROVED`, `REFUSED_BY_THE_RULES`), so it cannot pass by approving nothing or by approving everything.
- **Gate.** `self/gate-report.txt` is green, and the differential's checks 1–3 pass under bash 5.2 and zsh 5.9.

What falls short is item 7: `hooks/README.md` still describes the old approval in two places, and so does one docstring.

## Fixed in this pass

Nothing. I tried to correct the three drifted passages below in place. The edits under `hooks/` were not permitted in this run, and they would have staled the security audit in any case, so they are escalated instead.

## Escalated to the next round

1. **`hooks/README.md:1048-1050` describes a refusal that no longer exists.** It says ``command_allowed` refuses a line holding one (`quoted_separator_word`)``. That function is deleted, and such a line (`grep ';' README.md`, `ls '>' out`) is now approved under the per-command rules. The sentence should say: `command_allowed` reads the line through `simple_line`, which returns a quoted operator word as the literal argument it is, so `grep ';' README.md` is approved and every per-command rule still judges the word.
2. **`hooks/README.md:1056-1058` describes an approval rule that no longer exists.** It says a line holding a git word and a `$(…)`, a backtick, `<<` or `case`, "quoted or not", "is never approved (`fails_closed`, in `command_allowed`)". That is no longer true. `fails_closed` is deny-side only now, and `git log --grep case -1` and `git log --grep '$(x)' -1` are approved, per `self/tests/hook-cloud-profile.sh` table `T` and `NOTES.md`. The sentence should state that the approval no longer asks `fails_closed`, that an unquoted substitution or heredoc is outside the simple line, and that a quoted literal is approved under the per-command rules.
3. **The `bash_refuses` docstring at `hooks/allow-repo-commands.sh:2059-2060` is out of date.** It still says "The answer only ever ADDS the unreadable-git deny … it approves nothing". It now also withdraws approvals, because `command_allowed` and the orchestrator's record-move ALLOW in `main()` both ask it last. Add that clause. The docstring has no effect on behaviour, but it sits in the audit path.

All three are wording fixes to text under `hooks/`. They have no effect on behaviour, and the next round needs only those edits and a re-audit.

## Pre-existing, not blocking (suggested for `BACKLOG.md`)

- **A quoted pattern character is not judged as the literal path whenever the glob matches something.** `value_confined` (`hooks/allow-repo-commands.sh:4625`) checks `glob.glob(candidate) or [candidate]`, and the literal itself is checked only when the glob matches nothing. Take `cat 'dir/[^i]x'` with `dir/inner.txt` present and a link literally named `dir/[^i]x` → `/etc/hosts`: Python's glob matches `inner.txt` (fnmatch's `[^i]` is `{^, i}`), the literal link is never checked, and the line is approved while `cat` opens `/etc/hosts`. main's hook did the same, because shlex de-quoted the word to the same value. Under the owner's audit bar this is therefore not a blocker for this feature. Two things should go with the fix:
  - the fix itself: `for match in glob.glob(candidate) + [candidate]:`
  - a row in `allow-repo-commands.sh` that plants that link literally

  The review brief's contract "a quoted `*` or `[` is a literal and must be judged as the literal path" is the invariant that no test yet asserts.
- **The orchestrator's record move still reads raw text.** `orchestrator_moves_own_record` (`hooks/allow-repo-commands.sh:5954`) still strips `ORCHESTRATOR_HARMLESS_REDIRECT_RE` from the raw line, quoted text included. This is the same class of defect as `HARMLESS_REDIRECT_RE`, on the one approval that does not go through `command_allowed`. Item 1 names only `command_allowed`, and the move's operands are pinned by `orchestrator_record_move`, so this is outside this feature. It is worth carrying into `hook-allowlist-deny` or the backlog.

## Acceptance

| Item | Evidence | Result |
|---|---|---|
| 1 — The approval reads through the reader | `hooks/allow-repo-commands.sh:5293-5317` (`command_allowed`), `approvable` at :5249; removed `shell_active_outside_quotes`, `braces_simple`, `quoted_separator_word`, `expansion_allowed`, `HARMLESS_REDIRECT_RE`; `self/tests/hook-cloud-profile.sh` "a hooks/ without the reader approves nothing" | done |
| 2 — bash is asked before an ALLOW | `command_allowed` last line `return not bash_refuses(command)`; `main()` record-move ALLOW gated on `bash_refuses`; `self/tests/hook-cloud-profile.sh` H20 rows | done |
| 3 — The new reasons | `grammar_rewrite_lines` and `GRAMMAR_*_REWRITE_REASON`; `self/tests/allow-repo-commands.sh` `GRAMMAR_REWRITE` (the eleven rows of §6 first, each reason and word asserted), `GRAMMAR_NOT_REWRITTEN` | done |
| 4 — The planted-link approvals are gone | `self/tests/allow-repo-commands.sh` fixture links at "a >/dev/null b", `dir/esc`, ``dir/`x``; `DEFECT_NOT_APPROVED`, `DEFECT_PROMPT`, `DEFECT_CONTROLS` | done |
| 5 — Nothing else moves towards an approval | `NOTES.md` → "Rows that changed verdict" (every approval move is one of §1's three kinds); `NEWLY_APPROVABLE_STILL_JUDGED`, `WRITTEN_PROMPT`; hand-tried tier boundaries | done |
| 6 — Differential check 3 | `self/tests/hook-grammar-differential.sh` check 3; gate: 170,755 lines, 8,698 approved, bash 5.2 and zsh 5.9 green | done |
| 7 — The conventions | `CONVENTIONS.md` § Shell commands has all nine rows; but `hooks/README.md:1048-1050` and `:1056-1058` still describe the removed `quoted_separator_word`/`fails_closed` approval refusals | partial |
| Contract: an approval rests on the reader alone | `command_allowed`; only `bash_refuses` reads raw text, and it only refuses | done |
| Contract: narrowing | `NOTES.md` narrowing comparison; hand-tried tier boundaries listed above | done |
| Contract: the pattern check agrees with the shells | `pattern_matches`/`pattern_confined`, `PATTERN_PROMPT`/`PATTERN_ALLOW` (unquoted patterns, hidden names, absolute); the quoted-literal gap in `value_confined` is pre-existing, see above | done |
| Contract: the deny side did not move | no change to `never_judged`…`judged_tokens`; `policy.py`, `.claude/settings.json` absent from diff; verdict changes all listed in `NOTES.md` | done |
| Contract: bash is asked last and only withdraws | `command_allowed` tail; `main()` move ALLOW; `bash_refuses` args/env unchanged | done |
| Contract: tests were not weakened | moved rows with comments, none deleted; planted rows fail on main's hook; check 3 positive and negative rows | done |
| Contract: named constants, READMEs current, gate green | constants at `hooks/allow-repo-commands.sh:426-490`, `:1190-1240`; gate green; `hooks/README.md` drift (item 7) | partial |
| Contract: deviations recorded in NOTES.md | `NOTES.md` → Deviations | done |

## Deviations from the brief

- [decide] `echo a \> b` moves from a prompt to sent back (backslash reason), a deny outside §6's eleven rows, because its repair `echo a '>' b` is newly approvable (`NOTES.md` → Deviations).
- [decide] The brace expansion stays reachable from the approval as a refusal only (`literal_braces_allowed`), against item 1's "the brace expansion … leave[s] the approval path", so that `cat '{a,/etc/passwd}'` keeps prompting as on main.
- [note] The third newly approvable kind is read as "any quoted literal `fails_closed` refused" (e.g. `echo '$(git push origin main)'`, ``git log -1 --format='`x`'``), not only a git line with `case` or a single-quoted `$(`.
- [note] bash is also asked before the orchestrator's record-move ALLOW in `main()`, which does not go through `command_allowed`; this only narrows.
- [note] `cd <root>/src;` and `ls src # git rebase main` move from ALLOW to sent back outside §6's eleven; both are §1 shapes that item 3 covers.
