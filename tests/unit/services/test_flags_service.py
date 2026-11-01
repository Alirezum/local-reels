import pytest

from backend.app.schemas import FlagIn
from backend.app.services import flags_service
from backend.app.services.errors import InvalidInputError, NotFoundError


def test_set_flags_partial_updates(run_db, helpers, sql, tmp_path):
    async def scenario(conn):
        video_id = await helpers.insert_video(conn, tmp_path, "root.mp4")
        assert await flags_service.set_flags(conn, FlagIn(video_id=video_id, favorite=True)) == {
            "favorite": True,
            "blocked": False,
        }
        assert await flags_service.set_flags(conn, FlagIn(video_id=video_id, blocked=True)) == {
            "favorite": True,
            "blocked": True,
        }
        assert await flags_service.set_flags(conn, FlagIn(video_id=video_id, favorite=False)) == {
            "favorite": False,
            "blocked": True,
        }

    run_db(scenario)
    assert sql("SELECT favorite, blocked FROM user_flags") == [{"favorite": 0, "blocked": 1}]


def test_set_flags_validation(run_db):
    async def scenario(conn):
        with pytest.raises(InvalidInputError, match="Nothing to update"):
            await flags_service.set_flags(conn, FlagIn(video_id="unknown"))
        with pytest.raises(NotFoundError, match="Unknown video_id"):
            await flags_service.set_flags(conn, FlagIn(video_id="unknown", favorite=True))

    run_db(scenario)


def test_list_blocked_filters_removed(run_db, helpers, sql, tmp_path):
    async def scenario(conn):
        blocked_id = await helpers.insert_video(conn, tmp_path, "blocked.mp4")
        visible_id = await helpers.insert_video(conn, tmp_path, "visible.mp4")
        removed_id = await helpers.insert_video(conn, tmp_path, "removed.mp4")
        await helpers.insert_flag(conn, blocked_id, blocked=True)
        await helpers.insert_flag(conn, visible_id, favorite=True)
        await helpers.insert_flag(conn, removed_id, blocked=True)
        await conn.execute("UPDATE videos SET removed = 1 WHERE id = ?", (removed_id,))
        await conn.commit()
        assert await flags_service.list_blocked(conn) == [
            {"id": blocked_id, "relpath": "blocked.mp4"}
        ]

    run_db(scenario)
