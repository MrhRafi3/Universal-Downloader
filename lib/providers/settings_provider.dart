import 'package:flutter_riverpod/flutter_riverpod.dart';

class AppSettings {
  final String defaultVideoQuality;
  final String defaultAudioFormat;
  final int maxConcurrentDownloads;
  final bool wifiOnly;
  final bool clipboardAutoDetect;
  final String? customDownloadPath;
  final bool useBackendExtractor;
  final String backendApiUrl;

  const AppSettings({
    this.defaultVideoQuality = '1080p',
    this.defaultAudioFormat = 'mp3',
    this.maxConcurrentDownloads = 3,
    this.wifiOnly = false,
    this.clipboardAutoDetect = true,
    this.customDownloadPath,
    this.useBackendExtractor = false,
    this.backendApiUrl = 'http://10.0.2.2:8000',
  });

  AppSettings copyWith({
    String? defaultVideoQuality,
    String? defaultAudioFormat,
    int? maxConcurrentDownloads,
    bool? wifiOnly,
    bool? clipboardAutoDetect,
    String? customDownloadPath,
    bool? useBackendExtractor,
    String? backendApiUrl,
  }) {
    return AppSettings(
      defaultVideoQuality: defaultVideoQuality ?? this.defaultVideoQuality,
      defaultAudioFormat: defaultAudioFormat ?? this.defaultAudioFormat,
      maxConcurrentDownloads: maxConcurrentDownloads ?? this.maxConcurrentDownloads,
      wifiOnly: wifiOnly ?? this.wifiOnly,
      clipboardAutoDetect: clipboardAutoDetect ?? this.clipboardAutoDetect,
      customDownloadPath: customDownloadPath ?? this.customDownloadPath,
      useBackendExtractor: useBackendExtractor ?? this.useBackendExtractor,
      backendApiUrl: backendApiUrl ?? this.backendApiUrl,
    );
  }
}

class SettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() => const AppSettings();

  void setVideoQuality(String quality) {
    state = state.copyWith(defaultVideoQuality: quality);
  }

  void setAudioFormat(String format) {
    state = state.copyWith(defaultAudioFormat: format);
  }

  void setMaxConcurrentDownloads(int count) {
    state = state.copyWith(maxConcurrentDownloads: count.clamp(1, 5));
  }

  void toggleWifiOnly(bool value) {
    state = state.copyWith(wifiOnly: value);
  }

  void toggleClipboardAutoDetect(bool value) {
    state = state.copyWith(clipboardAutoDetect: value);
  }

  void setCustomDownloadPath(String? path) {
    state = state.copyWith(customDownloadPath: path);
  }

  void toggleBackendExtractor(bool value) {
    state = state.copyWith(useBackendExtractor: value);
  }

  void setBackendApiUrl(String url) {
    state = state.copyWith(backendApiUrl: url.trim());
  }
}

final settingsProvider =
    NotifierProvider<SettingsNotifier, AppSettings>(SettingsNotifier.new);
