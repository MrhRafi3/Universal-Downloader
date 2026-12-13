import os
from pathlib import Path
from typing import List, Optional
from pydantic import BaseModel, Field


def _parse_cors_origins() -> List[str]:
    raw = os.getenv("CORS_ALLOW_ORIGINS", "*").strip()
    if not raw or raw == "*":
        return ["*"]
    return [origin.strip() for origin in raw.split(",") if origin.strip()]


class Settings(BaseModel):
    app_name: str = "Universal Downloader Backend"
    version: str = "1.0.0"
    host: str = os.getenv("HOST", "0.0.0.0")
    port: int = int(os.getenv("PORT", "8000"))

    # Security & SSRF
    allowed_schemes: tuple = ("http", "https")
    disallowed_hosts: tuple = (
        "localhost", "127.0.0.1", "0.0.0.0", "::1", "169.254.169.254"
    )
    cors_allow_origins: List[str] = Field(default_factory=_parse_cors_origins)
    api_key: Optional[str] = os.getenv("API_KEY") or None
    max_url_length: int = 2048

    # Concurrency & limits
    max_concurrent_workers: int = int(os.getenv("MAX_CONCURRENT_WORKERS", "4"))
    request_timeout_seconds: int = int(os.getenv("REQUEST_TIMEOUT_SECONDS", "30"))
    download_timeout_seconds: int = int(os.getenv("DOWNLOAD_TIMEOUT_SECONDS", "300"))
    max_download_size_bytes: int = 2 * 1024 * 1024 * 1024  # 2 GB limit

    # Paths
    temp_dir: Path = Path(os.getenv("TEMP_DIR", "/tmp/universal_downloader_jobs"))


settings = Settings()
settings.temp_dir.mkdir(parents=True, exist_ok=True)
