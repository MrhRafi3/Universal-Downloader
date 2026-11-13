import 'package:youtube_explode_dart/youtube_explode_dart.dart' as yt;
import '../../../core/errors/app_exceptions.dart';
import '../../../models/media_format.dart';
import '../../../models/media_metadata.dart';
import '../../../models/platform_type.dart';
import 'base_extractor.dart';

class YouTubeExtractor implements BaseExtractor {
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

  @override
  Future<MediaMetadata> extract(Uri uri) async {
    try {
      final videoId = yt.VideoId(uri.toString());
      final video = await _ytClient.videos.get(videoId);
      final manifest = await _ytClient.videos.streamsClient.getManifest(videoId);

      final List<MediaFormat> videoFormats = [];
      final List<MediaFormat> audioFormats = [];

      // Find best companion audio stream for video-only streams needing muxing
      String? bestAudioUrl;
      final bestAudioStream = manifest.audioOnly.isNotEmpty
          ? manifest.audioOnly.withHighestBitrate()
          : null;
      if (bestAudioStream != null) {
        bestAudioUrl = bestAudioStream.url.toString();
      }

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
      for (final stream in manifest.videoOnly) {
        final resolution = stream.videoResolution;
        // Avoid duplicate quality labels if muxed already provides it, unless video-only is higher quality/bitrate
        final exists = videoFormats.any((f) => f.height == resolution.height && !f.requiresMuxing);
        if (exists && resolution.height <= 720) {
          continue;
        }

        final estTotalSize = stream.size.totalBytes +
            (bestAudioStream != null ? bestAudioStream.size.totalBytes : 0);

        videoFormats.add(
          MediaFormat(
            formatId: 'video_only_${stream.tag}',
            qualityLabel: '${resolution.height}p${resolution.height >= 1080 ? " (HD)" : ""}',
            extension: 'mp4',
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
        originalUrl: uri.toString(),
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

  void close() {
    _ytClient.close();
  }
}
