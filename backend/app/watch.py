"""Watch-event recording."""

from __future__ import annotations

import aiosqlite
from fastapi import APIRouter, Request

from .schemas import WatchIn
from .services import watch_service

router = APIRouter(prefix="/api/watch", tags=["watch"])


@router.post("")
async def record_watch(payload: WatchIn, request: Request) -> dict[str, bool]:
    conn: aiosqlite.Connection = request.app.state.conn
    return await watch_service.record_watch(conn, payload)
