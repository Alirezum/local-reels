# Contract: Feed Folder and Favorites Filters

**Feature**: `004-mobile-filters-dashboard` | **Version**: 1.0.0

This contract is normative. The feed filter and the dashboard folder breakdown MUST use
the same folder identity, and a selected folder MUST include its nested subfolders.

## 1. Folder identity

Given a stored `albumPath`:

1. Replace `\` with `/`.
2. Trim whitespace.
3. Collapse repeated `/` runs.
4. Strip leading and trailing `/`.
5. Take the first remaining segment.
6. If no segment remains, return `(root)`.

The comparison is case-sensitive on the stored value; platform paths are preserved as
reported. `(root)` is a display label and is never matched by a real path prefix.

### Vectors

| `albumPath` | `folderOf` |
|-------------|------------|
| `DCIM/Camera` | `DCIM` |
| `DCIM/Camera/` | `DCIM` |
| `/DCIM//Camera/` | `DCIM` |
| `Pictures\Screenshots` | `Pictures` |
| `Camera` | `Camera` |
| `` (empty) | `(root)` |
| `/` | `(root)` |
| `DCIM` | `DCIM` |

## 2. Recursive matching

An item matches a selected folder `F` when:

- `folderOf(item.albumPath) == F`, or
- the normalized path starts with `F + '/'`.

Because `folderOf` returns the first segment, the second condition is equivalent to
"the item is in a descendant of `F`". Matching MUST NOT use a bare prefix such as
`DCIM` matching `DCIMX`.

### Vectors

| Selected | Item path | Match |
|----------|-----------|-------|
| `DCIM` | `DCIM/Camera/a.mp4` | yes |
| `DCIM` | `DCIM/Screenshots/b.jpg` | yes |
| `DCIM` | `DCIM` | yes |
| `DCIM` | `DCIMX/Camera/c.mp4` | no |
| `Pictures` | `DCIM/Camera/a.mp4` | no |
| `(root)` | `` | yes |
| `(root)` | `DCIM/Camera/a.mp4` | no |

## 3. Filter composition

The eligible set is produced in this order:

1. Repository eligibility: `available = 1`, `hidden = 0`, `broken = 0`, active source.
2. Favorites-only, when enabled: `item.favorite == true`.
3. Folder set, when non-empty: item matches at least one selected folder.

An empty folder set means "all folders". Selecting every available folder is therefore
equivalent to selecting none for matching, but the UI still shows the filters as active
until cleared.

The resulting set is the only input to the discovery round builder. No item outside the
set may enter the round, including the item preserved across a filter change.

## 4. Persistence

- `settings.feed.folders` is a JSON array of folder keys. Missing or malformed values
  load as an empty set.
- `settings.feed.favorites_only` is `'0'` or `'1'`. Missing values load as `false`.
- On launch, saved folders that are not present in the current eligible set are dropped
  and the pruned set is saved back.
- Changing the source keeps the filter keys. A key that no longer exists is pruned on the
  next load.

## 5. Behavior

- Applying a filter rebuilds the round from the filtered eligible set and preserves the
  active item only when it still matches.
- If the filtered set is empty while the unfiltered set is not, the feed shows the
  "no matches" state with a clear action. The generic "no media" state is reserved for
  an empty library/source.
- Favorites-only plus unfavoriting the active item removes it from the round and advances
  to the next match; if none remains, the "no matches" state appears.
- Clearing filters resets both the folder set and favorites-only, persists the reset, and
  rebuilds the full round.
- Folder option counts are computed from the unfiltered eligible set and include nested
  descendants.
- Discovery order changes preserve the active filters and rebuild only the ordering.

## 6. Folder sources (Android)

- The source picker groups media-store buckets by `folderOf(relativePathAsync)` and sums
  their `assetCountAsync` values.
- Selecting folder `F` indexes every bucket whose normalized path is `F` or starts with
  `F/`.
- The source count equals the sum of the matching bucket counts.
- Rescanning invalidates the cached bucket resolution before counting.
- On iOS, this section does not apply: the picker lists albums, and no folder source is
  offered.
