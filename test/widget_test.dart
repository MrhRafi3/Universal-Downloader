import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:downloader_app/main.dart';

void main() {
  testWidgets('UniversalDownloaderApp smoke test - verifies navigation & tabs', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: UniversalDownloaderApp(),
      ),
    );

    // Initial pump
    await tester.pumpAndSettle();

    // Verify app bar title
    expect(find.text('UNIVERSAL DOWNLOADER'), findsOneWidget);

    // Verify the 4 bottom navigation tabs exist
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Downloads'), findsWidgets);
    expect(find.text('Library'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);

    // Switch to Downloads tab
    await tester.tap(find.text('Downloads').first);
    await tester.pumpAndSettle();

    // Switch to Library tab
    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();

    // Switch to Settings tab
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    expect(find.text('Preferred Video Quality'), findsOneWidget);
    expect(find.text('Max Simultaneous Downloads'), findsOneWidget);
  });
}
