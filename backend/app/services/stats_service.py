"""Aggregated watch-time statistics."""

from __future__ import annotations

from datetime import date, timedelta

import aiosqlite

from ..schemas import DailyOut, FolderStatOut, SummaryOut, TopVideoOut

FOLDER_EXPR = "CASE WHEN instr(v.filename, '/') > 0 THEN substr(v.filename, 1, instr(v.filename, '/') - 1) ELSE '(root)' END"

VIEW_GAP_SECONDS = 30

SESSIONS_CTE = f"""
WITH sessions AS (
    SELECT
        video_id,
        created_at,
        duration_watched,
        CASE
            WHEN LAG(created_at) OVER w IS NULL
                 OR (julianday(created_at) - julianday(LAG(created_at) OVER w)) * 86400.0
                    >= {VIEW_GAP_SECONDS}
            THEN 1
            ELSE 0
        END AS is_new_view
    FROM watch_events
    WINDOW w AS (PARTITION BY video_id ORDER BY created_at)
)
"""


async def summary(conn: aiosqlite.Connection) -> SummaryOut:
    sql = (
        SESSIONS_CTE + "SELECT COALESCE(SUM(duration_watched), 0) AS total, "
        "COALESCE(SUM(is_new_view), 0) AS views, "
        "COUNT(DISTINCT video_id) AS videos FROM sessions"
    )
    async with conn.execute(sql) as cur:
        row = await cur.fetchone()
    return SummaryOut(
        total_watch_seconds=round(float(row["total"]), 2),
        total_views=int(row["views"]),
        videos_watched=int(row["videos"]),
    )


async def top_videos(conn: aiosqlite.Connection, limit: int) -> list[TopVideoOut]:
    sql = (
        SESSIONS_CTE + "SELECT s.video_id AS video_id, v.filename AS filename, "
        "SUM(s.duration_watched) AS watch_seconds, SUM(s.is_new_view) AS views "
        "FROM sessions s JOIN videos v ON v.id = s.video_id "
        "GROUP BY s.video_id ORDER BY watch_seconds DESC LIMIT ?"
    )
    async with conn.execute(sql, (limit,)) as cur:
        rows = await cur.fetchall()
    return [
        TopVideoOut(
            video_id=r["video_id"],
            filename=r["filename"],
            watch_seconds=round(float(r["watch_seconds"]), 2),
            views=int(r["views"]),
        )
        for r in rows
    ]


async def daily(conn: aiosqlite.Connection, days: int, start: date) -> list[DailyOut]:
    sql = (
        SESSIONS_CTE + "SELECT date(created_at) AS day, SUM(duration_watched) AS watch_seconds, "
        "SUM(is_new_view) AS views FROM sessions WHERE date(created_at) >= ? "
        "GROUP BY day"
    )
    async with conn.execute(sql, (start.isoformat(),)) as cur:
        rows = await cur.fetchall()
    by_day = {r["day"]: r for r in rows}

    out: list[DailyOut] = []
    for i in range(days):
        key = (start + timedelta(days=i)).isoformat()
        r = by_day.get(key)
        out.append(
            DailyOut(
                date=key,
                watch_seconds=round(float(r["watch_seconds"]), 2) if r else 0.0,
                views=int(r["views"]) if r else 0,
            )
        )
    return out


async def folders(
    conn: aiosqlite.Connection, days: int, start: date
) -> list[FolderStatOut]:
    sql = (
        SESSIONS_CTE + f"SELECT {FOLDER_EXPR} AS folder, "
        "SUM(s.duration_watched) AS watch_seconds, SUM(s.is_new_view) AS views "
        "FROM sessions s JOIN videos v ON v.id = s.video_id "
        "WHERE date(s.created_at) >= ? "
        "GROUP BY folder ORDER BY watch_seconds DESC"
    )
    async with conn.execute(sql, (start.isoformat(),)) as cur:
        rows = await cur.fetchall()
    return [
        FolderStatOut(
            folder=r["folder"],
            watch_seconds=round(float(r["watch_seconds"]), 2),
            views=int(r["views"]),
        )
        for r in rows
    ]
