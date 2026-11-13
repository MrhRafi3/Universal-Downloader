class AppException implements Exception {
  final String message;
  final String? technicalDetails;

  const AppException(this.message, [this.technicalDetails]);

  @override
  String toString() => message;
}

class UnsupportedUrlException extends AppException {
  const UnsupportedUrlException([super.message = 'This URL is not supported or could not be recognized.']);
}

class ContentUnavailableException extends AppException {
  const ContentUnavailableException([super.message = 'The requested content is unavailable or has been removed.']);
}

class PrivateContentException extends AppException {
  const PrivateContentException([super.message = 'This content is private or requires authentication to view.']);
}

class NetworkExtractionException extends AppException {
  const NetworkExtractionException([
    super.message = 'Network connection failed while extracting media metadata.',
    super.technicalDetails,
  ]);
}

class QualityUnavailableException extends AppException {
  const QualityUnavailableException([super.message = 'The requested stream quality or format is not available.']);
}

class MediaProcessingException extends AppException {
  const MediaProcessingException([
    super.message = 'Media processing or stream merging failed.',
    super.technicalDetails,
  ]);
}
