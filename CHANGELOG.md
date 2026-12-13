# Changelog

All notable changes to Universal Downloader are documented in this file.

## [1.0.0] - 2026-12-13

### Added
- **YouTube Support**: Public video and audio downloads, including HD video/audio muxing via FFmpeg.
- **Facebook Support**: Public Facebook videos, Watch links, and Reels extraction.
- **Direct Media Support**: Direct downloads for MP4, MP3, WebM, M4A, WAV, and other media URLs.
- **Instagram (In Progress / Beta)**: Marked visibly as **In Progress** in the UI while extraction support is under active development.
- **Download Manager & Queue**: Background download engine with retry handling, pause/resume/cancel, and local notifications.
- **Media Library & Preview**: In-app preview sheet, SQLite history persistence, and share/open integration.
- **Android Native Integration**: Share intent receiver (`receive_sharing_intent`) and launcher icon configuration.
- **Production Release Signing & ABI Splits**: Configured production keystore signing via `android/key.properties` and ABI-split release APKs (`arm64-v8a`, `armeabi-v7a`, `x86_64`, and universal APK).
