import 'package:flutter_test/flutter_test.dart';
import 'package:local_reels/features/feed/widgets/round_advance_page.dart';
import 'package:local_reels/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pump(
    WidgetTester tester, {
    required bool loading,
    String? error,
    VoidCallback? onRetry,
    bool batch = false,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: RoundAdvancePage(
          title: batch ? 'Starting another pass' : 'Starting the next round',
          message: 'Preparing media.',
          loading: loading,
          error: error,
          onRetry: onRetry ?? () {},
          batch: batch,
        ),
      ),
    );
  }

  testWidgets('shows a live loading state', (tester) async {
    await pump(tester, loading: true);

    expect(find.text('Starting the next round'), findsOneWidget);
    expect(find.text('Preparing media.'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byKey(const Key('round-advance-retry')), findsNothing);
  });

  testWidgets('shows an error and calls retry', (tester) async {
    var retries = 0;
    await pump(
      tester,
      loading: false,
      error: 'No media available.',
      onRetry: () => retries++,
    );

    expect(find.text('Could not start the next round'), findsOneWidget);
    expect(find.text('No media available.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('round-advance-retry')));
    expect(retries, 1);
  });

  testWidgets('uses pass wording for a batch', (tester) async {
    await pump(tester, loading: false, error: 'Failed.', batch: true);

    expect(find.text('Could not start the next pass'), findsOneWidget);
    expect(find.text('Starting another pass'), findsNothing);
  });
}
