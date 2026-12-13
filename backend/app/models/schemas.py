from typing import List, Optional, Dict
from pydantic import BaseModel, Field

class MediaFormatSchema(BaseModel):
    format_id: str
    quality_label: str
    extension: str
    filesize: Optional[int] = None
    width: Optional[int] = None
    height: Optional[int] = None
    bitrate: Optional[int] = None
    has_audio: bool = True
    has_video: bool = True
    is_audio_only: bool = False
    video_codec: Optional[str] = None
    audio_codec: Optional[str] = None
    url: Optional[str] = None
    requires_muxing: bool = False
    companion_audio_url: Optional[str] = None
    headers: Optional[Dict[str, str]] = None
    requires_backend_job: bool = False

class MediaMetadataSchema(BaseModel):
    id: str
    original_url: str
    title: str
    platform: str
    thumbnail_url: Optional[str] = None
    author: Optional[str] = None
    duration_seconds: Optional[int] = None
    video_formats: List[MediaFormatSchema] = Field(default_factory=list)
    audio_formats: List[MediaFormatSchema] = Field(default_factory=list)
    extracted_at: str
    direct_download_supported: bool = True
    limitation_message: Optional[str] = None

class ExtractRequest(BaseModel):
    url: str

class ExtractResponse(BaseModel):
    success: bool
    metadata: MediaMetadataSchema

class JobCreateRequest(BaseModel):
    url: str
    format_id: Optional[str] = None
    is_audio_only: bool = False
    requires_muxing: bool = False

class JobStatusResponse(BaseModel):
    job_id: str
    status: str  # queued, extracting, downloading, processing, completed, failed, cancelled
    progress: float = 0.0
    downloaded_bytes: int = 0
    total_bytes: int = 0
    speed_bytes_per_sec: float = 0.0
    eta_seconds: Optional[int] = None
    file_name: Optional[str] = None
    file_size: Optional[int] = None
    download_url: Optional[str] = None
    error_message: Optional[str] = None

class HealthResponse(BaseModel):
    status: str
    version: str
    ytdlp_version: str
    active_jobs: int
    max_workers: int
