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
    res = client.get("/api/v1/jobs/nonexistent-job-id")
    assert res.status_code == 404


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
