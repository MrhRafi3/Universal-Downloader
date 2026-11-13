import datetime
import urllib.request
from urllib.parse import urlparse
import yt_dlp
from fastapi import HTTPException
from ..models.schemas import MediaMetadataSchema, MediaFormatSchema

def detect_platform(url: str, extractor_key: str = "") -> str:
    extractor_lower = extractor_key.lower()
    host_lower = urlparse(url).netloc.lower()

    if "youtube" in extractor_lower or "youtube" in host_lower or "youtu.be" in host_lower:
        return "youtube"
    if "facebook" in extractor_lower or "facebook" in host_lower or "fb.watch" in host_lower:
        return "facebook"
    if "instagram" in extractor_lower or "instagram" in host_lower:
        return "instagram"
    if "tiktok" in extractor_lower or "tiktok" in host_lower:
        return "tiktok"
    if "twitter" in extractor_lower or "twitter" in host_lower or "x.com" in host_lower:
        return "twitter"
    if "reddit" in extractor_lower or "reddit" in host_lower or "redd.it" in host_lower:
        return "reddit"
    if "vimeo" in extractor_lower or "vimeo" in host_lower:
        return "vimeo"
    if "dailymotion" in extractor_lower or "dailymotion" in host_lower:
        return "dailymotion"
    if "pinterest" in extractor_lower or "pinterest" in host_lower:
        return "pinterest"
    
    path_lower = urlparse(url).path.lower()
    if path_lower.endswith((".mp4", ".mkv", ".webm", ".mov", ".mp3", ".m4a", ".wav", ".flac", ".aac")):
        return "direct"
    return "generic"

class ExtractorService:
    @staticmethod
    def _extract_direct_media(url: str) -> MediaMetadataSchema:
        parsed = urlparse(url)
        path = parsed.path
        filename = path.split("/")[-1] if "/" in path else "direct_media"
        ext = filename.split(".")[-1].lower() if "." in filename else "mp4"
        is_audio = ext in ("mp3", "m4a", "wav", "flac", "aac", "ogg")

        # Head / Range request to inspect content-length
        filesize = None
        try:
            req = urllib.request.Request(
                url,
                headers={"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36"},
            )
            with urllib.request.urlopen(req, timeout=10) as resp:
                cl = resp.headers.get("Content-Length")
                if cl:
                    filesize = int(cl)
        except Exception:
            pass

        format_item = MediaFormatSchema(
            format_id="direct_stream",
            quality_label="Original Quality" if not is_audio else "Original Audio",
            extension=ext,
            filesize=filesize,
            has_audio=True,
            has_video=not is_audio,
            is_audio_only=is_audio,
            url=url,
            requires_muxing=False,
        )

        title = filename.rsplit(".", 1)[0].replace("_", " ").replace("-", " ")
        if not title:
            title = "Direct Media Download"

        return MediaMetadataSchema(
            id=str(abs(hash(url))),
            original_url=url,
            title=title,
            platform="direct",
            video_formats=[format_item] if not is_audio else [],
            audio_formats=[format_item] if is_audio else [],
            extracted_at=datetime.datetime.now(datetime.timezone.utc).isoformat(),
            direct_download_supported=True,
        )

    @staticmethod
    def extract_info(url: str) -> MediaMetadataSchema:
        path_lower = urlparse(url).path.lower()
        if path_lower.endswith((".mp4", ".mkv", ".webm", ".mov", ".mp3", ".m4a", ".wav", ".flac", ".aac")):
            try:
                return ExtractorService._extract_direct_media(url)
            except Exception:
                pass  # Fallback to yt-dlp

        ydl_opts = {

            "quiet": True,
            "no_warnings": True,
            "skip_download": True,
            "socket_timeout": 15,
            "nocheckcertificate": False,
            "no_color": True,
            "ignoreerrors": False,
        }

        try:
            with yt_dlp.YoutubeDL(ydl_opts) as ydl:
                info = ydl.extract_info(url, download=False)
        except yt_dlp.utils.DownloadError as e:
            err_str = str(e)
            if "login" in err_str.lower() or "authentication" in err_str.lower() or "cookies" in err_str.lower():
                raise HTTPException(
                    status_code=403,
                    detail="This content requires account login or private authentication cookies.",
                )
            if "private" in err_str.lower() or "not available" in err_str.lower() or "removed" in err_str.lower():
                raise HTTPException(
                    status_code=404,
                    detail="The requested media is private, removed, or unavailable.",
                )
            raise HTTPException(
                status_code=422,
                detail=f"Extraction failed: {err_str.splitlines()[-1] if err_str else 'Unknown error'}",
            )
        except Exception as e:
            raise HTTPException(status_code=500, detail="An error occurred during extraction processing.")

        if not info:
            raise HTTPException(status_code=404, detail="No media streams found at the provided URL.")

        raw_formats = info.get("formats", [])
        video_formats: list[MediaFormatSchema] = []
        audio_formats: list[MediaFormatSchema] = []

        # Find best audio format for companion muxing (prefer m4a/aac)
        companion_audio_url = None
        best_audio_stream = None
        audio_streams = [
            f for f in raw_formats
            if f.get("vcodec") == "none" and f.get("acodec") != "none" and f.get("url")
        ]
        if audio_streams:
            m4a_audio = [f for f in audio_streams if f.get("ext") in ("m4a", "aac")]
            best_audio_stream = m4a_audio[-1] if m4a_audio else audio_streams[-1]
            companion_audio_url = best_audio_stream.get("url")

        seen_resolutions: set[str] = set()

        for f in raw_formats:
            # Skip storyboard / mhtml images
            ext = f.get("ext", "mp4")
            if ext in ("mhtml", "jpg", "png", "webp") or not f.get("url"):
                continue

            vcodec = f.get("vcodec")
            acodec = f.get("acodec")
            has_video = vcodec not in ("none", None)
            has_audio = acodec not in ("none", None)
            format_id = str(f.get("format_id", ""))
            filesize = f.get("filesize") or f.get("filesize_approx")
            height = f.get("height")
            width = f.get("width")
            bitrate = int(f.get("tbr") * 1000) if f.get("tbr") else f.get("vbr") or f.get("abr")

            http_headers = f.get("http_headers")

            if has_video:
                # Video format (either muxed or video-only)
                label = f"{height}p" if height else (f.get("format_note") or "Standard")
                res_key = f"{label}_{ext}_{has_audio}"
                if res_key in seen_resolutions:
                    continue
                seen_resolutions.add(res_key)

                requires_muxing = not has_audio and companion_audio_url is not None
                est_size = filesize
                if requires_muxing and best_audio_stream:
                    audio_size = best_audio_stream.get("filesize") or best_audio_stream.get("filesize_approx") or 0
                    est_size = (filesize or 0) + audio_size if filesize else None

                video_formats.append(
                    MediaFormatSchema(
                        format_id=format_id,
                        quality_label=f"{label}{' (HD)' if height and height >= 1080 else ''}",
                        extension="mp4" if ext in ("mp4", "m4v") else ext,
                        filesize=est_size,
                        width=width,
                        height=height,
                        bitrate=bitrate,
                        has_audio=has_audio,
                        has_video=True,
                        is_audio_only=False,
                        video_codec=vcodec,
                        audio_codec=acodec,
                        url=f.get("url"),
                        requires_muxing=requires_muxing,
                        companion_audio_url=companion_audio_url if requires_muxing else None,
                        headers=http_headers,
                    )
                )

            elif has_audio and not has_video:
                # Audio-only stream
                abr = f.get("abr") or (bitrate / 1000 if bitrate else None)
                label = f"{int(abr)} kbps" if abr else "Audio"
                audio_formats.append(
                    MediaFormatSchema(
                        format_id=format_id,
                        quality_label=label,
                        extension="m4a" if ext in ("m4a", "aac") else ("mp3" if ext == "mp3" else ext),
                        filesize=filesize,
                        bitrate=int(abr * 1000) if abr else bitrate,
                        has_audio=True,
                        has_video=False,
                        is_audio_only=True,
                        audio_codec=acodec,
                        url=f.get("url"),
                        requires_muxing=False,
                        headers=http_headers,
                    )
                )

        # Sort video formats descending by resolution
        video_formats.sort(key=lambda x: (x.height or 0, 1 if x.has_audio else 0), reverse=True)
        # Sort audio formats descending by bitrate
        audio_formats.sort(key=lambda x: (x.bitrate or 0), reverse=True)

        platform = detect_platform(url, info.get("extractor_key", ""))

        return MediaMetadataSchema(
            id=str(info.get("id", "media")),
            original_url=url,
            title=info.get("title") or "Media Download",
            platform=platform,
            thumbnail_url=info.get("thumbnail"),
            author=info.get("uploader") or info.get("creator") or info.get("channel"),
            duration_seconds=int(info.get("duration")) if info.get("duration") else None,
            video_formats=video_formats,
            audio_formats=audio_formats,
            extracted_at=datetime.datetime.now(datetime.timezone.utc).isoformat(),
            direct_download_supported=len(video_formats) > 0 or len(audio_formats) > 0,
        )
