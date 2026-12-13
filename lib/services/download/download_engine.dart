import 'dart:async';
import 'dart:io';
import 'package:dio/dio.dart';
import '../../core/errors/app_exceptions.dart';
import '../../models/download_task.dart';
import '../../models/media_format.dart';
import '../../models/platform_type.dart';
import '../api/backend_api_client.dart';
import '../extraction/extractors/youtube_extractor.dart';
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
  final YouTubeExtractor? youtubeExtractor;
  final BackendApiClient? backendApiClient;
  String? backendBaseUrl;

  DownloadEngine({
    Dio? dio,
    MediaProcessor? mediaProcessor,
    this.onRefreshFormat,
    this.youtubeExtractor,
    this.backendApiClient,
    this.backendBaseUrl,
  })  : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 30),
              ),
            ),
        _mediaProcessor = mediaProcessor ?? MediaProcessor();

  bool _isLocalYouTubeFormat(DownloadTask task) {
    final id = task.format.formatId;
    return task.platform == PlatformType.youtube &&
        youtubeExtractor != null &&
        (id.startsWith('muxed_') || id.startsWith('video_only_') || id.startsWith('audio_'));
  }

  /// Executes a full download task, routing through the backend job pipeline when required,
  /// YouTube's client-matched stream pipeline for on-device YouTube formats, or HTTP Range
  /// downloading + FFmpeg muxing for direct/companion streams.
  Future<File> executeDownload({
    required DownloadTask task,
    required CancelToken cancelToken,
    required ProgressCallback onProgress,
  }) async {
    DownloadTask currentTask = task;
    final format = currentTask.format;

    // 1. Segmented / HLS / protected streams requiring server-side assembly
    if (format.requiresBackendJob) {
      if (backendBaseUrl == null || backendBaseUrl!.isEmpty || backendApiClient == null) {
        throw const AppException(
          'This stream requires the optional Backend Engine (yt-dlp) in Settings to download and assemble.',
        );
      }
      return await _downloadViaBackendJob(
        task: currentTask,
        cancelToken: cancelToken,
        onProgress: onProgress,
      );
    }

    // 2. Pre-flight fresh stream resolution for local YouTube formats
    if (onRefreshFormat != null && _isLocalYouTubeFormat(currentTask)) {
      try {
        final freshFormat = await onRefreshFormat!(currentTask.url, currentTask.format);
        currentTask = currentTask.copyWith(format: freshFormat);
      } catch (_) {
        // Fall back to original format if refresh encounters network glitch
      }
    }

    final activeFormat = currentTask.format;

    // 3. Check if task requires separate video + audio downloading and muxing
    if (activeFormat.requiresMuxing && activeFormat.companionAudioUrl != null) {
      return await _downloadAndMux(
        task: currentTask,
        cancelToken: cancelToken,
        onProgress: onProgress,
      );
    } else if (_isLocalYouTubeFormat(currentTask)) {
      return await _downloadYouTubeStream(
        task: currentTask,
        tempPath: currentTask.tempPath,
        finalPath: currentTask.filePath,
        cancelToken: cancelToken,
        onProgress: onProgress,
        isAudioStream: activeFormat.isAudioOnly,
      );
    } else {
      return await _downloadSingleStream(
        url: activeFormat.url,
        tempPath: currentTask.tempPath,
        finalPath: currentTask.filePath,
        cancelToken: cancelToken,
        onProgress: onProgress,
        task: currentTask,
        isAudioStream: false,
        customHeaders: activeFormat.headers,
      );
    }
  }

  /// Streams a YouTube track using youtube_explode_dart's client-matched stream pipeline.
  Future<File> _downloadYouTubeStream({
    required DownloadTask task,
    required String tempPath,
    required String finalPath,
    required CancelToken cancelToken,
    required ProgressCallback onProgress,
    bool isAudioStream = false,
  }) async {
    final resolved = await youtubeExtractor!.openStream(
      task.url,
      task.format,
      isAudioStream: isAudioStream,
    );

    return await _writeStreamToFile(
      byteStream: resolved.stream,
      tempPath: tempPath,
      finalPath: finalPath,
      existingBytes: 0,
      totalBytes: resolved.totalBytes,
      fileAccessMode: FileMode.write,
      cancelToken: cancelToken,
      onProgress: onProgress,
    );
  }

  /// Creates and polls a backend download/muxing job, then retrieves the completed file.
  Future<File> _downloadViaBackendJob({
    required DownloadTask task,
    required CancelToken cancelToken,
    required ProgressCallback onProgress,
  }) async {
    final client = backendApiClient!;
    final baseUrl = backendBaseUrl!;

    final jobId = await client.createJob(
      baseUrl,
      task.url,
      formatId: task.format.formatId,
      isAudioOnly: task.format.isAudioOnly,
      requiresMuxing: task.format.requiresMuxing,
    );

    cancelToken.whenCancel.then((_) {
      client.cancelJob(baseUrl, jobId);
    });

    String? downloadUrl;
    final pollDeadline = DateTime.now().add(const Duration(minutes: 10));
    var pollInterval = const Duration(milliseconds: 800);

    while (!cancelToken.isCancelled) {
      if (DateTime.now().isAfter(pollDeadline)) {
        await client.cancelJob(baseUrl, jobId);
        throw const NetworkExtractionException('Backend download job timed out.');
      }
      await Future.delayed(pollInterval);
      if (pollInterval.inMilliseconds < 1500) {
        pollInterval = const Duration(milliseconds: 1500);
      }
      if (cancelToken.isCancelled) {
        throw const AppException('Download was paused or cancelled.');
      }

      final job = await client.pollJob(baseUrl, jobId);
      final status = job['status'] as String? ?? 'queued';
      final progress = (job['progress'] as num?)?.toDouble() ?? 0.0;
      final downloaded = (job['downloaded_bytes'] as num?)?.toInt() ?? 0;
      final total = (job['total_bytes'] as num?)?.toInt() ?? 0;
      final speed = (job['speed_bytes_per_sec'] as num?)?.toDouble() ?? 0.0;
      final eta = (job['eta_seconds'] as num?)?.toInt();

      onProgress(
        progress: (progress * 0.75).clamp(0.0, 0.75),
        downloadedBytes: downloaded,
        totalBytes: total,
        speedBytesPerSec: speed,
        etaSeconds: eta,
      );

      if (status == 'completed') {
        downloadUrl = job['download_url'] as String?;
        break;
      } else if (status == 'failed') {
        throw NetworkExtractionException(
          job['error_message'] as String? ?? 'Backend download job failed.',
        );
      } else if (status == 'cancelled') {
        throw const AppException('Download was cancelled.');
      }
    }

    if (downloadUrl == null || downloadUrl.isEmpty) {
      throw const NetworkExtractionException('Backend job completed without a download URL.');
    }

    return await _downloadSingleStream(
      url: downloadUrl,
      tempPath: task.tempPath,
      finalPath: task.filePath,
      cancelToken: cancelToken,
      onProgress: ({
        required double progress,
        required int downloadedBytes,
        required int totalBytes,
        required double speedBytesPerSec,
        int? etaSeconds,
      }) {
        onProgress(
          progress: 0.75 + (progress * 0.25),
          downloadedBytes: downloadedBytes,
          totalBytes: totalBytes,
          speedBytesPerSec: speedBytesPerSec,
          etaSeconds: etaSeconds,
        );
      },
    );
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
    Map<String, String>? customHeaders,
  }) async {
    final tempFile = File(tempPath);
    await tempFile.parent.create(recursive: true);

    int existingBytes = 0;
    if (await tempFile.exists()) {
      existingBytes = await tempFile.length();
    }

    final headers = <String, dynamic>{
      'User-Agent':
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
      'Accept': '*/*',
      ...?customHeaders,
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
          } else if (backendBaseUrl != null &&
              backendBaseUrl!.isNotEmpty &&
              backendApiClient != null &&
              !isAudioStream) {
            return await _downloadViaBackendJob(
              task: task,
              cancelToken: cancelToken,
              onProgress: onProgress,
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
      } else if ((statusCode == 403 || statusCode == 410) &&
          backendBaseUrl != null &&
          backendBaseUrl!.isNotEmpty &&
          backendApiClient != null &&
          task != null &&
          !isAudioStream) {
        return await _downloadViaBackendJob(
          task: task,
          cancelToken: cancelToken,
          onProgress: onProgress,
        );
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

    const maxTransientRetries = 2;
    for (var attempt = 0; attempt <= maxTransientRetries; attempt++) {
      try {
        return await _writeStreamToFile(
          byteStream: response.data!.stream.map((chunk) => chunk.toList()),
          tempPath: tempPath,
          finalPath: finalPath,
          existingBytes: existingBytes,
          totalBytes: totalBytes,
          fileAccessMode: fileAccessMode,
          cancelToken: cancelToken,
          onProgress: onProgress,
        );
      } catch (e) {
        final msg = e is NetworkExtractionException ? e.message.toLowerCase() : '';
        final isTransient = e is NetworkExtractionException &&
            !cancelToken.isCancelled &&
            attempt < maxTransientRetries &&
            (msg.contains('timeout') ||
                msg.contains('connection error') ||
                msg.contains('socketexception') ||
                msg.contains('connection reset'));

        if (!isTransient) rethrow;

        await Future.delayed(Duration(milliseconds: 1500 * (attempt + 1)));
        if (cancelToken.isCancelled) rethrow;

        existingBytes = await tempFile.exists() ? await tempFile.length() : 0;
        if (existingBytes > 0) {
          headers['Range'] = 'bytes=$existingBytes-';
        }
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
      }
    }
    throw const NetworkExtractionException('Download failed after transient network retries.');
  }

  /// Writes a byte stream to [tempPath], atomically moves to [finalPath], and validates output.
  Future<File> _writeStreamToFile({
    required Stream<List<int>> byteStream,
    required String tempPath,
    required String finalPath,
    required int existingBytes,
    required int totalBytes,
    required FileMode fileAccessMode,
    required CancelToken cancelToken,
    required ProgressCallback onProgress,
  }) async {
    final tempFile = File(tempPath);
    await tempFile.parent.create(recursive: true);

    final sink = tempFile.openWrite(mode: fileAccessMode);
    int currentBytes = existingBytes;

    final stopwatch = Stopwatch()..start();
    int lastSampleTimeMs = 0;
    int bytesSinceLastSample = 0;
    double currentSpeed = 0.0;

    final completer = Completer<void>();

    final subscription = byteStream.listen(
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
              : (currentSpeed * 0.7) + (instantSpeed * 0.3);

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
      if (!completer.isCompleted) {
        completer.completeError(const AppException('Download was paused or cancelled.'));
      }
      sink.close();
    });

    try {
      await completer.future;
      await sink.flush();
      await sink.close();

      await _validateDownloadedTempFile(tempFile);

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

  /// Ensures downloaded bytes are non-empty and not an HTML error page or raw HLS playlist.
  Future<void> _validateDownloadedTempFile(File file) async {
    if (!await file.exists() || await file.length() == 0) {
      throw const NetworkExtractionException('Download produced an empty file.');
    }
    final raf = await file.open();
    try {
      final headerBytes = await raf.read(64);
      final prefix = String.fromCharCodes(headerBytes).trimLeft().toLowerCase();
      if (prefix.startsWith('<!doctype html') || prefix.startsWith('<html')) {
        throw const NetworkExtractionException(
          'Provider returned an HTML page instead of a media stream.',
        );
      }
      if (prefix.startsWith('#extm3u')) {
        throw const NetworkExtractionException(
          'Stream is an adaptive HLS playlist (.m3u8) and requires Backend Engine assembly.',
        );
      }
    } finally {
      await raf.close();
    }
  }

  /// Downloads both video and companion audio streams, then invokes FFmpeg to merge losslessly.
  Future<File> _downloadAndMux({
    required DownloadTask task,
    required CancelToken cancelToken,
    required ProgressCallback onProgress,
  }) async {
    final videoExt = task.format.extension.isNotEmpty ? task.format.extension : 'mp4';
    final audioExt = task.format.companionAudioExtension ?? 'm4a';
    final videoTempPath = '${task.tempPath}_video.$videoExt';
    final audioTempPath = '${task.tempPath}_audio.$audioExt';
    final videoPartPath = '$videoTempPath.part';
    final audioPartPath = '$audioTempPath.part';
    final useYouTubeClient = _isLocalYouTubeFormat(task);

    try {
      // 1. Download Video Track
      void handleVideoProgress({
        required double progress,
        required int downloadedBytes,
        required int totalBytes,
        required double speedBytesPerSec,
        int? etaSeconds,
      }) {
        onProgress(
          progress: progress * 0.8,
          downloadedBytes: downloadedBytes,
          totalBytes: totalBytes,
          speedBytesPerSec: speedBytesPerSec,
          etaSeconds: etaSeconds,
        );
      }

      if (useYouTubeClient) {
        await _downloadYouTubeStream(
          task: task,
          tempPath: videoPartPath,
          finalPath: videoTempPath,
          cancelToken: cancelToken,
          isAudioStream: false,
          onProgress: handleVideoProgress,
        );
      } else {
        await _downloadSingleStream(
          url: task.format.url,
          tempPath: videoPartPath,
          finalPath: videoTempPath,
          cancelToken: cancelToken,
          task: task,
          isAudioStream: false,
          customHeaders: task.format.headers,
          onProgress: handleVideoProgress,
        );
      }

      // 2. Download Companion Audio Track
      void handleAudioProgress({
        required double progress,
        required int downloadedBytes,
        required int totalBytes,
        required double speedBytesPerSec,
        int? etaSeconds,
      }) {
        onProgress(
          progress: 0.8 + (progress * 0.15),
          downloadedBytes: downloadedBytes,
          totalBytes: totalBytes,
          speedBytesPerSec: speedBytesPerSec,
          etaSeconds: etaSeconds,
        );
      }

      if (useYouTubeClient) {
        await _downloadYouTubeStream(
          task: task,
          tempPath: audioPartPath,
          finalPath: audioTempPath,
          cancelToken: cancelToken,
          isAudioStream: true,
          onProgress: handleAudioProgress,
        );
      } else {
        await _downloadSingleStream(
          url: task.format.companionAudioUrl!,
          tempPath: audioPartPath,
          finalPath: audioTempPath,
          cancelToken: cancelToken,
          task: task,
          isAudioStream: true,
          customHeaders: task.format.headers,
          onProgress: handleAudioProgress,
        );
      }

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
