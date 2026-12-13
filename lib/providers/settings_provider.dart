import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/storage/database_helper.dart';

abstract class SettingsStore {
  Future<Map<String, String>> getAll();
  Future<void> set(String key, String value);
}

class SqliteSettingsStore implements SettingsStore {
  final DatabaseHelper _db;
  SqliteSettingsStore([DatabaseHelper? db]) : _db = db ?? DatabaseHelper();

  @override
  Future<Map<String, String>> getAll() => _db.getAllSettings();

  @override
  Future<void> set(String key, String value) => _db.setSetting(key, value);
}

class AppSettings {
  static const String defaultBackendApiUrl = String.fromEnvironment(
    'BACKEND_API_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );

  final String defaultVideoQuality;
  final String defaultAudioFormat;
  final int maxConcurrentDownloads;
  final bool wifiOnly;
  final bool clipboardAutoDetect;
  final bool useBackendExtractor;
  final String backendApiUrl;
  final String themeMode; // 'dark', 'light', 'system'

  const AppSettings({
    this.defaultVideoQuality = '1080p (Full HD)',
    this.defaultAudioFormat = 'mp3',
    this.maxConcurrentDownloads = 3,
    this.wifiOnly = false,
    this.clipboardAutoDetect = true,
    this.useBackendExtractor = false,
    this.backendApiUrl = defaultBackendApiUrl,
    this.themeMode = 'dark',
  });

  AppSettings copyWith({
    String? defaultVideoQuality,
    String? defaultAudioFormat,
    int? maxConcurrentDownloads,
    bool? wifiOnly,
    bool? clipboardAutoDetect,
    bool? useBackendExtractor,
    String? backendApiUrl,
    String? themeMode,
  }) {
    return AppSettings(
      defaultVideoQuality: defaultVideoQuality ?? this.defaultVideoQuality,
      defaultAudioFormat: defaultAudioFormat ?? this.defaultAudioFormat,
      maxConcurrentDownloads: maxConcurrentDownloads ?? this.maxConcurrentDownloads,
      wifiOnly: wifiOnly ?? this.wifiOnly,
      clipboardAutoDetect: clipboardAutoDetect ?? this.clipboardAutoDetect,
      useBackendExtractor: useBackendExtractor ?? this.useBackendExtractor,
      backendApiUrl: backendApiUrl ?? this.backendApiUrl,
      themeMode: themeMode ?? this.themeMode,
    );
  }
}

class SettingsNotifier extends Notifier<AppSettings> {
  static const _kVideoQuality = 'default_video_quality';
  static const _kAudioFormat = 'default_audio_format';
  static const _kMaxConcurrent = 'max_concurrent_downloads';
  static const _kWifiOnly = 'wifi_only';
  static const _kClipboardAutoDetect = 'clipboard_auto_detect';
  static const _kUseBackend = 'use_backend_extractor';
  static const _kBackendUrl = 'backend_api_url';
  static const _kThemeMode = 'theme_mode';

  @override
  AppSettings build() => const AppSettings();

  SettingsStore get _store => ref.read(settingsStoreProvider);

  Future<void> loadSettings() async {
    try {
      final raw = await _store.getAll();
      if (raw.isEmpty) return;

      final storedUrl = raw[_kBackendUrl];
      final resolvedUrl = (storedUrl == null ||
              (storedUrl == 'http://10.0.2.2:8000' &&
                  AppSettings.defaultBackendApiUrl != 'http://10.0.2.2:8000'))
          ? AppSettings.defaultBackendApiUrl
          : storedUrl;

      final maxConc = int.tryParse(raw[_kMaxConcurrent] ?? '');
      state = AppSettings(
        defaultVideoQuality: raw[_kVideoQuality] ?? state.defaultVideoQuality,
        defaultAudioFormat: raw[_kAudioFormat] ?? state.defaultAudioFormat,
        maxConcurrentDownloads: (maxConc ?? state.maxConcurrentDownloads).clamp(1, 5),
        wifiOnly: raw[_kWifiOnly] != null ? raw[_kWifiOnly] == 'true' : state.wifiOnly,
        clipboardAutoDetect: raw[_kClipboardAutoDetect] != null
            ? raw[_kClipboardAutoDetect] == 'true'
            : state.clipboardAutoDetect,
        useBackendExtractor: raw[_kUseBackend] != null
            ? raw[_kUseBackend] == 'true'
            : state.useBackendExtractor,
        backendApiUrl: resolvedUrl,
        themeMode: raw[_kThemeMode] ?? state.themeMode,
      );
    } catch (_) {
      // Fall back to defaults if storage cannot be opened (e.g. widget tests)
    }
  }

  void _persist(String key, String value) {
    unawaited(_store.set(key, value).catchError((_) {}));
  }

  void setVideoQuality(String quality) {
    state = state.copyWith(defaultVideoQuality: quality);
    _persist(_kVideoQuality, quality);
  }

  void setAudioFormat(String format) {
    state = state.copyWith(defaultAudioFormat: format);
    _persist(_kAudioFormat, format);
  }

  void setMaxConcurrentDownloads(int count) {
    final clamped = count.clamp(1, 5);
    state = state.copyWith(maxConcurrentDownloads: clamped);
    _persist(_kMaxConcurrent, clamped.toString());
  }

  void toggleWifiOnly(bool value) {
    state = state.copyWith(wifiOnly: value);
    _persist(_kWifiOnly, value.toString());
  }

  void toggleClipboardAutoDetect(bool value) {
    state = state.copyWith(clipboardAutoDetect: value);
    _persist(_kClipboardAutoDetect, value.toString());
  }

  void toggleBackendExtractor(bool value) {
    state = state.copyWith(useBackendExtractor: value);
    _persist(_kUseBackend, value.toString());
  }

  void setBackendApiUrl(String url) {
    final trimmed = url.trim();
    state = state.copyWith(backendApiUrl: trimmed);
    _persist(_kBackendUrl, trimmed);
  }

  void setThemeMode(String mode) {
    if (mode != 'dark' && mode != 'light' && mode != 'system') return;
    state = state.copyWith(themeMode: mode);
    _persist(_kThemeMode, mode);
  }
}

final settingsStoreProvider = Provider<SettingsStore>((ref) {
  return SqliteSettingsStore();
});

final settingsProvider =
    NotifierProvider<SettingsNotifier, AppSettings>(SettingsNotifier.new);
