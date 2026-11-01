"""Watch-event recording."""

from __future__ import annotations

import aiosqlite

from ..db import video_exists
from ..schemas import WatchIn
from .errors import NotFoundError


async def record_watch(
    conn: aiosqlite.Connection, payload: WatchIn
) -> dict[str, bool]:
    if not await video_exists(conn, payload.video_id):
        raise NotFoundError("Unknown video_id")

    duration = max(0.0, min(payload.duration_watched, 3600.0))
    await conn.execute(
        "INSERT INTO watch_events (video_id, start_time, end_time, duration_watched, created_at) "
        "VALUES (?, ?, ?, ?, strftime('%Y-%m-%dT%H:%M:%SZ', 'now'))",
        (payload.video_id, payload.start_time, payload.end_time, duration),
    )
    await conn.commit()
    return {"ok": True}
