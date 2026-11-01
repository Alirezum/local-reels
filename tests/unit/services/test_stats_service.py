from datetime import date

from backend.app.services import stats_service


def test_summary_top_daily_and_folders(run_db, helpers, tmp_path):
    async def scenario(conn):
        root_id = await helpers.insert_video(conn, tmp_path, "root.mp4")
        nested_id = await helpers.insert_video(conn, tmp_path, "Alpha/first clip.MP4")
        for video_id, duration, timestamp in [
            (root_id, 5, "2026-06-13T12:00:00Z"),
            (root_id, 4, "2026-06-15T12:00:00Z"),
            (root_id, 6, "2026-06-15T12:00:10Z"),
            (root_id, 10, "2026-06-15T12:01:00Z"),
            (nested_id, 30, "2026-06-15T12:00:05Z"),
        ]:
            await helpers.insert_watch(conn, video_id, duration=duration, created_at=timestamp)

        summary = await stats_service.summary(conn)
        assert summary.model_dump() == {
            "total_watch_seconds": 55.0,
            "total_views": 4,
            "videos_watched": 2,
        }

        top = await stats_service.top_videos(conn, 10)
        assert [item.model_dump() for item in top] == [
            {
                "video_id": nested_id,
                "filename": "Alpha/first clip.MP4",
                "watch_seconds": 30.0,
                "views": 1,
            },
            {
                "video_id": root_id,
                "filename": "root.mp4",
                "watch_seconds": 25.0,
                "views": 3,
            },
        ]
        assert [item.video_id for item in await stats_service.top_videos(conn, 1)] == [nested_id]

        assert [item.model_dump() for item in await stats_service.daily(conn, 3, date(2026, 6, 13))] == [
            {"date": "2026-06-13", "watch_seconds": 5.0, "views": 1},
            {"date": "2026-06-14", "watch_seconds": 0.0, "views": 0},
            {"date": "2026-06-15", "watch_seconds": 50.0, "views": 3},
        ]
        assert [item.model_dump() for item in await stats_service.folders(conn, 1, date(2026, 6, 15))] == [
            {"folder": "Alpha", "watch_seconds": 30.0, "views": 1},
            {"folder": "(root)", "watch_seconds": 20.0, "views": 2},
        ]

    run_db(scenario)


def test_empty_stats(run_db):
    async def scenario(conn):
        assert (await stats_service.summary(conn)).model_dump() == {
            "total_watch_seconds": 0.0,
            "total_views": 0,
            "videos_watched": 0,
        }
        assert await stats_service.top_videos(conn, 10) == []
        assert await stats_service.folders(conn, 2, date(2026, 6, 14)) == []
        assert [item.model_dump() for item in await stats_service.daily(conn, 2, date(2026, 6, 14))] == [
            {"date": "2026-06-14", "watch_seconds": 0.0, "views": 0},
            {"date": "2026-06-15", "watch_seconds": 0.0, "views": 0},
        ]

    run_db(scenario)
