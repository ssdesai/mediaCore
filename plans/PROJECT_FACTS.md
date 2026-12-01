# Project facts for plan authors

Repo-specific facts that plans must pin so cold-start executors don't re-derive them
by grepping. See `../agentTooling/AGENT_PLANS.md` → "Pin the facts executors would
otherwise hunt for". Copy the relevant lines into each plan that depends on them —
executors share no context, so repeating a fact across plans in a batch is correct.

## What this repo is

- A contract package, nothing else. `INTEGRATION.md` §3–5.1 and §11 are the spec the
  code implements; a plan quotes the section it implements rather than restating it.
- Package name `mediacore`, layout `src/mediacore/` (src layout), `hatchling` build,
  Python ≥ 3.11, Pydantic v2 only — no other **runtime** dependencies. Optional extra
  `s3` = `boto3`, needed only by an `s3://` bundle store and imported lazily, so the
  package still installs and imports with nothing but Pydantic. Dev extras: `pytest`,
  `ruff`, `boto3`, `moto[s3]`.

## Types

- All wire shapes live in `src/mediacore/release.py`; refs helpers in
  `src/mediacore/refs.py`; the fold in `src/mediacore/normalize.py`; bundle I/O in
  `src/mediacore/bundle.py`; the bundle store in `src/mediacore/store.py`. Public surface
  is re-exported from `src/mediacore/__init__.py`; consumers import
  `from mediacore import Release, ...`.
- Models are `extra="forbid"` and round-trip through `model_dump(mode="json")` /
  `model_validate` without loss.
- `SCHEMA_VERSION` is **3** and the package is **0.4.0** (`INTEGRATION.md` §12, §13
  2026-09-24). `Release.original_year: int | None`, after `released`, is the year the
  *work* was first released when this release is a reissue; `None` is absence (unknown,
  or this release is the original — `year` already is its year). Validated on
  `Release`: 1877 (`EARLIEST_ORIGINAL_YEAR`) to the current year inclusive, read at
  validation time, and never later than `year` when `year` is present. No issue/kind
  enum: presence is the reissue signal. A schema-1 or schema-2 bundle still reads with
  the field `None`; `write_bundle` stamps 3.
- Schema 2 / 0.3.0 (§13 2026-09-06) added `Track { position, title, artist, duration,
  credits }`: `artist` is the
  track-level artist a compilation prints, optional and defaulting to `None`, and `None`
  is absence — never "same as the release artist". Because extras are forbidden, adding
  a field is an on-disk shape change and not an additive one, which is why the schema
  and the minor version both moved; a schema-1 bundle still reads, and `read_bundle`
  still refuses anything newer than this install's `SCHEMA_VERSION`. No plan may
  reintroduce a vinyl-specific field alongside it: `artist` is neutral, and
  vinylCatalogue's `tracklist[].artist` is only its source.
- Every `refs` field is **evidence recorded by an external source**, never identity
  (`INTEGRATION.md` §4). All are optional and default to `{}`; no plan may make one
  required, privilege a source, or add uniqueness semantics anywhere.
- `MediaFile.file` / `AudioFile.file` are validated to be exactly
  `media/<sha256>.<ext>` for that entry's own digest, `<ext>` matching `[a-z0-9]{1,8}`,
  and `sha256` is a lowercase 64-character hex digest. Bundles reach both consumers as
  untrusted browser uploads, so this is a security boundary: never relax it, and never
  hand-write a `file` value in a test — derive it from the digest.
- `Release` has two cross-entry `model_validator`s beyond the single-entry checks
  above: every `sha256` shared by two or more `media`/`audio` entries must name the
  same `file` (one digest, one file — content addressing), and every
  `AudioFile.track_position` must equal some `Track.position` (an orphan audio file is
  rejected, not silently allowed). `AudioFile.size_bytes` requires `>= 0`.
  `read_bundle(verify=True)` additionally checks each `AudioFile`'s actual byte size on
  disk against `size_bytes`, and `read_bundle` unconditionally rejects a
  `release.json` whose `schema_version` is newer than this install's `SCHEMA_VERSION`
  (equal passes) — a forward-compatibility guard for a consumer running an older
  `mediacore` than the bundle was written with.
- `write_bundle` is atomic: it stages into a sibling temp directory and swaps it into
  place. A failed write leaves the previous `dest` intact, or nothing at all. It also
  **stamps** `schema_version` with this install's (`INTEGRATION.md` §12, §13
  2026-09-06): whatever version the `Release` carries, the file — and so
  `BundleStore.put`'s entry — is labelled with the shape it was written in, while
  reading still preserves the file's own version on the model. No plan may make the
  writer emit a version it did not write.
- `mediacore.store` (§5.1) adds `open_store(uri)` → `BundleStore` with exactly
  `list` / `open` / `put` and no delete, over `file://` and `s3://`. Key layout
  `<root>/<record ULID>/<exported_at, ISO basic>/<slug>/<bundle>`; `BundleEntry
  { record_id, exported_at, slug, uri, schema_version }` is always read from the entry's
  `release.json` (the `provenance` entry whose `kind` is `vinylcat`, plus a derived
  slug), never from the key. A re-export is a new version beside the old and `put` refuses an existing one; `open`
  verifies through `read_bundle` and refuses a newer `schema_version`, while `list`
  reports it without validating. No plan may add a delete, an overwrite, or key parsing.
- `normalize_text` must equal `vinylcat.normalize.normalize_text`
  (`~/dev/vinylCatalogue/src/vinylcat/normalize.py`): NFKD, drop combining marks,
  uppercase, collapse whitespace, strip. `normalize_catno` likewise strips non-alnum.

## Fixture

- `fixtures/its-saxy/` is a complete bundle (`release.json` + `media/<sha256>.<ext>`)
  generated by `scripts/make_fixture_its_saxy.py` from the metadata in
  `INTEGRATION.md` §11. Placeholder media: PNG images and short silent WAV audio,
  generated deterministically (fixed bytes, no randomness, no timestamps) so the
  script is idempotent. `exported_at` in the fixture is a fixed constant.
- `mediacore.fixtures.its_saxy_bundle() -> Path` returns that directory so consumer
  test suites can load it without knowing the install path.
- `mediacore.seed_its_saxy_store(store_uri) -> BundleEntry` puts that bundle into a
  bundle store and is idempotent; it ships in the package because the consuming dev
  stacks install the wheel and cannot run this repo's `scripts/`.
  `scripts/seed_its_saxy_store.py <uri>` is the local wrapper.

## Commands

Build plans have no bash — these belong in verify plans and interactive plans.

- Toolchain: `.venv/` created by `python -m venv .venv && .venv/bin/pip install -e ".[dev]"`.
- Tests: `.venv/bin/python -m pytest -q`. Lint: `.venv/bin/python -m ruff check src tests`.
- The gate (`plans/gate.sh`) runs install, ruff, the fixture script (fails if it
  changes any tracked file), a wheel build asserting
  `mediacore/_fixtures/its-saxy/release.json` is packaged into it, then pytest.

## Tests

- Tests mirror `src/`: `tests/test_release.py`, `tests/test_refs.py`,
  `tests/test_normalize.py`, `tests/test_bundle.py`, `tests/test_store.py`,
  `tests/test_fixture.py`.
- No behavioural spec file; `INTEGRATION.md` is quoted instead.
- The `s3://` store is tested for real, offline, with `moto`'s `mock_aws`; every store
  behaviour runs against both backends through one parametrized fixture. A skipped s3
  test would read as a pass, so there are none.

## Conventions and gotchas

- Branches are bare camelCase, no prefix (see `CLAUDE.md`).
- Nothing vinyl-specific may enter `src/` — `medium="vinyl"` is a *value*, the adapter
  that sets it lives in vinylCatalogue.

## This repo's `plans/` contents

The generated `plans/README.md`, `features/README.md` and `interactive/README.md` hold
the rules every repo shares and are overwritten on every pull, so this repo's own entries
for those folders live here. Keep this section even when it is empty.

- `features/` holds only directories the harness wrote: this repo's own features
  (`release-contract`, `track-artist-field`, `release-original-year`,
  `bundle-store-direct`, `bundle-store-direct-rework`, `integration-hnm-wording`,
  `backlog-mirror-cleanup`) and one `pull-agenttooling-*` directory per agentTooling
  propagation (`../agentTooling/LIFECYCLE.md` → "Propagate"; the first,
  `pull-agenttooling-2026-09-21`, predates the `pull-agenttooling-pr<N>` naming). The
  hand-authored files in each are the manifest's prose and the review brief; everything
  else is written by the start, the review pass or the capture.
- `interactive/` holds no runbooks: this repo has no first-run setup beyond what
  `cloud-setup.sh` and `worktree-setup.sh` do.
- `environment.sh` sets nothing — nothing here differs between a laptop and a cloud
  container. `cloud-setup.sh` creates `.venv` with the editable `[dev]` install at a cloud
  session's start, and `worktree-setup.sh` does the same inside each new local worktree.
- `gate.sh`'s REPO-SPECIFIC checks are the list under "Commands" above: install, ruff, the
  fixture script (fails if it changes any tracked file), a wheel build asserting the
  fixture is packaged, then pytest. Its `FAILURE_MARKERS` are pytest's `FAILED` and
  `ERROR`; its reset block (template-version 4) is empty on purpose — the checks leave no
  database, server, port or lock file behind, and `fixtures/its-saxy/` is tracked, so a
  gate input the fixture check judges, never state to reset.
- This section was seeded by hand on the PR-92 pull (`features/pull-agenttooling-pr92/`),
  per `../agentTooling/README.md` → "Adopting the repo-owned plans/ contents". That sync
  reported every generated stub `synced` or `unchanged` and dropped no hand-written line,
  so nothing was carried over from the old stubs.
