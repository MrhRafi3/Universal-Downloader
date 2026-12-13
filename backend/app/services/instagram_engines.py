import datetime
import logging
import re
from typing import Callable, List, Optional
from urllib.parse import urlparse
import instaloader
import parth_dl
from fastapi import HTTPException
from ..models.schemas import MediaFormatSchema, MediaMetadataSchema

logger = logging.getLogger("universal_downloader.instagram")

_SHORTCODE_RE = re.compile(r"^/(?:reel|reels|p|tv)/([A-Za-z0-9_-]+)")


def extract_instagram_shortcode(url: str) -> Optional[str]:
    """Extracts the Instagram shortcode from /reel/, /reels/, /p/, or /tv/ URLs."""
    parsed = urlparse(url.strip())
    match = _SHORTCODE_RE.match(parsed.path)
    if match:
        return match.group(1)
    return None


class ParthDlInstagramAdapter:
    """Fallback Instagram extractor backed by parth-dl (MIT License)."""

    name = "parth-dl"

    @staticmethod
    def extract(url: str) -> MediaMetadataSchema:
        try:
            info = parth_dl.get_info(url, verbose=False)
        except parth_dl.RateLimitError as e:
            raise HTTPException(status_code=429, detail="Instagram rate limit reached. Please try again later.") from e
        except parth_dl.ValidationError as e:
            raise HTTPException(status_code=400, detail=f"Invalid Instagram URL: {e}") from e
        except (parth_dl.DownloadError, parth_dl.NetworkError) as e:
            msg = str(e).lower()
            if "login" in msg or "private" in msg or "403" in msg or "401" in msg:
                raise HTTPException(
                    status_code=403,
                    detail="Instagram blocked unauthenticated access or requires login cookies for this content.",
                ) from e
            raise HTTPException(status_code=422, detail=f"parth-dl extraction failed: {e}") from e

        if not isinstance(info, dict):
            raise HTTPException(status_code=404, detail="No media metadata returned by parth-dl.")

        raw_media = info.get("media") or []
        video_formats: List[MediaFormatSchema] = []
        idx = 1
        for item in raw_media:
            if not isinstance(item, dict):
                continue
            item_url = item.get("url")
            kind = str(item.get("kind") or info.get("type") or "").lower()
            if not item_url or (kind and kind != "video"):
                continue
            height = item.get("height")
            width = item.get("width")
            label = f"{height}p" if height else (f"Reel/Video {idx}" if idx > 1 else "HD Video")
            video_formats.append(
                MediaFormatSchema(
                    format_id=f"parthdl_{idx}",
                    quality_label=label,
                    extension="mp4",
                    width=int(width) if width else None,
                    height=int(height) if height else None,
                    has_audio=True,
                    has_video=True,
                    is_audio_only=False,
                    url=str(item_url),
                    requires_muxing=False,
                    requires_backend_job=True,
                )
            )
            idx += 1

        if not video_formats and info.get("url") and str(info.get("type", "")).lower() == "video":
            video_formats.append(
                MediaFormatSchema(
                    format_id="parthdl_1",
                    quality_label="HD Video",
                    extension="mp4",
                    has_audio=True,
                    has_video=True,
                    is_audio_only=False,
                    url=str(info["url"]),
                    requires_muxing=False,
                    requires_backend_job=True,
                )
            )

        if not video_formats:
            raise HTTPException(
                status_code=404,
                detail="No downloadable video streams found in this Instagram post.",
            )

        shortcode = extract_instagram_shortcode(url) or "instagram_media"
        return MediaMetadataSchema(
            id=str(info.get("id") or shortcode),
            original_url=url,
            title=str(info.get("title") or "Instagram Video"),
            platform="instagram",
            thumbnail_url=info.get("thumbnail"),
            author=info.get("uploader") or info.get("owner"),
            video_formats=video_formats,
            audio_formats=[],
            extracted_at=datetime.datetime.now(datetime.timezone.utc).isoformat(),
            direct_download_supported=True,
        )


class InstaloaderInstagramAdapter:
    """Secondary fallback Instagram extractor backed by Instaloader (MIT License)."""

    name = "instaloader"

    @staticmethod
    def extract(url: str) -> MediaMetadataSchema:
        shortcode = extract_instagram_shortcode(url)
        if not shortcode:
            raise HTTPException(status_code=400, detail="Could not extract Instagram shortcode from URL.")

        loader = instaloader.Instaloader(
            quiet=True,
            download_pictures=False,
            download_videos=False,
            download_video_thumbnails=False,
            download_geotags=False,
            download_comments=False,
            save_metadata=False,
        )
        try:
            post = instaloader.Post.from_shortcode(loader.context, shortcode)
        except instaloader.exceptions.LoginRequiredException as e:
            raise HTTPException(
                status_code=403,
                detail="Instagram blocked unauthenticated access or requires login cookies for this content.",
            ) from e
        except instaloader.exceptions.TooManyRequestsException as e:
            raise HTTPException(
                status_code=429,
                detail="Instagram rate limit reached. Please try again later.",
            ) from e
        except instaloader.exceptions.BadResponseException as e:
            raise HTTPException(
                status_code=404,
                detail="The requested Instagram media is unavailable or has been removed.",
            ) from e
        except Exception as e:
            msg = str(e).lower()
            if "login" in msg or "401" in msg or "403" in msg:
                raise HTTPException(
                    status_code=403,
                    detail="Instagram blocked unauthenticated access or requires login cookies for this content.",
                ) from e
            raise HTTPException(status_code=422, detail=f"Instaloader extraction failed: {e}") from e

        video_formats: List[MediaFormatSchema] = []
        if post.is_video and post.video_url:
            video_formats.append(
                MediaFormatSchema(
                    format_id="instaloader_1",
                    quality_label="HD Video",
                    extension="mp4",
                    has_audio=True,
                    has_video=True,
                    is_audio_only=False,
                    url=str(post.video_url),
                    requires_muxing=False,
                    requires_backend_job=True,
                )
            )
        elif post.typename == "GraphSidecar":
            idx = 1
            for node in post.get_sidecar_nodes():
                if node.is_video and node.video_url:
                    video_formats.append(
                        MediaFormatSchema(
                            format_id=f"instaloader_{idx}",
                            quality_label=f"Clip {idx}" if idx > 1 else "HD Video",
                            extension="mp4",
                            has_audio=True,
                            has_video=True,
                            is_audio_only=False,
                            url=str(node.video_url),
                            requires_muxing=False,
                            requires_backend_job=True,
                        )
                    )
                    idx += 1

        if not video_formats:
            raise HTTPException(
                status_code=404,
                detail="No downloadable video streams found in this Instagram post.",
            )

        title = (post.caption or "").splitlines()[0][:80] if post.caption else "Instagram Video"
        return MediaMetadataSchema(
            id=shortcode,
            original_url=url,
            title=title or "Instagram Video",
            platform="instagram",
            thumbnail_url=post.url,
            author=f"@{post.owner_username}" if post.owner_username else None,
            duration_seconds=int(post.video_duration) if getattr(post, "video_duration", None) else None,
            video_formats=video_formats,
            audio_formats=[],
            extracted_at=datetime.datetime.now(datetime.timezone.utc).isoformat(),
            direct_download_supported=True,
        )


class InstagramEngineManager:
    """
    Unified Instagram extraction sequence:
      1. Primary: yt-dlp
      2. Fallback 1: parth-dl (MIT)
      3. Fallback 2: instaloader (MIT)
    """

    @staticmethod
    def extract(
        url: str,
        ytdlp_fn: Callable[[str], MediaMetadataSchema],
        parthdl_fn: Optional[Callable[[str], MediaMetadataSchema]] = None,
        instaloader_fn: Optional[Callable[[str], MediaMetadataSchema]] = None,
    ) -> MediaMetadataSchema:
        engines: List[tuple[str, Callable[[str], MediaMetadataSchema]]] = [
            ("yt-dlp", ytdlp_fn),
            ("parth-dl", parthdl_fn or ParthDlInstagramAdapter.extract),
            ("instaloader", instaloader_fn or InstaloaderInstagramAdapter.extract),
        ]

        last_exc: Optional[HTTPException] = None
        for engine_name, fn in engines:
            try:
                result = fn(url)
                if result.video_formats or result.audio_formats:
                    logger.info("Instagram extraction succeeded via %s", engine_name)
                    return result
            except HTTPException as exc:
                logger.warning("Instagram engine %s failed (HTTP %s)", engine_name, exc.status_code)
                last_exc = exc
                if exc.status_code == 400:
                    raise
            except Exception as exc:
                logger.warning("Instagram engine %s raised unexpected error: %s", engine_name, type(exc).__name__)
                last_exc = HTTPException(status_code=422, detail=f"Instagram extraction failed: {exc}")

        if last_exc is not None:
            raise last_exc
        raise HTTPException(
            status_code=404,
            detail="No downloadable media found for this Instagram URL.",
        )
