"""Guards that keep HTTP route modules as thin adapters.

The service-boundary test only proves the service modules are UI-agnostic. These
tests prove the opposite direction: route modules must delegate to services and
must not grow SQL, selection, batch mutation, move remapping, or statistics logic
again.
"""

from __future__ import annotations

import ast
import re
from pathlib import Path
from unittest.mock import Mock

import pytest

from backend.app import batch, config_api, flags, media, move, stats, videos, watch
from backend.app.services import (
    batch_service,
    catalog_service,
    config_service,
    flags_service,
    move_service,
    stats_service,
    watch_service,
)

ROUTE_MODULES = {
    "videos": videos,
    "watch": watch,
    "stats": stats,
    "flags": flags,
    "config_api": config_api,
    "batch": batch,
    "move": move,
    "media": media,
}

# Match SQL statements, not isolated words such as "delete" in a docstring.
SQL_PATTERN = re.compile(
    r"(?:"
    r"\bSELECT\b[\s\S]*?\bFROM\b"
    r"|\bINSERT\s+INTO\b"
    r"|\bUPDATE\s+\w+\s+SET\b"
    r"|\bDELETE\s+FROM\b"
    r"|\bCREATE\s+TABLE\b"
    r"|\bALTER\s+TABLE\b"
    r"|\bDROP\s+TABLE\b"
    r"|\bGROUP\s+BY\b"
    r"|\bORDER\s+BY\b"
    r"|\bCOALESCE\s*\("
    r"|\bSUM\s*\("
    r"|\bCOUNT\s*\("
    r")",
    re.IGNORECASE,
)

FORBIDDEN_ATTRIBUTE_CALLS = {
    ("random", "random"),
    ("random", "shuffle"),
    ("random", "sample"),
    ("random", "choice"),
    ("random", "choices"),
    ("secrets", "choice"),
    ("os", "rename"),
    ("os", "replace"),
    ("shutil", "move"),
    ("json", "loads"),
    ("json", "dumps"),
}
FORBIDDEN_DB_METHODS = {"execute", "executemany", "executescript"}
FORBIDDEN_STATS_EXPORTS = {"SESSIONS_CTE", "FOLDER_EXPR"}


def _attribute_call(node: ast.AST) -> tuple[str | None, str | None]:
    if isinstance(node, ast.Attribute):
        base = node.value.id if isinstance(node.value, ast.Name) else None
        return base, node.attr
    return None, None


@pytest.mark.parametrize("name", sorted(ROUTE_MODULES))
def test_route_modules_contain_no_business_logic(name):
    module = ROUTE_MODULES[name]
    tree = ast.parse(Path(module.__file__).read_text())

    for node in ast.walk(tree):
        if isinstance(node, ast.Constant) and isinstance(node.value, str):
            match = SQL_PATTERN.search(node.value)
            assert match is None, f"{name} contains SQL-like text: {match.group(0)!r}"

        elif isinstance(node, ast.Call):
            base, attribute = _attribute_call(node.func)
            assert (base, attribute) not in FORBIDDEN_ATTRIBUTE_CALLS, (
                f"{name} calls {base}.{attribute}; keep that logic in a service"
            )
            if attribute in FORBIDDEN_DB_METHODS:
                assert base not in {"conn", "cur", "cursor"}, (
                    f"{name} performs direct database access via {base}.{attribute}"
                )

        elif isinstance(node, ast.Import):
            for alias in node.names:
                assert alias.name.split(".", 1)[0] != "sqlite3", (
                    f"{name} imports sqlite3; use the service layer"
                )

        elif isinstance(node, ast.ImportFrom):
            root = (node.module or "").split(".", 1)[0]
            assert root != "sqlite3", f"{name} imports from sqlite3"
            for alias in node.names:
                assert alias.name not in FORBIDDEN_STATS_EXPORTS, (
                    f"{name} imports {alias.name}; statistics SQL belongs in stats_service"
                )


def _spy(monkeypatch, module, attribute):
    spy = Mock(wraps=getattr(module, attribute))
    monkeypatch.setattr(module, attribute, spy)
    return spy


def test_video_routes_delegate_to_catalog_service(client, library, monkeypatch):
    list_spy = _spy(monkeypatch, catalog_service, "list_videos")
    random_spy = _spy(monkeypatch, catalog_service, "random_videos")
    folders_spy = _spy(monkeypatch, catalog_service, "list_folders")

    assert client.get("/api/videos").status_code == 200
    assert client.get("/api/videos/random").status_code == 200
    assert client.get("/api/videos/folders").status_code == 200

    assert list_spy.called
    assert random_spy.called
    assert folders_spy.called


def test_watch_and_flag_routes_delegate(client, library, monkeypatch):
    video_id = library["root.mp4"]["id"]
    watch_spy = _spy(monkeypatch, watch_service, "record_watch")
    flags_spy = _spy(monkeypatch, flags_service, "set_flags")

    response = client.post(
        "/api/watch",
        json={
            "video_id": video_id,
            "start_time": 0.0,
            "end_time": 10.0,
            "duration_watched": 10.0,
        },
    )
    assert response.status_code == 200

    response = client.post("/api/flags", json={"video_id": video_id, "favorite": True})
    assert response.status_code == 200

    assert watch_spy.called
    assert flags_spy.called


def test_stats_routes_delegate_to_stats_service(client, library, monkeypatch):
    summary_spy = _spy(monkeypatch, stats_service, "summary")
    top_spy = _spy(monkeypatch, stats_service, "top_videos")
    daily_spy = _spy(monkeypatch, stats_service, "daily")
    folders_spy = _spy(monkeypatch, stats_service, "folders")

    for path in (
        "/api/stats/summary",
        "/api/stats/top-videos",
        "/api/stats/daily",
        "/api/stats/folders",
    ):
        assert client.get(path).status_code == 200

    assert summary_spy.called
    assert top_spy.called
    assert daily_spy.called
    assert folders_spy.called


def test_config_batch_and_move_routes_delegate(client, library, sandbox, monkeypatch):
    config_spy = _spy(monkeypatch, config_service, "get_config")
    batch_spy = _spy(monkeypatch, batch_service, "get_batch")
    move_spy = _spy(monkeypatch, move_service, "move_video")

    assert client.get("/api/config").status_code == 200
    assert client.get("/api/batch", params={"date": "2026-10-31"}).status_code == 404

    (sandbox.media_dir / "Archive").mkdir()
    video_id = library["root.mp4"]["id"]
    response = client.post(
        "/api/videos/move",
        json={"video_id": video_id, "folder": "Archive"},
    )
    assert response.status_code == 200

    assert config_spy.called
    assert batch_spy.called
    assert move_spy.called


def test_media_route_delegates_to_media_service(client, library, monkeypatch):
    resolve_spy = _spy(monkeypatch, media, "resolve_media_path")
    range_spy = _spy(monkeypatch, media, "_parse_range")

    response = client.get("/videos/root.mp4", headers={"range": "bytes=0-1"})
    assert response.status_code == 206

    assert resolve_spy.called
    assert range_spy.called
