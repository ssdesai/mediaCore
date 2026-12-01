# orchestration-classifier-gaps — notes

## Rulings made in the build

1. **Union of every fence, not "refuse a record with more than one fence".** The entry offered
   both. The union keeps a record that legitimately grew a second fence classifiable, and it is
   the reading the hook's G9 decision already half-used (it refused on any fence listing
   agentTooling). Every fence must also parse as a record: one fence that does not makes the
   whole record unclassifiable, earlier or last, so a planted or broken fence can never hide a
   repo from the classifier.
2. **One reading, shared, so the hook and `roots.py` cannot disagree.** The fence reading
   (`record_repo_keys`) lives in `hooks/orchestrator_role.py`, the module that already reads
   every fence of a record for the role, and the name normalization (`repo_display_name`,
   `record_repo_key`) in `hooks/shared_rules.py`; `roots.py`, the hook and
   `capture_planning.repo_display_name` all call them. `shared_rules.py` keeps its stdlib
   `re`/`sys`-only rule, which is why JSON parsing went to `orchestrator_role.py`.
3. **The hook now takes the union for the consuming repo too.** It used to require the LAST
   fence to list the consumer; under the union rule `roots.py` calls a record whose consumer
   feature is in an earlier fence only stranded, and prescribes the `git mv`. The hook approves
   that move now, so an orchestrator following the start's own remedy is not stopped. Every
   other way the hook is stricter or equal: agentTooling spelled `agentTooling.git`,
   `"agentTooling "` or as its origin URL beside the consumer used to be approved as stranded
   (a move that would delete an agentTooling wave from the consumer's `agentTooling/`) and is
   now refused; a `repo` that is no string or is missing used to read as `""` and is now
   unclassifiable.
4. **A folder with no README stays agentTooling's own** (`CLAIM_OWN`): the entry is about a
   README that exists but cannot be read as a record; a folder with no record in it is no record.
5. **The R6 fixture `fence-last` changed sides.** It held "a consumer feature in an earlier
   fence only is agentTooling's own", the last-fence-only rule this feature removes; it is now an
   R15 case asserting stranded.

## Brief facts found untrue

- The brief says `feature-start.sh` has a "no-brief notice"; it has none. The one-notice
  degradation is `run-review.sh`'s and the close's (`LIFECYCLE.md` → Rollout), unchanged here.
