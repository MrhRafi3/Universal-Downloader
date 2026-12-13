import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import '../../core/theme/app_tokens.dart';
import '../../models/download_task.dart';
import '../../providers/download_provider.dart';
import '../../providers/settings_provider.dart';
import '../../services/api/backend_api_client.dart';
import '../../services/native/android_media_scanner.dart';
import '../../widgets/app_primitives.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  String _themeLabel(String mode) {
    switch (mode) {
      case 'light':
        return 'Light';
      case 'system':
        return 'System default';
      case 'dark':
      default:
        return 'Dark';
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return Scaffold(
      backgroundColor: tokens.background,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: AppAtmosphericBackground(
        child: SafeArea(
          child: AppResponsiveContainer(
            child: ListView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.md,
              ),
              children: [
                const AppSectionHeader(
                  title: 'Appearance',
                  icon: Icons.palette_outlined,
                ),
            const SizedBox(height: AppSpacing.sm),
            AppSurfaceCard(
              child: ListTile(
                leading: Icon(Icons.palette_outlined, color: tokens.primarySoft),
                title: Text('Theme', style: context.textTheme.titleSmall),
                subtitle: Text(
                  _themeLabel(settings.themeMode),
                  style: context.textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                ),
                trailing: Icon(Icons.chevron_right_rounded, color: tokens.textMuted),
                onTap: () => _showThemeDialog(context, settings.themeMode, notifier.setThemeMode),
              ),
            ),

            const SizedBox(height: AppSpacing.xl),

            const AppSectionHeader(
              title: 'Downloads',
              icon: Icons.download_rounded,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppSurfaceCard(
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(Icons.hd_outlined, color: tokens.primarySoft),
                    title: Text('Preferred Video Quality', style: context.textTheme.titleSmall),
                    subtitle: Text(
                      settings.defaultVideoQuality,
                      style: context.textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                    ),
                    trailing: Icon(Icons.chevron_right_rounded, color: tokens.textMuted),
                    onTap: () => _showQualityDialog(
                      context,
                      settings.defaultVideoQuality,
                      notifier.setVideoQuality,
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: Icon(Icons.audiotrack_outlined, color: tokens.textSecondary),
                    title: Text('Preferred Audio Format', style: context.textTheme.titleSmall),
                    subtitle: Text(
                      settings.defaultAudioFormat.toUpperCase(),
                      style: context.textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                    ),
                    trailing: Icon(Icons.chevron_right_rounded, color: tokens.textMuted),
                    onTap: () => _showAudioFormatDialog(
                      context,
                      settings.defaultAudioFormat,
                      notifier.setAudioFormat,
                    ),
                  ),
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.md,
                      AppSpacing.lg,
                      AppSpacing.sm,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.speed_rounded, size: 20, color: tokens.primarySoft),
                                const SizedBox(width: AppSpacing.md),
                                Text(
                                  'Max Simultaneous Downloads',
                                  style: context.textTheme.titleSmall,
                                ),
                              ],
                            ),
                            AppStatusPill(
                              label: '${settings.maxConcurrentDownloads}',
                              color: tokens.primary,
                            ),
                          ],
                        ),
                        Slider(
                          value: settings.maxConcurrentDownloads.toDouble(),
                          min: 1,
                          max: 5,
                          divisions: 4,
                          activeColor: tokens.primary,
                          inactiveColor: tokens.surfaceSubtle,
                          onChanged: (val) => notifier.setMaxConcurrentDownloads(val.toInt()),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: Icon(Icons.wifi_rounded, color: tokens.textSecondary),
                    title: Text('Download over Wi-Fi only', style: context.textTheme.titleSmall),
                    subtitle: Text(
                      'Pauses queued downloads when on mobile data',
                      style: context.textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                    ),
                    value: settings.wifiOnly,
                    activeThumbColor: tokens.primary,
                    onChanged: notifier.toggleWifiOnly,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: Icon(Icons.content_paste_search_rounded, color: tokens.textSecondary),
                    title: Text('Auto-detect copied links', style: context.textTheme.titleSmall),
                    subtitle: Text(
                      'Show quick analyze banner for copied media URLs',
                      style: context.textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                    ),
                    value: settings.clipboardAutoDetect,
                    activeThumbColor: tokens.primary,
                    onChanged: notifier.toggleClipboardAutoDetect,
                  ),
                ],
              ),
            ),

            const SizedBox(height: AppSpacing.xl),

            const AppSectionHeader(
              title: 'Storage & Maintenance',
              icon: Icons.folder_outlined,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppSurfaceCard(
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(Icons.folder_outlined, color: tokens.textSecondary),
                    title: Text('Download Folder', style: context.textTheme.titleSmall),
                    subtitle: Text(
                      'Downloads/UniversalDownloader',
                      style: context.textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: Icon(Icons.cleaning_services_outlined, color: tokens.warning),
                    title: Text('Clean Temporary Cache', style: context.textTheme.titleSmall),
                    subtitle: Text(
                      'Remove incomplete .part and intermediate files',
                      style: context.textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                    ),
                    trailing: TextButton(
                      onPressed: () => _cleanTemporaryCache(context, ref),
                      child: Text('Clean', style: TextStyle(color: tokens.warning)),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: AppSpacing.xl),

            const AppSectionHeader(
              title: 'Advanced',
              icon: Icons.tune_rounded,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppSurfaceCard(
              child: Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  leading: Icon(Icons.tune_rounded, color: tokens.textSecondary),
                  title: Text('Server & Developer Options', style: context.textTheme.titleSmall),
                  subtitle: Text(
                    'Optional server endpoint and connectivity diagnostics',
                    style: context.textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                  ),
                  children: [
                    const Divider(height: 1),
                    ListTile(
                      leading: Icon(Icons.dns_outlined, color: tokens.textSecondary),
                      title: Text('Download Server URL', style: context.textTheme.titleSmall),
                      subtitle: Text(
                        settings.backendApiUrl,
                        style: context.textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                      ),
                      trailing: Icon(Icons.edit_outlined, size: 19, color: tokens.textMuted),
                      onTap: () => _showBackendUrlDialog(
                        context,
                        settings.backendApiUrl,
                        notifier.setBackendApiUrl,
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: Icon(Icons.network_check_rounded, color: tokens.info),
                      title: Text('Check Server Connection', style: context.textTheme.titleSmall),
                      trailing: TextButton(
                        onPressed: () => _testBackendConnection(context, settings.backendApiUrl),
                        child: const Text('Check'),
                      ),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      secondary: Icon(Icons.cloud_sync_outlined, color: tokens.primarySoft),
                      title: Text(
                        'Prefer Server for All Platforms',
                        style: context.textTheme.titleSmall,
                      ),
                      subtitle: Text(
                        'Enable to prefer the optional server for YouTube & Facebook (Instagram is currently in beta)',
                        style: context.textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                      ),
                      value: settings.useBackendExtractor,
                      activeThumbColor: tokens.primary,
                      onChanged: notifier.toggleBackendExtractor,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: AppSpacing.xl),

            const AppSectionHeader(
              title: 'About Application',
              icon: Icons.info_outline_rounded,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppSurfaceCard(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.info_outline_rounded, size: 20, color: tokens.primarySoft),
                      const SizedBox(width: AppSpacing.sm),
                      Text('Universal Downloader v1.0.0', style: context.textTheme.titleSmall),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Media downloader for YouTube, Facebook, Instagram, and direct media links.',
                    style: context.textTheme.bodySmall?.copyWith(height: 1.45),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  const Divider(height: 1),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Text('Developer: ', style: context.textTheme.bodySmall?.copyWith(color: tokens.textMuted)),
                      Text('Rafi', style: context.textTheme.titleSmall?.copyWith(fontSize: 12.5)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  InkWell(
                    onTap: () => AndroidMediaScanner.openExternalUrl('https://github.com/MrhRafi3'),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'GitHub: ',
                            style: context.textTheme.bodySmall?.copyWith(color: tokens.textMuted),
                          ),
                          Text(
                            'https://github.com/MrhRafi3',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: tokens.primarySoft,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(Icons.open_in_new_rounded, size: 13, color: tokens.primarySoft),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: AppSpacing.xxxl),
          ],
        ),
      ),
    ),
  ),
);
  }

  void _showThemeDialog(BuildContext context, String current, ValueChanged<String> onSelect) {
    final tokens = context.tokens;
    const options = [
      ('dark', 'Dark'),
      ('light', 'Light'),
      ('system', 'System default'),
    ];
    showDialog(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('Theme', style: context.textTheme.titleMedium),
        children: options.map((opt) {
          final isSelected = current == opt.$1;
          return SimpleDialogOption(
            onPressed: () {
              onSelect(opt.$1);
              Navigator.pop(ctx);
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  opt.$2,
                  style: TextStyle(color: isSelected ? tokens.primarySoft : tokens.textPrimary),
                ),
                if (isSelected) Icon(Icons.check_rounded, size: 18, color: tokens.primarySoft),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  void _showQualityDialog(BuildContext context, String current, ValueChanged<String> onSelect) {
    final tokens = context.tokens;
    final qualities = [
      '2160p (4K)',
      '1440p (2K)',
      '1080p (Full HD)',
      '720p (HD)',
      '480p (SD)',
      'Best Available',
    ];
    showDialog(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('Preferred Video Quality', style: context.textTheme.titleMedium),
        children: qualities.map((q) {
          final isSelected = current == q || (current == '1080p' && q.contains('1080p'));
          return SimpleDialogOption(
            onPressed: () {
              onSelect(q);
              Navigator.pop(ctx);
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  q,
                  style: TextStyle(color: isSelected ? tokens.primarySoft : tokens.textPrimary),
                ),
                if (isSelected) Icon(Icons.check_rounded, size: 18, color: tokens.primarySoft),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  void _showAudioFormatDialog(BuildContext context, String current, ValueChanged<String> onSelect) {
    final tokens = context.tokens;
    final formats = ['mp3', 'm4a', 'original'];
    showDialog(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('Preferred Audio Format', style: context.textTheme.titleMedium),
        children: formats.map((f) {
          final isSelected = current.toLowerCase() == f.toLowerCase();
          return SimpleDialogOption(
            onPressed: () {
              onSelect(f);
              Navigator.pop(ctx);
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  f.toUpperCase(),
                  style: TextStyle(color: isSelected ? tokens.primarySoft : tokens.textPrimary),
                ),
                if (isSelected) Icon(Icons.check_rounded, size: 18, color: tokens.primarySoft),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  void _showBackendUrlDialog(BuildContext context, String current, ValueChanged<String> onSave) {
    final controller = TextEditingController(text: current);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Backend API Endpoint', style: context.textTheme.titleMedium),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Enter the URL of your FastAPI extractor backend.\n(e.g., http://10.0.2.2:8000 for emulator or LAN IP for physical device)',
              style: context.textTheme.bodySmall?.copyWith(color: context.tokens.textMuted),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: controller,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(hintText: 'http://10.0.2.2:8000'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              onSave(controller.text.trim());
              Navigator.pop(ctx);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _testBackendConnection(BuildContext context, String url) async {
    final tokens = context.tokens;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Testing connection to backend service...'),
        duration: Duration(seconds: 1),
      ),
    );

    final client = BackendApiClient();
    final health = await client.checkHealth(url);

    if (context.mounted) {
      if (health != null && health['status'] == 'ok') {
        final version = health['ytdlp_version'] ?? 'unknown';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Backend Connected (yt-dlp v$version)'),
            backgroundColor: tokens.success,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Cannot connect to backend at $url'),
            backgroundColor: tokens.error,
          ),
        );
      }
    }
  }

  Future<void> _cleanTemporaryCache(BuildContext context, WidgetRef ref) async {
    final activeTasks = ref
        .read(downloadTasksProvider)
        .where((t) =>
            t.status == DownloadStatus.downloading || t.status == DownloadStatus.processing)
        .map((t) => t.tempPath)
        .toSet();

    int deletedCount = 0;
    int reclaimedBytes = 0;

    try {
      final tempDir = await getTemporaryDirectory();
      if (await tempDir.exists()) {
        await for (final entity in tempDir.list()) {
          if (entity is File) {
            final path = entity.path;
            final isDownloaderTemp = path.endsWith('.part') ||
                path.endsWith('.tmp') ||
                path.contains('_video.') ||
                path.contains('_audio.');
            final isInUse = activeTasks.any((active) => path.startsWith(active));
            if (isDownloaderTemp && !isInUse) {
              try {
                reclaimedBytes += await entity.length();
                await entity.delete();
                deletedCount++;
              } catch (_) {}
            }
          }
        }
      }
    } catch (_) {}

    if (context.mounted) {
      final mb = (reclaimedBytes / (1024 * 1024)).toStringAsFixed(1);
      final msg = deletedCount == 0
          ? 'Temporary cache is already clean'
          : 'Cleared $deletedCount temporary file(s) ($mb MB freed)';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }
}
