import pytest

from backend.app.services import media_service
from backend.app.services.errors import NotFoundError


@pytest.mark.parametrize(
    ("header", "size", "expected"),
    [
        ("bytes=2-5", 10, (2, 5)),
        ("bytes=6-", 10, (6, 9)),
        ("bytes=-3", 10, (7, 9)),
        ("bytes=7-100", 10, (7, 9)),
        ("bytes=-100", 10, (0, 9)),
        ("bytes=0-0", 10, (0, 0)),
        (" bytes=1-2 ", 10, (1, 2)),
        ("bytes=0001-0002", 10, (1, 2)),
        ("bytes=10-", 10, None),
        ("bytes=20-30", 10, None),
        ("bytes=5-2", 10, None),
        ("bytes=-0", 10, None),
        ("bytes=0-", 0, None),
        ("bytes=0-0", 0, None),
        ("bytes=-1", 0, None),
    ],
)
def test_parse_range(header, size, expected):
    assert media_service.parse_range(header, size) == expected


@pytest.mark.parametrize("size", [0, 10])
@pytest.mark.parametrize(
    "header",
    ["", " ", "bytes=-", "bytes=abc-def", "items=0-1", "bytes=0-1,3-4", "bytes=1", "Bytes=0-1"],
)
def test_parse_range_rejects_malformed_headers(header, size):
    with pytest.raises(ValueError):
        media_service.parse_range(header, size)


def test_resolve_media_path(tmp_path):
    path = tmp_path / "file.bin"
    path.write_bytes(b"data")
    assert media_service.resolve_media_path(tmp_path, "file.bin") == path.resolve()
    with pytest.raises(NotFoundError, match="Video not found"):
        media_service.resolve_media_path(tmp_path, "missing.bin")

    outside = tmp_path.parent / "outside-media"
    outside.mkdir()
    (outside / "secret.bin").write_bytes(b"secret")
    (tmp_path / "link.bin").symlink_to(outside / "secret.bin")
    with pytest.raises(NotFoundError, match="Video not found"):
        media_service.resolve_media_path(tmp_path, "link.bin")


def test_file_iter_streams_bounded_byte_slices(tmp_path):
    path = tmp_path / "file.bin"
    data = b"x" * (media_service.CHUNK_BYTES + 10)
    path.write_bytes(data)

    chunks = list(media_service.file_iter(path, 0, len(data)))
    assert [len(chunk) for chunk in chunks] == [media_service.CHUNK_BYTES, 10]
    assert b"".join(chunks) == data
    assert b"".join(media_service.file_iter(path, 2, 4)) == data[2:6]
