import 'dart:io';
import 'package:flutter/services.dart';

class PublicSaveResult {
  final String filePath;
  final String displayName;
  final String? uri;

  const PublicSaveResult({
    required this.filePath,
    required this.displayName,
    this.uri,
  });
}

class AndroidMediaScanner {
  static const MethodChannel _channel = MethodChannel('com.antigravity.downloader/native');

  /// Notifies the Android MediaStore to scan and index a downloaded media file.
  static Future<bool> scanMediaFile(String filePath, {String? mimeType}) async {
    if (!Platform.isAndroid) return false;

    try {
      final success = await _channel.invokeMethod<bool>('scanMediaFile', {
        'filePath': filePath,
        'mimeType': mimeType,
      });
      return success ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Copies a completed media file into Android's public Downloads/UniversalDownloader folder
  /// via MediaStore (API 29+) or public external storage (API 24-28), deleting the staging file.
  static Future<PublicSaveResult?> saveToPublicDownloads({
    required String sourcePath,
    required String displayName,
    required String mimeType,
  }) async {
    if (!Platform.isAndroid) return null;

    try {
      final result = await _channel.invokeMapMethod<String, dynamic>('saveToPublicDownloads', {
        'sourcePath': sourcePath,
        'displayName': displayName,
        'mimeType': mimeType,
      });
      if (result == null) return null;
      final filePath = result['filePath'] as String?;
      final resolvedName = result['displayName'] as String? ?? displayName;
      if (filePath == null || filePath.isEmpty) return null;
      return PublicSaveResult(
        filePath: filePath,
        displayName: resolvedName,
        uri: result['uri'] as String?,
      );
    } catch (_) {
      return null;
    }
  }

  /// Checks whether the active network connection is Wi-Fi (returns true on non-Android hosts).
  static Future<bool> isOnWifi() async {
    if (!Platform.isAndroid) return true;

    try {
      final result = await _channel.invokeMethod<bool>('isOnWifi');
      return result ?? false;
    } catch (_) {
      return true;
    }
  }

  /// Opens an external HTTP/HTTPS URL in the device browser.
  static Future<bool> openExternalUrl(String url) async {
    if (!Platform.isAndroid) return false;

    try {
      final result = await _channel.invokeMethod<bool>('openExternalUrl', {'url': url});
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Returns available internal device storage in bytes.
  static Future<int?> getAvailableStorage() async {
    if (!Platform.isAndroid) return null;

    try {
      return await _channel.invokeMethod<int>('getAvailableStorage');
    } catch (_) {
      return null;
    }
  }
}
