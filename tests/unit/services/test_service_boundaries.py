from __future__ import annotations

import ast
import importlib
import pkgutil
from pathlib import Path

from backend.app import media, services, videos

SERVICES_DIR = Path(services.__file__).parent
EXPECTED_SERVICES = {
    "batch_service",
    "catalog_service",
    "config_service",
    "errors",
    "flags_service",
    "media_service",
    "move_service",
    "stats_service",
    "watch_service",
}
FORBIDDEN_ROOTS = {"fastapi", "starlette"}
FORBIDDEN_NAMES = {"Request", "Response"}


def test_service_modules_are_ui_agnostic():
    modules = sorted(
        module.name
        for module in pkgutil.iter_modules(services.__path__)
        if module.name != "__init__"
    )
    assert set(modules) == EXPECTED_SERVICES

    for name in modules:
        module = importlib.import_module(f"backend.app.services.{name}")
        assert not hasattr(module, "Request")
        assert not hasattr(module, "Response")

        tree = ast.parse((SERVICES_DIR / f"{name}.py").read_text())
        for node in ast.walk(tree):
            if isinstance(node, ast.Import):
                for alias in node.names:
                    root = alias.name.split(".", 1)[0]
                    assert root not in FORBIDDEN_ROOTS, (
                        f"{name} imports forbidden module {alias.name}"
                    )
            elif isinstance(node, ast.ImportFrom):
                root = (node.module or "").split(".", 1)[0]
                assert root not in FORBIDDEN_ROOTS, (
                    f"{name} imports from forbidden module {node.module}"
                )
                for alias in node.names:
                    assert alias.name not in FORBIDDEN_NAMES, (
                        f"{name} imports forbidden name {alias.name}"
                    )


def test_route_compatibility_exports_still_exist():
    assert videos.ROOT_FOLDER == "(root)"
    for name in [
        "top_folder",
        "fetch_videos",
        "list_videos",
        "random_videos",
        "list_folders",
        "fetch_view_weights",
        "weighted_sample_without_replacement",
    ]:
        assert callable(getattr(videos, name))
        assert name in videos.__all__

    assert callable(media._parse_range)
    assert media._parse_range("bytes=1-2", 10) == (1, 2)
