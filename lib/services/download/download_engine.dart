import 'dart:async';
import 'dart:io';
import 'package:dio/dio.dart';
import '../../core/errors/app_exceptions.dart';
import '../../models/download_task.dart';
import '../../models/media_format.dart';
import '../../models/platform_type.dart';
import '../media/media_processor.dart';

typedef ProgressCallback = void Function({
  required double progress,
  required int downloadedBytes,
  required int totalBytes,
  required double speedBytesPerSec,
  int? etaSeconds,
});

typedef FormatRefreshCallback = Future<MediaFormat> Function(String url, MediaFormat format);

class DownloadEngine {
  final Dio _dio;
  final MediaProcessor _mediaProcessor;
  final FormatRefreshCallback? onRefreshFormat;

  DownloadEngine({
    Dio? dio,
    MediaProcessor? mediaProcessor,
    this.onRefreshFormat,
  })  : _dio = dio ?? Dio(),
        _mediaProcessor = mediaProcessor ?? MediaProcessor();

  /// Executes a full download task, including pre-flight live stream resolution,
  /// range resumption, companion stream fetching, and FFmpeg stream muxing if required.
  Future<File> executeDownload({
    required DownloadTask task,
    required CancelToken cancelToken,
    required ProgressCallback onProgress,
  }) async {
    DownloadTask currentTask = task;

    // Pre-flight fresh stream resolution for YouTube to prevent stale signature 403
    if (onRefreshFormat != null &&
        (task.platform == PlatformType.youtube || task.format.url.contains('googlevideo.com'))) {
      try {
        final freshFormat = await onRefreshFormat!(task.url, task.format);
        currentTask = task.copyWith(format: freshFormat);
      } catch (_) {
        // Fall back to original format if refresh encounters network glitch
      }
    }

    final format = currentTask.format;

    // Check if task requires separate video + audio downloading and muxing
    if (format.requiresMuxing && format.companionAudioUrl != null) {
      return await _downloadAndMux(
        task: currentTask,
        cancelToken: cancelToken,
        onProgress: onProgress,
      );
    } else {
      return await _downloadSingleStream(
        url: format.url,
        tempPath: currentTask.tempPath,
        finalPath: currentTask.filePath,
        cancelToken: cancelToken,
        onProgress: onProgress,
        task: currentTask,
        isAudioStream: false,
      );
    }
  }

  /// Downloads a single unified media stream with HTTP Range resume support
  /// and bounded 403 re-extraction retry.
  Future<File> _downloadSingleStream({
    required String url,
    required String tempPath,
    required String finalPath,
    required CancelToken cancelToken,
    required ProgressCallback onProgress,
    DownloadTask? task,
    bool isAudioStream = false,
  }) async {
    final tempFile = File(tempPath);
    await tempFile.parent.create(recursive: true);

    int existingBytes = 0;
    if (await tempFile.exists()) {
      existingBytes = await tempFile.length();
    }

    final isGoogleVideo = url.contains('googlevideo.com');
    final headers = <String, dynamic>{
      'User-Agent': isGoogleVideo
          ? 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36'
          : 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
      'Accept': '*/*',
    };

    if (existingBytes > 0) {
      headers['Range'] = 'bytes=$existingBytes-';
    }

    Response<ResponseBody> response;
    try {
      response = await _dio.get<ResponseBody>(
        url,
        options: Options(
          headers: headers,
          responseType: ResponseType.stream,
          validateStatus: (status) =>
              status != null && (status == 200 || status == 206),
        ),
        cancelToken: cancelToken,
      );
    } on DioException catch (e) {
      final statusCode = e.response?.statusCode;
      // Handle 416 Range Not Satisfiable: partial file corrupted or already complete
      if (statusCode == 416 && existingBytes > 0) {
        if (await tempFile.exists()) {
          await tempFile.delete();
        }
        headers.remove('Range');
        existingBytes = 0;
        response = await _dio.get<ResponseBody>(
          url,
          options: Options(
            headers: headers,
            responseType: ResponseType.stream,
            validateStatus: (status) =>
                status != null && (status == 200 || status == 206),
          ),
          cancelToken: cancelToken,
        );
      } else if ((statusCode == 403 || statusCode == 410) && onRefreshFormat != null && task != null) {
        // One-time bounded retry with fresh stream re-extraction (prevents infinite retries)
        try {
          final refreshed = await onRefreshFormat!(task.url, task.format);
          final freshUrl = isAudioStream
              ? (refreshed.companionAudioUrl ?? url)
              : refreshed.url;

          if (freshUrl != url && freshUrl.isNotEmpty) {
            response = await _dio.get<ResponseBody>(
              freshUrl,
              options: Options(
                headers: headers,
                responseType: ResponseType.stream,
                validateStatus: (status) =>
                    status != null && (status == 200 || status == 206),
              ),
              cancelToken: cancelToken,
            );
          } else {
            throw const NetworkExtractionException(
              'Media stream access forbidden (HTTP 403). Playback signature expired or restricted by provider.',
            );
          }
        } catch (refreshErr) {
          if (refreshErr is AppException) rethrow;
          throw const NetworkExtractionException(
            'Media stream access forbidden (HTTP 403). Playback signature expired or restricted by provider.',
          );
        }
      } else {
        if (statusCode == 403) {
          throw const NetworkExtractionException(
            'Media stream access forbidden (HTTP 403). Playback signature expired or restricted by provider.',
          );
        }
        rethrow;
      }
    }

    final isPartial = response.statusCode == 206;
    final fileAccessMode = isPartial ? FileMode.append : FileMode.write;
    if (!isPartial && existingBytes > 0) {
      existingBytes = 0;
    }

    final totalBytesHeader = response.headers.value('content-length');
    final streamLength = totalBytesHeader != null ? int.tryParse(totalBytesHeader) ?? 0 : 0;
    final totalBytes = existingBytes + streamLength;

    final sink = tempFile.openWrite(mode: fileAccessMode);
    int currentBytes = existingBytes;

    final stopwatch = Stopwatch()..start();
    int lastSampleTimeMs = 0;
    int bytesSinceLastSample = 0;
    double currentSpeed = 0.0;

    final completer = Completer<void>();

    final subscription = response.data!.stream.listen(
      (chunk) {
        sink.add(chunk);
        currentBytes += chunk.length;
        bytesSinceLastSample += chunk.length;

        final elapsedMs = stopwatch.elapsedMilliseconds;
        if (elapsedMs - lastSampleTimeMs >= 500) {
          final timeDeltaSec = (elapsedMs - lastSampleTimeMs) / 1000.0;
          final instantSpeed = bytesSinceLastSample / timeDeltaSec;
          currentSpeed = currentSpeed == 0.0
              ? instantSpeed
              : (currentSpeed * 0.7) + (instantSpeed * 0.3); // EMA smoothing

          lastSampleTimeMs = elapsedMs;
          bytesSinceLastSample = 0;

          final progress = totalBytes > 0 ? (currentBytes / totalBytes).clamp(0.0, 1.0) : 0.0;
          final remainingBytes = totalBytes > currentBytes ? totalBytes - currentBytes : 0;
          final eta = currentSpeed > 0 ? (remainingBytes / currentSpeed).round() : null;

          onProgress(
            progress: progress,
            downloadedBytes: currentBytes,
            totalBytes: totalBytes,
            speedBytesPerSec: currentSpeed,
            etaSeconds: eta,
          );
        }
      },
      onError: (err) {
        if (!completer.isCompleted) completer.completeError(err);
      },
      onDone: () {
        if (!completer.isCompleted) completer.complete();
      },
      cancelOnError: true,
    );

    cancelToken.whenCancel.then((_) {
      subscription.cancel();
      sink.close();
    });

    try {
      await completer.future;
      await sink.flush();
      await sink.close();

      // Safe atomic move or rename to final path
      final finalFile = File(finalPath);
      await finalFile.parent.create(recursive: true);

      if (tempFile.path != finalFile.path) {
        if (await finalFile.exists()) {
          await finalFile.delete();
        }
        try {
          await tempFile.rename(finalPath);
        } on FileSystemException {
          // EXDEV Cross-device link fallback on Android/Linux
          await tempFile.copy(finalPath);
          try {
            await tempFile.delete();
          } catch (_) {}
        }
      }

      final resultFile = File(finalPath);
      if (!await resultFile.exists() || await resultFile.length() == 0) {
        throw const NetworkExtractionException(
          'Download produced an empty or missing output file.',
        );
      }
      return resultFile;
    } catch (e) {
      await sink.close();
      if (cancelToken.isCancelled) {
        throw const AppException('Download was paused or cancelled.');
      }
      if (e is AppException) rethrow;
      throw NetworkExtractionException('Download interrupted: $e');
    }
  }

  /// Downloads both video and companion audio streams concurrently, then invokes FFmpeg to merge.
  Future<File> _downloadAndMux({
    required DownloadTask task,
    required CancelToken cancelToken,
    required ProgressCallback onProgress,
  }) async {
    final videoTempPath = '${task.tempPath}_video.tmp';
    final audioTempPath = '${task.tempPath}_audio.tmp';
    final videoPartPath = '$videoTempPath.part';
    final audioPartPath = '$audioTempPath.part';

    try {
      // 1. Download Video Track
      await _downloadSingleStream(
        url: task.format.url,
        tempPath: videoPartPath,
        finalPath: videoTempPath,
        cancelToken: cancelToken,
        task: task,
        isAudioStream: false,
        onProgress: ({
          required double progress,
          required int downloadedBytes,
          required int totalBytes,
          required double speedBytesPerSec,
          int? etaSeconds,
        }) {
          onProgress(
            progress: progress * 0.8, // 0-80% for video stream
            downloadedBytes: downloadedBytes,
            totalBytes: totalBytes,
            speedBytesPerSec: speedBytesPerSec,
            etaSeconds: etaSeconds,
          );
        },
      );

      // 2. Download Companion Audio Track
      await _downloadSingleStream(
        url: task.format.companionAudioUrl!,
        tempPath: audioPartPath,
        finalPath: audioTempPath,
        cancelToken: cancelToken,
        task: task,
        isAudioStream: true,
        onProgress: ({
          required double progress,
          required int downloadedBytes,
          required int totalBytes,
          required double speedBytesPerSec,
          int? etaSeconds,
        }) {
          onProgress(
            progress: 0.8 + (progress * 0.15), // 80-95% for audio stream
            downloadedBytes: downloadedBytes,
            totalBytes: totalBytes,
            speedBytesPerSec: speedBytesPerSec,
            etaSeconds: etaSeconds,
          );
        },
      );

      // 3. Merge with embedded FFmpeg
      onProgress(
        progress: 0.98,
        downloadedBytes: task.totalBytes,
        totalBytes: task.totalBytes,
        speedBytesPerSec: 0.0,
        etaSeconds: 2,
      );

      final finalFile = await _mediaProcessor.mergeVideoAudio(
        videoPath: videoTempPath,
        audioPath: audioTempPath,
        outputPath: task.filePath,
      );

      final finalLength = await finalFile.length();
      if (finalLength == 0) {
        throw const MediaProcessingException('Merged media output file is empty.');
      }

      onProgress(
        progress: 1.0,
        downloadedBytes: finalLength,
        totalBytes: finalLength,
        speedBytesPerSec: 0.0,
        etaSeconds: 0,
      );

      return finalFile;
    } finally {
      // Clean up temporary chunks and track files
      for (final p in [videoPartPath, videoTempPath, audioPartPath, audioTempPath]) {
        try {
          final f = File(p);
          if (await f.exists()) {
            await f.delete();
          }
        } catch (_) {}
      }
    }
  }
}
