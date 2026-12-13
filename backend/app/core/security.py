import asyncio
import hmac
import ipaddress
import re
import socket
import urllib.request
import uuid
from typing import Optional
from urllib.parse import urlparse
from fastapi import Header, HTTPException
from .config import settings

DISALLOWED_DOMAINS = {
    "localhost",
    "127.0.0.1",
    "0.0.0.0",
    "::1",
    "metadata.google.internal",
    "instance-data",
}


def validate_safe_url(url: str) -> str:
    """
    Validates a URL against Server-Side Request Forgery (SSRF).
    Ensures URL uses HTTP/HTTPS, has no embedded credentials, fits within max length,
    and does NOT resolve to private, loopback, link-local, multicast, or cloud metadata IPs.
    """
    if not url or not isinstance(url, str):
        raise HTTPException(status_code=400, detail="Invalid URL provided.")

    cleaned = url.strip()
    if len(cleaned) > settings.max_url_length:
        raise HTTPException(status_code=400, detail="URL exceeds maximum allowed length.")

    parsed = urlparse(cleaned)
    if parsed.scheme.lower() not in settings.allowed_schemes:
        raise HTTPException(
            status_code=400,
            detail=f"Unsupported URL scheme: {parsed.scheme}. Only HTTP/HTTPS are allowed.",
        )

    if parsed.username or parsed.password:
        raise HTTPException(
            status_code=400,
            detail="URLs with embedded credentials are not allowed.",
        )

    hostname = parsed.hostname
    if not hostname:
        raise HTTPException(status_code=400, detail="URL missing valid hostname.")

    hostname_lower = hostname.lower()
    if (
        hostname_lower in DISALLOWED_DOMAINS
        or hostname_lower.endswith(".local")
        or hostname_lower.endswith(".internal")
    ):
        raise HTTPException(
            status_code=400,
            detail="Requests to private, local, or internal hosts are strictly forbidden.",
        )

    try:
        addr_info = socket.getaddrinfo(hostname, None)
    except socket.gaierror:
        raise HTTPException(status_code=400, detail=f"Hostname could not be resolved: {hostname}")

    for item in addr_info:
        sockaddr = item[4]
        ip_str = sockaddr[0]
        try:
            ip = ipaddress.ip_address(ip_str)
            if (
                ip.is_private
                or ip.is_loopback
                or ip.is_link_local
                or ip.is_multicast
                or ip.is_reserved
                or ip.is_unspecified
            ):
                raise HTTPException(
                    status_code=400,
                    detail="Access to private or non-routable IP ranges is strictly forbidden.",
                )
        except ValueError:
            raise HTTPException(status_code=400, detail=f"Invalid IP address representation: {ip_str}")

    return cleaned


async def validate_safe_url_async(url: str) -> str:
    """Runs SSRF validation and DNS resolution off the async event loop."""
    return await asyncio.to_thread(validate_safe_url, url)


class SafeRedirectHandler(urllib.request.HTTPRedirectHandler):
    """Re-validates every HTTP redirect destination against SSRF rules."""

    def redirect_request(self, req, fp, code, msg, headers, newurl):
        validate_safe_url(newurl)
        return super().redirect_request(req, fp, code, msg, headers, newurl)


def validate_job_id(job_id: str) -> str:
    """Validates job_id is a strict UUID to prevent path traversal."""
    try:
        parsed = uuid.UUID(job_id)
        return str(parsed)
    except (ValueError, AttributeError):
        raise HTTPException(status_code=400, detail="Invalid job ID format.")


def sanitize_filename(name: str) -> str:
    """Strips directory components, traversal sequences, and control chars."""
    base = name.replace("\\", "/").split("/")[-1]
    cleaned = re.sub(r'[<>:"/\\|?*\x00-\x1f\x7f]', "_", base)
    cleaned = cleaned.replace("..", "_").lstrip("._ ").strip()
    return cleaned or "downloaded_media.mp4"


async def verify_api_key(x_api_key: Optional[str] = Header(default=None)):
    """Enforces optional X-API-Key authentication when API_KEY is configured."""
    configured = settings.api_key
    if not configured:
        return
    if not x_api_key or not hmac.compare_digest(x_api_key, configured):
        raise HTTPException(status_code=401, detail="Invalid or missing API key.")
