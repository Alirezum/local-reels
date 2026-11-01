"""Daily batch mode: a fixed per-day subset of the library."""

from __future__ import annotations

import aiosqlite
from fastapi import APIRouter, Query, Request

from .scan import sync_directory
from .schemas import (
    DATE_PATTERN,
    BatchAddIn,
    BatchContinueIn,
    BatchNewIn,
    BatchOut,
    BatchReplaceIn,
)
from .services import batch_service

router = APIRouter(prefix="/api/batch", tags=["batch"])


@router.get("", response_model=BatchOut)
async def get_batch(
    request: Request, date: str = Query(pattern=DATE_PATTERN)
) -> BatchOut:
    conn: aiosqlite.Connection = request.app.state.conn
    request.app.state.video_dir = await sync_directory(conn)
    return await batch_service.get_batch(conn, date)


@router.get("/previous", response_model=BatchOut)
async def get_previous_batch(
    request: Request, before: str = Query(pattern=DATE_PATTERN)
) -> BatchOut:
    conn: aiosqlite.Connection = request.app.state.conn
    request.app.state.video_dir = await sync_directory(conn)
    return await batch_service.get_previous(conn, before)


@router.post("/new", response_model=BatchOut)
async def new_batch(payload: BatchNewIn, request: Request) -> BatchOut:
    conn: aiosqlite.Connection = request.app.state.conn
    request.app.state.video_dir = await sync_directory(conn)
    return await batch_service.new_batch(conn, payload)


@router.post("/continue", response_model=BatchOut)
async def continue_batch(payload: BatchContinueIn, request: Request) -> BatchOut:
    conn: aiosqlite.Connection = request.app.state.conn
    request.app.state.video_dir = await sync_directory(conn)
    return await batch_service.continue_batch(conn, payload)


@router.post("/add-random", response_model=BatchOut)
async def add_random_to_batch(payload: BatchAddIn, request: Request) -> BatchOut:
    conn: aiosqlite.Connection = request.app.state.conn
    request.app.state.video_dir = await sync_directory(conn)
    return await batch_service.add_random(conn, payload)


@router.delete("/{date}/{video_id}", response_model=BatchOut)
async def remove_from_batch(date: str, video_id: str, request: Request) -> BatchOut:
    conn: aiosqlite.Connection = request.app.state.conn
    return await batch_service.remove_from_batch(conn, date, video_id)


@router.post("/replace", response_model=BatchOut)
async def replace_in_batch(payload: BatchReplaceIn, request: Request) -> BatchOut:
    """Swap one stored video ID for another (e.g. after moving a file, which
    gives it a new ID), keeping its position in the batch."""
    conn: aiosqlite.Connection = request.app.state.conn
    request.app.state.video_dir = await sync_directory(conn)
    return await batch_service.replace_in_batch(conn, payload)
