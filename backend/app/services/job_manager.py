import asyncio
import datetime
import os
import shutil
import time
import uuid
from pathlib import Path
from typing import Dict, Optional
import httpx
import yt_dlp
from ..core.config import settings
from ..models.schemas import JobStatusResponse
from .extractor import ExtractorService

class Job:
    def __init__(
        self,
        job_id: str,
        url: str,
        format_id: Optional[str] = None,
        is_audio_only: bool = False,
        requires_muxing: bool = False,
    ):
        self.job_id = job_id
        self.url = url
        self.format_id = format_id
        self.is_audio_only = is_audio_only
        self.requires_muxing = requires_muxing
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

    def create_job(
        self,
        url: str,
        format_id: Optional[str] = None,
        is_audio_only: bool = False,
        requires_muxing: bool = False,
    ) -> Job:
        job_id = str(uuid.uuid4())
        job = Job(
            job_id=job_id,
            url=url,
            format_id=format_id,
            is_audio_only=is_audio_only,
            requires_muxing=requires_muxing,
        )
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

            if job.is_audio_only:
                format_spec = job.format_id or "bestaudio/best"
            elif job.format_id and job.requires_muxing:
                format_spec = f"{job.format_id}+bestaudio[ext=m4a]/{job.format_id}+bestaudio/best"
            elif job.format_id:
                format_spec = job.format_id
            else:
                format_spec = "bestvideo[ext=mp4]+bestaudio[ext=m4a]/bestvideo+bestaudio/best"

            ydl_opts = {
                "format": format_spec,
                "outtmpl": output_template,
                "quiet": True,
                "no_warnings": True,
                "noplaylist": True,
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
            else:
                ydl_opts["merge_output_format"] = "mp4"

            try:
                loop = asyncio.get_running_loop()
                try:
                    await loop.run_in_executor(None, lambda: yt_dlp.YoutubeDL(ydl_opts).download([job.url]))
                except Exception:
                    if "instagram.com" not in job.url.lower():
                        raise
                    # Fall back to InstagramEngineManager (parth-dl / instaloader) when yt-dlp fails
                    await self._download_instagram_fallback(job, job_dir)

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

                final_file = downloaded_files[0].resolve()
                if not final_file.is_relative_to(settings.temp_dir.resolve()):
                    job.status = "failed"
                    job.error_message = "Resolved output file path escaped permitted workspace."
                    self._cleanup_job_files(job.job_id)
                    return

                file_size = final_file.stat().st_size
                if file_size <= 0:
                    job.status = "failed"
                    job.error_message = "Downloaded media file is empty."
                    self._cleanup_job_files(job.job_id)
                    return

                job.file_path = final_file
                job.file_name = final_file.name
                job.file_size = file_size
                job.progress = 1.0
                job.status = "completed"

            except asyncio.CancelledError:
                job.status = "cancelled"
                self._cleanup_job_files(job.job_id)
            except Exception as e:
                job.status = "failed"
                job.error_message = str(e).splitlines()[-1] if str(e) else "Download execution failed."
                self._cleanup_job_files(job.job_id)

    async def _download_instagram_fallback(self, job: Job, job_dir: Path):
        """Resolves Instagram stream via fallback engines and streams it to job_dir."""
        metadata = await asyncio.to_thread(ExtractorService.extract_info, job.url)
        formats = metadata.video_formats or metadata.audio_formats
        if not formats:
            raise RuntimeError("No downloadable Instagram stream found.")

        selected = next((f for f in formats if f.format_id == job.format_id), formats[0])
        if not selected.url:
            raise RuntimeError("Selected Instagram format is missing a stream URL.")

        ext = selected.extension or "mp4"
        out_path = job_dir / f"instagram_{metadata.id}.{ext}"

        async with httpx.AsyncClient(follow_redirects=True, timeout=60.0) as client:
            async with client.stream("GET", selected.url, headers=selected.headers or {}) as resp:
                resp.raise_for_status()
                total = int(resp.headers.get("content-length", "0") or "0")
                job.total_bytes = total
                downloaded = 0
                with out_path.open("wb") as f:
                    async for chunk in resp.aiter_bytes(chunk_size=65536):
                        if job.cancelled:
                            raise asyncio.CancelledError("Job cancelled by user.")
                        f.write(chunk)
                        downloaded += len(chunk)
                        job.downloaded_bytes = downloaded
                        if total > 0:
                            job.progress = min(downloaded / total, 0.99)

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

    async def shutdown(self):
        """Cancels all active jobs and cleans temporary directories on server shutdown."""
        for job_id, job in list(self._jobs.items()):
            job.cancelled = True
            if job.task and not job.task.done():
                job.task.cancel()
            self._cleanup_job_files(job_id)
        self._jobs.clear()

job_manager = JobManager()
