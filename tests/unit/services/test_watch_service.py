import pytest

from backend.app.scan import video_id_for
from backend.app.schemas import WatchIn
from backend.app.services import watch_service
from backend.app.services.errors import NotFoundError


def test_record_watch_appends_event(run_db, helpers, sql, tmp_path):
    async def scenario(conn):
        video_id = await helpers.insert_video(conn, tmp_path, "root.mp4")
        result = await watch_service.record_watch(
            conn,
            WatchIn(
                video_id=video_id,
                start_time=2,
                end_time=8,
                duration_watched=6,
            ),
        )
        assert result == {"ok": True}

    run_db(scenario)
    assert sql(
        "SELECT video_id, start_time, end_time, duration_watched FROM watch_events"
    ) == [
        {
            "video_id": video_id_for("root.mp4"),
            "start_time": 2,
            "end_time": 8,
            "duration_watched": 6,
        }
    ]


def test_record_watch_clamps_duration(run_db, helpers, sql, tmp_path):
    async def scenario(conn):
        video_id = await helpers.insert_video(conn, tmp_path, "root.mp4")
        await watch_service.record_watch(
            conn,
            WatchIn.model_construct(
                video_id=video_id,
                start_time=0,
                end_time=0,
                duration_watched=-5,
            ),
        )

    run_db(scenario)
    assert sql("SELECT duration_watched FROM watch_events") == [{"duration_watched": 0}]


def test_record_watch_unknown_video(run_db):
    async def scenario(conn):
        with pytest.raises(NotFoundError, match="Unknown video_id"):
            await watch_service.record_watch(
                conn,
                WatchIn(
                    video_id="unknown",
                    start_time=0,
                    end_time=1,
                    duration_watched=1,
                ),
            )

    run_db(scenario)
