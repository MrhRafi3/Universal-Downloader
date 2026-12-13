import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:downloader_app/core/theme/app_theme.dart';
import 'package:downloader_app/features/home/home_screen.dart';
import 'package:downloader_app/features/media_preview/media_preview_sheet.dart';
import 'package:downloader_app/main.dart';
import 'package:downloader_app/models/media_format.dart';
import 'package:downloader_app/models/media_metadata.dart';
import 'package:downloader_app/models/platform_type.dart';

void main() {
  testWidgets('UniversalDownloaderApp smoke test - navigation, themes & About credit',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: UniversalDownloaderApp(),
      ),
    );

    await tester.pumpAndSettle();

    // Home tab
    expect(find.text('Universal Downloader'), findsOneWidget);
    expect(find.text('Analyze Link'), findsOneWidget);

    // 4 bottom navigation tabs
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Downloads'), findsOneWidget);
    expect(find.text('Library'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);

    // Downloads tab
    await tester.tap(find.text('Downloads'));
    await tester.pumpAndSettle();
    expect(find.text('No active downloads'), findsOneWidget);

    // Library tab
    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
    expect(find.text('No media files yet'), findsOneWidget);

    // Settings tab + Theme + About developer credit
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Theme'), findsOneWidget);
    expect(find.text('Preferred Video Quality'), findsOneWidget);
    expect(find.text('Max Simultaneous Downloads'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Rafi'), 200);
    expect(find.text('Developer: '), findsOneWidget);
    expect(find.text('Rafi'), findsOneWidget);
    expect(find.text('https://github.com/MrhRafi3'), findsOneWidget);

    // Switch theme to Light and verify it renders cleanly
    await tester.scrollUntilVisible(find.text('Theme'), -200);
    await tester.ensureVisible(find.text('Theme'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Theme'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    expect(find.text('Light'), findsOneWidget);
  });

  testWidgets('MediaPreviewSheet selects preferred format and triggers download callback',
      (WidgetTester tester) async {
    MediaFormat? chosen;
    final metadata = MediaMetadata(
      id: 'vid_1',
      originalUrl: 'https://www.youtube.com/watch?v=jNQXAC9IVRw',
      title: 'Me at the zoo',
      platform: PlatformType.youtube,
      author: 'jawed',
      duration: const Duration(seconds: 19),
      videoFormats: const [
        MediaFormat(
          formatId: 'muxed_18',
          qualityLabel: '360p',
          extension: 'mp4',
          height: 360,
          filesize: 1024 * 1024,
          url: 'https://example.com/360.mp4',
        ),
        MediaFormat(
          formatId: 'video_137',
          qualityLabel: '1080p (HD)',
          extension: 'mp4',
          height: 1080,
          filesize: 5 * 1024 * 1024,
          requiresMuxing: true,
          url: 'https://example.com/1080.mp4',
        ),
      ],
      audioFormats: const [
        MediaFormat(
          formatId: 'audio_140',
          qualityLabel: '128 kbps',
          extension: 'm4a',
          isAudioOnly: true,
          url: 'https://example.com/audio.m4a',
        ),
      ],
      extractedAt: DateTime.now(),
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: MediaPreviewSheet(
              metadata: metadata,
              onDownloadSelected: (fmt) => chosen = fmt,
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.text('Me at the zoo'), findsOneWidget);
    expect(find.text('1080p (HD)'), findsOneWidget);

    await tester.tap(find.text('Download'));
    await tester.pumpAndSettle();
    expect(chosen?.formatId, 'video_137');
  });

  testWidgets('Instagram chip displays Beta & In Progress and shows friendly message',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: UniversalDownloaderApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Instagram'), findsOneWidget);
    expect(find.text('BETA'), findsOneWidget);
    expect(find.text('In Progress'), findsOneWidget);

    await tester.tap(find.text('Instagram'));
    await tester.pumpAndSettle();

    expect(find.text(PlatformType.instagramInProgressMessage), findsOneWidget);
  });

  testWidgets('Instagram URL disables Analyze action and displays In Progress message',
      (WidgetTester tester) async {
    String? analyzedUrl;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: HomeScreen(
            onAnalyzeUrl: (url) => analyzedUrl = url,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextField),
      'https://www.instagram.com/reel/C34xyz/',
    );
    await tester.pumpAndSettle();

    expect(find.text(PlatformType.instagramInProgressMessage), findsOneWidget);

    await tester.tap(find.text('Analyze Link'));
    await tester.pumpAndSettle();
    expect(analyzedUrl, isNull);
  });

  testWidgets('YouTube and Facebook URLs keep Analyze enabled and trigger callback',
      (WidgetTester tester) async {
    final analyzed = <String>[];
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: HomeScreen(
            onAnalyzeUrl: analyzed.add,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextField),
      'https://www.youtube.com/watch?v=jNQXAC9IVRw',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Analyze Link'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextField),
      'https://www.facebook.com/watch/?v=123456',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Analyze Link'));
    await tester.pumpAndSettle();

    expect(analyzed, [
      'https://www.youtube.com/watch?v=jNQXAC9IVRw',
      'https://www.facebook.com/watch/?v=123456',
    ]);
  });

  testWidgets('Home renders cleanly on narrow Android viewport (360x800)',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const ProviderScope(
        child: UniversalDownloaderApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Universal Downloader'), findsOneWidget);
    expect(find.text('Supported Sources'), findsOneWidget);
  });

  group('Android Back Navigation', () {
    testWidgets('Back from Downloads, Library, and Settings returns to Home without exiting',
        (WidgetTester tester) async {
      int systemPopCount = 0;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (MethodCall methodCall) async {
          if (methodCall.method == 'SystemNavigator.pop') {
            systemPopCount++;
          }
          return null;
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
      });

      await tester.pumpWidget(
        const ProviderScope(
          child: UniversalDownloaderApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Downloads -> Back -> Home
      await tester.tap(find.text('Downloads'));
      await tester.pumpAndSettle();
      expect(find.text('No active downloads'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Universal Downloader'), findsOneWidget);
      expect(systemPopCount, 0);

      // Library -> Back -> Home
      await tester.tap(find.text('Library'));
      await tester.pumpAndSettle();
      expect(find.text('No media files yet'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Universal Downloader'), findsOneWidget);
      expect(systemPopCount, 0);

      // Settings -> Back -> Home
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Appearance'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Universal Downloader'), findsOneWidget);
      expect(systemPopCount, 0);
    });

    testWidgets('Back closes open Home dialog and bottom sheet before exiting on clean Home',
        (WidgetTester tester) async {
      int systemPopCount = 0;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (MethodCall methodCall) async {
          if (methodCall.method == 'SystemNavigator.pop') {
            systemPopCount++;
          }
          return null;
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
      });

      await tester.pumpWidget(
        const ProviderScope(
          child: UniversalDownloaderApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Open platform info dialog on Home
      await tester.tap(find.text('Instagram'));
      await tester.pumpAndSettle();
      expect(find.text(PlatformType.instagramInProgressMessage), findsOneWidget);

      // Back closes dialog, stays on Home
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text(PlatformType.instagramInProgressMessage), findsNothing);
      expect(find.text('Universal Downloader'), findsOneWidget);
      expect(systemPopCount, 0);

      // Open Supported Sources bottom sheet on Home
      await tester.tap(find.text('See all').first);
      await tester.pumpAndSettle();
      expect(find.text('Available'), findsWidgets);

      // Back closes bottom sheet, stays on Home
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Universal Downloader'), findsOneWidget);
      expect(systemPopCount, 0);

      // Back on clean Home exits app cleanly
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(systemPopCount, 1);
      expect(find.text('Universal Downloader'), findsOneWidget);
    });
  });
}
