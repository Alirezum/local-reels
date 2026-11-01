import json

import pytest

from backend.app.scan import video_id_for
from backend.app.schemas import MoveIn
from backend.app.services import move_service
from backend.app.services.errors import ConflictError, InvalidInputError, NotFoundError


def test_move_video_preserves_history_flags_and_batches(run_db, helpers, tmp_path):
    async def scenario(conn):
        old_id = await helpers.insert_video(
            conn,
            tmp_path,
            "root.mp4",
            content=b"data",
            created_at="2026-01-02T03:04:05Z",
        )
        other_id = await helpers.insert_video(conn, tmp_path, "other.mp4", content=b"other")
        await helpers.insert_watch(conn, old_id, duration=5)
        await helpers.insert_flag(conn, old_id, favorite=True)
        await helpers.insert_batch(conn, "2026-09-22", [old_id, other_id], size=2)
        (tmp_path / "beta").mkdir()

        result = await move_service.move_video(
            conn, MoveIn(video_id=old_id, folder="beta"), media_root=tmp_path
        )
        new_id = video_id_for("beta/root.mp4")
        assert result == {"id": new_id, "relpath": "beta/root.mp4"}
        assert not (tmp_path / "root.mp4").exists()
        assert (tmp_path / "beta" / "root.mp4").is_file()

        async with conn.execute(
            "SELECT id, filename, created_at FROM videos WHERE id = ?", (new_id,)
        ) as cur:
            row = await cur.fetchone()
        assert dict(row) == {
            "id": new_id,
            "filename": "beta/root.mp4",
            "created_at": "2026-01-02T03:04:05Z",
        }
        async with conn.execute(
            "SELECT video_id FROM watch_events"
        ) as cur:
            assert [r["video_id"] for r in await cur.fetchall()] == [new_id]
        async with conn.execute("SELECT video_id FROM user_flags") as cur:
            assert [r["video_id"] for r in await cur.fetchall()] == [new_id]
        async with conn.execute("SELECT video_ids FROM daily_batches") as cur:
            assert json.loads((await cur.fetchone())["video_ids"]) == [new_id, other_id]

    run_db(scenario)


def test_move_unknown_video(run_db, tmp_path):
    async def scenario(conn):
        with pytest.raises(NotFoundError, match="Unknown video_id"):
            await move_service.move_video(
                conn, MoveIn(video_id="unknown", folder="beta"), media_root=tmp_path
            )

    run_db(scenario)


def test_move_rejects_bad_folder_names(run_db, helpers, tmp_path):
    async def scenario(conn):
        video_id = await helpers.insert_video(conn, tmp_path, "root.mp4", content=b"data")
        for folder in ["../outside", "..", "Alpha/nested", ".hidden", "a/b", "a\\b"]:
            with pytest.raises(InvalidInputError, match="Invalid folder name"):
                await move_service.move_video(
                    conn, MoveIn(video_id=video_id, folder=folder), media_root=tmp_path
                )
        assert (tmp_path / "root.mp4").is_file()

    run_db(scenario)


def test_move_rejects_traversal_symlink(run_db, helpers, tmp_path):
    async def scenario(conn):
        video_id = await helpers.insert_video(conn, tmp_path, "root.mp4", content=b"data")
        outside = tmp_path.parent / "outside-move"
        outside.mkdir()
        (tmp_path / "link").symlink_to(outside, target_is_directory=True)
        with pytest.raises(InvalidInputError, match="Invalid folder"):
            await move_service.move_video(
                conn, MoveIn(video_id=video_id, folder="link"), media_root=tmp_path
            )

    run_db(scenario)


def test_move_missing_parent_and_conflicts(run_db, helpers, tmp_path):
    async def scenario(conn):
        video_id = await helpers.insert_video(conn, tmp_path, "root.mp4", content=b"data")
        with pytest.raises(InvalidInputError, match="Folder does not exist: missing"):
            await move_service.move_video(
                conn, MoveIn(video_id=video_id, folder="missing"), media_root=tmp_path
            )

        beta = tmp_path / "beta"
        beta.mkdir()
        (beta / "root.mp4").write_bytes(b"existing")
        with pytest.raises(ConflictError, match="Target already exists: beta/root.mp4"):
            await move_service.move_video(
                conn, MoveIn(video_id=video_id, folder="beta"), media_root=tmp_path
            )

        (beta / "root.mp4").unlink()
        await helpers.insert_video(conn, tmp_path, "beta/root.mp4")
        with pytest.raises(ConflictError, match="A record for this path already exists"):
            await move_service.move_video(
                conn, MoveIn(video_id=video_id, folder="beta"), media_root=tmp_path
            )
        assert (tmp_path / "root.mp4").is_file()

    run_db(scenario)
