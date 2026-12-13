import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';
import '../core/storage/database_helper.dart';
import '../models/download_task.dart';
import '../services/api/backend_api_client.dart';
import '../services/download/download_engine.dart';
import '../services/download/download_queue_manager.dart';
import '../services/extraction/extractors/youtube_extractor.dart';
import 'settings_provider.dart';

class DownloadTasksNotifier extends Notifier<List<DownloadTask>> {
  @override
  List<DownloadTask> build() => [];

  Future<void> loadFromDatabase() async {
    try {
      final db = DatabaseHelper();
      final tasks = await db.getAllTasks();
      state = tasks;
    } catch (_) {}
  }

  void addTask(DownloadTask task) {
    state = [task, ...state.where((t) => t.id != task.id)];
  }

  void updateProgress({
    required String id,
    required double progress,
    required int downloadedBytes,
    required int totalBytes,
    required double speedBytesPerSec,
    int? etaSeconds,
  }) {
    state = state.map((task) {
      if (task.id == id) {
        return task.copyWith(
          progress: progress,
          downloadedBytes: downloadedBytes,
          totalBytes: totalBytes,
          speedBytesPerSec: speedBytesPerSec,
          etaSeconds: etaSeconds,
          status: DownloadStatus.downloading,
        );
      }
      return task;
    }).toList();
  }

  void updateStatus({
    required String id,
    required DownloadStatus status,
    String? errorMessage,
    String? filePath,
  }) {
    state = state.map((task) {
      if (task.id == id) {
        return task.copyWith(
          status: status,
          errorMessage: errorMessage,
          filePath: filePath,
          completedAt: status == DownloadStatus.completed ? DateTime.now() : null,
        );
      }
      return task;
    }).toList();
  }

  void pauseTask(String id) {
    updateStatus(id: id, status: DownloadStatus.paused);
  }

  void resumeTask(String id) {
    updateStatus(id: id, status: DownloadStatus.queued);
  }

  void cancelTask(String id) {
    updateStatus(id: id, status: DownloadStatus.cancelled);
  }

  void retryTask(String id) {
    state = state.map((task) {
      if (task.id == id) {
        return task.copyWith(
          status: DownloadStatus.queued,
          progress: 0.0,
          downloadedBytes: 0,
          clearError: true,
        );
      }
      return task;
    }).toList();
  }

  void removeTask(String id) {
    state = state.where((task) => task.id != id).toList();
  }

  List<DownloadTask> get tasks => List.unmodifiable(state);

  DownloadTask? findTask(String id) {
    for (final task in state) {
      if (task.id == id) return task;
    }
    return null;
  }

  Future<void> openFile(DownloadTask task) async {
    final file = File(task.filePath);
    if (await file.exists()) {
      await OpenFilex.open(task.filePath);
    }
  }

  Future<void> shareFile(DownloadTask task) async {
    final file = File(task.filePath);
    if (await file.exists()) {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(task.filePath)],
          subject: task.title,
        ),
      );
    }
  }
}

final downloadTasksProvider =
    NotifierProvider<DownloadTasksNotifier, List<DownloadTask>>(DownloadTasksNotifier.new);

final downloadQueueManagerProvider = Provider<DownloadQueueManager>((ref) {
  final notifier = ref.watch(downloadTasksProvider.notifier);
  final initialSettings = ref.read(settingsProvider);
  final ytExtractor = YouTubeExtractor();
  ref.onDispose(ytExtractor.close);

  String? resolveBackendUrl(AppSettings s) =>
      s.backendApiUrl.trim().isNotEmpty ? s.backendApiUrl.trim() : null;

  final engine = DownloadEngine(
    youtubeExtractor: ytExtractor,
    backendApiClient: BackendApiClient(),
    backendBaseUrl: resolveBackendUrl(initialSettings),
    onRefreshFormat: (url, format) => ytExtractor.refreshFormat(url, format),
  );

  final manager = DownloadQueueManager(
    notifier: notifier,
    engine: engine,
    maxConcurrency: initialSettings.maxConcurrentDownloads,
    wifiOnly: initialSettings.wifiOnly,
  );

  ref.listen<AppSettings>(settingsProvider, (previous, next) {
    manager.setMaxConcurrency(next.maxConcurrentDownloads);
    manager.setWifiOnly(next.wifiOnly);
    manager.setBackendBaseUrl(resolveBackendUrl(next));
  });

  return manager;
});
