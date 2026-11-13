import yt_dlp
from fastapi import APIRouter, HTTPException, Request
from fastapi.responses import FileResponse
from ..core.config import settings
from ..core.security import validate_safe_url
from ..models.schemas import (
    ExtractRequest,
    ExtractResponse,
    HealthResponse,
    JobCreateRequest,
    JobStatusResponse,
)
from ..services.extractor import ExtractorService
from ..services.job_manager import job_manager

router = APIRouter()

@router.get("/health", response_model=HealthResponse)
async def health_check():
    return HealthResponse(
        status="ok",
        version=settings.version,
        ytdlp_version=getattr(yt_dlp, "version", None)
        and getattr(yt_dlp.version, "__version__", "unknown")
        or "unknown",
        active_jobs=job_manager.get_active_job_count(),
        max_workers=settings.max_concurrent_workers,
    )

@router.post("/api/v1/extract", response_model=ExtractResponse)
async def extract_media(request: ExtractRequest):
    safe_url = validate_safe_url(request.url)
    metadata = ExtractorService.extract_info(safe_url)
    return ExtractResponse(success=True, metadata=metadata)

@router.post("/api/v1/jobs", response_model=JobStatusResponse)
async def create_download_job(request: JobCreateRequest, req: Request):
    safe_url = validate_safe_url(request.url)
    job = job_manager.create_job(
        url=safe_url,
        format_id=request.format_id,
        is_audio_only=request.is_audio_only,
    )
    base_url = str(req.base_url).rstrip("/")
    return job_manager.to_response(job, base_url=base_url)

@router.get("/api/v1/jobs/{job_id}", response_model=JobStatusResponse)
async def get_job_status(job_id: str, req: Request):
    job = job_manager.get_job(job_id)
    if not job:
        raise HTTPException(status_code=404, detail="Job not found.")
    base_url = str(req.base_url).rstrip("/")
    return job_manager.to_response(job, base_url=base_url)

@router.post("/api/v1/jobs/{job_id}/cancel")
async def cancel_job(job_id: str):
    success = job_manager.cancel_job(job_id)
    if not success:
        raise HTTPException(status_code=404, detail="Job not found or already terminated.")
    return {"status": "cancelled", "job_id": job_id}

@router.get("/api/v1/jobs/{job_id}/download")
async def download_job_output(job_id: str):
    job = job_manager.get_job(job_id)
    if not job:
        raise HTTPException(status_code=404, detail="Job not found.")
    if job.status != "completed" or not job.file_path or not job.file_path.exists():
        raise HTTPException(status_code=400, detail=f"Job file not ready (current status: {job.status}).")

    return FileResponse(
        path=str(job.file_path),
        filename=job.file_name or "downloaded_media.mp4",
        media_type="application/octet-stream",
    )
