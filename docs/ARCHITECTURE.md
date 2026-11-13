# Architecture & Implementation Report — Universal Downloader (Phase 01)

## 1. Executive Summary & Verification Status

The baseline inspection, development environment validation, dependency compatibility verification, and Android toolchain build have been successfully completed.

- **Flutter Version:** 3.44.5 (Channel stable)
- **Dart Version:** 3.12.2
- **JDK:** OpenJDK 17 (`/opt/homebrew/opt/openjdk@17`)
- **Android SDK:** 37.0.0 (API 37 compileSdk, targetSdk 35, minSdk 24)
- **Gradle:** 9.3.1
- **Android Gradle Plugin (AGP):** 9.1.0
- **Desugaring:** `com.android.tools:desugar_jdk_libs:2.1.4` enabled
- **Core Native Integration:** Embedded native FFmpeg (`ffmpeg_kit_flutter_new`) multi-ABI binaries verified and successfully linked into `build/app/outputs/flutter-apk/app-debug.apk` (318MB multi-ABI debug APK).
- **Static Analysis & Unit Tests:** `flutter analyze` 0 issues, initial widget tests passing.

---

## 2. System Architecture

The application adopts a feature-first, layered architecture adhering to separation of concerns:

```mermaid
graph TD
    UI[Presentation Layer: Flutter Material 3 Dark UI] --> Providers[State Management: Riverpod 3.5]
    Providers --> CoreFeatures[Features: Home, Preview, Downloads, Library, Settings]
    CoreFeatures --> Services[Domain Services]
    
    subgraph Services Layer
        URLDetect[URL Detection & Router]
        ExtractorReg[Extractor Registry]
        DownloadEngine[Download Engine & Queue]
        MediaProc[Media Processor / FFmpeg]
        StorageMgr[Storage & MediaStore Manager]
        ShareReceiver[Share Intent & Clipboard]
    end

    ExtractorReg --> YT[YouTube Explode Dart]
    ExtractorReg --> Direct[Direct HTTP Stream Extractor]
    ExtractorReg --> Social[Multi-Platform Social Adapters]
    
    DownloadEngine --> DioClient[Dio Chunked & Range HTTP Client]
    DownloadEngine --> SQLite[SQLite Task & History DB]
    DownloadEngine --> Notifs[Android Local Notifications]
    
    MediaProc --> FFmpegKit[Native FFmpeg C/C++ Engine]
```

### Layer Breakdown

1. **Presentation Layer (`lib/features/`, `lib/widgets/`)**:
   - Custom Material 3 Dark design system:
     - Background: Deep Obsidian (`#0D0E12`)
     - Surface 1: Elevated Charcoal (`#16181F`)
     - Surface 2: Card Charcoal (`#1E222B`)
     - Accents: Electric Indigo (`#6366F1`) & Vivid Cyan (`#06B6D4`)
     - Typography: Clean sans-serif hierarchy with high legibility.
   - 4-tab bottom navigation (`Home`, `Downloads`, `Library`, `Settings`).
   - Media Preview sheet displaying real extracted stream formats, audio/video toggles, bitrate, and size estimates.

2. **State Management (`lib/providers/`)**:
   - `flutter_riverpod` providers for:
     - Clipboard / URL detection status.
     - Extractor query execution & metadata state.
     - Active download tasks, real-time speed, progress, pause/resume/cancel.
     - Download history and media library listings.
     - User preferences (concurrency limit, default resolution, download paths).

3. **Extraction Engine (`lib/services/extraction/`)**:
   - `MediaExtractorRegistry`: Central registry mapping detected URLs to the optimal platform extractor.
   - Built-in extractors:
     - **YouTube**: `youtube_explode_dart` (supports up to 4K streams, separate video/audio tracks, audio-only m4a/webm, titles, duration, thumbnails).
     - **Direct Media Extractor**: Probes URL headers (HEAD/GET with ranges) to detect Content-Type, Content-Length, and Accept-Ranges.
     - **Social Media Extractors**: Adapters for Reddit, Vimeo, Dailymotion, Twitter/X, TikTok, Instagram, Pinterest public media endpoints.
     - **Generic OpenGraph / HTML5 Video Extractor**: Fallback for any standard web page containing `<meta property="og:video">` or `<video src="...">`.

4. **Download Engine (`lib/services/download/`)**:
   - Resumable HTTP downloads using Dio with byte-range headers (`bytes=start-end`).
   - Concurrency controller (configurable 1–5 simultaneous downloads).
   - Atomic file finalization (download to `.tmp`, verify size/completion, atomic rename to final filename).
   - Task state recovery from SQLite on app restart.
   - Foreground notification updates with progress bar, speed, and cancel actions.

5. **Media Processing Pipeline (`lib/services/media/`)**:
   - Embedded FFmpeg engine (`ffmpeg_kit_flutter_new`).
   - Automated video + audio muxing when separate streams are downloaded (e.g. 1080p+ streams without merged audio).
   - Audio extraction and MP3/M4A conversion.
   - Media validation to ensure headers and playback integrity before moving to Library.

6. **Local Storage & Database (`lib/core/storage/`)**:
   - SQLite (`sqflite`) for downloads database: `download_tasks`, `media_library_items`, and user settings.
   - App private cache for temporary downloads and atomic staging.
   - Public/MediaStore storage for finalized video and audio files.

---

## 3. Directory Structure

```text
lib/
├── core/
│   ├── constants/        # App constants, API headers, colors
│   ├── errors/           # Custom AppExceptions, failure models
│   ├── network/          # Dio client setup, interceptors, retry logic
│   ├── storage/          # SQLite database helper, file utilities
│   └── theme/            # Material 3 Dark theme, colors, typography
├── features/
│   ├── home/             # URL input, clipboard banner, platform chips
│   ├── media_preview/    # Metadata display, stream picker, download trigger
│   ├── downloads/        # Active/completed queues, speed, pause/resume
│   ├── library/          # Local media browser, playback launcher, share/delete
│   └── settings/         # App settings, concurrency, paths, theme
├── models/
│   ├── download_task.dart
│   ├── media_format.dart
│   ├── media_metadata.dart
│   └── platform_type.dart
├── providers/            # Riverpod state providers
├── services/
│   ├── clipboard/        # Clipboard monitor & Android Share Intent bridge
│   ├── download/         # Queue manager, Dio downloader, resume engine
│   ├── extraction/       # Registry, YouTube, Direct, Reddit, Vimeo, etc.
│   └── media/            # FFmpeg muxer, audio converter, validator
└── widgets/              # Reusable UI cards, buttons, badges, sheets
```
