from backend.app.services import catalog_service


def test_fetch_videos_filters_and_flags(run_db, helpers, tmp_path):
    async def scenario(conn):
        root_id = await helpers.insert_video(conn, tmp_path, "root.mp4")
        first_id = await helpers.insert_video(conn, tmp_path, "Alpha/first.mp4")
        await helpers.insert_video(conn, tmp_path, "Alpha/nested/photo.PNG")
        blocked_id = await helpers.insert_video(conn, tmp_path, "beta/last.webm")
        await helpers.insert_flag(conn, root_id, favorite=True)
        await helpers.insert_flag(conn, blocked_id, blocked=True)

        assert [video.relpath for video in await catalog_service.fetch_videos(conn)] == [
            "Alpha/first.mp4",
            "Alpha/nested/photo.PNG",
            "root.mp4",
        ]
        assert [
            video.relpath for video in await catalog_service.fetch_videos(conn, folder="(root)")
        ] == ["root.mp4"]
        alpha = await catalog_service.fetch_videos(conn, folder="Alpha")
        assert [video.relpath for video in alpha] == [
            "Alpha/first.mp4",
            "Alpha/nested/photo.PNG",
        ]
        assert [
            video.relpath
            for video in await catalog_service.fetch_videos(conn, folder="Alpha/nested")
        ] == ["Alpha/nested/photo.PNG"]
        assert await catalog_service.fetch_videos(conn, folder="missing") == []
        assert [
            video.id for video in await catalog_service.fetch_videos(conn, favorites_only=True)
        ] == [root_id]
        assert blocked_id in {
            video.id for video in await catalog_service.fetch_videos(conn, include_blocked=True)
        }
        assert first_id in {video.id for video in await catalog_service.fetch_videos(conn)}

        listed = await catalog_service.list_videos(
            conn, folders=["Alpha"], favorites_only=False
        )
        assert [video.id for video in listed] == [video.id for video in alpha]

    run_db(scenario)


def test_list_folders_includes_empty_directories(run_db, helpers, tmp_path):
    async def scenario(conn):
        await helpers.insert_video(conn, tmp_path, "root.mp4")
        await helpers.insert_video(conn, tmp_path, "Alpha/first.mp4")
        await helpers.insert_video(conn, tmp_path, "Alpha/nested/photo.PNG")
        await helpers.insert_video(conn, tmp_path, "beta/last.webm")
        (tmp_path / "Empty").mkdir()
        (tmp_path / ".hidden").mkdir()
        (tmp_path / "not-a-folder.txt").write_text("text")

        folders = await catalog_service.list_folders(conn, tmp_path)
        assert [folder.model_dump() for folder in folders] == [
            {"name": "Alpha", "count": 2},
            {"name": "beta", "count": 1},
            {"name": "Empty", "count": 0},
            {"name": "(root)", "count": 1},
        ]

    run_db(scenario)


def test_random_videos_delegates_selection(run_db, helpers, tmp_path, monkeypatch):
    async def scenario(conn):
        first = await helpers.insert_video(conn, tmp_path, "first.mp4")
        second = await helpers.insert_video(conn, tmp_path, "second.mp4")
        third = await helpers.insert_video(conn, tmp_path, "third.mp4")

        async def fake_weights(_conn):
            return {first: 1.0, second: 1.0, third: 1.0}

        def fake_sample(videos, _weights):
            return list(reversed(videos))

        monkeypatch.setattr(catalog_service, "fetch_view_weights", fake_weights)
        monkeypatch.setattr(
            catalog_service, "weighted_sample_without_replacement", fake_sample
        )
        weighted = await catalog_service.random_videos(
            conn, limit=None, order="weighted", folders=None, favorites_only=False
        )
        assert [video.id for video in weighted] == [third, second, first]
        limited = await catalog_service.random_videos(
            conn, limit=2, order="weighted", folders=None, favorites_only=False
        )
        assert [video.id for video in limited] == [third, second]

        monkeypatch.setattr(
            catalog_service.random, "shuffle", lambda videos: videos.reverse()
        )
        shuffled = await catalog_service.random_videos(
            conn, limit=None, order="random", folders=None, favorites_only=False
        )
        assert [video.id for video in shuffled] == [third, second, first]

    run_db(scenario)


def test_top_folder():
    assert catalog_service.top_folder("root.mp4") == "(root)"
    assert catalog_service.top_folder("Alpha/nested/photo.png") == "Alpha"
