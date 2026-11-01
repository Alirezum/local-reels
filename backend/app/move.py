"""Move media files between top-level folders, preserving IDs and history."""

from __future__ import annotations

import aiosqlite
from fastapi import APIRouter, Request

from .schemas import MoveIn
from .services import move_service

move_router = APIRouter(prefix="/api/videos", tags=["videos"])


@move_router.post("/move")
async def move_video(payload: MoveIn, request: Request) -> dict[str, str]:
    conn: aiosqlite.Connection = request.app.state.conn
    return await move_service.move_video(
        conn, payload, media_root=request.app.state.video_dir
    )
