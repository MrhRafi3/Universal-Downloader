import 'dart:io';
import 'package:flutter/services.dart';

class AndroidMediaScanner {
  static const MethodChannel _channel = MethodChannel('com.antigravity.downloader/native');

  /// Notifies the Android MediaStore to scan and index a downloaded media file
  /// so it appears immediately in Gallery, Photos, and Media Players.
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
