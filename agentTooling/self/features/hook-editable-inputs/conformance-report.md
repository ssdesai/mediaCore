## Conformance

| Item | Evidence | Result |
|---|---|---|
| 1 | `hooks/allow-repo-commands.sh` `names_protected_path`/`protected_reason` wired into `main()` (ask, or deny when headless); `hook-editable-inputs.sh` `PROTECTED_WRITES` (cp/mv/tee/redirect into rulings.md in both layouts, headless deny), `PROTECTED_READS` (`cat` still approved), `REWRITE_SHAPES`; README G8 and LIFECYCLE rule 6 state what stays best-effort | done |
| 2 | `orchestrator_record_is_stranded` replaces the `roots.py` subprocess in `orchestrator_stranded_own_record`; `hook-editable-inputs.sh` `CLASSIFIERS`/`NOT_STRANDED` (edited classifier approves no shipped-record move), untouched classifier still approves a stranded own record, `CLASSIFIER_AGREES`; PROTECTED_WRITES covers `analysis/roots.py`, `hooks/*`, and `.git/config` writes; `orchestration-start.sh` left open and recorded in `self/BACKLOG.md` ("An edited `analysis/roots.py` still decides `orchestration-start.sh`'s refusals") | done |
| 3 | `config_records`/`config_key_allowed`/`config_allows`, with `CONFIG_ALLOWED_KEYS` and related tables in `allow-repo-commands.sh`, wired into `subcommand_allowed`, `own_push_config_allows` and the record move (`move_config_allows`); `hook-editable-inputs.sh` `SOURCES`/`BAD_KEYS` (repo, global, include, includeIf, worktree, env sources; `!` alias, `core.pager`, `diff.external`, `core.fsmonitor`, `core.hooksPath`, unknown key), `COMMON_KEYS`/`CLOUD_KEYS` still approve, live cloud row; `hook-cloud-profile.sh` Q11; writes to `.git/config` and `config.worktree` covered by PROTECTED_WRITES | done |
| 4 | `hooks/README.md` contract rows G8, G9, G10 each name their tests, and the best-effort list names what is left; `self/BACKLOG.md` removes or narrows the three named entries (git config entry, `roots.py` entry, rulings entry), each narrowed with remaining assertions | done |

## Out of scope

- None
