import pytest

from backend.app.schemas import ConfigIn
from backend.app.services import config_service
from backend.app.services.errors import InvalidInputError


def test_get_config_counts_visible_non_blocked(run_db, helpers, tmp_path):
    async def scenario(conn):
        media_dir = tmp_path / "media"
        media_dir.mkdir()
        visible = await helpers.insert_video(conn, media_dir, "visible.mp4")
        blocked = await helpers.insert_video(conn, media_dir, "blocked.mp4")
        await helpers.insert_flag(conn, visible, favorite=True)
        await helpers.insert_flag(conn, blocked, blocked=True)

        result = await config_service.get_config(conn, media_dir)
        assert result.model_dump() == {
            "video_dir": str(media_dir),
            "exists": True,
            "video_count": 1,
        }

    run_db(scenario)


def test_update_config_persists_and_syncs(
    run_db, helpers, sql, tmp_path, monkeypatch
):
    async def fail_probe(_path):
        raise AssertionError("ffprobe should not run for images")

    monkeypatch.setattr("backend.app.scan.probe_duration", fail_probe)

    async def scenario(conn):
        old_dir = tmp_path / "media"
        old_dir.mkdir()
        await helpers.insert_video(conn, old_dir, "old.mp4")
        new_dir = tmp_path / "replacement"
        new_dir.mkdir()
        (new_dir / "new.jpg").write_bytes(b"image")

        path, result = await config_service.update_config(
            conn, ConfigIn(video_dir="replacement"), base=tmp_path
        )
        assert path == new_dir
        assert result.model_dump() == {
            "video_dir": str(new_dir),
            "exists": True,
            "video_count": 1,
        }
        assert (await config_service.get_config(conn, path)).video_count == 1

    run_db(scenario)
    assert sql("SELECT key, value FROM config") == [
        {"key": "video_dir", "value": str(tmp_path / "replacement")}
    ]


def test_update_config_invalid_preserves_state(run_db, helpers, sql, tmp_path):
    async def scenario(conn):
        media_dir = tmp_path / "media"
        media_dir.mkdir()
        await helpers.insert_video(conn, media_dir, "old.mp4")
        missing = tmp_path / "missing"

        with pytest.raises(
            InvalidInputError, match=f"Not a valid directory: {missing}"
        ):
            await config_service.update_config(
                conn, ConfigIn(video_dir=str(missing)), base=tmp_path
            )
        assert (await config_service.get_config(conn, media_dir)).video_count == 1

    run_db(scenario)
    assert sql("SELECT * FROM config") == []
