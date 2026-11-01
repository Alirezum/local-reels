"""Daily batch operations."""

from __future__ import annotations

import json
import random
import re

import aiosqlite

from ..db import video_exists
from ..schemas import (
    DATE_PATTERN,
    BatchAddIn,
    BatchContinueIn,
    BatchNewIn,
    BatchOut,
    BatchReplaceIn,
)
from .catalog_service import fetch_videos
from .errors import InvalidInputError, NotFoundError

_DATE_RE = re.compile(DATE_PATTERN)


def _check_date(value: str) -> str:
    if not _DATE_RE.match(value):
        raise InvalidInputError("Invalid date, expected YYYY-MM-DD")
    return value


def _normalize_folder(folder: str | None) -> str | None:
    if folder is None:
        return None
    folder = folder.strip()
    return folder or None


async def _read_row(conn: aiosqlite.Connection, date: str) -> aiosqlite.Row | None:
    async with conn.execute(
        "SELECT date, size, folder, video_ids FROM daily_batches WHERE date = ?", (date,)
    ) as cur:
        return await cur.fetchone()


def _parse_ids(row: aiosqlite.Row) -> list[str]:
    try:
        ids = json.loads(row["video_ids"])
    except (TypeError, ValueError):
        return []
    return [video_id for video_id in ids if isinstance(video_id, str)] if isinstance(ids, list) else []


async def _require_row(
    conn: aiosqlite.Connection, date: str, detail: str = "No batch for this date"
) -> aiosqlite.Row:
    row = await _read_row(conn, date)
    if row is None:
        raise NotFoundError(detail)
    return row


async def _batch_out(conn: aiosqlite.Connection, row: aiosqlite.Row) -> BatchOut:
    ids = _parse_ids(row)
    pool = await fetch_videos(conn, folder=row["folder"])
    by_id = {video.id: video for video in pool}
    return BatchOut(
        date=row["date"],
        size=row["size"],
        folder=row["folder"],
        videos=[by_id[video_id] for video_id in ids if video_id in by_id],
    )


async def _store_batch(
    conn: aiosqlite.Connection, *, date: str, size: int, folder: str | None, ids: list[str]
) -> None:
    await conn.execute(
        "INSERT INTO daily_batches (date, size, folder, video_ids, created_at) "
        "VALUES (?, ?, ?, ?, strftime('%Y-%m-%dT%H:%M:%SZ', 'now')) "
        "ON CONFLICT(date) DO UPDATE SET size = excluded.size, folder = excluded.folder, "
        "video_ids = excluded.video_ids",
        (date, size, folder, json.dumps(ids)),
    )
    await conn.commit()


async def _store_and_render(
    conn: aiosqlite.Connection, *, date: str, size: int, folder: str | None, ids: list[str]
) -> BatchOut:
    await _store_batch(conn, date=date, size=size, folder=folder, ids=ids)
    row = await _read_row(conn, date)
    assert row is not None
    return await _batch_out(conn, row)


async def get_batch(conn: aiosqlite.Connection, date: str) -> BatchOut:
    row = await _require_row(conn, date)
    return await _batch_out(conn, row)


async def get_previous(conn: aiosqlite.Connection, before: str) -> BatchOut:
    async with conn.execute(
        "SELECT date, size, folder, video_ids FROM daily_batches "
        "WHERE date < ? ORDER BY date DESC LIMIT 1",
        (before,),
    ) as cur:
        row = await cur.fetchone()
    if row is None:
        raise NotFoundError("No previous batch")
    return await _batch_out(conn, row)


async def new_batch(conn: aiosqlite.Connection, payload: BatchNewIn) -> BatchOut:
    folder = _normalize_folder(payload.folder)
    pool = await fetch_videos(conn, folder=folder)
    if not pool:
        raise InvalidInputError("No videos available for this scope")
    picked = random.sample(pool, min(payload.size, len(pool)))
    return await _store_and_render(
        conn, date=payload.date, size=payload.size, folder=folder, ids=[v.id for v in picked]
    )


async def continue_batch(
    conn: aiosqlite.Connection, payload: BatchContinueIn
) -> BatchOut:
    source = await _require_row(conn, payload.from_date, detail="No previous batch")
    return await _store_and_render(
        conn,
        date=payload.date,
        size=source["size"],
        folder=source["folder"],
        ids=_parse_ids(source),
    )


async def add_random(conn: aiosqlite.Connection, payload: BatchAddIn) -> BatchOut:
    row = await _require_row(conn, payload.date)
    ids = _parse_ids(row)
    pool = await fetch_videos(conn, folder=row["folder"])
    candidates = [video for video in pool if video.id not in ids]
    if not candidates:
        raise InvalidInputError("No more videos to add")
    ids.append(random.choice(candidates).id)
    return await _store_and_render(
        conn, date=row["date"], size=row["size"], folder=row["folder"], ids=ids
    )


async def remove_from_batch(
    conn: aiosqlite.Connection, date: str, video_id: str
) -> BatchOut:
    _check_date(date)
    row = await _require_row(conn, date)
    ids = _parse_ids(row)
    if video_id not in ids:
        raise NotFoundError("Video is not in this batch")
    ids.remove(video_id)
    return await _store_and_render(
        conn, date=row["date"], size=row["size"], folder=row["folder"], ids=ids
    )


async def replace_in_batch(
    conn: aiosqlite.Connection, payload: BatchReplaceIn
) -> BatchOut:
    row = await _require_row(conn, payload.date)
    ids = _parse_ids(row)
    if payload.old_id not in ids:
        raise NotFoundError("Video is not in this batch")
    if not await video_exists(conn, payload.new_id, exclude_removed=True):
        raise NotFoundError("Unknown video_id")
    ids = [payload.new_id if video_id == payload.old_id else video_id for video_id in ids]
    return await _store_and_render(
        conn, date=row["date"], size=row["size"], folder=row["folder"], ids=ids
    )
