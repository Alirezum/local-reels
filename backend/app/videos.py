"""Video listing endpoints."""

from __future__ import annotations

import aiosqlite
from fastapi import APIRouter, Query, Request

from .scan import sync_directory
from .schemas import FolderOut, VideoOut
from .services import catalog_service
from .services.catalog_service import ROOT_FOLDER, fetch_videos, top_folder
from .weights import fetch_view_weights, weighted_sample_without_replacement

router = APIRouter(prefix="/api/videos", tags=["videos"])

__all__ = [
    "ROOT_FOLDER",
    "router",
    "top_folder",
    "fetch_videos",
    "list_videos",
    "random_videos",
    "list_folders",
    "fetch_view_weights",
    "weighted_sample_without_replacement",
]


@router.get("", response_model=list[VideoOut])
async def list_videos(
    request: Request,
    folder: list[str] | None = Query(default=None),
    favorites: bool = Query(default=False),
) -> list[VideoOut]:
    conn: aiosqlite.Connection = request.app.state.conn
    request.app.state.video_dir = await sync_directory(conn)
    return await catalog_service.list_videos(
        conn, folders=folder, favorites_only=favorites
    )


@router.get("/random", response_model=list[VideoOut])
async def random_videos(
    request: Request,
    limit: int | None = Query(default=None, ge=1, le=500),
    order: str = Query(default="weighted", pattern="^(weighted|random)$"),
    folder: list[str] | None = Query(default=None),
    favorites: bool = Query(default=False),
) -> list[VideoOut]:
    conn: aiosqlite.Connection = request.app.state.conn
    return await catalog_service.random_videos(
        conn,
        limit=limit,
        order=order,
        folders=folder,
        favorites_only=favorites,
    )


@router.get("/folders", response_model=list[FolderOut])
async def list_folders(request: Request) -> list[FolderOut]:
    conn: aiosqlite.Connection = request.app.state.conn
    return await catalog_service.list_folders(conn, request.app.state.video_dir)
