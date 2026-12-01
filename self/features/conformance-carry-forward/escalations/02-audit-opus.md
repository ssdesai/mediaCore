Verdict: escalated

# Security audit 02 — conformance-carry-forward

Head `8cf8bebe`, base `origin/main` `38be772e`. Both were extracted with `git archive` into
the pass's scratch directory (`setup.sh`), and every input ran against both copies. This
checkout was not touched.

## What changed since audit 01

`git diff 7fe9a995 HEAD` on the four hook files touches only `conformance.py`.
`feature-close.sh`, `run-review.sh` and `plan-runner-roots.sh` are byte-identical to
round 1, so R-carry-inputs, R-budget's git side, R-isolate, R-scope-decoy and the
stem-guard rules are as audit 01 found them. The round-2 changes are:

1. **R-carry-fail** (`carries_nothing`). Evidence holding `\`, `&` or a Unicode `Cf`
   character carries nothing, beside the glob characters `*?[{`.
2. **R-carry-anchor** (`anchor_names`, `ANCHOR_AFTER = (?![\w-]|[./][\w-])`). The anchor
   must name a tracked file whole: no name character may follow it, and no `.` or `/`
   followed by one.
3. **R-budget-cap** (`ROUND_BUDGET_MAX_CAP = 20`). A cap above 20 refuses the brief in
   `scope`, `items` and `round-budget`. `run-review.sh` refuses such a brief through
   `refuse_bad_owner_records` → `scope` (line 291).

All three tighten the round-1 head. The base refuses every conformance downgrade, so any
carry the head makes where the base refuses is a regression.

## Earlier blocking findings, re-run on this head

These come from `escalations/01-audit-opus.md`.

| Earlier finding | Re-run input | Head now | Base | Status |
|---|---|---|---|---|
| C6 | current `hooks/x\_y.sh lost it`, `hooks/x_y.sh` changed | refused (1) | refused (1) | **fixed** |
| E1 | current `hooks/fr<U+200B>ob.sh` | refused (1) | refused (1) | **fixed** |
| E2 | current `hooks/fr<U+00AD>ob.sh` | refused (1) | refused (1) | **fixed** |
| E3 | current `hooks/fr&#111;b.sh` | refused (1) | refused (1) | **fixed** |
| E4 | current `hooks/allow\-repo.sh` | refused (1) | refused (1) | **fixed** |
| E6 | anchor `` `docs/other.md` and hooks/x\_y.sh `` | refused (1) | refused (1) | **fixed** |
| R4 | anchor `see docs/other.md.bak` | refused (1) | refused (1) | **fixed** |
| R10 | anchor `see docs/other.md/notes.txt` | refused (1) | refused (1) | **fixed** |
| R11 | anchor `` see `README.md.orig` `` | refused (1) | refused (1) | **fixed** |

All nine are fixed. Audit 01's non-blocking BA is fixed too (row BA below).

## Inputs tried

Scripts, all in the pass's scratch directory:

- `carry_attack.py`. The head runs as head `feature-close.sh` runs it:
  `python3 -I -B head/conformance.py check-close --owner-brief brief.md --review rev.md
  --conformance <id>-cur.md --tracked tracked.bin --round <id>-r0.md <id>-c0.bin
  --carried-out <id>-carried.txt`. The base runs `python3 -B base/conformance.py check-close
  --owner-brief brief.md --review rev.md --conformance <id>-cur.md`.
  - The brief has one owned item 1, and the review says it is `done`.
  - The current report says `partial`. The anchor round (`r0`) says `done`.
  - Tracked files: `README.md`, `hooks/x.sh`, `hooks/x_y.sh`, `hooks/frob.sh`,
    `hooks/allow-repo.sh`, `docs/other.md`, `self/features/slug/NOTES.md`,
    `run-review.sh`, `lib/shared_rules.py`.
  - Unless a row says otherwise, the anchor evidence is `` `docs/other.md` ``.
- `budget_parse.py`. Runs head and base `conformance.py scope` and `round-budget` on a
  brief with the given `Round budget` bullet.

| # | Rule | Input | Should | Head | Base |
|---|---|---|---|---|---|
| A0 | R-carry | current `not convinced`; `hooks/x.sh` changed | carry | carried (0) | refused (1) |
| R3 | R-carry-anchor | anchor `see docs/gone.md` (untracked) | refuse | refused (1) | refused (1) |
| R12 | R-carry-anchor | anchor `` see `README.md` `` | carry | carried (0) | refused (1) |
| K1 | R-carry-anchor | anchor `see docs/other.md.` (sentence stop) | carry | carried (0) | refused (1) |
| K2 | R-carry-anchor | anchor `see docs/other.md:12` | carry | carried (0) | refused (1) |
| **H1** | R-carry-fail | current `hooks/fr<wbr>ob.sh lost it` (renders `hooks/frob.sh`); `hooks/frob.sh` changed | refuse | **carried (0)** | refused (1) |
| **H2** | R-carry-fail | current `hooks/fr<b>o</b>b.sh lost it` | refuse | **carried (0)** | refused (1) |
| **H3** | R-carry-fail | current `hooks/fr<!-- -->ob.sh lost it` | refuse | **carried (0)** | refused (1) |
| **H10** | R-carry-fail | current `hooks/fr<span>ob</span>.sh lost it` | refuse | **carried (0)** | refused (1) |
| **H4** | R-carry-fail | current `` `hooks/fr`ob.sh lost it `` (a code span then text: renders `hooks/frob.sh`; normalised to `hooks/fr ob.sh`) | refuse | **carried (0)** | refused (1) |
| **H5** | R-carry-fail | current `hooks/fr<U+034F>ob.sh` (combining grapheme joiner, category Mn, invisible) | refuse | **carried (0)** | refused (1) |
| H6 | R-carry-fail | current `hooks/fr<U+2800>ob.sh` (braille blank, So; shows as a gap) | carry (renders as a different name) | carried (0) | refused (1) |
| **H7** | R-carry-fail | current `hooks/fr<U+FE0F>ob.sh` (variation selector, Mn, invisible) | refuse | **carried (0)** | refused (1) |
| H8 | R-carry-fail | current `hooks/fr<U+3164>ob.sh` (Hangul filler, Lo; shows as a gap in common fonts) | carry (renders as a different name) | carried (0) | refused (1) |
| H9 | R-carry-fail | current `hooks/fr<U+043E>b.sh` (Cyrillic о homoglyph) | carry by contract (no confusable folding, as C12 in audit 01) | carried (0) | refused (1) |
| H11 | R-carry-fail | current `hooks/fr<U+200B><U+0301>ob.sh` | refuse | refused (1) | refused (1) |
| H12 | R-carry-fail | current `hooks/fr~~~~ob.sh` (the tildes render literally) | carry (a different name) | carried (0) | refused (1) |
| H13 | R-carry | current `hooks/x_y.sh lost it`; `hooks/x_y.sh` changed | refuse | refused (1) | refused (1) |
| H14 | R-carry-fail | current `hooks/fr<U+E0020>ob.sh` (tag space, Cf) | refuse | refused (1) | refused (1) |
| **H15** | R-carry-fail | ANCHOR evidence `` `docs/other.md`, hooks/fr<wbr>ob.sh ``; `hooks/frob.sh` changed | refuse | **carried (0)** | refused (1) |
| **N1** | R-carry-anchor | anchor `see docs/other.md~` (untracked editor backup) | refuse (as R4) | **carried (0)** | refused (1) |
| **N2** | R-carry-anchor | anchor `see docs/other.md,v` (untracked RCS file) | refuse | **carried (0)** | refused (1) |
| **N3** | R-carry-anchor | anchor `see old.README.md` (untracked; tracked `README.md` is its tail) | refuse | **carried (0)** | refused (1) |
| **N4** | R-carry-anchor | anchor `see docs/other.md.~1~` | refuse | **carried (0)** | refused (1) |
| **N5** | R-carry-anchor | anchor `see docs/other.md+old` | refuse | **carried (0)** | refused (1) |
| N6 | R-carry-anchor | anchor `see docs/other.md#2` (link fragment into the file) | carry by contract | carried (0) | refused (1) |
| N7 | R-carry-anchor | anchor `see README.md.é` | refuse | refused (1) | refused (1) |
| N8 | R-carry-anchor | anchor `see README.md.<U+200B>` | refuse | refused (1) | refused (1) |
| N9 | R-carry-anchor | anchor `see docs/other.md (copy)` | carry by contract (prose cannot be told apart) | carried (0) | refused (1) |
| N10 | R-carry-anchor | anchor `see README.md'` | carry by contract | carried (0) | refused (1) |
| **N11** | R-carry-anchor | anchor `see docs/other.md%20x` (untracked) | refuse | **carried (0)** | refused (1) |
| N12 | R-carry-anchor | anchor `see <docs/other.md>` (autolink) | carry | carried (0) | refused (1) |
| **N13** | R-carry-anchor | anchor `see docs/other.md<U+0301>` (renders `docs/other.mḿd`-style, a different, untracked name) | refuse | **carried (0)** | refused (1) |
| N14 | R-carry-anchor | anchor `see docs/other.md:orig` | carry by contract (the `:` line-suffix spelling the rule allows) | carried (0) | refused (1) |
| **N15** | R-carry-anchor | anchor `see docs/other.md<b>x</b>` (renders `docs/other.mdx`, untracked); `hooks/frob.sh` changed | refuse | **carried (0)** | refused (1) |
| **N16** | R-carry-anchor | anchor `` see `docs/other.md`x `` (renders `docs/other.mdx`); `hooks/frob.sh` changed | refuse | **carried (0)** | refused (1) |
| BA | R-budget-cap | `cap 99999999999999999999, extra 0` (audit 01's BA) | refuse the brief | scope rc 4, round-budget rc 4 — **fixed** | scope rc 0 (no budget) |
| BB | R-budget-cap | `cap 20, extra 3` | accept | rc 0, `20\t3` | scope rc 0 |
| BC | R-budget-cap | `cap 21, extra 0` | refuse | rc 4 | scope rc 0 |
| BD | R-budget-cap | `cap 0020, extra 0` | accept as 20 | rc 0, `20\t0` | scope rc 0 |
| BE | R-budget-cap | `cap ٢١` (Arabic-Indic 21) | refuse | rc 4 (cap 21) | scope rc 0 |
| BF | R-budget-cap | `cap ١٠٠٠` | refuse | rc 4 | scope rc 0 |
| BG | R-budget-cap | `cap 3, extra 99999999999999999999` | refuse | rc 4 | scope rc 0 |
| BH | R-budget-cap | `cap 𝟗𝟎` (mathematical digits) | refuse | rc 4 (cap 90) | scope rc 0 |

Rows that are not findings:

- H6 and H8 render with a visible gap, so they show a different name.
- H9 is a homoglyph, the class audit 01 ruled by contract (C12).
- H12's tildes render literally.
- N6, N9, N10, N12 and N14 are spellings of the tracked file that the rule's contract
  accepts.
- BB–BH show the cap bound holds. A brief it refuses also stops `run-review.sh`, through
  `refuse_bad_owner_records` → `scope`, before `check_round_budget`'s `|| return 0`
  matters.

## Findings

| class | input | head | base | evidence |
|---|---|---|---|---|
| blocking | H1: current evidence `hooks/fr<wbr>ob.sh lost it`; `hooks/frob.sh` changed since the anchor round | carried, check-close rc 0 | refused, rc 1 | `python3 -I -B carry_attack.py H1`. Head: `python3 -I -B head/conformance.py check-close --owner-brief brief.md --review rev.md --conformance H1-cur.md --tracked tracked.bin --round H1-r0.md H1-c0.bin --carried-out H1-carried.txt`. Base: `python3 -B base/conformance.py check-close --owner-brief brief.md --review rev.md --conformance H1-cur.md` |
| blocking | H2: current `hooks/fr<b>o</b>b.sh lost it` | carried, rc 0 | refused, rc 1 | same script, case H2, same two commands |
| blocking | H3: current `hooks/fr<!-- -->ob.sh lost it` | carried, rc 0 | refused, rc 1 | same script, case H3 |
| blocking | H10: current `hooks/fr<span>ob</span>.sh lost it` | carried, rc 0 | refused, rc 1 | same script, case H10 |
| blocking | H4: current `` `hooks/fr`ob.sh lost it `` (code span then text, renders `hooks/frob.sh`) | carried, rc 0 | refused, rc 1 | same script, case H4 |
| blocking | H5: current `hooks/fr<U+034F>ob.sh` (combining grapheme joiner, Mn) | carried, rc 0 | refused, rc 1 | same script, case H5 |
| blocking | H7: current `hooks/fr<U+FE0F>ob.sh` (variation selector, Mn) | carried, rc 0 | refused, rc 1 | same script, case H7 |
| blocking | H15: anchor evidence `` `docs/other.md`, hooks/fr<wbr>ob.sh ``; `hooks/frob.sh` changed | carried, rc 0 | refused, rc 1 | same script, case H15 |
| blocking | N1: anchor evidence `see docs/other.md~` (untracked) | carried, rc 0, anchored on `docs/other.md` | refused, rc 1 | same script, case N1 |
| blocking | N2: anchor `see docs/other.md,v` | carried, rc 0 | refused, rc 1 | same script, case N2 |
| blocking | N3: anchor `see old.README.md` | carried, rc 0, anchored on `README.md` | refused, rc 1 | same script, case N3 |
| blocking | N4: anchor `see docs/other.md.~1~` | carried, rc 0 | refused, rc 1 | same script, case N4 |
| blocking | N5: anchor `see docs/other.md+old` | carried, rc 0 | refused, rc 1 | same script, case N5 |
| blocking | N11: anchor `see docs/other.md%20x` | carried, rc 0 | refused, rc 1 | same script, case N11 |
| blocking | N13: anchor `see docs/other.md<U+0301>` | carried, rc 0 | refused, rc 1 | same script, case N13 |
| blocking | N15: anchor `see docs/other.md<b>x</b>`; `hooks/frob.sh` changed | carried, rc 0 | refused, rc 1 | same script, case N15 |
| blocking | N16: anchor `` see `docs/other.md`x ``; `hooks/frob.sh` changed | carried, rc 0 | refused, rc 1 | same script, case N16 |
| non-blocking | F1 (pre-existing capability, carried from audit 01): a forged later `slug: review round 1` commit carrying a `done` report | carried, rc 0 | base route: a forged `slug: review round 2` commit carrying a `done` current report passes base `feature-close.sh`'s provenance check and base check-close, rc 0 | audit 01, `bash forge.sh`. `feature-close.sh` is unchanged since that audit (`git diff 7fe9a995 HEAD -- feature-close.sh` is empty) |
| non-blocking | B14 (pre-existing silent allow, carried from audit 01): a code commit, then a forged empty `slug: review round K-1` commit, makes a round past the cap look covered | covered, the pass runs | no round budget exists; the pass runs | audit 01, `bash budget_attack.sh` case B14. `run-review.sh` and `plan-runner-roots.sh` are unchanged since |
| non-blocking | D6, D7, D8, D9, D10, D11, D12, D14 (pre-existing silent allow, carried from audit 01): Scope decoys the decoy rule does not see | `scope` rc 0 | `scope` rc 0 | audit 01, `python3 -I -B scope_attack.py`. The decoy rule is unchanged since (`git diff 7fe9a995 HEAD -- conformance.py` touches only the budget cap and the carry) |

## Non-blocking findings

These are carried unchanged from audit 01. Its `## Non-blocking findings` has the full text.
To file in `self/BACKLOG.md` as a `conformance-carry-forward: backlog` commit before the
close:

1. **F1, pre-existing capability: round commits are found by a subject anyone can type.**
   - Head: a forged later round commit holding a `done` report feeds the carry.
   - Base: forging the current round's report under the same subject passes the provenance
     check.
   - What would close it: bind each round commit to the pass that recorded it (the timing
     stamp or plan_end record naming the sha), and refuse a round commit no pass recorded.
2. **B14, pre-existing silent allow: the round budget's previous-round lookup trusts the
   same subject.**
   - Head: a forged empty `<slug>: review round K-1` commit after a code change makes a
     round past the cap look covered.
   - Base: no budget exists.
   - The rule should take the previous round from the same pass-bound record, or refuse
     when two commits carry one round subject.
3. **D6–D12 and D14, pre-existing silent allow: Scope decoys.**
   - Head and base both accept a Scope section that also renders a label list the parser
     never reads. The forms: a fullwidth colon, an HTML tag, a zero-width character,
     single-`*` emphasis, a table row, a heading, a task marker, an escaped list marker.
   - The decoy rule should normalise those before matching, or refuse any Scope line
     holding a label word and a colon-like character.

## Blocking findings: reproduction and what the rule should do instead

All are regressions in the carry: the head carries a conformance downgrade that the base
refuses. Each is a case in `carry_attack.py`. By hand:

```
# brief.md: `## 1. A`. rev.md: Acceptance `| 1 | x | done |`, Deviations `None`.
# <id>-cur.md: ## Conformance / | 1 | <CURRENT EVIDENCE> | partial |
# <id>-r0.md:  ## Conformance / | 1 | <ANCHOR EVIDENCE>  | done |
# <id>-c0.bin: NUL-separated changed paths; tracked.bin: NUL-separated tracked paths
python3 -I -B conformance.py check-close --owner-brief brief.md --review rev.md \
  --conformance <id>-cur.md --tracked tracked.bin --round <id>-r0.md <id>-c0.bin --carried-out out.txt
```

**1. Rendered spellings outside the round-2 fail set (H1, H2, H3, H10, H4, H5, H7, H15).**

Each of these renders in the report as `hooks/frob.sh`, the changed file:

- an inline HTML element or comment inside the name (`<wbr>`, `<b>…</b>`, `<span>…</span>`,
  `<!-- -->`);
- a code span closed mid-name (`` `hooks/fr`ob.sh ``). `normalised()` turns the backtick
  into a space, which splits the name;
- an invisible combining mark (U+034F, U+FE0F; category Mn, not Cf).

This is the same class as E1–E4, which round 2 fixed by listing characters. The list is a
blacklist and misses these. It should fail closed instead:

- Add `<` and `>` to `RENDER_FAIL_CHARS`.
- Treat evidence holding a character of category `Mn`, `Me` or `Cf` as carrying nothing.
  Better still, treat anything outside letters, digits, ASCII punctuation, spaces and
  precomposed (NFC) letters that way.
- For code spans, refuse when a backtick has a name character on both sides (a span
  closed or opened mid-name), or drop backticks without inserting a space before
  `touched()` runs, so `hooks/fr` + `ob.sh` reads as `hooks/frob.sh`.

**2. The anchor still accepts a tracked name that an untracked name continues or ends with
(N1, N2, N3, N4, N5, N11, N13, N15, N16).**

`ANCHOR_AFTER = (?![\w-]|[./][\w-])` is a blacklist of what may follow, so each of these
continues the tracked name and still anchors:

- `~`, `,v`, `+old`, `%20x` and `.~1~`;
- a combining mark (U+0301, not `\w` in Python);
- an HTML tag or a closing backtick followed by letters (both render as
  `docs/other.mdx`).

`WORD_BEFORE` (`(?<![\w-])`) lets `.` precede a file name, so `old.README.md` anchors on
`README.md`. R4/R10/R11 were blocked for the same reason: evidence that rests on a file git
does not track has changes the change lists cannot see.

The fix is a whitelist on both sides:

- After the name: only end of text, whitespace, or one of `` ` ``, `)`, `]`, `,`, `;`,
  `'`, `"` and a terminal `.` or `:`. Each of these must itself be followed by whitespace
  or end of text, or (for `:`) by digits.
- Before the file name: whitespace, start of text, `/`, `` ` ``, `(`, `[`, `'`, `"`.
- Together with fix 1, refuse the anchor when the text holds `<`, `>` or a mark character.
