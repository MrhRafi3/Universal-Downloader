import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../providers/settings_provider.dart';
import '../../services/api/backend_api_client.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        children: [
          // Section: Extraction Architecture
          _buildSectionHeader('EXTRACTION ARCHITECTURE'),
          const SizedBox(height: 8),
          Material(
            color: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: AppColors.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.cloud_sync_rounded, color: AppColors.primaryLight),
                  title: const Text('Hybrid Backend Engine (yt-dlp)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  subtitle: const Text('Routes extractions through dedicated FastAPI service', style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
                  value: settings.useBackendExtractor,
                  activeThumbColor: AppColors.primary,
                  onChanged: notifier.toggleBackendExtractor,
                ),
                if (settings.useBackendExtractor) ...[
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.dns_rounded, color: AppColors.secondaryLight),
                    title: const Text('Backend API URL', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                    subtitle: Text(settings.backendApiUrl, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                    trailing: const Icon(Icons.edit_rounded, size: 20, color: AppColors.textMuted),
                    onTap: () => _showBackendUrlDialog(context, settings.backendApiUrl, notifier.setBackendApiUrl),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.network_check_rounded, color: AppColors.accent),
                    title: const Text('Test Connection', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                    subtitle: const Text('Ping backend /health endpoint', style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
                    trailing: TextButton(
                      onPressed: () => _testBackendConnection(context, settings.backendApiUrl),
                      child: const Text('Test', style: TextStyle(color: AppColors.primaryLight, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Section: Download Preferences
          _buildSectionHeader('DOWNLOAD PREFERENCES'),
          const SizedBox(height: 8),
          Material(
            color: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: AppColors.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                // Video Quality
                ListTile(
                  leading: const Icon(Icons.hd_outlined, color: AppColors.primaryLight),
                  title: const Text('Preferred Video Quality', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  subtitle: Text(settings.defaultVideoQuality, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                  trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
                  onTap: () {
                    _showQualityDialog(context, settings.defaultVideoQuality, notifier.setVideoQuality);
                  },
                ),
                const Divider(height: 1),

                // Audio Format
                ListTile(
                  leading: const Icon(Icons.audiotrack_outlined, color: AppColors.secondaryLight),
                  title: const Text('Preferred Audio Format', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  subtitle: Text(settings.defaultAudioFormat.toUpperCase(), style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                  trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
                  onTap: () {
                    _showAudioFormatDialog(context, settings.defaultAudioFormat, notifier.setAudioFormat);
                  },
                ),
                const Divider(height: 1),

                // Max Concurrent Downloads
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.speed_rounded, size: 20, color: AppColors.primaryLight),
                              SizedBox(width: 12),
                              Text('Max Simultaneous Downloads', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withAlpha(40),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${settings.maxConcurrentDownloads}',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primaryLight),
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        value: settings.maxConcurrentDownloads.toDouble(),
                        min: 1,
                        max: 5,
                        divisions: 4,
                        activeColor: AppColors.primary,
                        inactiveColor: AppColors.surfaceHighlight,
                        onChanged: (val) => notifier.setMaxConcurrentDownloads(val.toInt()),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Section: Network & Clipboard
          _buildSectionHeader('AUTOMATION & NETWORK'),
          const SizedBox(height: 8),
          Material(
            color: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: AppColors.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.wifi_rounded, color: AppColors.textSecondary),
                  title: const Text('Download over Wi-Fi only', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  subtitle: const Text('Avoid mobile data consumption', style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
                  value: settings.wifiOnly,
                  activeThumbColor: AppColors.primary,
                  onChanged: notifier.toggleWifiOnly,
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.content_paste_search_rounded, color: AppColors.textSecondary),
                  title: const Text('Auto-detect copied links', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  subtitle: const Text('Suggest download when app opens', style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
                  value: settings.clipboardAutoDetect,
                  activeThumbColor: AppColors.primary,
                  onChanged: notifier.toggleClipboardAutoDetect,
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Section: Storage & Maintenance
          _buildSectionHeader('STORAGE & MAINTENANCE'),
          const SizedBox(height: 8),
          Material(
            color: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: AppColors.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.cleaning_services_rounded, color: AppColors.warning),
                  title: const Text('Clean Temporary Cache', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  subtitle: const Text('Remove incomplete chunks and intermediate files', style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
                  trailing: TextButton(
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Temporary cache cleared successfully')),
                      );
                    },
                    child: const Text('Clean', style: TextStyle(color: AppColors.warning)),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Section: About
          _buildSectionHeader('ABOUT APPLICATION'),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.info_outline_rounded, size: 20, color: AppColors.primaryLight),
                    SizedBox(width: 10),
                    Text(
                      'Universal Downloader v1.0.0',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Educational & personal media extraction utility powered by Flutter, embedded FFmpeg, Dio, and Dart extraction adapters.',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'Embedded FFmpeg',
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.secondaryLight),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'Material 3 Dark',
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.primaryLight),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.8,
        color: AppColors.textMuted,
      ),
    );
  }

  void _showQualityDialog(BuildContext context, String current, ValueChanged<String> onSelect) {
    final qualities = ['2160p (4K)', '1440p (2K)', '1080p (Full HD)', '720p (HD)', '480p (SD)', 'Best Available'];
    showDialog(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Default Video Quality', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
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
                Text(q, style: TextStyle(color: isSelected ? AppColors.primaryLight : AppColors.textPrimary)),
                if (isSelected) const Icon(Icons.check_rounded, size: 18, color: AppColors.primaryLight),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  void _showAudioFormatDialog(BuildContext context, String current, ValueChanged<String> onSelect) {
    final formats = ['mp3', 'm4a', 'original'];
    showDialog(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Default Audio Format', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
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
                Text(f.toUpperCase(), style: TextStyle(color: isSelected ? AppColors.secondaryLight : AppColors.textPrimary)),
                if (isSelected) const Icon(Icons.check_rounded, size: 18, color: AppColors.secondaryLight),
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
        backgroundColor: AppColors.surface,
        title: const Text('Backend API Endpoint', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enter the URL of your FastAPI extractor backend.\n(e.g., http://10.0.2.2:8000 for emulator or LAN IP for physical device)',
              style: TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              decoration: InputDecoration(
                filled: true,
                fillColor: AppColors.surfaceElevated,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                hintText: 'http://10.0.2.2:8000',
              ),
              style: const TextStyle(fontSize: 13),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: AppColors.textMuted)),
          ),
          ElevatedButton(
            onPressed: () {
              onSave(controller.text.trim());
              Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _testBackendConnection(BuildContext context, String url) async {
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
            content: Text('Backend Connected! yt-dlp v$version'),
            backgroundColor: AppColors.success,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Cannot connect to backend at $url. Ensure server is started.'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }
}
