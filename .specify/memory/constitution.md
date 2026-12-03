# Local Reels Constitution

## Core Principles

### I. Local-First and Private by Default

Local Reels MUST run entirely on the user's machine or self-hosted infrastructure.
The product MUST NOT require accounts, cloud uploads, external feeds, third-party
analytics, or telemetry. The web UI and API MUST bind to loopback by default and MUST
NOT be exposed as a shared service without an explicit operator decision. Launching
an external program MUST require an explicit user action. Any future networked
feature requires a constitutional amendment, not an implementation detail. Media
files MUST remain in the user-configured directory, and the only persistent state
outside that directory MUST be the local SQLite database and configuration.
Features MUST degrade gracefully when optional tools such as `ffprobe` are
unavailable.

Rationale: The core value proposition is private, offline ownership of personal
media and watch history; any dependency on external services breaks that promise.

### II. Filesystem and Data Containment

Every media path MUST resolve inside the configured media directory. The server MUST
reject path traversal attempts, including URL-encoded and nested variants, and MUST
NOT follow symlinked directories during recursive scans. Directory changes MUST be
validated before persistence, and invalid paths MUST return a client error rather
than crashing the application.

The tool MUST NOT delete user-selected files and MUST NOT overwrite an existing
file. A move MUST be an explicit user action, MUST be validated against the media
root, MUST refuse an existing target, and MUST preserve watch history, flags, and
batch membership. Persistent writes that span filesystem and database state MUST be
transactional or leave both media and history recoverable; failures MUST leave the
target and existing history intact. Secrets and credentials MUST NEVER be logged or
committed.

Rationale: The application serves and reorganizes arbitrary local files, so
containment and non-destructive behavior are the primary safety boundaries
protecting the host filesystem and the user's data.

### III. Accurate Analytics, Data Durability, and Stable Selection

Watch time MUST be recorded only while the active media is actually playing, and
MUST account for pauses, tab switches, page unloads, and failed flushes. A view
session MUST be defined by a documented inactivity gap (currently 30 seconds), and
totals MUST be derived from sessions rather than raw flush intervals. Schema
changes MUST preserve existing watch history through runtime migrations. User flags
and statistics MUST be keyed by stable relative paths, and files removed from disk
MUST remain represented in historical data.

Persisted daily batches MUST remain stable across reloads and devices: rendering a
batch MUST NOT reshuffle it, and ordering MUST be derived deterministically from the
stored IDs and recorded filters. Randomized selection MUST live in one UI-agnostic
implementation used by every interface, with stable ordering and tie-breaking.
Randomness MUST NOT be reimplemented in an interface layer. If a seed parameter is
introduced, it MUST make selection reproducible and MUST be treated as a public
contract.

Rationale: The dashboard is only useful if its numbers are trustworthy and history
survives upgrades, rescans, and file moves; a batch that changes on reload is
equally untrustworthy.

### IV. Explicit API Contracts and Shared Core

Backend endpoints MUST expose typed request and response models through FastAPI and
Pydantic. The backend MUST use Python type hints and async I/O for database and
filesystem-facing work. Selection, storage, preview, and media-serving logic MUST
remain UI-agnostic; the web UI and any future CLI or TUI MUST be thin adapters over
shared helpers. UI-specific dependencies MUST remain frontend-only or optional.
Adding a core runtime dependency requires justification, and a dependency that
changes the local deployment model requires a constitutional amendment.

Frontend state and API payloads MUST use the shared contract, with media identity
represented by the relative POSIX path. Public contracts — CLI flags and exit codes
where applicable, the database schema, and the HTTP API shape — change only with a
documented migration or a MAJOR amendment.

Rationale: A small codebase still benefits from unambiguous contracts; typed
boundaries catch regressions early, and a single core prevents interfaces from
drifting apart.

### V. Test-First Quality and Simplicity

Every behavior change MUST include automated tests: `pytest` for backend logic and
`node --test` for frontend logic. Bug fixes MUST include a regression test unless the
change is documentation-only. Python MUST pass the repository's test and lint gates
(`pytest` and `ruff`); frontend changes MUST pass the production build. Tests MUST
remain runnable with the repository's standard commands, without a hidden harness.
New dependencies and abstractions MUST be justified by a concrete need; the simplest
reversible solution that satisfies the requirement MUST be preferred. Directory
scans MUST remain incremental so repeated listing stays cheap. User-visible changes
MUST update `README.md`; if a `CHANGELOG.md` is introduced, it MUST be updated too.

Rationale: The project is intentionally small and self-hosted; disciplined tests and
YAGNI keep it maintainable without adding operational weight.

## Technology & Operational Constraints

The backend MUST use FastAPI on Python 3.10+ with `aiosqlite` for SQLite access. The
frontend MUST use Vue 3 Composition API with Vite, and charts MUST use Chart.js. The
application MUST remain configurable through environment variables or a `.env` file,
with `VIDEO_DIR`, `DB_PATH`, `HOST`, and `PORT` as the supported settings. Runtime
configuration stored in the database MUST take precedence over environment values
until explicitly changed. Supported media extensions MUST be documented, and media
MUST be served with HTTP Range support for seeking.

Frontend visual design MUST follow the installed `frontend-design` skill at
`.agents/skills/frontend-design/SKILL.md` whenever new UI is built or an existing
interface is materially reshaped. Before implementation, authors MUST produce a short
design plan covering palette, typography, layout, and guiding principles grounded in
the product's actual subject matter; choices MUST avoid generic, templated defaults.
The resulting UI MUST remain responsive, keyboard-accessible, readable at its intended
contrast, and respectful of reduced-motion preferences.

### Native Offline Adapter

A native Flutter client MAY implement the reels experience directly on-device without
the backend, as an offline-only adapter over the platform media library. It MUST NOT
add accounts, telemetry, cloud storage, or network access; its release manifest MUST
NOT request the Android `INTERNET` permission. It MUST read media read-only and MUST
NOT move, rename, or delete user media. It MUST keep its state in a private on-device
SQLite database and MUST preserve the documented product contracts for discovery
weighting, round construction, 30-second view sessions, and the 5-second flush
cadence in `specs/003-native-reels-mvp/contracts/`. The web app, backend, and HTTP API
remain unchanged and authoritative for the desktop experience; the native adapter is
an additional interface, not a replacement.

Media preview and streaming MUST be bounded: large payloads MUST stream rather than
load wholly into memory, and scans MUST NOT read file contents unless required.
External tools such as `ffprobe` are optional and MUST NOT be required for playback.
The application MUST be deployable with the provided Dockerfile and
`docker-compose.yml`, with the database persisted outside the container. Generated
frontend assets MUST be built before packaging and release; frontend source remains
in `frontend/`.

## Development Workflow & Quality Gates

Changes MUST be reviewed against this constitution before merge. Authors MUST run the
backend test suite, frontend test suite, `ruff`, and the frontend production build
for changes that touch their respective areas. CI, when present, defines the
authoritative commands. The README MUST be updated when user-facing behavior,
configuration, API routes, or supported formats change. Commits MUST be focused and
use the repository's conventional commit style.

A core change MUST be verified through every interface it affects. Backward
compatibility MUST be preserved unless a migration is documented and approved.
Reviewers MUST check privacy, data safety, resource bounds, and consistency across
the web UI and API. Complexity that cannot be justified against Principle V MUST be
rejected or simplified before merge.

## Git & Commit Policy

- Each completed task MUST be committed separately after its tests pass.
- Commit messages MUST follow Conventional Commits:
  `<type>(<scope>): <short description>`.
- Allowed types: `feat`, `fix`, `refactor`, `test`, `chore`, `docs`, `style`.
- Code that fails existing tests or linters MUST NOT be committed.

## Governance

This constitution supersedes conflicting project practices and conventions.
Amendments MUST be proposed through the constitution workflow, documented with a
rationale and a migration or follow-up plan where applicable, and approved before
merge. Versioning follows semantic versioning: MAJOR for incompatible governance or
principle removals/redefinitions, MINOR for new principles or materially expanded
guidance, and PATCH for clarifications and non-semantic refinements. Breaking changes
to public contracts require a migration note.

All reviews MUST verify compliance with the principles above, and any violation MUST
be resolved or explicitly justified in the change record. Compliance review is
required at every merge; runtime development guidance is maintained in the README and
`.specify` templates. The temporary Sync Impact Report MUST be removed before the
amended constitution is committed.

**Version**: 1.3.0 | **Ratified**: 2026-10-31 | **Last Amended**: 2026-12-03
