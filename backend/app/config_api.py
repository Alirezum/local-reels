"""Runtime configuration endpoints (media directory)."""

from __future__ import annotations

from pathlib import Path

import aiosqlite
from fastapi import APIRouter, Request

from .schemas import ConfigIn, ConfigOut
from .services import config_service

config_router = APIRouter(prefix="/api/config", tags=["config"])


@config_router.get("", response_model=ConfigOut)
async def get_config(request: Request) -> ConfigOut:
    conn: aiosqlite.Connection = request.app.state.conn
    return await config_service.get_config(conn, request.app.state.video_dir)


@config_router.post("", response_model=ConfigOut)
async def update_config(payload: ConfigIn, request: Request) -> ConfigOut:
    conn: aiosqlite.Connection = request.app.state.conn
    candidate, result = await config_service.update_config(
        conn, payload, base=Path.cwd()
    )
    request.app.state.video_dir = candidate
    return result
