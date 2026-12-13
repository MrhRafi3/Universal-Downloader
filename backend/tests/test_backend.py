import pytest
from fastapi.testclient import TestClient
from backend.app.main import app
from backend.app.core.security import validate_safe_url
from fastapi import HTTPException

client = TestClient(app)

def test_health_endpoint():
    response = client.get("/health")
    assert response.status_code == 200
    data = response.json()
    assert data["status"] == "ok"
    assert "version" in data
    assert "ytdlp_version" in data
    assert "active_jobs" in data

def test_ssrf_blocking():
    blocked_urls = [
        "http://localhost:8000/secret",
        "http://127.0.0.1/admin",
        "http://0.0.0.0/",
        "http://169.254.169.254/latest/meta-data/",
        "http://10.0.0.1/router",
        "http://192.168.1.1/",
        "http://172.16.0.1/",
        "file:///etc/passwd",
        "gopher://127.0.0.1:25",
        "ftp://internal.server/data",
    ]
    for url in blocked_urls:
        with pytest.raises(HTTPException) as exc_info:
            validate_safe_url(url)
        assert exc_info.value.status_code == 400

def test_extract_ssrf_rejected():
    response = client.post("/api/v1/extract", json={"url": "http://127.0.0.1:8000/internal"})
    assert response.status_code == 400
    assert "forbidden" in response.json()["detail"].lower() or "invalid" in response.json()["detail"].lower()

def test_job_lifecycle():
    # 1. Create a job for a public sample
    res = client.post(
        "/api/v1/jobs",
        json={"url": "https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4"},
    )
    assert res.status_code == 200
    job_data = res.json()
    job_id = job_data["job_id"]
    assert job_id is not None
    assert job_data["status"] in ("queued", "downloading", "completed")

    # 2. Check status
    status_res = client.get(f"/api/v1/jobs/{job_id}")
    assert status_res.status_code == 200
    assert status_res.json()["job_id"] == job_id

    # 3. Cancel job
    cancel_res = client.post(f"/api/v1/jobs/{job_id}/cancel")
    assert cancel_res.status_code == 200
    assert cancel_res.json()["status"] == "cancelled"

def test_unknown_job_404():
    res = client.get("/api/v1/jobs/00000000-0000-0000-0000-000000000000")
    assert res.status_code == 404


def test_invalid_job_id_rejected():
    for bad_id in ["nonexistent-job-id", "../../etc/passwd", "abc;rm -rf /"]:
        res = client.get(f"/api/v1/jobs/{bad_id}")
        assert res.status_code in (400, 404)
        res_cancel = client.post(f"/api/v1/jobs/{bad_id}/cancel")
        assert res_cancel.status_code in (400, 404)


def test_ssrf_blocks_embedded_credentials_and_oversized_urls():
    with pytest.raises(HTTPException) as exc1:
        validate_safe_url("https://user:pass@example.com/video.mp4")
    assert exc1.value.status_code == 400

    with pytest.raises(HTTPException) as exc2:
        validate_safe_url("https://example.com/" + ("a" * 2100))
    assert exc2.value.status_code == 400


def test_safe_redirect_handler_blocks_internal_redirect():
    import urllib.request
    from backend.app.core.security import SafeRedirectHandler

    handler = SafeRedirectHandler()
    req = urllib.request.Request("https://example.com/video.mp4")
    for evil_target in [
        "http://127.0.0.1:8000/admin",
        "http://169.254.169.254/latest/meta-data/",
        "http://10.0.0.1/internal",
    ]:
        with pytest.raises(HTTPException) as exc_info:
            handler.redirect_request(req, None, 302, "Found", {}, evil_target)
        assert exc_info.value.status_code == 400


def test_sanitize_filename_prevents_traversal():
    from backend.app.core.security import sanitize_filename

    assert "/" not in sanitize_filename("../../etc/passwd")
    assert ".." not in sanitize_filename("../../etc/passwd")
    assert sanitize_filename("..hidden.mp4") == "hidden.mp4"
    assert sanitize_filename("...") == "downloaded_media.mp4"


def test_optional_api_key_protection(monkeypatch):
    from backend.app.core.config import settings

    monkeypatch.setattr(settings, "api_key", "super-secret-beta-key")
    # Health remains open
    assert client.get("/health").status_code == 200
    # Protected endpoints require X-API-Key
    assert client.post("/api/v1/extract", json={"url": "https://www.youtube.com/watch?v=jNQXAC9IVRw"}).status_code == 401
    assert client.post(
        "/api/v1/extract",
        json={"url": "https://www.youtube.com/watch?v=jNQXAC9IVRw"},
        headers={"X-API-Key": "wrong-key"},
    ).status_code == 401
    assert client.post(
        "/api/v1/extract",
        json={"url": "https://www.youtube.com/watch?v=jNQXAC9IVRw"},
        headers={"X-API-Key": "super-secret-beta-key"},
    ).status_code == 200


def test_extract_direct_mp4():
    res = client.post(
        "/api/v1/extract",
        json={"url": "https://www.w3schools.com/html/mov_bbb.mp4"},
    )
    assert res.status_code == 200
    data = res.json()
    assert data["success"] is True
    meta = data["metadata"]
    assert meta["platform"] == "direct"
    assert len(meta["video_formats"]) > 0

def test_extract_youtube():
    res = client.post(
        "/api/v1/extract",
        json={"url": "https://www.youtube.com/watch?v=jNQXAC9IVRw"},
    )
    assert res.status_code == 200
    data = res.json()
    assert data["success"] is True
    meta = data["metadata"]
    assert meta["platform"] == "youtube"
    assert "zoo" in meta["title"].lower()
    assert len(meta["video_formats"]) > 0
    assert len(meta["audio_formats"]) > 0


def test_job_create_with_requires_muxing():
    res = client.post(
        "/api/v1/jobs",
        json={
            "url": "https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4",
            "format_id": "137",
            "is_audio_only": False,
            "requires_muxing": True,
        },
    )
    assert res.status_code == 200
    job_id = res.json()["job_id"]
    from backend.app.services.job_manager import job_manager
    job = job_manager.get_job(job_id)
    assert job is not None
    assert job.requires_muxing is True
    client.post(f"/api/v1/jobs/{job_id}/cancel")


def test_extractor_handles_float_bitrate_and_m3u8(monkeypatch):
    from backend.app.services.extractor import ExtractorService

    class FakeYDL:
        def __init__(self, opts):
            self.opts = opts
            assert opts.get("noplaylist") is True

        def __enter__(self):
            return self

        def __exit__(self, *args):
            pass

        def extract_info(self, url, download=False):
            return {
                "id": "abc123",
                "title": "Test HLS Stream",
                "formats": [
                    {
                        "format_id": "hls-720",
                        "ext": "mp4",
                        "height": 720,
                        "width": 1280,
                        "vcodec": "avc1",
                        "acodec": "mp4a",
                        "vbr": 1234.56,
                        "protocol": "m3u8_native",
                        "url": "https://cdn.example.com/playlist.m3u8",
                        "http_headers": {"Referer": "https://www.facebook.com/"},
                    }
                ],
            }

    import yt_dlp
    monkeypatch.setattr(yt_dlp, "YoutubeDL", FakeYDL)
    meta = ExtractorService.extract_info("https://www.facebook.com/reel/123")
    assert meta.platform == "facebook"
    assert len(meta.video_formats) == 1
    fmt = meta.video_formats[0]
    assert fmt.bitrate == 1234560
    assert isinstance(fmt.bitrate, int)
    assert fmt.requires_backend_job is True
    assert fmt.headers == {"Referer": "https://www.facebook.com/"}


def test_extractor_handles_unknown_codecs_like_facebook(monkeypatch):
    from backend.app.services.extractor import ExtractorService

    class FakeFacebookYDL:
        def __init__(self, opts):
            pass

        def __enter__(self):
            return self

        def __exit__(self, *args):
            pass

        def extract_info(self, url, download=False):
            return {
                "id": "10153231379946729",
                "title": "Public FB Video",
                "formats": [
                    {"format_id": "sd", "ext": "mp4", "vcodec": None, "acodec": None, "url": "https://video.fbcdn.net/sd.mp4"},
                    {"format_id": "hd", "ext": "mp4", "vcodec": None, "acodec": None, "url": "https://video.fbcdn.net/hd.mp4"},
                ],
            }

    import yt_dlp
    monkeypatch.setattr(yt_dlp, "YoutubeDL", FakeFacebookYDL)
    meta = ExtractorService.extract_info("https://www.facebook.com/watch/?v=10153231379946729")
    assert meta.platform == "facebook"
    assert len(meta.video_formats) == 2
    assert {f.quality_label for f in meta.video_formats} == {"SD", "HD"}


def test_extract_rejects_unsupported_platforms():
    for url in [
        "https://www.tiktok.com/@user/video/123456",
        "https://x.com/user/status/123456",
        "https://www.reddit.com/r/videos/comments/123/test/",
    ]:
        res = client.post("/api/v1/extract", json={"url": url})
        assert res.status_code == 400
        assert "unsupported platform" in res.json()["detail"].lower()


def test_instagram_extract_sets_backend_job_and_handles_login_gate(monkeypatch):
    import yt_dlp
    from backend.app.services.extractor import ExtractorService

    class FakeInstagramSuccessYDL:
        def __init__(self, opts):
            pass

        def __enter__(self):
            return self

        def __exit__(self, *args):
            pass

        def extract_info(self, url, download=False):
            return {
                "id": "C8x1Z1yP1Z1",
                "title": "Public Instagram Reel",
                "extractor_key": "Instagram",
                "formats": [
                    {
                        "format_id": "dash-video-1",
                        "ext": "mp4",
                        "height": 1080,
                        "width": 1080,
                        "vcodec": "avc1",
                        "acodec": "mp4a",
                        "url": "https://scontent.cdninstagram.com/v/reel.mp4",
                    }
                ],
            }

    monkeypatch.setattr(yt_dlp, "YoutubeDL", FakeInstagramSuccessYDL)
    meta = ExtractorService.extract_info("https://www.instagram.com/reel/C8x1Z1yP1Z1/")
    assert meta.platform == "instagram"
    assert len(meta.video_formats) == 1
    assert meta.video_formats[0].requires_backend_job is True

    class FakeInstagramLoginGateYDL:
        def __init__(self, opts):
            pass

        def __enter__(self):
            return self

        def __exit__(self, *args):
            pass

        def extract_info(self, url, download=False):
            raise yt_dlp.utils.DownloadError(
                "ERROR: [Instagram] C8x1Z1yP1Z1: Instagram sent an empty media response."
            )

    monkeypatch.setattr(yt_dlp, "YoutubeDL", FakeInstagramLoginGateYDL)
    # Disable real fallback network calls so this unit test stays deterministic
    from backend.app.services import instagram_engines
    monkeypatch.setattr(
        instagram_engines.ParthDlInstagramAdapter,
        "extract",
        staticmethod(lambda url: (_ for _ in ()).throw(HTTPException(status_code=403, detail="Login required"))),
    )
    monkeypatch.setattr(
        instagram_engines.InstaloaderInstagramAdapter,
        "extract",
        staticmethod(lambda url: (_ for _ in ()).throw(HTTPException(status_code=403, detail="Login required"))),
    )
    res = client.post("/api/v1/extract", json={"url": "https://www.instagram.com/reel/C8x1Z1yP1Z1/"})
    assert res.status_code == 403
    assert "login" in res.json()["detail"].lower() or "unauthenticated" in res.json()["detail"].lower()


def test_instagram_engine_manager_fallback_sequence():
    import datetime
    from backend.app.models.schemas import MediaFormatSchema, MediaMetadataSchema
    from backend.app.services.instagram_engines import InstagramEngineManager

    sample_meta = MediaMetadataSchema(
        id="C8x1Z1yP1Z1",
        original_url="https://www.instagram.com/reel/C8x1Z1yP1Z1/",
        title="Fallback Reel",
        platform="instagram",
        video_formats=[
            MediaFormatSchema(
                format_id="fallback_1",
                quality_label="HD Video",
                extension="mp4",
                url="https://cdn.example.com/reel.mp4",
                requires_backend_job=True,
            )
        ],
        audio_formats=[],
        extracted_at=datetime.datetime.now(datetime.timezone.utc).isoformat(),
    )

    # 1. yt-dlp fails -> parth-dl succeeds (instaloader not called)
    called = []
    def fail_ytdlp(url):
        called.append("yt-dlp")
        raise HTTPException(status_code=403, detail="empty media response")

    def ok_parthdl(url):
        called.append("parth-dl")
        return sample_meta

    def unused_instaloader(url):
        called.append("instaloader")
        return sample_meta

    res1 = InstagramEngineManager.extract(
        "https://www.instagram.com/reel/C8x1Z1yP1Z1/",
        ytdlp_fn=fail_ytdlp,
        parthdl_fn=ok_parthdl,
        instaloader_fn=unused_instaloader,
    )
    assert res1.id == "C8x1Z1yP1Z1"
    assert called == ["yt-dlp", "parth-dl"]

    # 2. yt-dlp & parth-dl fail -> instaloader succeeds
    called.clear()
    def fail_parthdl(url):
        called.append("parth-dl")
        raise HTTPException(status_code=422, detail="parth-dl failed")

    res2 = InstagramEngineManager.extract(
        "https://www.instagram.com/reel/C8x1Z1yP1Z1/",
        ytdlp_fn=fail_ytdlp,
        parthdl_fn=fail_parthdl,
        instaloader_fn=unused_instaloader,
    )
    assert res2.id == "C8x1Z1yP1Z1"
    assert called == ["yt-dlp", "parth-dl", "instaloader"]
