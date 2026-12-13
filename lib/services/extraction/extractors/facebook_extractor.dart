import 'package:dio/dio.dart';
import 'package:html/parser.dart' as html_parser;
import '../../../core/errors/app_exceptions.dart';
import '../../../models/media_format.dart';
import '../../../models/media_metadata.dart';
import '../../../models/platform_type.dart';
import 'base_extractor.dart';

class FacebookExtractor implements BaseExtractor {
  final Dio _dio;

  FacebookExtractor({Dio? dio}) : _dio = dio ?? Dio();

  @override
  PlatformType get platformType => PlatformType.facebook;

  @override
  bool canHandle(Uri uri) {
    final host = uri.host.toLowerCase();
    return host.contains('facebook.com') ||
        host.contains('fb.watch') ||
        host.contains('fb.com');
  }

  String _cleanUrl(String raw) {
    return raw
        .replaceAll(r'\/', '/')
        .replaceAll(r'\u0026', '&')
        .replaceAll(r'\u003d', '=')
        .replaceAll('&amp;', '&');
  }

  Uri _normalizeFacebookUri(Uri uri) {
    final host = uri.host.toLowerCase();
    if (host == 'm.facebook.com' || host == 'mbasic.facebook.com') {
      return uri.replace(host: 'www.facebook.com');
    }
    return uri;
  }

  @override
  Future<MediaMetadata> extract(Uri uri) async {
    const userAgent =
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36';
    final normalizedUri = _normalizeFacebookUri(uri);
    final requestHeaders = <String, String>{
      'User-Agent': userAgent,
      'Referer': 'https://www.facebook.com/',
    };

    try {
      final response = await _dio.get(
        normalizedUri.toString(),
        options: Options(
          headers: {
            'User-Agent': userAgent,
            'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
            'Accept-Language': 'en-us,en;q=0.5',
            'Sec-Fetch-Mode': 'navigate',
          },
          sendTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 12),
          followRedirects: true,
          maxRedirects: 5,
          validateStatus: (s) => s != null && s < 500,
        ),
      );

      final htmlContent = response.data.toString();
      final List<MediaFormat> videoFormats = [];

      // 1. Search for HD stream URLs
      final hdRegex = RegExp(
        r'"(?:browser_native_hd_url|playable_url_quality_hd|hd_src)":\s*"(https:[^"]+)"',
      );
      final hdMatch = hdRegex.firstMatch(htmlContent);
      if (hdMatch != null) {
        final hdUrl = _cleanUrl(hdMatch.group(1)!);
        videoFormats.add(
          MediaFormat(
            formatId: 'facebook_hd',
            qualityLabel: 'HD Video (720p)',
            extension: 'mp4',
            hasAudio: true,
            hasVideo: true,
            height: 720,
            url: hdUrl,
            requiresMuxing: false,
            headers: requestHeaders,
          ),
        );
      }

      // 2. Search for SD stream URLs
      final sdRegex = RegExp(
        r'"(?:browser_native_sd_url|playable_url|sd_src)":\s*"(https:[^"]+)"',
      );
      final sdMatch = sdRegex.firstMatch(htmlContent);
      if (sdMatch != null) {
        final sdUrl = _cleanUrl(sdMatch.group(1)!);
        // Avoid duplicate if same url as HD
        if (!videoFormats.any((f) => f.url == sdUrl)) {
          videoFormats.add(
            MediaFormat(
              formatId: 'facebook_sd',
              qualityLabel: 'SD Video (360p)',
              extension: 'mp4',
              hasAudio: true,
              hasVideo: true,
              height: 360,
              url: sdUrl,
              requiresMuxing: false,
              headers: requestHeaders,
            ),
          );
        }
      }

      // 3. Fallback to OpenGraph video if neither regex matched
      if (videoFormats.isEmpty) {
        final document = html_parser.parse(htmlContent);
        final ogVideo = document
                .querySelector('meta[property="og:video:secure_url"]')
                ?.attributes['content'] ??
            document.querySelector('meta[property="og:video"]')?.attributes['content'];

        if (ogVideo != null && ogVideo.startsWith('http')) {
          videoFormats.add(
            MediaFormat(
              formatId: 'facebook_og',
              qualityLabel: 'Standard Video',
              extension: 'mp4',
              hasAudio: true,
              hasVideo: true,
              url: _cleanUrl(ogVideo),
              requiresMuxing: false,
              headers: requestHeaders,
            ),
          );
        }
      }

      if (videoFormats.isNotEmpty) {
        final document = html_parser.parse(htmlContent);
        var title = document.querySelector('meta[property="og:title"]')?.attributes['content'];
        if (title == null || title.isEmpty) {
          title = document.querySelector('title')?.text ?? 'Facebook Video';
        }
        title = title.replaceAll(RegExp(r'\s*\|\s*Facebook$'), '').trim();

        final thumbnail = document.querySelector('meta[property="og:image"]')?.attributes['content'];

        return MediaMetadata(
          id: response.realUri.pathSegments.isNotEmpty
              ? response.realUri.pathSegments.last
              : DateTime.now().millisecondsSinceEpoch.toString(),
          originalUrl: uri.toString(),
          title: title.isNotEmpty ? title : 'Facebook Video',
          platform: PlatformType.facebook,
          thumbnailUrl: thumbnail != null ? _cleanUrl(thumbnail) : null,
          videoFormats: videoFormats,
          audioFormats: [],
          extractedAt: DateTime.now(),
        );
      }

      // If no playable stream is detected, report truthfully that authentication or backend is required
      throw const PrivateContentException(
        'Facebook video requires account authentication, security session cookies, or the optional Backend Engine (yt-dlp) for public Reels/Share links.',
      );
    } on AppException {
      rethrow;
    } catch (e) {
      throw const PrivateContentException(
        'Facebook video requires account authentication, security session cookies, or the optional Backend Engine (yt-dlp) for public Reels/Share links.',
      );
    }
  }
}
