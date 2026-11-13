import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class DownloadNotificationService {
  static final DownloadNotificationService instance = DownloadNotificationService._();
  DownloadNotificationService._();

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);

    await _plugin.initialize(settings: initSettings);

    final androidImpl = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await androidImpl?.requestNotificationsPermission();

    _initialized = true;
  }

  Future<void> showProgressNotification({
    required int id,
    required String title,
    required int progress, // 0 to 100
    required String speed,
    required String eta,
  }) async {
    final androidDetails = AndroidNotificationDetails(
      'downloads_progress_channel',
      'Active Downloads',
      channelDescription: 'Real-time progress for ongoing downloads',
      importance: Importance.low,
      priority: Priority.low,
      onlyAlertOnce: true,
      showProgress: true,
      maxProgress: 100,
      progress: progress,
      ongoing: true,
    );

    await _plugin.show(
      id: id,
      title: title,
      body: '$progress% • $speed ${eta.isNotEmpty ? "• $eta" : ""}',
      notificationDetails: NotificationDetails(android: androidDetails),
    );
  }

  Future<void> showCompletedNotification({
    required int id,
    required String title,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      'downloads_complete_channel',
      'Completed Downloads',
      channelDescription: 'Notifications for finished downloads',
      importance: Importance.high,
      priority: Priority.high,
    );

    await _plugin.show(
      id: id,
      title: 'Download Complete',
      body: title,
      notificationDetails: const NotificationDetails(android: androidDetails),
    );
  }

  Future<void> showFailedNotification({
    required int id,
    required String title,
    required String error,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      'downloads_failed_channel',
      'Download Failures',
      channelDescription: 'Alerts when downloads encounter errors',
      importance: Importance.high,
      priority: Priority.high,
    );

    await _plugin.show(
      id: id,
      title: 'Download Failed',
      body: '$title: $error',
      notificationDetails: const NotificationDetails(android: androidDetails),
    );
  }

  Future<void> cancelNotification(int id) async {
    await _plugin.cancel(id: id);
  }
}
