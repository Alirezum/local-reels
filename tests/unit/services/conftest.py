"""Shared fixtures for service-layer tests."""

from __future__ import annotations

import asyncio
import json
import sqlite3
from collections.abc import Awaitable, Callable
from contextlib import closing
from pathlib import Path
from types import SimpleNamespace
from typing import TypeVar

import aiosqlite
import pytest

from backend.app import db
from backend.app.scan import media_kind, video_id_for

T = TypeVar("T")


@pytest.fixture
def db_path(tmp_path: Path) -> Path:
    return tmp_path / "service.db"


@pytest.fixture
def run_db(db_path: Path) -> Callable[[Callable[[aiosqlite.Connection], Awaitable[T]]], T]:
    """Run an async scenario with a fresh, schema-initialized connection."""

    def run(scenario: Callable[[aiosqlite.Connection], Awaitable[T]]) -> T:
        async def wrapper() -> T:
            conn = await aiosqlite.connect(db_path)
            try:
                conn.row_factory = aiosqlite.Row
                await conn.execute("PRAGMA foreign_keys = ON")
                await db.init_schema(conn)
                result = await scenario(conn)
                await conn.commit()
                return result
            finally:
                await conn.close()

        return asyncio.run(wrapper())

    return run


@pytest.fixture
def sql(db_path: Path):
    def execute(statement: str, parameters: tuple[object, ...] = ()) -> list[dict]:
        with closing(sqlite3.connect(db_path)) as conn:
            conn.row_factory = sqlite3.Row
            with conn:
                rows = conn.execute(statement, parameters).fetchall()
                return [dict(row) for row in rows]

    return execute


@pytest.fixture
def helpers() -> SimpleNamespace:
    async def insert_video(
        conn: aiosqlite.Connection,
        root: Path,
        relpath: str,
        *,
        kind: str | None = None,
        duration: float = 10.0,
        content: bytes | None = None,
        created_at: str = "2026-01-01T00:00:00Z",
    ) -> str:
        path = root / relpath
        if content is not None:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(content)
        size = path.stat().st_size if path.exists() else len(content or b"")
        mtime = path.stat().st_mtime if path.exists() else 0.0
        kind = kind or media_kind(relpath)
        video_id = video_id_for(relpath)
        await conn.execute(
            "INSERT INTO videos "
            "(id, filename, path, type, duration, size, mtime, removed, created_at) "
            "VALUES (?, ?, ?, ?, ?, ?, ?, 0, ?)",
            (video_id, relpath, str(path), kind, duration, size, mtime, created_at),
        )
        await conn.commit()
        return video_id

    async def insert_watch(
        conn: aiosqlite.Connection,
        video_id: str,
        *,
        duration: float = 5.0,
        start_time: float = 0.0,
        end_time: float | None = None,
        created_at: str = "2026-01-01T00:00:00Z",
    ) -> None:
        await conn.execute(
            "INSERT INTO watch_events "
            "(video_id, start_time, end_time, duration_watched, created_at) "
            "VALUES (?, ?, ?, ?, ?)",
            (
                video_id,
                start_time,
                end_time if end_time is not None else duration,
                duration,
                created_at,
            ),
        )
        await conn.commit()

    async def insert_flag(
        conn: aiosqlite.Connection,
        video_id: str,
        *,
        favorite: bool = False,
        blocked: bool = False,
    ) -> None:
        await conn.execute(
            "INSERT INTO user_flags (video_id, favorite, blocked, updated_at) "
            "VALUES (?, ?, ?, '2026-01-01T00:00:00Z')",
            (video_id, int(favorite), int(blocked)),
        )
        await conn.commit()

    async def insert_batch(
        conn: aiosqlite.Connection,
        date: str,
        video_ids: list[str],
        *,
        size: int | None = None,
        folder: str | None = None,
        created_at: str = "2026-01-01T00:00:00Z",
    ) -> None:
        await conn.execute(
            "INSERT INTO daily_batches (date, size, folder, video_ids, created_at) "
            "VALUES (?, ?, ?, ?, ?)",
            (date, size if size is not None else len(video_ids), folder, json.dumps(video_ids), created_at),
        )
        await conn.commit()

    return SimpleNamespace(
        insert_video=insert_video,
        insert_watch=insert_watch,
        insert_flag=insert_flag,
        insert_batch=insert_batch,
    )
