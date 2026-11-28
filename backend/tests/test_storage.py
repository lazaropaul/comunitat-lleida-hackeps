"""Photo processing and local storage. No database needed."""

import io

import pytest
from PIL import Image

from app.services.storage import InvalidImageError, LocalPhotoStorage, process_photo


def image_bytes(fmt="JPEG", size=(800, 600), mode="RGB", exif_gps=False, orientation=None):
    img = Image.new(mode, size, (200, 30, 30) if mode == "RGB" else (200, 30, 30, 0))
    exif = Image.Exif()
    if exif_gps:
        exif[0x8825] = {2: (41.0, 37.0, 0.0), 4: (0.0, 37.0, 0.0)}  # GPSInfo
        exif[0x010F] = "PhoneMaker"  # Make
    if orientation:
        exif[0x0112] = orientation
    out = io.BytesIO()
    img.save(out, format=fmt, exif=exif.tobytes()) if (exif_gps or orientation) else img.save(
        out, format=fmt
    )
    return out.getvalue()


def opened(data: bytes) -> Image.Image:
    return Image.open(io.BytesIO(data))


def test_output_is_jpeg_without_exif():
    out = process_photo(image_bytes(exif_gps=True), max_side=1600)
    img = opened(out)
    assert img.format == "JPEG"
    assert dict(img.getexif()) == {}  # GPS and phone model removed


def test_large_photos_are_shrunk_keeping_aspect_ratio():
    img = opened(process_photo(image_bytes(size=(4000, 3000)), max_side=1600))
    assert img.size == (1600, 1200)


def test_small_photos_are_not_enlarged():
    assert opened(process_photo(image_bytes(size=(300, 200)), max_side=1600)).size == (300, 200)


def test_exif_rotation_is_applied():
    # Orientation 6 = "rotate 90° clockwise to display".
    img = opened(process_photo(image_bytes(size=(800, 600), orientation=6), max_side=1600))
    assert img.size == (600, 800)


@pytest.mark.parametrize("fmt", ["PNG", "WEBP"])
def test_png_and_webp_are_accepted(fmt):
    assert opened(process_photo(image_bytes(fmt=fmt), max_side=1600)).format == "JPEG"


def test_transparent_png_is_flattened():
    img = opened(process_photo(image_bytes(fmt="PNG", mode="RGBA"), max_side=1600))
    assert img.mode == "RGB"


@pytest.mark.parametrize(
    "data",
    [
        b"",
        b"not an image at all",
        b"%PDF-1.7 fake pdf",
        image_bytes()[:200],  # truncated JPEG
    ],
)
def test_invalid_data_is_rejected(data):
    with pytest.raises(InvalidImageError):
        process_photo(data, max_side=1600)


def test_gif_is_rejected():
    out = io.BytesIO()
    Image.new("RGB", (10, 10)).save(out, format="GIF")
    with pytest.raises(InvalidImageError):
        process_photo(out.getvalue(), max_side=1600)


async def test_local_storage_save_and_delete(tmp_path):
    storage = LocalPhotoStorage(tmp_path)
    url = await storage.save(b"jpeg-bytes", folder="reports/abc")
    assert url.startswith("/media/reports/abc/") and url.endswith(".jpg")
    path = tmp_path / url.removeprefix("/media/")
    assert path.read_bytes() == b"jpeg-bytes"

    await storage.delete(url)
    assert not path.exists()
    await storage.delete(url)  # deleting twice is fine


@pytest.mark.parametrize(
    "url", ["/media/../secret.txt", "/media/../../etc/passwd", "/etc/passwd", "secret.txt"]
)
async def test_local_storage_never_deletes_outside_its_folder(tmp_path, url):
    root = tmp_path / "media"
    root.mkdir()
    secret = tmp_path / "secret.txt"
    secret.write_text("keep me")
    await LocalPhotoStorage(root).delete(url)
    assert secret.exists()
