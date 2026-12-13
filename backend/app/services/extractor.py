import datetime
import urllib.request
from urllib.parse import urlparse
import yt_dlp
from fastapi import HTTPException
from ..core.security import SafeRedirectHandler
from ..models.schemas import MediaMetadataSchema, MediaFormatSchema
from .instagram_engines import InstagramEngineManager

def detect_platform(url: str, extractor_key: str = "") -> str:
    extractor_lower = extractor_key.lower()
    host_lower = urlparse(url).netloc.lower()

    if "youtube" in extractor_lower or "youtube" in host_lower or "youtu.be" in host_lower:
        return "youtube"
    if "facebook" in extractor_lower or "facebook" in host_lower or "fb.watch" in host_lower or "fb.com" in host_lower:
        return "facebook"
    if "instagram" in extractor_lower or "instagram" in host_lower:
        return "instagram"

    path_lower = urlparse(url).path.lower()
    if path_lower.endswith((".mp4", ".mkv", ".webm", ".mov", ".mp3", ".m4a", ".wav", ".flac", ".aac")):
        return "direct"
    return "unsupported"

class ExtractorService:
    @staticmethod
    def _extract_direct_media(url: str) -> MediaMetadataSchema:
        parsed = urlparse(url)
        path = parsed.path
        filename = path.split("/")[-1] if "/" in path else "direct_media"
        ext = filename.split(".")[-1].lower() if "." in filename else "mp4"
        is_audio = ext in ("mp3", "m4a", "wav", "flac", "aac", "ogg")

        # Head / Range request to inspect content-length with SSRF-safe redirect handling
        filesize = None
        try:
            opener = urllib.request.build_opener(SafeRedirectHandler())
            req = urllib.request.Request(
                url,
                headers={"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36"},
            )
            with opener.open(req, timeout=10) as resp:
                cl = resp.headers.get("Content-Length")
                if cl:
                    filesize = int(cl)
        except HTTPException:
            raise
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
        initial_platform = detect_platform(url)
        if initial_platform == "unsupported":
            raise HTTPException(
                status_code=400,
                detail="Unsupported platform. Only YouTube, Facebook, Instagram, and direct media URLs are supported.",
            )

        if initial_platform == "instagram":
            return InstagramEngineManager.extract(
                url,
                ytdlp_fn=ExtractorService._extract_via_ytdlp,
            )

        return ExtractorService._extract_via_ytdlp(url)

    @staticmethod
    def _extract_via_ytdlp(url: str) -> MediaMetadataSchema:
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
            "noplaylist": True,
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
            err_lower = err_str.lower()
            if "429" in err_lower or "rate-limit" in err_lower or "too many requests" in err_lower:
                raise HTTPException(
                    status_code=429,
                    detail="Platform rate limit reached (HTTP 429). Please wait and try again later.",
                )
            if (
                "login" in err_lower
                or "sign in" in err_lower
                or "authentication" in err_lower
                or "cookies" in err_lower
                or "empty media response" in err_lower
                or "checkpoint" in err_lower
            ):
                raise HTTPException(
                    status_code=403,
                    detail="Instagram/platform blocked unauthenticated access or requires login cookies for this content.",
                )
            if "private" in err_lower or "not available" in err_lower or "unavailable" in err_lower or "removed" in err_lower or "deleted" in err_lower:
                raise HTTPException(
                    status_code=404,
                    detail="The requested media is private, removed, or unavailable.",
                )
            raise HTTPException(
                status_code=422,
                detail=f"Extraction failed: {err_str.splitlines()[-1] if err_str else 'Unknown error'}",
            )
        except HTTPException:
            raise
        except Exception:
            raise HTTPException(status_code=500, detail="An error occurred during extraction processing.")

        if not info:
            raise HTTPException(status_code=404, detail="No media streams found at the provided URL.")

        raw_formats = info.get("formats") or ([info] if info.get("url") else [])
        platform = detect_platform(url, info.get("extractor_key", ""))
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
            is_audio_ext = ext in ("mp3", "m4a", "aac", "wav", "flac", "ogg", "opus")
            has_video = vcodec != "none" and (vcodec is not None or not is_audio_ext)
            has_audio = acodec != "none"
            format_id = str(f.get("format_id", ""))
            filesize = f.get("filesize") or f.get("filesize_approx")
            height = f.get("height")
            width = f.get("width")
            raw_rate = f.get("tbr") or f.get("vbr") or f.get("abr")
            bitrate = int(round(float(raw_rate) * 1000)) if raw_rate else None

            raw_headers = f.get("http_headers") or info.get("http_headers")
            http_headers = {str(k): str(v) for k, v in raw_headers.items()} if isinstance(raw_headers, dict) else None
            stream_url = str(f.get("url", ""))
            protocol = str(f.get("protocol", "")).lower()
            is_segmented = (
                protocol in ("m3u8", "m3u8_native", "http_dash_segments", "m3u8_frag_urls")
                or ".m3u8" in stream_url.lower()
                or platform == "instagram"
            )

            if has_video:
                # Video format (either muxed or video-only)
                label = (
                    f"{height}p"
                    if height
                    else (f.get("format_note") or (format_id.upper() if format_id in ("hd", "sd") else "Standard"))
                )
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
                        url=stream_url,
                        requires_muxing=requires_muxing,
                        companion_audio_url=companion_audio_url if requires_muxing else None,
                        headers=http_headers,
                        requires_backend_job=is_segmented,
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
                        url=stream_url,
                        requires_muxing=False,
                        headers=http_headers,
                        requires_backend_job=is_segmented,
                    )
                )

        # Sort video formats descending by resolution
        video_formats.sort(key=lambda x: (x.height or 0, 1 if x.has_audio else 0), reverse=True)
        # Sort audio formats descending by bitrate
        audio_formats.sort(key=lambda x: (x.bitrate or 0), reverse=True)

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
