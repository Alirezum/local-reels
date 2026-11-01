"""User flags (favorite / blocked) endpoints."""

from __future__ import annotations

import aiosqlite
from fastapi import APIRouter, Request

from .schemas import FlagIn
from .services import flags_service

flag_router = APIRouter(tags=["flags"])


@flag_router.post("/api/flags")
async def set_flags(payload: FlagIn, request: Request) -> dict[str, bool]:
    conn: aiosqlite.Connection = request.app.state.conn
    return await flags_service.set_flags(conn, payload)


@flag_router.get("/api/blocked")
async def list_blocked(request: Request) -> list[dict[str, str]]:
    conn: aiosqlite.Connection = request.app.state.conn
    return await flags_service.list_blocked(conn)
