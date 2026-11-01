"""Byte-range streaming of local video and image files."""

from __future__ import annotations

import mimetypes
from pathlib import Path

from fastapi import APIRouter, HTTPException, Request
from fastapi.responses import FileResponse, Response, StreamingResponse

from .services.media_service import file_iter, resolve_media_path
from .services.media_service import parse_range as _parse_range

router = APIRouter(tags=["media"])


@router.get("/videos/{rel:path}")
async def stream_video(rel: str, request: Request) -> Response:
    root: Path = request.app.state.video_dir
    target = resolve_media_path(root, rel)

    size = target.stat().st_size
    media_type = mimetypes.guess_type(rel)[0] or "video/mp4"
    range_header = request.headers.get("range")

    if not range_header:
        return FileResponse(
            target,
            media_type=media_type,
            headers={"Accept-Ranges": "bytes", "Content-Length": str(size)},
        )

    try:
        byte_range = _parse_range(range_header, size)
    except ValueError:
        raise HTTPException(status_code=416, detail="Invalid range")

    if byte_range is None:
        return Response(
            status_code=416,
            headers={"Content-Range": f"bytes */{size}", "Accept-Ranges": "bytes"},
        )

    start, end = byte_range
    length = end - start + 1
    return StreamingResponse(
        file_iter(target, start, length),
        status_code=206,
        media_type=media_type,
        headers={
            "Content-Range": f"bytes {start}-{end}/{size}",
            "Content-Length": str(length),
            "Accept-Ranges": "bytes",
        },
    )
