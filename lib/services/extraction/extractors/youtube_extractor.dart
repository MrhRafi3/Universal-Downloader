import 'package:youtube_explode_dart/youtube_explode_dart.dart' as yt;
import '../../../core/errors/app_exceptions.dart';
import '../../../models/media_format.dart';
import '../../../models/media_metadata.dart';
import '../../../models/platform_type.dart';
import 'base_extractor.dart';

class YouTubeExtractor implements BaseExtractor {
  static final RegExp _videoIdPattern = RegExp(r'^[A-Za-z0-9_-]{11}$');
  final yt.YoutubeExplode _ytClient;

  YouTubeExtractor({yt.YoutubeExplode? client})
      : _ytClient = client ?? yt.YoutubeExplode();

  @override
  PlatformType get platformType => PlatformType.youtube;

  @override
  bool canHandle(Uri uri) {
    final host = uri.host.toLowerCase();
    return host.contains('youtube.com') || host.contains('youtu.be');
  }

  /// Extracts and validates an 11-character YouTube video ID from standard watch,
  /// Shorts, youtu.be, embed, or live URLs (ignoring tracking query parameters
  /// such as `si`, `feature`, `utm_*`, etc.).
  static String? extractVideoId(String rawUrlOrId) {
    final trimmed = rawUrlOrId.trim();
    if (_videoIdPattern.hasMatch(trimmed)) {
      return trimmed;
    }

    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasAuthority) return null;

    final host = uri.host.toLowerCase();
    final isYouTubeHost = host == 'youtu.be' ||
        host.endsWith('.youtu.be') ||
        host == 'youtube.com' ||
        host.endsWith('.youtube.com');
    if (!isYouTubeHost) return null;

    String? candidate;
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();

    if (host == 'youtu.be' || host.endsWith('.youtu.be')) {
      if (segments.isNotEmpty) {
        candidate = segments.first;
      }
    } else {
      final vParam = uri.queryParameters['v']?.trim();
      if (vParam != null && vParam.isNotEmpty) {
        candidate = vParam;
      } else if (segments.length >= 2 &&
          (segments[0] == 'shorts' ||
              segments[0] == 'embed' ||
              segments[0] == 'live' ||
              segments[0] == 'v')) {
        candidate = segments[1];
      }
    }

    if (candidate != null && _videoIdPattern.hasMatch(candidate)) {
      return candidate;
    }
    return null;
  }

  /// Resolves a validated [yt.VideoId] or throws [UnsupportedUrlException].
  static yt.VideoId resolveVideoId(String rawUrlOrId) {
    final id = extractVideoId(rawUrlOrId);
    if (id == null) {
      throw const UnsupportedUrlException(
        'Invalid YouTube video URL or video ID.',
      );
    }
    return yt.VideoId(id);
  }

  @override
  Future<MediaMetadata> extract(Uri uri) async {
    try {
      final videoId = resolveVideoId(uri.toString());
      final video = await _ytClient.videos.get(videoId);
      final manifest = await _ytClient.videos.streamsClient.getManifest(videoId);

      final List<MediaFormat> videoFormats = [];
      final List<MediaFormat> audioFormats = [];

      // Find best companion audio stream (prefer M4A/AAC for lossless MP4 copy muxing)
      final m4aStreams = manifest.audioOnly.where((s) => s.container.name == 'mp4');
      final bestAudioStream = m4aStreams.isNotEmpty
          ? m4aStreams.withHighestBitrate()
          : (manifest.audioOnly.isNotEmpty ? manifest.audioOnly.withHighestBitrate() : null);

      final bestAudioUrl = bestAudioStream?.url.toString();
      final bestAudioExt = bestAudioStream == null
          ? null
          : (bestAudioStream.container.name == 'webm' ? 'opus' : 'm4a');

      // 1. Process Muxed Streams (Audio + Video combined, usually up to 720p)
      for (final stream in manifest.muxed) {
        final resolution = stream.videoResolution;
        videoFormats.add(
          MediaFormat(
            formatId: 'muxed_${stream.tag}',
            qualityLabel: '${resolution.height}p',
            extension: stream.container.name,
            filesize: stream.size.totalBytes,
            width: resolution.width,
            height: resolution.height,
            bitrate: stream.bitrate.bitsPerSecond,
            hasAudio: true,
            hasVideo: true,
            videoCodec: stream.videoCodec,
            audioCodec: stream.audioCodec,
            url: stream.url.toString(),
            requiresMuxing: false,
          ),
        );
      }

      // 2. Process Video-Only Streams (DASH 1080p, 1440p, 2160p/4K)
      // Sort video-only streams prioritizing MP4/H.264 for mobile playback compatibility
      final sortedVideoOnly = manifest.videoOnly.toList()
        ..sort((a, b) {
          // Prefer mp4 container over webm for same resolution
          if (a.videoResolution.height == b.videoResolution.height) {
            if (a.container.name == 'mp4' && b.container.name != 'mp4') return -1;
            if (b.container.name == 'mp4' && a.container.name != 'mp4') return 1;
            return b.bitrate.bitsPerSecond.compareTo(a.bitrate.bitsPerSecond);
          }
          return b.videoResolution.height.compareTo(a.videoResolution.height);
        });

      final Set<String> seenResolutions = {};
      for (final stream in sortedVideoOnly) {
        final resolution = stream.videoResolution;
        final qualityKey = '${resolution.height}p_${stream.container.name}';
        
        // Skip duplicate quality entries
        if (seenResolutions.contains(qualityKey)) continue;

        // If muxed already provides 720p or lower with audio, only add if significantly better
        final existsMuxed = videoFormats.any((f) => f.height == resolution.height && !f.requiresMuxing);
        if (existsMuxed && resolution.height <= 720) {
          continue;
        }

        seenResolutions.add(qualityKey);
        final estTotalSize = stream.size.totalBytes + (bestAudioStream?.size.totalBytes ?? 0);
        final ext = stream.container.name == 'webm' ? 'webm' : 'mp4';

        videoFormats.add(
          MediaFormat(
            formatId: 'video_only_${stream.tag}',
            qualityLabel: '${resolution.height}p${resolution.height >= 1080 ? " (HD)" : ""}',
            extension: ext,
            filesize: estTotalSize,
            width: resolution.width,
            height: resolution.height,
            bitrate: stream.bitrate.bitsPerSecond,
            hasAudio: false,
            hasVideo: true,
            videoCodec: stream.videoCodec,
            url: stream.url.toString(),
            requiresMuxing: true,
            companionAudioUrl: bestAudioUrl,
            companionAudioExtension: bestAudioExt,
          ),
        );
      }

      // Sort video formats highest resolution first
      videoFormats.sort((a, b) => (b.height ?? 0).compareTo(a.height ?? 0));

      // 3. Process Audio-Only Streams
      for (final stream in manifest.audioOnly) {
        final kbps = (stream.bitrate.bitsPerSecond / 1000).round();
        audioFormats.add(
          MediaFormat(
            formatId: 'audio_${stream.tag}',
            qualityLabel: '$kbps kbps',
            extension: stream.container.name == 'webm' ? 'opus' : 'm4a',
            filesize: stream.size.totalBytes,
            bitrate: stream.bitrate.bitsPerSecond,
            hasAudio: true,
            hasVideo: false,
            isAudioOnly: true,
            audioCodec: stream.audioCodec,
            url: stream.url.toString(),
            requiresMuxing: false,
          ),
        );
      }

      // Sort audio formats highest bitrate first
      audioFormats.sort((a, b) => (b.bitrate ?? 0).compareTo(a.bitrate ?? 0));

      return MediaMetadata(
        id: video.id.value,
        originalUrl: 'https://www.youtube.com/watch?v=${video.id.value}',
        title: video.title,
        platform: PlatformType.youtube,
        thumbnailUrl: video.thumbnails.highResUrl,
        author: video.author,
        duration: video.duration,
        videoFormats: videoFormats,
        audioFormats: audioFormats,
        extractedAt: DateTime.now(),
      );
    } on yt.VideoRequiresPurchaseException {
      throw const PrivateContentException('This YouTube content requires purchase or rent.');
    } on yt.VideoUnavailableException {
      throw const ContentUnavailableException('The requested YouTube video does not exist or has been removed.');
    } on yt.VideoUnplayableException catch (e) {
      throw ContentUnavailableException('This YouTube video is unplayable or unavailable: ${e.message}');
    } catch (e) {
      if (e is AppException) rethrow;
      throw NetworkExtractionException('Failed to extract YouTube metadata: $e');
    }
  }

  /// Refreshes the signed stream URL for a YouTube format before starting download,
  /// preventing HTTP 403 Forbidden caused by expired or stale playback signatures.
  Future<MediaFormat> refreshFormat(String videoUrl, MediaFormat oldFormat) async {
    if (!oldFormat.formatId.startsWith('muxed_') &&
        !oldFormat.formatId.startsWith('video_only_') &&
        !oldFormat.formatId.startsWith('audio_')) {
      return oldFormat;
    }

    try {
      final videoId = resolveVideoId(videoUrl);
      final manifest = await _ytClient.videos.streamsClient.getManifest(videoId);

      final m4aStreams = manifest.audioOnly.where((s) => s.container.name == 'mp4');
      final bestAudioStream = m4aStreams.isNotEmpty
          ? m4aStreams.withHighestBitrate()
          : (manifest.audioOnly.isNotEmpty ? manifest.audioOnly.withHighestBitrate() : null);
      final bestAudioUrl = bestAudioStream?.url.toString();
      final bestAudioExt = bestAudioStream == null
          ? null
          : (bestAudioStream.container.name == 'webm' ? 'opus' : 'm4a');

      // Audio-only format
      if (oldFormat.isAudioOnly) {
        yt.AudioStreamInfo? matchedAudio;
        final tagStr = oldFormat.formatId.replaceFirst('audio_', '');
        final tag = int.tryParse(tagStr);
        if (tag != null) {
          matchedAudio = manifest.audioOnly.firstWhere(
            (s) => s.tag == tag,
            orElse: () => manifest.audioOnly.withHighestBitrate(),
          );
        } else {
          matchedAudio = manifest.audioOnly.withHighestBitrate();
        }
        return oldFormat.copyWith(
          url: matchedAudio.url.toString(),
          filesize: matchedAudio.size.totalBytes,
        );
      }

      // Muxed format
      if (!oldFormat.requiresMuxing) {
        final tagStr = oldFormat.formatId.replaceFirst('muxed_', '');
        final tag = int.tryParse(tagStr);
        if (tag != null && manifest.muxed.any((s) => s.tag == tag)) {
          final matched = manifest.muxed.firstWhere((s) => s.tag == tag);
          return oldFormat.copyWith(
            url: matched.url.toString(),
            filesize: matched.size.totalBytes,
          );
        }
      }

      // Video-only format
      final tagStr = oldFormat.formatId.replaceFirst('video_only_', '');
      final tag = int.tryParse(tagStr);
      yt.VideoStreamInfo? matchedVideo;
      if (tag != null && manifest.videoOnly.any((s) => s.tag == tag)) {
        matchedVideo = manifest.videoOnly.firstWhere((s) => s.tag == tag);
      } else if (oldFormat.height != null) {
        final sameHeight = manifest.videoOnly.where((s) => s.videoResolution.height == oldFormat.height);
        if (sameHeight.isNotEmpty) {
          matchedVideo = sameHeight.first;
        }
      }
      matchedVideo ??= manifest.videoOnly.isNotEmpty ? manifest.videoOnly.first : null;

      if (matchedVideo != null) {
        return oldFormat.copyWith(
          url: matchedVideo.url.toString(),
          companionAudioUrl: bestAudioUrl,
          companionAudioExtension: bestAudioExt,
          filesize: matchedVideo.size.totalBytes + (bestAudioStream?.size.totalBytes ?? 0),
        );
      }

      return oldFormat;
    } catch (_) {
      return oldFormat;
    }
  }

  /// Resolves the live [yt.StreamInfo] and opens a byte stream using youtube_explode_dart's
  /// own authenticated/client-matched HTTP pipeline to avoid 403 Forbidden from mismatched headers.
  Future<({Stream<List<int>> stream, int totalBytes})> openStream(
    String videoUrl,
    MediaFormat format, {
    bool isAudioStream = false,
  }) async {
    final videoId = resolveVideoId(videoUrl);
    final manifest = await _ytClient.videos.streamsClient.getManifest(videoId);

    late yt.StreamInfo streamInfo;
    if (isAudioStream || format.isAudioOnly) {
      final tagStr = format.formatId.replaceFirst('audio_', '');
      final tag = int.tryParse(tagStr);
      if (!isAudioStream && tag != null && manifest.audioOnly.any((s) => s.tag == tag)) {
        streamInfo = manifest.audioOnly.firstWhere((s) => s.tag == tag);
      } else {
        final m4aStreams = manifest.audioOnly.where((s) => s.container.name == 'mp4');
        streamInfo = m4aStreams.isNotEmpty
            ? m4aStreams.withHighestBitrate()
            : manifest.audioOnly.withHighestBitrate();
      }
    } else if (!format.requiresMuxing) {
      final tagStr = format.formatId.replaceFirst('muxed_', '');
      final tag = int.tryParse(tagStr);
      if (tag != null && manifest.muxed.any((s) => s.tag == tag)) {
        streamInfo = manifest.muxed.firstWhere((s) => s.tag == tag);
      } else {
        streamInfo = manifest.muxed.withHighestBitrate();
      }
    } else {
      final tagStr = format.formatId.replaceFirst('video_only_', '');
      final tag = int.tryParse(tagStr);
      if (tag != null && manifest.videoOnly.any((s) => s.tag == tag)) {
        streamInfo = manifest.videoOnly.firstWhere((s) => s.tag == tag);
      } else if (format.height != null &&
          manifest.videoOnly.any((s) => s.videoResolution.height == format.height)) {
        streamInfo = manifest.videoOnly.firstWhere(
          (s) => s.videoResolution.height == format.height,
        );
      } else {
        streamInfo = manifest.videoOnly.withHighestBitrate();
      }
    }

    return (
      stream: _ytClient.videos.streamsClient.get(streamInfo),
      totalBytes: streamInfo.size.totalBytes,
    );
  }

  void close() {
    _ytClient.close();
  }
}
