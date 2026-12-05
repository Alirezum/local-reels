# Requirements Checklist: Mobile Daily Batch

**Purpose**: Validate that the feature requirements are complete, unambiguous, and
testable before implementation.
**Created**: 2026-12-05
**Feature**: [spec.md](../spec.md)

**Note**: This checklist is a reviewer-owned requirements-quality artifact. `[x]` means
the criterion has been reviewed and satisfied for requirements quality, not that the
implementation is complete.

## Completeness

- [x] CHK001 Creation, resume, previous continue, and new-set paths each have a user
      story and functional requirement.
- [x] CHK002 Feed actions (favorite, hide, remove, add random, new set) and empty states
      are specified.
- [x] CHK003 Folder scope, root, whole-library scope, and nested descendants are defined.
- [x] CHK004 Persistence, stable order, and schema migration are explicit.
- [x] CHK005 Offline, read-only, no-new-permission, and no-web-change constraints are
      stated.

## Clarity

- [x] CHK006 "Daily batch" is defined as a date-keyed ordered ID record, not a media
      copy.
- [x] CHK007 Local date, size bounds, and default size are unambiguous.
- [x] CHK008 The difference between hide/broken (retain ID) and remove (delete ID) is
      explicit.
- [x] CHK009 Add-random exclusion covers stored-but-not-rendered IDs.
- [x] CHK010 The stable-order deviation from the web's per-render shuffle is documented
      with its constitutional rationale.

## Consistency

- [x] CHK011 Folder matching reuses `folderOf`/`matchesFolder`, consistent with feature
      004.
- [x] CHK012 Dashboard remains in Settings as requested.
- [x] CHK013 The release APK contract (no `INTERNET`, debug signing, sideload) is
      unchanged.
- [x] CHK014 Batch storage is separate from media rows and never deletes user media.

## Coverage

- [x] CHK015 Each functional requirement maps to at least one task.
- [x] CHK016 Edge cases cover empty scope, fewer items than requested, missing media,
      duplicate IDs, invalid size, date rollover, and one-item loops.
- [x] CHK017 Success criteria are measurable without a server.
- [x] CHK018 Manual device checks are separated from automated verification.

## Notes

- On-device permission, playback, force-stop, and upgrade smoke tests cannot run in
  this environment.
