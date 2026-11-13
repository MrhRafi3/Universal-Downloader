import asyncio
import datetime
import os
import shutil
import time
import uuid
from pathlib import Path
from typing import Dict, Optional
import yt_dlp
from ..core.config import settings
from ..models.schemas import JobStatusResponse

class Job:
    def __init__(self, job_id: str, url: str, format_id: Optional[str] = None, is_audio_only: bool = False):
        self.job_id = job_id
        self.url = url
        self.format_id = format_id
        self.is_audio_only = is_audio_only
        self.status = "queued"  # queued, downloading, processing, completed, failed, cancelled
        self.progress = 0.0
        self.downloaded_bytes = 0
        self.total_bytes = 0
        self.speed_bytes_per_sec = 0.0
        self.eta_seconds: Optional[int] = None
        self.file_path: Optional[Path] = None
        self.file_name: Optional[str] = None
        self.file_size: Optional[int] = None
        self.error_message: Optional[str] = None
        self.created_at = time.time()
        self.cancelled = False
        self.task: Optional[asyncio.Task] = None

class JobManager:
    def __init__(self):
        self._jobs: Dict[str, Job] = {}
        self._semaphore = asyncio.Semaphore(settings.max_concurrent_workers)

    def create_job(self, url: str, format_id: Optional[str] = None, is_audio_only: bool = False) -> Job:
        job_id = str(uuid.uuid4())
        job = Job(job_id=job_id, url=url, format_id=format_id, is_audio_only=is_audio_only)
        self._jobs[job_id] = job
        job.task = asyncio.create_task(self._execute_job(job))
        return job

    def get_job(self, job_id: str) -> Optional[Job]:
        return self._jobs.get(job_id)

    def cancel_job(self, job_id: str) -> bool:
        job = self._jobs.get(job_id)
        if not job:
            return False
        job.cancelled = True
        job.status = "cancelled"
        if job.task and not job.task.done():
            job.task.cancel()
        self._cleanup_job_files(job_id)
        return True

    def get_active_job_count(self) -> int:
        return sum(1 for j in self._jobs.values() if j.status in ("queued", "downloading", "processing"))

    def to_response(self, job: Job, base_url: str = "") -> JobStatusResponse:
        download_url = None
        if job.status == "completed" and job.file_path and job.file_path.exists():
            download_url = f"{base_url}/api/v1/jobs/{job.job_id}/download"

        return JobStatusResponse(
            job_id=job.job_id,
            status=job.status,
            progress=job.progress,
            downloaded_bytes=job.downloaded_bytes,
            total_bytes=job.total_bytes,
            speed_bytes_per_sec=job.speed_bytes_per_sec,
            eta_seconds=job.eta_seconds,
            file_name=job.file_name,
            file_size=job.file_size,
            download_url=download_url,
            error_message=job.error_message,
        )

    def _cleanup_job_files(self, job_id: str):
        job_dir = settings.temp_dir / job_id
        if job_dir.exists():
            try:
                shutil.rmtree(job_dir, ignore_errors=True)
            except Exception:
                pass

    async def _execute_job(self, job: Job):
        async with self._semaphore:
            if job.cancelled:
                return

            job.status = "downloading"
            job_dir = settings.temp_dir / job.job_id
            job_dir.mkdir(parents=True, exist_ok=True)
            output_template = str(job_dir / "%(title).80s [%(id)s].%(ext)s")

            def progress_hook(d):
                if job.cancelled:
                    raise asyncio.CancelledError("Job cancelled by user.")

                status = d.get("status")
                if status == "downloading":
                    job.status = "downloading"
                    downloaded = d.get("downloaded_bytes", 0)
                    total = d.get("total_bytes") or d.get("total_bytes_estimate", 0)
                    speed = d.get("speed") or 0.0
                    eta = d.get("eta")

                    job.downloaded_bytes = downloaded
                    job.total_bytes = total
                    job.speed_bytes_per_sec = speed
                    job.eta_seconds = eta
                    job.progress = (downloaded / total) if total > 0 else 0.0

                elif status == "finished":
                    job.status = "processing"
                    job.progress = 0.99

            format_spec = job.format_id if job.format_id else ("bestaudio/best" if job.is_audio_only else "bestvideo+bestaudio/best")

            ydl_opts = {
                "format": format_spec,
                "outtmpl": output_template,
                "quiet": True,
                "no_warnings": True,
                "progress_hooks": [progress_hook],
                "socket_timeout": 30,
                "max_filesize": settings.max_download_size_bytes,
                "nocheckcertificate": False,
            }

            if job.is_audio_only:
                ydl_opts["postprocessors"] = [{
                    "key": "FFmpegExtractAudio",
                    "preferredcodec": "mp3",
                    "preferredquality": "192",
                }]

            try:
                loop = asyncio.get_running_loop()
                await loop.run_in_executor(None, lambda: yt_dlp.YoutubeDL(ydl_opts).download([job.url]))

                if job.cancelled:
                    job.status = "cancelled"
                    self._cleanup_job_files(job.job_id)
                    return

                # Find generated output file
                downloaded_files = [f for f in job_dir.iterdir() if f.is_file() and not f.name.endswith(".part")]
                if not downloaded_files:
                    job.status = "failed"
                    job.error_message = "No final media file found after download execution."
                    return

                final_file = downloaded_files[0]
                job.file_path = final_file
                job.file_name = final_file.name
                job.file_size = final_file.stat().st_size
                job.progress = 1.0
                job.status = "completed"

            except asyncio.CancelledError:
                job.status = "cancelled"
                self._cleanup_job_files(job.job_id)
            except Exception as e:
                job.status = "failed"
                job.error_message = str(e).splitlines()[-1] if str(e) else "Download execution failed."
                self._cleanup_job_files(job.job_id)

    async def periodic_cleanup(self):
        """Removes expired jobs older than 1 hour to prevent disk bloat."""
        now = time.time()
        to_delete = []
        for job_id, job in self._jobs.items():
            if now - job.created_at > 3600 and job.status in ("completed", "failed", "cancelled"):
                to_delete.append(job_id)
        for job_id in to_delete:
            self._cleanup_job_files(job_id)
            self._jobs.pop(job_id, None)

job_manager = JobManager()
