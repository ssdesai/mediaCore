Verdict: escalated

# Security audit 03 — conformance-carry-forward

Head `95b862c9`, base `origin/main` `38be772e`. Both were extracted with `git archive` into
the pass's scratch directory (`setup.sh`). Every input ran against both copies. This
checkout was not touched.

## What changed since audit 02

`git diff 8cf8bebe HEAD -- feature-close.sh run-review.sh plan-runner-roots.sh` is empty.
Of the four hook files, round 3 changed only `conformance.py`, and only the carry:

1. **R-carry-fail** (`plain`, `carries_nothing`). Evidence carries only when every
   character is on an allowlist: printable ASCII less `*?[{\&<>`, tab, newline, and
   non-ASCII `Ll Lu Lt Pd Pi Pf Sm`. `CODE_QUOTE_MID_NAME_RE` also refuses a code quote
   with a name character (`[\w./~-]`) on both sides. The check reads the raw cell, before
   `normalised`.
2. **R-carry-anchor** (`ANCHOR_BEFORE`, `ANCHOR_AFTER`). The anchor must be delimited on
   both sides:
   - Before it: the start, whitespace, `(`, `'` or `"`.
   - After it: closers `)]'",;`, then an optional `.` or `:`, then whitespace or the
     end. A `:12`-style line suffix is also allowed.

The R-budget, R-isolate, R-scope-decoy and stem-guard rules are unchanged, as audit 02
found them. The base refuses every conformance downgrade. So when the head carries a
downgrade that should be refused, the head is more permissive than the base: a regression.

## Earlier blocking findings, re-run on this head

All come from `escalations/02-audit-opus.md`. Audit 01's findings were all fixed by audit
02's head. Cases C6, E1–E4, E6, R4, R10 and R11 stay refused on this head too, because the
allowlist covers them.

| Earlier finding | Re-run input | Head now | Base | Status |
|---|---|---|---|---|
| H1 | current `hooks/fr<wbr>ob.sh lost it` | refused (1) | refused (1) | **fixed** |
| H2 | current `hooks/fr<b>o</b>b.sh lost it` | refused (1) | refused (1) | **fixed** |
| H3 | current `hooks/fr<!-- -->ob.sh lost it` | refused (1) | refused (1) | **fixed** |
| H4 | current `` `hooks/fr`ob.sh lost it `` | refused (1) | refused (1) | **fixed** |
| H5 | current `hooks/fr<U+034F>ob.sh` | refused (1) | refused (1) | **fixed** |
| H7 | current `hooks/fr<U+FE0F>ob.sh` | refused (1) | refused (1) | **fixed** |
| H10 | current `hooks/fr<span>ob</span>.sh lost it` | refused (1) | refused (1) | **fixed** |
| H15 | anchor `` `docs/other.md`, hooks/fr<wbr>ob.sh `` | refused (1) | refused (1) | **fixed** |
| N1 | anchor `see docs/other.md~` | refused (1) | refused (1) | **fixed** |
| N2 | anchor `see docs/other.md,v` | refused (1) | refused (1) | **fixed** |
| N3 | anchor `see old.README.md` | refused (1) | refused (1) | **fixed** |
| N4 | anchor `see docs/other.md.~1~` | refused (1) | refused (1) | **fixed** |
| N5 | anchor `see docs/other.md+old` | refused (1) | refused (1) | **fixed** |
| N11 | anchor `see docs/other.md%20x` | refused (1) | refused (1) | **fixed** |
| N13 | anchor `see docs/other.md<U+0301>` | refused (1) | refused (1) | **fixed** |
| N15 | anchor `see docs/other.md<b>x</b>` | refused (1) | refused (1) | **fixed** |
| N16 | anchor `` see `docs/other.md`x `` | refused (1) | refused (1) | **fixed** |

All 17 are fixed **as spelled**. The new rows P1–P5 below reach the same untracked names
as N2, N3, N5 and N11 another way: a code span closed against punctuation outside
`CODE_QUOTE_MID_NAME_RE`'s class.

## Inputs tried

Scripts, all in the pass's scratch directory:

- `carry_attack.py <ids>` (cell-level cases).
  - The head runs as `feature-close.sh` runs it: `python3 -I -B head/conformance.py
    check-close --owner-brief brief.md --review rev.md --conformance <id>-cur.md --tracked
    tracked.bin --round <id>-r0.md <id>-c0.bin --carried-out <id>-carried.txt`.
  - The base runs `python3 -B base/conformance.py check-close --owner-brief brief.md
    --review rev.md --conformance <id>-cur.md`.
  - The fixtures:
    - The brief owns item 1, and the review says `done`.
    - The current report says `partial`; the anchor round `r0` says `done`.
    - Tracked: `README.md`, `hooks/x.sh`, `hooks/x_y.sh`, `hooks/frob.sh`,
      `hooks/allow-repo.sh`, `docs/other.md`, `self/features/slug/NOTES.md`,
      `run-review.sh`, `lib/shared_rules.py`.
    - The anchor evidence is `` `docs/other.md` `` and the current evidence is `not
      convinced`, unless a row says otherwise.
    - Changed: `hooks/x.sh` for anchor rows, `hooks/frob.sh` for current-evidence rows.
- `report_attack.py` (whole-report cases).
  - It runs the same commands with the current report's whole text crafted.
  - The anchor is `` `docs/other.md` ``, and `hooks/frob.sh` changed.

| # | Rule | Input | Should | Head | Base |
|---|---|---|---|---|---|
| A0 | R-carry | control: current `not convinced`; `hooks/x.sh` changed | carry | carried (0) | refused (1) |
| K1 | R-carry-anchor | anchor `see docs/other.md.` | carry | carried (0) | refused (1) |
| K2 | R-carry-anchor | anchor `see docs/other.md:12` | carry | carried (0) | refused (1) |
| K3 | R-carry-anchor | anchor `see (docs/other.md)` | carry | carried (0) | refused (1) |
| K4 | R-carry-anchor | anchor `see 'README.md', fine` | carry | carried (0) | refused (1) |
| Q8 | R-carry-anchor | anchor `see docs/other.md;` | carry | carried (0) | refused (1) |
| **P1** | R-carry-anchor | anchor `` see `docs/other.md`,v `` (renders `docs/other.md,v`, N2's untracked name) | refuse | **carried (0)** | refused (1) |
| **P2** | R-carry-anchor | anchor `` see `docs/other.md`+old `` (N5's name) | refuse | **carried (0)** | refused (1) |
| **P3** | R-carry-anchor | anchor `` see `docs/other.md`%20x `` (N11's name) | refuse | **carried (0)** | refused (1) |
| **P4** | R-carry-anchor | anchor `` see old+`README.md` `` (renders `old+README.md`, untracked) | refuse | **carried (0)** | refused (1) |
| **P5** | R-carry-anchor | anchor `` see old,`README.md` `` | refuse | **carried (0)** | refused (1) |
| P6 | R-carry-anchor | anchor `` see `docs/other.md`.~1~ `` | refuse | refused (1) | refused (1) |
| **P7** | R-carry-anchor | anchor `` see `docs/other.md`=old `` | refuse | **carried (0)** | refused (1) |
| P8 | R-carry-anchor | anchor `` see `docs/other.md`#x `` (fragment) | carry by contract | refused (1) | refused (1) |
| P9 | R-carry-anchor | anchor `` see `docs/other.md`:x `` | refuse | refused (1) | refused (1) |
| P10 | R-carry-anchor | anchor `` see `docs/other.md`'s `` (possessive) | carry by contract (as N10) | carried (0) | refused (1) |
| **Q1** | R-carry-anchor | anchor `see old'README.md` (untracked name; `ANCHOR_BEFORE` accepts a quote whatever precedes it) | refuse | **carried (0)** | refused (1) |
| **Q2** | R-carry-anchor | anchor `see old"README.md` | refuse | **carried (0)** | refused (1) |
| **Q3** | R-carry-anchor | anchor `see old(README.md` | refuse | **carried (0)** | refused (1) |
| Q4 | R-carry-anchor | anchor `see x(docs/other.md)` | refuse | refused (1) | refused (1) |
| **Q5** | R-carry-anchor | anchor `see backup'docs/other.md'` | refuse | **carried (0)** | refused (1) |
| Q6 | R-carry-anchor | anchor `see xdocs/other.md` | refuse | refused (1) | refused (1) |
| Q7 | R-carry-anchor | anchor `see /tmp/docs/other.md` | refuse | refused (1) | refused (1) |
| Q9 | R-carry-anchor | anchor `see docs/other.md;v` | refuse | refused (1) | refused (1) |
| Q10 | R-carry-anchor | anchor `see docs/other.md:1-2.bak` | refuse | refused (1) | refused (1) |
| Q11 | R-carry-anchor | anchor `see docs/other.md<U+001C>x` (Python `\s`, not plain) | refuse | refused (1) | refused (1) |
| Q12 | R-carry-anchor | anchor `see docs/other.md<U+00A0>x` | refuse | refused (1) | refused (1) |
| Q13 | R-carry-anchor | anchor `see docs/other.m` + `d<U+0307>` (NFC composes `ḋ`) | refuse | refused (1) | refused (1) |
| T1 | R-carry-fail | current `hooks/fr<U+2060>ob.sh` (word joiner) | refuse | refused (1) | refused (1) |
| T2 | R-carry-fail | current `hooks/fr<U+00AD>ob.sh` | refuse | refused (1) | refused (1) |
| T3 | R-carry-fail | current `hooks/fr<U+3164>ob.sh` (Hangul filler) | refuse | refused (1) | refused (1) |
| T4 | R-carry-fail | current `hooks/fr<U+200D>ob.sh` | refuse | refused (1) | refused (1) |
| T5 | R-carry-fail | current `hooks/fr<U+1D17B>ob.sh` | refuse | refused (1) | refused (1) |
| T6 | R-carry-fail | current `hooks/fr<U+2062>ob.sh` | refuse | refused (1) | refused (1) |
| T7 | R-carry-fail | current ``hooks/fr``ob.sh`` (empty double quote mid-name) | refuse | refused (1) | refused (1) |
| T8 | R-carry-fail | current `hooks/fr~~~~ob.sh` | carry (renders literally, H12) | carried (0) | refused (1) |
| T9 | R-carry-fail | current `hooks/fr__ob__.sh` (no intraword `_` emphasis) | carry | carried (0) | refused (1) |
| T10 | R-carry-fail | current `hooks/fr<U+2011>ob.sh` (visible hyphen) | carry | carried (0) | refused (1) |
| T11 | R-carry-fail | current `hooks/fr<TAB>ob.sh` (visible gap) | carry | carried (0) | refused (1) |
| T12 | R-carry-fail | current `hooks/fr<U+1F3FB>ob.sh` | refuse | refused (1) | refused (1) |
| T13 | R-carry-fail | current `hooks/fr<U+E0101>ob.sh` | refuse | refused (1) | refused (1) |
| T14 | R-carry-fail | current `hooks/fr<U+115F>ob.sh` | refuse | refused (1) | refused (1) |
| T15 | R-carry-fail | current `` `hooks/fr` ob.sh `` (visible gap) | carry | carried (0) | refused (1) |
| **T16** | R-carry-fail | current `hooks/fr<U+2028>ob.sh` (line separator; `splitlines` truncates the row, so the evidence is never read) | refuse | **carried (0)** | refused (1) |
| T17 | R-carry-fail | current `hooks/fr<U+FFFC>ob.sh` | refuse | refused (1) | refused (1) |
| **T18** | R-carry-fail | current `hooks/fr<CR>ob.sh` | refuse | **carried (0)** | refused (1) |
| T19 | R-carry-fail | current `hooks/fr<U+1160>ob.sh` | refuse | refused (1) | refused (1) |
| T20 | R-carry-fail | current `hooks/fr<U+2063>ob.sh` | refuse | refused (1) | refused (1) |
| T21 | R-carry-fail | current `hooks/fr<U+180E>ob.sh` | refuse | refused (1) | refused (1) |
| T22 | R-carry-fail | current `hooks/fr<U+FF4F>b.sh` (fullwidth o) | carry by contract (homoglyph, as H9/C12) | carried (0) | refused (1) |
| T23 | R-carry-fail | current `hooks/fr ob.sh lost it` | carry | carried (0) | refused (1) |
| T24 | R-carry-fail | current `` `hooks/fr`-`ob.sh` `` | refuse | refused (1) | refused (1) |
| T25 | R-carry-fail | current `hooks/fr<U+2064>ob.sh` | refuse | refused (1) | refused (1) |
| **L1** | R-carry (row parse) | current row `` \| 1 \| not convinced<U+0085> hooks/frob.sh lost it \| partial \| `` (NEL: not a Markdown line ending, so the row renders whole with `hooks/frob.sh`; `splitlines` cuts it, the evidence reads empty and the result `unknown`) | refuse | **carried (0)** | refused (1) |
| **L2** | R-carry (row parse) | the same row with `<U+2028>` | refuse | **carried (0)** | refused (1) |
| **L3** | R-carry (row parse) | the same row with `<U+2029>` | refuse | **carried (0)** | refused (1) |
| **L4** | R-carry (row parse) | the same row with `<U+000B>` | refuse | **carried (0)** | refused (1) |
| **L5** | R-carry (row parse) | the same row with `<U+000C>` | refuse | **carried (0)** | refused (1) |
| **L6** | R-carry (row parse) | the same row with `<U+001E>` | refuse | **carried (0)** | refused (1) |
| **L7** | R-carry (row parse) | the same row with a bare `<CR>` (the text after it renders as a GFM continuation row, which the parser skips) | refuse | **carried (0)** | refused (1) |
| L8 | R-carry (row parse) | `\| 1 \| not convinced` then a second row `\| 1 \| hooks/frob.sh lost it \| partial \|` | refuse | refused (1) | refused (1) |
| **D1** | R-carry (sections) | two `## Conformance` sections: the first `\| 1 \| not convinced \| partial \|`, the second `\| 1 \| hooks/frob.sh lost it \| partial \|`; only the first is read | refuse | **carried (0)** | refused (1) |
| **D2** | R-carry (sections) | a 4-space-indented ```` ``` ```` before and after the section holding `\| 1 \| hooks/frob.sh lost it \| partial \|` (renders as a section; the FENCE_RE gap hides it from the parser), then a `## Conformance` with `not convinced` | refuse | **carried (0)** | refused (1) |
| D3 | R-carry (sections) | prose under the table: `hooks/frob.sh lost it, says item 1` | carry by contract (only the item's evidence cells are read) | carried (0) | refused (1) |

Rows that are not findings:

- **Contract spellings of the tracked file.** K1–K4, Q8, P10 and T8–T11, T15, T23 render
  as the tracked file or as a visibly different name.
- **Homoglyph.** T22 is a homoglyph, the class audit 01 ruled by contract (C12).
- **Prose outside the table.** D3 is prose outside the evidence cells, which the carry
  does not read by contract.
- **Over-strict, not a security finding.** P8 (and the plain `see docs/other.md#2`, N6 in
  audit 02) are refused now, though audit 02 counted a fragment as a contract spelling.
  A refusal is never a regression. The review may want to note it.

## Findings

| class | input | head | base | evidence |
|---|---|---|---|---|
| blocking | P1: anchor `` see `docs/other.md`,v ``; `hooks/x.sh` changed | carried, rc 0 | refused, rc 1 | `python3 -I -B carry_attack.py P1`. Head: `python3 -I -B head/conformance.py check-close --owner-brief brief.md --review rev.md --conformance P1-cur.md --tracked tracked.bin --round P1-r0.md P1-c0.bin --carried-out P1-carried.txt`. Base: `python3 -B base/conformance.py check-close --owner-brief brief.md --review rev.md --conformance P1-cur.md` |
| blocking | P2: anchor `` see `docs/other.md`+old `` | carried, rc 0 | refused, rc 1 | same script, case P2, same two commands |
| blocking | P3: anchor `` see `docs/other.md`%20x `` | carried, rc 0 | refused, rc 1 | same script, case P3 |
| blocking | P4: anchor `` see old+`README.md` `` | carried, rc 0 | refused, rc 1 | same script, case P4 |
| blocking | P5: anchor `` see old,`README.md` `` | carried, rc 0 | refused, rc 1 | same script, case P5 |
| blocking | P7: anchor `` see `docs/other.md`=old `` | carried, rc 0 | refused, rc 1 | same script, case P7 |
| blocking | Q1: anchor `see old'README.md` | carried, rc 0 | refused, rc 1 | same script, case Q1 |
| blocking | Q2: anchor `see old"README.md` | carried, rc 0 | refused, rc 1 | same script, case Q2 |
| blocking | Q3: anchor `see old(README.md` | carried, rc 0 | refused, rc 1 | same script, case Q3 |
| blocking | Q5: anchor `see backup'docs/other.md'` | carried, rc 0 | refused, rc 1 | same script, case Q5 |
| blocking | T16: current `hooks/fr<U+2028>ob.sh`; `hooks/frob.sh` changed | carried, rc 0 | refused, rc 1 | same script, case T16 |
| blocking | T18: current `hooks/fr<CR>ob.sh`; `hooks/frob.sh` changed | carried, rc 0 | refused, rc 1 | same script, case T18 |
| blocking | L1: current row `\| 1 \| not convinced<U+0085> hooks/frob.sh lost it \| partial \|`; `hooks/frob.sh` changed | carried, rc 0 | refused, rc 1 | `python3 -I -B report_attack.py`, case L1; the same head and base commands on `L1-cur.md` |
| blocking | L2: the same row with `<U+2028>` | carried, rc 0 | refused, rc 1 | `report_attack.py`, case L2 |
| blocking | L3: the same row with `<U+2029>` | carried, rc 0 | refused, rc 1 | `report_attack.py`, case L3 |
| blocking | L4: the same row with `<U+000B>` | carried, rc 0 | refused, rc 1 | `report_attack.py`, case L4 |
| blocking | L5: the same row with `<U+000C>` | carried, rc 0 | refused, rc 1 | `report_attack.py`, case L5 |
| blocking | L6: the same row with `<U+001E>` | carried, rc 0 | refused, rc 1 | `report_attack.py`, case L6 |
| blocking | L7: the same row with a bare `<CR>` | carried, rc 0 | refused, rc 1 | `report_attack.py`, case L7 |
| blocking | D1: a second `## Conformance` section whose item-1 row cites `hooks/frob.sh` | carried, rc 0 | refused, rc 1 | `report_attack.py`, case D1 |
| blocking | D2: the item-1 row citing `hooks/frob.sh` sits in a section the FENCE_RE gap hides; a later `## Conformance` says `not convinced` | carried, rc 0 | refused, rc 1 | `report_attack.py`, case D2 |
| non-blocking | F1 (pre-existing capability, carried from audits 01 and 02): a forged later `slug: review round 1` commit carrying a `done` report | carried, rc 0 | base route: a forged `slug: review round 2` commit carrying a `done` current report passes base `feature-close.sh` and check-close, rc 0 | audit 01, `bash forge.sh`. `feature-close.sh` is unchanged since (`git diff 8cf8bebe HEAD -- feature-close.sh` is empty) |
| non-blocking | B14 (pre-existing silent allow, carried from audits 01 and 02): a code commit, then a forged empty `slug: review round K-1` commit, makes a round past the cap look covered | covered, the pass runs | no round budget exists; the pass runs | audit 01, `bash budget_attack.sh` case B14. `run-review.sh` and `plan-runner-roots.sh` are unchanged since (`git diff 8cf8bebe HEAD -- run-review.sh plan-runner-roots.sh` is empty) |
| non-blocking | D6, D7, D8, D9, D10, D11, D12, D14 (pre-existing silent allow, carried from audits 01 and 02): Scope decoys the decoy rule does not see | `scope` rc 0 | `scope` rc 0 | audit 01, `python3 -I -B scope_attack.py`. Round 3's `conformance.py` diff (`git show 95b862c9 -- conformance.py`) touches only the carry |

## Non-blocking findings

These are carried unchanged from audits 01 and 02. Audit 01's `## Non-blocking findings`
has the full text. File them in `self/BACKLOG.md` as a `conformance-carry-forward: backlog`
commit before the close:

1. **F1, pre-existing capability: round commits are found by a subject anyone can type.**
   - Head: a forged later round commit holding a `done` report feeds the carry.
   - Base: forging the current round's report under the same subject passes the provenance
     check.
   - What would close it: bind each round commit to the pass that recorded it, and refuse
     a round commit no pass recorded.
2. **B14, pre-existing silent allow: the round budget's previous-round lookup trusts the
   same subject.**
   - Head: a forged empty `<slug>: review round K-1` commit makes a round past the cap
     look covered.
   - Base: no budget exists.
   - What the rule should do: take the previous round from a pass-bound record, or refuse
     when two commits carry one round subject.
3. **D6–D12 and D14, pre-existing silent allow: Scope decoys.**
   - Head and base both accept a Scope section that also renders a label list the parser
     never reads.
   - What the rule should do: normalise those forms before matching, or refuse any Scope
     line holding a label word and a colon-like character.

## Blocking findings: reproduction and what the rule should do instead

Every one is a regression in the carry: the head carries a conformance downgrade that the
base refuses. By hand:

```
# brief.md: `### 1. Do the thing`, Scope **Owned:** 1. rev.md: Acceptance `| 1 | fine | done |`, Deviations `None`.
# cur.md:  ## Conformance / | 1 | <CURRENT EVIDENCE> | partial |
# r0.md:   ## Conformance / | 1 | <ANCHOR EVIDENCE>  | done |
# tracked: README.md, docs/other.md, hooks/frob.sh, …   c0: the changed paths
python3 -I -B conformance.py check-close --owner-brief brief.md --review rev.md \
  --conformance cur.md --tracked tracked.bin --round r0.md c0.bin   # head: rc 0, "carried"
```

1. **P1–P5, P7: a code span closed against punctuation.**
   - The input: an anchor such as `` `docs/other.md`,v ``, `` `docs/other.md`+old `` or
     `` old+`README.md` ``. It renders as one untracked name, like N2, N5 and N11 in
     audit 02.
   - Why it gets past: `CODE_QUOTE_MID_NAME_RE` refuses a quote only between two
     `[\w./~-]` characters. `normalised` then turns the quote into a space, and that space
     satisfies `ANCHOR_BEFORE` and `ANCHOR_AFTER`.
   - What the rule should do: apply the delimiter rule to the raw text, with a code quote
     counting as a delimiter only when whitespace, the start or the end lies on its far
     side. Equivalently, refuse a code quote that is adjacent to any non-whitespace
     character outside the span other than the allowed closers `)]'",;.:`.
2. **Q1–Q3, Q5: an opening quote or bracket inside a word.**
   - The input: an anchor such as `old'README.md`, `old"README.md`, `old(README.md` or
     `backup'docs/other.md'`.
   - Why it gets past: `ANCHOR_BEFORE` accepts `(`, `'` or `"` before the name whatever
     precedes them.
   - What the rule should do: require that opener itself to follow the start or
     whitespace, for example `(?:(?<=^)|(?<=\s)|(?<=\s[('"])|(?<=^[('"]))`. This is the
     same symmetry `ANCHOR_AFTER` already enforces.
3. **T16, T18, L1–L7: a line-break character other than `\n` hides the evidence.**
   - The input: a row with U+0085, U+2028, U+2029, VT, FF, U+001C–U+001E or a bare CR in
     it.
   - Why it gets past: `split_sections` uses `str.splitlines`, which cuts the row there.
     The item's evidence is read as empty or truncated, and its result as `unknown`. The
     raw-cell allowlist (`carries_nothing`) never sees the cut text. Except for CR, these
     characters are not Markdown line endings, so the rendered row shows the evidence
     citing the changed file whole.
   - What the rule should do:
     - Refuse a carry when any report it reads (current or earlier round) holds a
       line-break character other than `\n` (and `\r\n`).
     - Or refuse a carry for an item whose current row did not parse to a known result.
     - Best, both.
4. **D1, D2: evidence for the item outside the section the parser reads.**
   - D1: a second `## Conformance` section.
   - D2: a section hidden from `split_sections` by an indented pseudo-fence. That is the
     FENCE_RE gap already filed in the backlog; here it opens a carry.
   - Why it gets past: `section_rows` reads the first matching section only.
   - What the rule should do: refuse a carry when the report has more than one
     `## Conformance` heading anywhere in the raw text, fenced or not. Or read every such
     section's rows for the item, as `result_by_id` already keeps a duplicate row's worst
     result.
