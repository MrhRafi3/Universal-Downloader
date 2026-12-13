# Universal Downloader — Dedicated Extraction & Processing Backend

Production-grade, asynchronous backend API built with FastAPI and yt-dlp to provide resilient media extraction and download worker management for the Universal Downloader Android client.

## Core Capabilities
- **Universal Extraction Engine**: Extracts metadata and media format streams via maintained `yt-dlp`.
- **SSRF Hardening**: Validates all incoming target URLs; strictly denies private IP ranges (10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16, 127.0.0.0/8, 169.254.0.0/16, IPv6 loopback/link-local/multicast) and dangerous cloud metadata endpoints.
- **Asynchronous Job Worker**: Background queue with worker concurrency limits (`MAX_CONCURRENT_WORKERS=4`), active cancellation, and progress estimation.
- **Direct & Proxied Streaming**: Delivers high-speed direct CDN streams to mobile devices when supported; streams processed/muxed media when required.
- **Safe Resource Cleanup**: Automatic pruning of completed, failed, and expired temporary jobs.

## API Specification

### 1. Health & Diagnostics
- **`GET /health`**
  - Returns backend status, yt-dlp version, active worker count, and maximum concurrency.
  ```json
  {
    "status": "ok",
    "version": "1.0.0",
    "ytdlp_version": "2026.10.26",
    "active_jobs": 0,
    "max_workers": 4
  }
  ```

### 2. Extract Media Metadata
- **`POST /api/v1/extract`**
  - Payload: `{"url": "https://..."}`
  - Returns structured `MediaMetadata` with normalized video and audio formats.
  ```json
  {
    "success": true,
    "metadata": {
      "id": "dQw4w9WgXcQ",
      "original_url": "https://www.youtube.com/watch?v=dQw4w9WgXcQ",
      "title": "Rick Astley - Never Gonna Give You Up",
      "platform": "youtube",
      "thumbnail_url": "https://i.ytimg.com/vi/dQw4w9WgXcQ/maxresdefault.jpg",
      "duration_seconds": 213,
      "video_formats": [...],
      "audio_formats": [...]
    }
  }
  ```

### 3. Background Download & Muxing Job
- **`POST /api/v1/jobs`**
  - Payload: `{"url": "https://...", "format_id": "18", "is_audio_only": false}`
  - Returns initial job status with UUID.
- **`GET /api/v1/jobs/{job_id}`**
  - Returns current job status, progress (0.0 - 1.0), download speed, ETA, and final download URL when completed.
- **`GET /api/v1/jobs/{job_id}/download`**
  - Streams the completed file with HTTP Range support.
- **`POST /api/v1/jobs/{job_id}/cancel`**
  - Aborts active job and purges temporary files.

## Running Locally (Mac + Physical Android Device on Same Wi-Fi)

1. Start the backend server:
```bash
./backend/start.sh
```
The script binds to `0.0.0.0:8000` and prints your Mac's reachable LAN URL (for example `http://192.168.x.x:8000/health`).

2. Verify from your Mac or phone browser that `http://<MAC_LAN_IP>:8000/health` returns `{"status":"ok",...}`.

3. Build or configure the Android app with that LAN URL:
- **Build-time (recommended for dev):**
  ```bash
  flutter build apk --debug --split-per-abi --dart-define=BACKEND_API_URL=http://<MAC_LAN_IP>:8000
  ```
- **Runtime (Settings → Advanced → Server & Developer Options):** Enter `http://<MAC_LAN_IP>:8000` in **Download Server URL** and tap **Check**.
- Note: `10.0.2.2:8000` only works inside the Android Emulator; physical phones must use the Mac's LAN IP.

## Production Configuration (HTTPS)

For production builds, deploy the FastAPI backend behind HTTPS (TLS) and pass the HTTPS endpoint at build time:
```bash
flutter build apk --release --split-per-abi --dart-define=BACKEND_API_URL=https://api.yourdomain.com
```

## Docker Deployment

```bash
docker build -t universal-downloader-backend -f backend/Dockerfile .
docker run -d -p 8000:8000 --name downloader-api universal-downloader-backend
```
