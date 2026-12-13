import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_tokens.dart';
import '../../models/download_task.dart';
import '../../providers/download_provider.dart';
import '../../providers/navigation_provider.dart';
import '../../widgets/app_primitives.dart';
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

  void _confirmDelete(BuildContext context, DownloadTask task) {
    final tokens = context.tokens;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Remove Download', style: context.textTheme.titleMedium),
        content: Text(
          'Remove "${task.title}" from your download list?',
          style: context.textTheme.bodySmall,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              ref.read(downloadQueueManagerProvider).removeTask(task.id);
            },
            style: ElevatedButton.styleFrom(backgroundColor: tokens.error),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final tasks = ref.watch(downloadTasksProvider);
    final activeTasks = tasks
        .where((t) => t.status.isActive || t.status == DownloadStatus.paused)
        .toList();
    final completedTasks = tasks.where((t) => t.status.isDone).toList();

    return Scaffold(
      backgroundColor: tokens.background,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Downloads'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(54),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: AppResponsiveContainer(
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: tokens.surface,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  border: Border.all(color: tokens.border),
                ),
                child: TabBar(
                  controller: _tabController,
                  indicatorSize: TabBarIndicatorSize.tab,
                  dividerColor: Colors.transparent,
                  labelColor: Colors.white,
                  unselectedLabelColor: tokens.textMuted,
                  indicator: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        tokens.primaryGradientStart,
                        tokens.primaryGradientEnd,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  tabs: [
                    Tab(
                      height: 36,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text('Active'),
                          if (activeTasks.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            AppStatusPill(
                              label: '${activeTasks.length}',
                              color: tokens.primary,
                            ),
                          ],
                        ],
                      ),
                    ),
                    Tab(
                      height: 36,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text('Completed'),
                          if (completedTasks.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            AppStatusPill(
                              label: '${completedTasks.length}',
                              color: tokens.textMuted,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      body: AppAtmosphericBackground(
        child: SafeArea(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildTaskList(
                activeTasks,
                emptyIcon: Icons.downloading_rounded,
                emptyTitle: 'No active downloads',
                emptySubtitle:
                    'Paste a YouTube, Facebook, or direct media link on Home to start.',
                showHomeButton: true,
              ),
              _buildTaskList(
                completedTasks,
                emptyIcon: Icons.download_done_rounded,
                emptyTitle: 'No download history',
                emptySubtitle:
                    'Completed, failed, or cancelled downloads will appear here.',
                showHomeButton: false,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTaskList(
    List<DownloadTask> taskList, {
    required IconData emptyIcon,
    required String emptyTitle,
    required String emptySubtitle,
    required bool showHomeButton,
  }) {
    if (taskList.isEmpty) {
      return AppEmptyState(
        icon: emptyIcon,
        title: emptyTitle,
        subtitle: emptySubtitle,
        actionLabel: showHomeButton ? 'Add Link' : null,
        onAction: showHomeButton
            ? () => ref.read(navigationIndexProvider.notifier).setIndex(0)
            : null,
      );
    }

    final queueManager = ref.read(downloadQueueManagerProvider);
    final notifier = ref.read(downloadTasksProvider.notifier);

    return AppResponsiveContainer(
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        itemCount: taskList.length,
        itemBuilder: (context, index) {
          final task = taskList[index];
          return DownloadTaskCard(
            task: task,
            onPause: () => queueManager.pauseTask(task.id),
            onResume: () => queueManager.resumeTask(task.id),
            onCancel: () => queueManager.cancelTask(task.id),
            onRetry: () => queueManager.retryTask(task.id),
            onOpen: () => notifier.openFile(task),
            onShare: () => notifier.shareFile(task),
            onDelete: () => _confirmDelete(context, task),
          );
        },
      ),
    );
  }
}
