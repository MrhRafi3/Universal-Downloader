import '../../../models/media_metadata.dart';
import '../../../models/platform_type.dart';
import '../../api/backend_api_client.dart';
import 'base_extractor.dart';

class BackendExtractor implements BaseExtractor {
  final BackendApiClient _client;
  final String backendUrl;

  BackendExtractor({
    BackendApiClient? client,
    required this.backendUrl,
  }) : _client = client ?? BackendApiClient();

  @override
  PlatformType get platformType => PlatformType.generic;

  @override
  bool canHandle(Uri uri) {
    return uri.isScheme('http') || uri.isScheme('https');
  }

  @override
  Future<MediaMetadata> extract(Uri uri) async {
    return await _client.extract(backendUrl, uri.toString());
  }
}
