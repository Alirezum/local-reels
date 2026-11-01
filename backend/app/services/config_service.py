"""Runtime configuration operations (media directory)."""

from __future__ import annotations

from pathlib import Path

import aiosqlite

from ..config import resolve_path
from ..db import set_setting
from ..scan import sync_directory
from ..schemas import ConfigIn, ConfigOut
from .catalog_service import fetch_videos
from .errors import InvalidInputError


async def get_config(
    conn: aiosqlite.Connection, video_dir: Path
) -> ConfigOut:
    videos = await fetch_videos(conn)
    return ConfigOut(
        video_dir=str(video_dir),
        exists=video_dir.is_dir(),
        video_count=len(videos),
    )


async def update_config(
    conn: aiosqlite.Connection, payload: ConfigIn, *, base: Path
) -> tuple[Path, ConfigOut]:
    candidate = resolve_path(payload.video_dir, base=base)
    if not candidate.is_dir():
        raise InvalidInputError(f"Not a valid directory: {candidate}")

    await set_setting(conn, "video_dir", str(candidate))
    await sync_directory(conn, video_dir=candidate)
    videos = await fetch_videos(conn)
    return candidate, ConfigOut(
        video_dir=str(candidate),
        exists=True,
        video_count=len(videos),
    )
