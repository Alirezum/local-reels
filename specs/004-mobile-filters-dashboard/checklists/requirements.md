# Requirements Checklist: Mobile Feed Filters and Watch Dashboard

**Purpose**: Validate that the feature requirements are complete, unambiguous, and
testable before implementation.
**Created**: 2026-12-03
**Feature**: [spec.md](../spec.md)

**Note**: This checklist is a reviewer-owned requirements-quality artifact. `[x]` means
the criterion has been reviewed and satisfied for requirements quality, not that the
implementation is complete.

## Completeness

- [x] CHK001 Folder filters, favorites-only, recursive inclusion, persistence, and clear
      behavior each have a functional requirement.
- [x] CHK002 The source picker behavior is defined separately for Android folders and
      iOS albums.
- [x] CHK003 Dashboard summary, ranges, daily/weekly grouping, top list, and folder
      breakdown are all covered.
- [x] CHK004 Loading, empty, error, and refresh states are specified for the dashboard.
- [x] CHK005 Offline, read-only, and no-new-permission constraints are stated.

## Clarity

- [x] CHK006 "Folder" is defined precisely as the first non-empty `albumPath` segment,
      with nested descendants included.
- [x] CHK007 Week boundaries, timezone, and the 30-second view gap are unambiguous.
- [x] CHK008 The interaction between favorites-only and unfavoriting the active item is
      described.
- [x] CHK009 The difference between "no media" and "no filter matches" is explicit.
- [x] CHK010 All-time versus range-scoped dashboard sections are distinguished.

## Consistency

- [x] CHK011 Feed folder identity and dashboard folder breakdown use the same rule.
- [x] CHK012 The existing 30-second session and 5-second flush contracts are preserved.
- [x] CHK013 Source changes preserve favorites, hidden items, and watch history.
- [x] CHK014 The web app, backend, and HTTP API remain unchanged.

## Testability

- [x] CHK015 Recursive folder matching has concrete positive and negative vectors.
- [x] CHK016 Dashboard aggregation has a complete reference vector with expected totals.
- [x] CHK017 Session boundaries are testable at 29,999 ms and 30,000 ms.
- [x] CHK018 Source counts are specified as the sum of descendant bucket counts.
- [x] CHK019 Success criteria include automated tests, analyzer cleanliness, and the
      no-INTERNET check.

## Edge Cases and Assumptions

- [x] CHK020 Trailing slashes, backslashes, empty paths, and root media are addressed.
- [x] CHK021 Removed media still contributes history and gets a fallback name.
- [x] CHK022 DST and local-day grouping are called out.
- [x] CHK023 Limited-permission behavior is addressed.
- [x] CHK024 The no-new-dependency and no-schema-migration assumptions are explicit.

## Notes

- The feature intentionally does not add arbitrary filesystem folder picking on iOS or
  batch/move tools; those remain outside the Reels MVP.
- Reviewer should confirm the folder filter label matches the final UI copy before
  release.
