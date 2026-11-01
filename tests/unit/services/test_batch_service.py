
import pytest

from backend.app.schemas import (
    BatchAddIn,
    BatchContinueIn,
    BatchNewIn,
    BatchReplaceIn,
)
from backend.app.services import batch_service
from backend.app.services.errors import InvalidInputError, NotFoundError

TODAY = "2026-09-22"
YESTERDAY = "2026-09-21"


def ids(batch):
    return [video.id for video in batch.videos]


def test_new_and_get_batch(run_db, helpers, tmp_path, monkeypatch):
    async def scenario(conn):
        video_ids = [
            await helpers.insert_video(conn, tmp_path, "a.mp4"),
            await helpers.insert_video(conn, tmp_path, "b.mp4"),
            await helpers.insert_video(conn, tmp_path, "c.mp4"),
        ]
        monkeypatch.setattr(
            batch_service.random, "sample", lambda pool, size: pool[:size]
        )
        batch = await batch_service.new_batch(conn, BatchNewIn(date=TODAY, size=2))
        assert batch.date == TODAY
        assert batch.size == 2
        assert batch.folder is None
        assert ids(batch) == video_ids[:2]
        assert ids(await batch_service.get_batch(conn, TODAY)) == video_ids[:2]

        clamped = await batch_service.new_batch(
            conn, BatchNewIn(date="2026-09-23", size=500)
        )
        assert len(clamped.videos) == len(video_ids)

    run_db(scenario)


def test_new_batch_folder_scope_and_empty_scope(run_db, helpers, tmp_path):
    async def scenario(conn):
        await helpers.insert_video(conn, tmp_path, "Alpha/a.mp4")
        await helpers.insert_video(conn, tmp_path, "beta/b.mp4")
        batch = await batch_service.new_batch(
            conn, BatchNewIn(date=TODAY, size=10, folder="Alpha")
        )
        assert batch.folder == "Alpha"
        assert {video.relpath for video in batch.videos} == {"Alpha/a.mp4"}

        normalized = await batch_service.new_batch(
            conn, BatchNewIn(date="2026-09-23", size=10, folder="   ")
        )
        assert normalized.folder is None

        with pytest.raises(InvalidInputError, match="No videos available for this scope"):
            await batch_service.new_batch(
                conn, BatchNewIn(date="2026-09-24", size=5, folder="missing")
            )

    run_db(scenario)


def test_new_batch_excludes_blocked(run_db, helpers, tmp_path, monkeypatch):
    async def scenario(conn):
        blocked = await helpers.insert_video(conn, tmp_path, "blocked.mp4")
        await helpers.insert_video(conn, tmp_path, "visible.mp4")
        await helpers.insert_flag(conn, blocked, blocked=True)
        monkeypatch.setattr(batch_service.random, "sample", lambda pool, size: pool[:size])
        batch = await batch_service.new_batch(conn, BatchNewIn(date=TODAY, size=10))
        assert blocked not in ids(batch)
        assert len(batch.videos) == 1

    run_db(scenario)


def test_continue_batch(run_db, helpers, tmp_path, monkeypatch):
    async def scenario(conn):
        await helpers.insert_video(conn, tmp_path, "a.mp4")
        await helpers.insert_video(conn, tmp_path, "b.mp4")
        monkeypatch.setattr(batch_service.random, "sample", lambda pool, size: pool[:size])
        first = await batch_service.new_batch(
            conn, BatchNewIn(date=YESTERDAY, size=2)
        )
        continued = await batch_service.continue_batch(
            conn, BatchContinueIn(date=TODAY, from_date=YESTERDAY)
        )
        assert ids(continued) == ids(first)
        assert continued.date == TODAY

        with pytest.raises(NotFoundError, match="No previous batch"):
            await batch_service.continue_batch(
                conn, BatchContinueIn(date="2026-09-23", from_date="2026-09-20")
            )

    run_db(scenario)


def test_add_random_and_exhaustion(run_db, helpers, tmp_path, monkeypatch):
    async def scenario(conn):
        await helpers.insert_video(conn, tmp_path, "a.mp4")
        await helpers.insert_video(conn, tmp_path, "b.mp4")
        monkeypatch.setattr(batch_service.random, "sample", lambda pool, size: pool[:size])
        monkeypatch.setattr(batch_service.random, "choice", lambda pool: pool[0])
        batch = await batch_service.new_batch(conn, BatchNewIn(date=TODAY, size=1))
        grown = await batch_service.add_random(conn, BatchAddIn(date=TODAY))
        assert len(grown.videos) == 2
        assert ids(grown)[:1] == ids(batch)
        assert len(set(ids(grown))) == 2

        full = await batch_service.new_batch(conn, BatchNewIn(date="2026-09-23", size=500))
        assert len(full.videos) == 2
        with pytest.raises(InvalidInputError, match="No more videos to add"):
            await batch_service.add_random(conn, BatchAddIn(date="2026-09-23"))

    run_db(scenario)


def test_remove_and_replace(run_db, helpers, tmp_path, monkeypatch):
    async def scenario(conn):
        video_ids = [
            await helpers.insert_video(conn, tmp_path, "a.mp4"),
            await helpers.insert_video(conn, tmp_path, "b.mp4"),
            await helpers.insert_video(conn, tmp_path, "c.mp4"),
            await helpers.insert_video(conn, tmp_path, "d.mp4"),
        ]
        monkeypatch.setattr(batch_service.random, "sample", lambda pool, size: pool[:size])
        batch = await batch_service.new_batch(conn, BatchNewIn(date=TODAY, size=3))
        victim = ids(batch)[0]
        shrunk = await batch_service.remove_from_batch(conn, TODAY, victim)
        assert victim not in ids(shrunk)
        assert len(shrunk.videos) == 2

        with pytest.raises(NotFoundError, match="Video is not in this batch"):
            await batch_service.remove_from_batch(conn, TODAY, "nope")
        with pytest.raises(InvalidInputError, match="Invalid date"):
            await batch_service.remove_from_batch(conn, "yesterday", victim)
        with pytest.raises(NotFoundError, match="No batch for this date"):
            await batch_service.remove_from_batch(conn, "2026-09-30", victim)

        current = await batch_service.get_batch(conn, TODAY)
        old_id = ids(current)[0]
        new_id = video_ids[3]
        replaced = await batch_service.replace_in_batch(
            conn, BatchReplaceIn(date=TODAY, old_id=old_id, new_id=new_id)
        )
        assert ids(replaced)[0] == new_id

        with pytest.raises(NotFoundError, match="Video is not in this batch"):
            await batch_service.replace_in_batch(
                conn, BatchReplaceIn(date=TODAY, old_id="nope", new_id=video_ids[0])
            )
        with pytest.raises(NotFoundError, match="Unknown video_id"):
            await batch_service.replace_in_batch(
                conn, BatchReplaceIn(date=TODAY, old_id=new_id, new_id="missing")
            )
        with pytest.raises(NotFoundError, match="No batch for this date"):
            await batch_service.replace_in_batch(
                conn, BatchReplaceIn(date="2020-01-01", old_id="a", new_id="b")
            )

    run_db(scenario)


def test_previous_and_render_filtering(run_db, helpers, tmp_path):
    async def scenario(conn):
        first = await helpers.insert_video(conn, tmp_path, "a.mp4")
        second = await helpers.insert_video(conn, tmp_path, "b.mp4")
        await helpers.insert_batch(conn, "2026-09-19", [first], size=1)
        await helpers.insert_batch(conn, YESTERDAY, [first], size=1)
        previous = await batch_service.get_previous(conn, TODAY)
        assert previous.date == YESTERDAY
        with pytest.raises(NotFoundError, match="No previous batch"):
            await batch_service.get_previous(conn, "2026-09-19")

        await helpers.insert_batch(conn, TODAY, [first, "missing", second], size=3)
        rendered = await batch_service.get_batch(conn, TODAY)
        assert ids(rendered) == [first, second]

        with pytest.raises(NotFoundError, match="No batch for this date"):
            await batch_service.get_batch(conn, "2026-09-30")

    run_db(scenario)
