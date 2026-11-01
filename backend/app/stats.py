"""Aggregated watch-time statistics."""

from __future__ import annotations

from datetime import date, datetime, timedelta, timezone

import aiosqlite
from fastapi import APIRouter, Query, Request

from .schemas import DailyOut, FolderStatOut, SummaryOut, TopVideoOut
from .services import stats_service

router = APIRouter(prefix="/api/stats", tags=["stats"])


def _window_start(days: int) -> date:
    return datetime.now(timezone.utc).date() - timedelta(days=days - 1)


@router.get("/summary", response_model=SummaryOut)
async def summary(request: Request) -> SummaryOut:
    conn: aiosqlite.Connection = request.app.state.conn
    return await stats_service.summary(conn)


@router.get("/top-videos", response_model=list[TopVideoOut])
async def top_videos(
    request: Request, limit: int = Query(default=10, ge=1, le=100)
) -> list[TopVideoOut]:
    conn: aiosqlite.Connection = request.app.state.conn
    return await stats_service.top_videos(conn, limit)


@router.get("/daily", response_model=list[DailyOut])
async def daily(request: Request, days: int = Query(default=30, ge=1, le=365)) -> list[DailyOut]:
    conn: aiosqlite.Connection = request.app.state.conn
    return await stats_service.daily(conn, days, _window_start(days))


@router.get("/folders", response_model=list[FolderStatOut])
async def folders(
    request: Request, days: int = Query(default=30, ge=1, le=365)
) -> list[FolderStatOut]:
    conn: aiosqlite.Connection = request.app.state.conn
    return await stats_service.folders(conn, days, _window_start(days))
