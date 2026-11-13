import 'dart:async';
import 'dart:io';
import 'package:dio/dio.dart';
import '../../core/errors/app_exceptions.dart';
import '../../models/download_task.dart';
import '../media/media_processor.dart';

typedef ProgressCallback = void Function({
  required double progress,
  required int downloadedBytes,
  required int totalBytes,
  required double speedBytesPerSec,
  int? etaSeconds,
});

class DownloadEngine {
  final Dio _dio;
  final MediaProcessor _mediaProcessor;

  DownloadEngine({Dio? dio, MediaProcessor? mediaProcessor})
      : _dio = dio ?? Dio(),
        _mediaProcessor = mediaProcessor ?? MediaProcessor();

  /// Executes a full download task, including range resumption, multi-stream fetching,
  /// and FFmpeg stream muxing if required.
  Future<File> executeDownload({
    required DownloadTask task,
    required CancelToken cancelToken,
    required ProgressCallback onProgress,
  }) async {
    final format = task.format;

    // Check if task requires separate video + audio downloading and muxing
    if (format.requiresMuxing && format.companionAudioUrl != null) {
      return await _downloadAndMux(
        task: task,
        cancelToken: cancelToken,
        onProgress: onProgress,
      );
    } else {
      return await _downloadSingleStream(
        url: format.url,
        tempPath: task.tempPath,
        finalPath: task.filePath,
        cancelToken: cancelToken,
        onProgress: onProgress,
      );
    }
  }

  /// Downloads a single unified media stream with HTTP Range resume support.
  Future<File> _downloadSingleStream({
    required String url,
    required String tempPath,
    required String finalPath,
    required CancelToken cancelToken,
    required ProgressCallback onProgress,
  }) async {
    final tempFile = File(tempPath);
    await tempFile.parent.create(recursive: true);

    int existingBytes = 0;
    if (await tempFile.exists()) {
      existingBytes = await tempFile.length();
    }

    final headers = <String, dynamic>{
      'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)',
    };

    if (existingBytes > 0) {
      headers['Range'] = 'bytes=$existingBytes-';
    }

    final response = await _dio.get<ResponseBody>(
      url,
      options: Options(
        headers: headers,
        responseType: ResponseType.stream,
        validateStatus: (status) =>
            status != null && (status == 200 || status == 206),
      ),
      cancelToken: cancelToken,
    );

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

      // Atomic rename to final path
      final finalFile = File(finalPath);
      await finalFile.parent.create(recursive: true);
      if (await finalFile.exists()) {
        await finalFile.delete();
      }
      return await tempFile.rename(finalPath);
    } catch (e) {
      await sink.close();
      if (cancelToken.isCancelled) {
        throw const AppException('Download was paused or cancelled.');
      }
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

    // 1. Download Video Track
    await _downloadSingleStream(
      url: task.format.url,
      tempPath: videoTempPath,
      finalPath: videoTempPath,
      cancelToken: cancelToken,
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
      tempPath: audioTempPath,
      finalPath: audioTempPath,
      cancelToken: cancelToken,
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

    onProgress(
      progress: 1.0,
      downloadedBytes: await finalFile.length(),
      totalBytes: await finalFile.length(),
      speedBytesPerSec: 0.0,
      etaSeconds: 0,
    );

    return finalFile;
  }
}
