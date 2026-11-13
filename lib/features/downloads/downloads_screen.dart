import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../models/download_task.dart';
import '../../providers/download_provider.dart';
import '../../providers/navigation_provider.dart';
import '../../widgets/download_task_card.dart';

class DownloadsScreen extends ConsumerStatefulWidget {
  const DownloadsScreen({super.key});

  @override
  ConsumerState<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends ConsumerState<DownloadsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tasks = ref.watch(downloadTasksProvider);
    final activeTasks = tasks.where((t) => t.status.isActive || t.status == DownloadStatus.paused).toList();
    final completedTasks = tasks.where((t) => t.status.isDone).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Downloads'),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.primary,
          indicatorSize: TabBarIndicatorSize.tab,
          dividerColor: AppColors.border,
          labelColor: Colors.white,
          unselectedLabelColor: AppColors.textMuted,
          labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          tabs: [
            Tab(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('Active'),
                  if (activeTasks.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${activeTasks.length}',
                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Tab(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('Completed'),
                  if (completedTasks.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${completedTasks.length}',
                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildTaskList(
            activeTasks,
            emptyTitle: 'No Active Downloads',
            emptySubtitle: 'Paste a link on the Home tab to begin downloading',
            showHomeButton: true,
          ),
          _buildTaskList(
            completedTasks,
            emptyTitle: 'No Completed Downloads',
            emptySubtitle: 'Files you download will appear here',
            showHomeButton: false,
          ),
        ],
      ),
    );
  }

  Widget _buildTaskList(
    List<DownloadTask> taskList, {
    required String emptyTitle,
    required String emptySubtitle,
    required bool showHomeButton,
  }) {
    if (taskList.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.download_done_rounded,
                  size: 48,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                emptyTitle,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                emptySubtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
              ),
              if (showHomeButton) ...[
                const SizedBox(height: 20),
                ElevatedButton.icon(
                  onPressed: () {
                    ref.read(navigationIndexProvider.notifier).setIndex(0);
                  },
                  icon: const Icon(Icons.add_link_rounded, size: 18),
                  label: const Text('Add Download'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: taskList.length,
      itemBuilder: (context, index) {
        final task = taskList[index];
        final queueManager = ref.read(downloadQueueManagerProvider);
        final notifier = ref.read(downloadTasksProvider.notifier);

        return DownloadTaskCard(
          task: task,
          onPause: () => queueManager.pauseTask(task.id),
          onResume: () => queueManager.resumeTask(task.id),
          onCancel: () => queueManager.cancelTask(task.id),
          onRetry: () => queueManager.retryTask(task.id),
          onOpen: () => notifier.openFile(task),
          onShare: () => notifier.shareFile(task),
          onDelete: () => queueManager.removeTask(task.id),
        );
      },
    );
  }
}
