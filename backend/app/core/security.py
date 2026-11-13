import ipaddress
import socket
from urllib.parse import urlparse
from fastapi import HTTPException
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
    Ensures URL uses HTTP/HTTPS and does NOT resolve to private,
    loopback, link-local, multicast, or cloud metadata IP addresses.
    """
    if not url or not isinstance(url, str):
        raise HTTPException(status_code=400, detail="Invalid URL provided.")

    parsed = urlparse(url.strip())
    if parsed.scheme.lower() not in settings.allowed_schemes:
        raise HTTPException(
            status_code=400,
            detail=f"Unsupported URL scheme: {parsed.scheme}. Only HTTP/HTTPS are allowed.",
        )

    hostname = parsed.hostname
    if not hostname:
        raise HTTPException(status_code=400, detail="URL missing valid hostname.")

    hostname_lower = hostname.lower()
    if hostname_lower in DISALLOWED_DOMAINS or hostname_lower.endswith(".local") or hostname_lower.endswith(".internal"):
        raise HTTPException(
            status_code=400,
            detail="Requests to private, local, or internal hosts are strictly forbidden.",
        )

    # Resolve hostname to IPv4 and IPv6 addresses and verify each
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

    return url.strip()
