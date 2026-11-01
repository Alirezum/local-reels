"""Byte-range parsing and file streaming helpers."""

from __future__ import annotations

import re
from collections.abc import Iterator
from pathlib import Path

from .errors import InvalidInputError, NotFoundError

RANGE_RE = re.compile(r"bytes=(\d*)-(\d*)$")
CHUNK_BYTES = 1024 * 1024


def resolve_media_path(root: Path, rel: str) -> Path:
    try:
        target = (root / rel).resolve()
    except OSError:
        raise InvalidInputError("Invalid filename")
    if not target.is_relative_to(root.resolve()) or not target.is_file():
        raise NotFoundError("Video not found")
    return target


def parse_range(header: str, size: int) -> tuple[int, int] | None:
    match = RANGE_RE.match(header.strip())
    if not match or (not match.group(1) and not match.group(2)):
        raise ValueError("Invalid range")

    if match.group(1):
        start = int(match.group(1))
        end = int(match.group(2)) if match.group(2) else size - 1
    else:
        suffix = int(match.group(2))
        start = max(size - suffix, 0)
        end = size - 1

    end = min(end, size - 1)
    if start > end or start >= size:
        return None
    return start, end


def file_iter(path: Path, start: int, length: int) -> Iterator[bytes]:
    with path.open("rb") as fh:
        fh.seek(start)
        remaining = length
        while remaining > 0:
            chunk = fh.read(min(CHUNK_BYTES, remaining))
            if not chunk:
                break
            remaining -= len(chunk)
            yield chunk


_parse_range = parse_range
