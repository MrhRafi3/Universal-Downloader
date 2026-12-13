import 'dart:async';
import 'dart:io';
import 'package:dio/dio.dart';
import '../../core/storage/database_helper.dart';
import '../../models/download_task.dart';
import '../../providers/download_provider.dart';
import '../native/android_media_scanner.dart';
import '../notifications/download_notification_service.dart';
import 'download_engine.dart';

class DownloadQueueManager {
  final DownloadEngine _engine;
  final DatabaseHelper _db;
  final DownloadNotificationService _notifications;

  int maxConcurrency;
  bool wifiOnly;
  final DownloadTasksNotifier notifier;
  final Map<String, CancelToken> _activeTokens = {};
  final Set<String> _runningTaskIds = {};
  bool _isProcessingQueue = false;

  DownloadQueueManager({
    DownloadEngine? engine,
    DatabaseHelper? db,
    DownloadNotificationService? notifications,
    required this.notifier,
    this.maxConcurrency = 3,
    this.wifiOnly = false,
  })  : _engine = engine ?? DownloadEngine(),
        _db = db ?? DatabaseHelper(),
        _notifications = notifications ?? DownloadNotificationService.instance;

  void setMaxConcurrency(int count) {
    maxConcurrency = count.clamp(1, 5);
    _checkQueue();
  }

  void setWifiOnly(bool enabled) {
    wifiOnly = enabled;
  }

  void setBackendBaseUrl(String? baseUrl) {
    _engine.backendBaseUrl = baseUrl;
  }

  Future<void> enqueueTask(DownloadTask task) async {
    await _db.insertTask(task);
    notifier.addTask(task);
    _checkQueue();
  }

  void pauseTask(String id) {
    if (_activeTokens.containsKey(id)) {
      _activeTokens[id]?.cancel('Paused by user');
      _activeTokens.remove(id);
    }
    _runningTaskIds.remove(id);
    notifier.pauseTask(id);
    _db.updateTaskStatus(id, DownloadStatus.paused);
    _notifications.cancelNotification(id.hashCode);
    _checkQueue();
  }

  void resumeTask(String id) {
    notifier.resumeTask(id);
    _db.updateTaskStatus(id, DownloadStatus.queued);
    _checkQueue();
  }

  Future<void> _cleanupTempFilesForTaskId(String id) async {
    final task = notifier.findTask(id);
    if (task == null) return;
    final candidates = <String>[
      task.tempPath,
      '${task.tempPath}_video.mp4',
      '${task.tempPath}_video.webm',
      '${task.tempPath}_video.mp4.part',
      '${task.tempPath}_video.webm.part',
      '${task.tempPath}_audio.m4a',
      '${task.tempPath}_audio.opus',
      '${task.tempPath}_audio.m4a.part',
      '${task.tempPath}_audio.opus.part',
    ];
    for (final path in candidates) {
      try {
        final file = File(path);
        if (await file.exists()) {
          await file.delete();
        }
      } catch (_) {}
    }
  }

  void cancelTask(String id) {
    if (_activeTokens.containsKey(id)) {
      _activeTokens[id]?.cancel('Cancelled by user');
      _activeTokens.remove(id);
    }
    _runningTaskIds.remove(id);
    _cleanupTempFilesForTaskId(id);
    notifier.cancelTask(id);
    _db.updateTaskStatus(id, DownloadStatus.cancelled);
    _notifications.cancelNotification(id.hashCode);
    _checkQueue();
  }

  void retryTask(String id) {
    notifier.retryTask(id);
    _db.updateTaskStatus(id, DownloadStatus.queued);
    _checkQueue();
  }

  Future<void> removeTask(String id, {bool deleteFile = false}) async {
    final task = notifier.findTask(id);
    await _cleanupTempFilesForTaskId(id);
    cancelTask(id);
    if (deleteFile && task != null && task.filePath.isNotEmpty) {
      try {
        final file = File(task.filePath);
        if (await file.exists()) {
          await file.delete();
        }
      } catch (_) {}
    }
    notifier.removeTask(id);
    await _db.deleteTask(id);
  }

  Future<void> _checkQueue() async {
    if (_isProcessingQueue) return;
    _isProcessingQueue = true;

    try {
      final queuedTasks = notifier.tasks
          .where((t) => t.status == DownloadStatus.queued)
          .toList()
          .reversed
          .toList();

      while (_runningTaskIds.length < maxConcurrency && queuedTasks.isNotEmpty) {
        final taskToRun = queuedTasks.removeAt(0);
        if (!_runningTaskIds.contains(taskToRun.id)) {
          _runTask(taskToRun);
        }
      }
    } finally {
      _isProcessingQueue = false;
    }
  }

  String _mimeTypeForExtension(String ext) {
    switch (ext.toLowerCase()) {
      case 'mp4':
      case 'm4v':
        return 'video/mp4';
      case 'webm':
        return 'video/webm';
      case 'mkv':
        return 'video/x-matroska';
      case 'mp3':
        return 'audio/mpeg';
      case 'm4a':
      case 'aac':
        return 'audio/mp4';
      case 'opus':
        return 'audio/opus';
      case 'wav':
        return 'audio/wav';
      default:
        return 'application/octet-stream';
    }
  }

  Future<void> _runTask(DownloadTask task) async {
    final taskId = task.id;
    _runningTaskIds.add(taskId);

    if (wifiOnly) {
      final onWifi = await AndroidMediaScanner.isOnWifi();
      if (!onWifi) {
        _runningTaskIds.remove(taskId);
        const msg = 'Paused: Wi-Fi only mode is enabled.';
        notifier.updateStatus(
          id: taskId,
          status: DownloadStatus.paused,
          errorMessage: msg,
        );
        await _db.updateTaskStatus(
          taskId,
          DownloadStatus.paused,
          errorMessage: msg,
        );
        return;
      }
    }

    final cancelToken = CancelToken();
    _activeTokens[taskId] = cancelToken;

    notifier.updateStatus(id: taskId, status: DownloadStatus.downloading);
    await _db.updateTaskStatus(taskId, DownloadStatus.downloading);

    var lastNotifTimeMs = 0;
    var lastDbPersistTimeMs = 0;
    final progressStopwatch = Stopwatch()..start();

    try {
      final file = await _engine.executeDownload(
        task: task,
        cancelToken: cancelToken,
        onProgress: ({
          required double progress,
          required int downloadedBytes,
          required int totalBytes,
          required double speedBytesPerSec,
          int? etaSeconds,
        }) {
          notifier.updateProgress(
            id: taskId,
            progress: progress,
            downloadedBytes: downloadedBytes,
            totalBytes: totalBytes,
            speedBytesPerSec: speedBytesPerSec,
            etaSeconds: etaSeconds,
          );

          final nowMs = progressStopwatch.elapsedMilliseconds;
          if (nowMs - lastDbPersistTimeMs >= 2000) {
            lastDbPersistTimeMs = nowMs;
            unawaited(
              _db.updateTaskProgress(
                id: taskId,
                progress: progress,
                downloadedBytes: downloadedBytes,
                totalBytes: totalBytes,
              ).catchError((_) {}),
            );
          }

          if (nowMs - lastNotifTimeMs >= 1000) {
            lastNotifTimeMs = nowMs;
            final percent = (progress * 100).toInt().clamp(0, 100);
            final speedStr = '${(speedBytesPerSec / (1024 * 1024)).toStringAsFixed(1)} MB/s';
            final etaStr = etaSeconds != null ? '${etaSeconds}s' : '';
            _notifications.showProgressNotification(
              id: taskId.hashCode,
              title: task.title,
              progress: percent,
              speed: speedStr,
              eta: etaStr,
            );
          }
        },
      );

      // Move completed file into Android public Downloads/UniversalDownloader via MediaStore
      String finalFilePath = file.path;
      final mimeType = _mimeTypeForExtension(task.format.extension);
      final displayName = file.uri.pathSegments.isNotEmpty
          ? file.uri.pathSegments.last
          : '${task.title}.${task.format.extension}';

      final publicResult = await AndroidMediaScanner.saveToPublicDownloads(
        sourcePath: file.path,
        displayName: displayName,
        mimeType: mimeType,
      );
      if (publicResult != null) {
        finalFilePath = publicResult.filePath;
      } else {
        try {
          await AndroidMediaScanner.scanMediaFile(finalFilePath, mimeType: mimeType);
        } catch (_) {}
      }

      // Task Completed Successfully
      notifier.updateStatus(
        id: taskId,
        status: DownloadStatus.completed,
        filePath: finalFilePath,
      );
      await _db.updateTaskStatus(
        taskId,
        DownloadStatus.completed,
        filePath: finalFilePath,
        completedAt: DateTime.now(),
      );

      _notifications.showCompletedNotification(
        id: taskId.hashCode,
        title: task.title,
      );
    } catch (e) {
      if (cancelToken.isCancelled) {
        // Paused or Cancelled
        return;
      }

      // Failed
      final errorMsg = e.toString().replaceFirst('Exception: ', '');
      notifier.updateStatus(
        id: taskId,
        status: DownloadStatus.failed,
        errorMessage: errorMsg,
      );
      await _db.updateTaskStatus(
        taskId,
        DownloadStatus.failed,
        errorMessage: errorMsg,
      );

      _notifications.showFailedNotification(
        id: taskId.hashCode,
        title: task.title,
        error: errorMsg,
      );
    } finally {
      _activeTokens.remove(taskId);
      _runningTaskIds.remove(taskId);
      _checkQueue(); // Advance to next queued task
    }
  }
}
