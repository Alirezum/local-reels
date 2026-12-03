# Contract: Media Source and Index

**Feature**: `003-native-reels-mvp` | **Status**: Normative

This contract defines how the mobile app selects a source, asks for permission, indexes
media, and identifies items. All access is read-only. The app never contacts a network
and never modifies, moves, or deletes user media.

## Source

A source is exactly one of:

- `library`: the whole system photo/video library.
- `album`: one album exposed by the platform media library.

Only one source is active at a time. The source persists as:

```text
source.kind            library | album
source.platform_id     album identifier, or "all" for the library
source.display_name    human-readable name
source.permission_scope full | limited | denied
source.last_indexed_at epoch ms, 0 if never completed
```

The user chooses the source on first launch and can change it in settings. Changing the
source clears the in-memory round but does not delete indexed rows, flags, or watch
history.

## Permission states

| State | Meaning | Behavior |
|-------|---------|----------|
| `full` | Full library access | Index the source normally |
| `limited` | iOS limited access | Index only the approved assets; show a manage-access action |
| `denied` | Denied or restricted | Explain the state, offer retry or system settings, never crash |
| `revoked` | Was granted, now lost | Same as denied; keep existing history and flags |

The app MUST handle a permission change while running without a restart loop. A denied
permission never deletes the local index or history.

## Indexing

1. Request permission through the platform flow.
2. List the selected source's assets in pages (200 items per page).
3. Map each asset to a `media_items` row and upsert in batched transactions.
4. Publish the first batch to the feed immediately; do not wait for the whole library.
5. After a complete scan, set `available = 0` for rows in the active source that were
   not seen. Never hard-delete rows.
6. On a partial or interrupted scan, do not mark anything unavailable.
7. On launch and on returning to the foreground, rescan the active source.

Supported types: videos and images the platform can decode. Live Photos are indexed as
images. Unsupported assets are skipped.

### iCloud and cloud-only assets

An asset that is not downloaded on the device cannot be played offline. On iOS, check
local availability before playback. If it is not available locally, skip it, mark it
`broken` with a short reason, and continue the feed. Never fetch it over the network.

## Identity

- Primary key: the platform asset identifier (`AssetEntity.id`).
- Display name and album path are snapshots for UI and diagnostics.
- Duplicate filenames in different albums remain distinct.
- Identity is stable for the life of the install. Reinstall or device restore may
  change IDs; the app MUST NOT guess identity from filenames.
- Favorites, hidden state, and watch events are keyed by `asset_id` and survive rescans
  and source changes.

## Availability and broken media

- `available = 1` while the asset is present in the last complete scan.
- `available = 0` after a complete scan no longer sees it; the row and history remain.
- `broken = 1` after a load or decode failure. Broken items are excluded from rounds.
- A broken item is retried when its platform modification time changes, or after a
  full rescan clears the flag. It is not retried every round.
- A hidden item is excluded regardless of availability.

## Read-only guarantee

The app MUST NOT write to the media library, move files, rename files, delete files, or
upload anything. Media access is limited to reading asset metadata, thumbnails, and a
playback file handle.

## Platform configuration

- Android: `READ_MEDIA_VIDEO` and `READ_MEDIA_IMAGES` on API 33+, plus
  `READ_MEDIA_VISUAL_USER_SELECTED` on API 34+; `READ_EXTERNAL_STORAGE` capped at API
  32. No `INTERNET` permission in the release manifest.
- iOS: `NSPhotoLibraryUsageDescription`; support limited access and the system manage
  flow. No network entitlements.

## Empty and error states

- No supported media: show an empty state with "Choose another source".
- All items hidden: show an empty state that links to the hidden list.
- Database open failure: report the error, keep the existing file, do not delete it.
- Permission denied: explain and offer retry or settings; do not show a blank feed.

## Tests

Repository tests MUST cover upsert idempotency, batched inserts, availability after a
complete scan, preservation after a partial scan, flag persistence across source
changes, and history retention when an asset disappears. Platform permission and
playback paths are validated on a device.
