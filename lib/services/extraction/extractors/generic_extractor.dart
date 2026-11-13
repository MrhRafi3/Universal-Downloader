import 'package:dio/dio.dart';
import 'package:html/parser.dart' as html_parser;
import '../../../core/errors/app_exceptions.dart';
import '../../../models/media_format.dart';
import '../../../models/media_metadata.dart';
import '../../../models/platform_type.dart';
import 'base_extractor.dart';

class GenericExtractor implements BaseExtractor {
  final Dio _dio;

  GenericExtractor({Dio? dio}) : _dio = dio ?? Dio();

  @override
  PlatformType get platformType => PlatformType.generic;

  @override
  bool canHandle(Uri uri) => true; // Fallback for any HTTP/HTTPS URL

  @override
  Future<MediaMetadata> extract(Uri uri) async {
    try {
      final response = await _dio.get(
        uri.toString(),
        options: Options(
          headers: {
            'User-Agent':
                'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
          },
        ),
      );

      final htmlContent = response.data.toString();
      final document = html_parser.parse(htmlContent);

      // 1. Extract Title
      String? title = document
          .querySelector('meta[property="og:title"]')
          ?.attributes['content'];
      title ??= document.querySelector('title')?.text.trim();
      title ??= 'Web Media (${uri.host})';

      // 2. Extract Thumbnail
      final thumbnail = document
          .querySelector('meta[property="og:image"]')
          ?.attributes['content'];

      // 3. Extract Video Sources
      final videoCandidates = <String>{};

      // OpenGraph video tags
      final ogVideo = document
          .querySelector('meta[property="og:video"]')
          ?.attributes['content'];
      if (ogVideo != null && _isValidMediaStream(ogVideo)) {
        videoCandidates.add(_resolveUrl(uri, ogVideo));
      }

      final ogVideoSecure = document
          .querySelector('meta[property="og:video:secure_url"]')
          ?.attributes['content'];
      if (ogVideoSecure != null && _isValidMediaStream(ogVideoSecure)) {
        videoCandidates.add(_resolveUrl(uri, ogVideoSecure));
      }

      final ogVideoUrl = document
          .querySelector('meta[property="og:video:url"]')
          ?.attributes['content'];
      if (ogVideoUrl != null && _isValidMediaStream(ogVideoUrl)) {
        videoCandidates.add(_resolveUrl(uri, ogVideoUrl));
      }

      // HTML5 video elements
      for (final videoEl in document.querySelectorAll('video')) {
        final src = videoEl.attributes['src'];
        if (src != null && _isValidMediaStream(src)) {
          videoCandidates.add(_resolveUrl(uri, src));
        }
      }

      // HTML5 source elements
      for (final sourceEl in document.querySelectorAll('video source')) {
        final src = sourceEl.attributes['src'];
        if (src != null && _isValidMediaStream(src)) {
          videoCandidates.add(_resolveUrl(uri, src));
        }
      }

      if (videoCandidates.isEmpty) {
        throw const ContentUnavailableException(
          'No direct or OpenGraph video streams detected on this web page.',
        );
      }

      final List<MediaFormat> formats = [];
      int counter = 1;

      for (final videoUrl in videoCandidates) {
        // Probe stream
        int? length;
        try {
          final head = await _dio.head(
            videoUrl,
            options: Options(
              headers: {'User-Agent': 'Mozilla/5.0 (Android; Mobile; rv:120.0)'},
              validateStatus: (s) => s != null && s < 400,
            ),
          );
          final cl = head.headers.value('content-length');
          if (cl != null) length = int.tryParse(cl);
        } catch (_) {}

        final ext = videoUrl.contains('.webm') ? 'webm' : 'mp4';

        formats.add(
          MediaFormat(
            formatId: 'web_stream_$counter',
            qualityLabel: 'Web Video ($ext)',
            extension: ext,
            filesize: length,
            hasAudio: true,
            hasVideo: true,
            url: videoUrl,
            requiresMuxing: false,
          ),
        );
        counter++;
      }

      return MediaMetadata(
        id: uri.pathSegments.isNotEmpty
            ? uri.pathSegments.last
            : DateTime.now().millisecondsSinceEpoch.toString(),
        originalUrl: uri.toString(),
        title: title,
        platform: PlatformType.generic,
        thumbnailUrl: thumbnail,
        videoFormats: formats,
        audioFormats: [],
        extractedAt: DateTime.now(),
      );
    } catch (e) {
      if (e is AppException) rethrow;
      throw NetworkExtractionException('Failed to extract web media: $e');
    }
  }

  bool _isValidMediaStream(String url) {
    final lower = url.toLowerCase();
    return lower.contains('.mp4') ||
        lower.contains('.webm') ||
        lower.contains('.mkv') ||
        lower.contains('.m4v') ||
        lower.contains('.m3u8');
  }

  String _resolveUrl(Uri baseUri, String relativeOrAbsolute) {
    if (relativeOrAbsolute.startsWith('http://') ||
        relativeOrAbsolute.startsWith('https://')) {
      return relativeOrAbsolute;
    }
    return baseUri.resolve(relativeOrAbsolute).toString();
  }
}
