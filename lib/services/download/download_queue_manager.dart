import 'dart:async';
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
  })  : _engine = engine ?? DownloadEngine(),
        _db = db ?? DatabaseHelper(),
        _notifications = notifications ?? DownloadNotificationService.instance;

  void setMaxConcurrency(int count) {
    maxConcurrency = count.clamp(1, 5);
    _checkQueue();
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

  void cancelTask(String id) {
    if (_activeTokens.containsKey(id)) {
      _activeTokens[id]?.cancel('Cancelled by user');
      _activeTokens.remove(id);
    }
    _runningTaskIds.remove(id);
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

  Future<void> removeTask(String id) async {
    cancelTask(id);
    notifier.removeTask(id);
    await _db.deleteTask(id);
  }

  Future<void> _checkQueue() async {
    if (_isProcessingQueue) return;
    _isProcessingQueue = true;

    try {
      final allTasks = await _db.getAllTasks();
      final queuedTasks = allTasks.where((t) => t.status == DownloadStatus.queued).toList();

      while (_runningTaskIds.length < maxConcurrency && queuedTasks.isNotEmpty) {
        final taskToRun = queuedTasks.removeAt(0);
        _runTask(taskToRun);
      }
    } finally {
      _isProcessingQueue = false;
    }
  }

  Future<void> _runTask(DownloadTask task) async {
    final taskId = task.id;
    _runningTaskIds.add(taskId);
    final cancelToken = CancelToken();
    _activeTokens[taskId] = cancelToken;

    notifier.updateStatus(id: taskId, status: DownloadStatus.downloading);
    await _db.updateTaskStatus(taskId, DownloadStatus.downloading);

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

          // Update Android foreground notification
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
        },
      );

      // Task Completed Successfully
      notifier.updateStatus(
        id: taskId,
        status: DownloadStatus.completed,
        filePath: file.path,
      );
      await _db.updateTaskStatus(
        taskId,
        DownloadStatus.completed,
        filePath: file.path,
        completedAt: DateTime.now(),
      );

      // Register file in Android MediaStore
      try {
        await AndroidMediaScanner.scanMediaFile(file.path);
      } catch (_) {}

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
