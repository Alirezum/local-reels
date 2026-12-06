import 'package:flutter_test/flutter_test.dart';
import 'package:local_reels/theme/app_theme.dart';
import 'package:local_reels/widgets/exit_guard.dart';
import 'package:material_ui/material_ui.dart';

Widget _app({required VoidCallback onExit, Widget? child}) {
  return MaterialApp(
    theme: AppTheme.dark(),
    home: ExitGuard(
      onExit: onExit,
      child: child ?? const Scaffold(body: Center(child: Text('Feed'))),
    ),
  );
}

void main() {
  testWidgets('first Back warns and second Back exits', (tester) async {
    var exits = 0;
    await tester.pumpWidget(_app(onExit: () => exits++));

    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pump();

    expect(find.text('Press back again to exit'), findsOneWidget);
    expect(exits, 0);

    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pump();

    expect(exits, 1);
  });

  testWidgets('the guard resets after the two-second window', (tester) async {
    var exits = 0;
    await tester.pumpWidget(_app(onExit: () => exits++));

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('Press back again to exit'), findsOneWidget);

    // Finish the SnackBar entrance before its two-second display timer starts.
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Press back again to exit'), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pump();

    expect(find.text('Press back again to exit'), findsOneWidget);
    expect(exits, 0);
  });

  testWidgets('a pushed route pops without invoking the exit guard', (
    tester,
  ) async {
    var exits = 0;
    await tester.pumpWidget(
      _app(
        onExit: () => exits++,
        child: Builder(
          builder: (context) {
            return Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () {
                    Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        builder: (_) => const Scaffold(
                          body: Center(child: Text('Settings')),
                        ),
                      ),
                    );
                  },
                  child: const Text('Open settings'),
                ),
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('Open settings'));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);

    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();

    expect(find.text('Settings'), findsNothing);
    expect(find.text('Open settings'), findsOneWidget);
    expect(exits, 0);
  });

  testWidgets('a modal surface consumes Back before the guard', (tester) async {
    var exits = 0;
    await tester.pumpWidget(
      _app(
        onExit: () => exits++,
        child: Builder(
          builder: (context) {
            return Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () {
                    showDialog<void>(
                      context: context,
                      builder: (_) =>
                          const AlertDialog(content: Text('Dialog body')),
                    );
                  },
                  child: const Text('Open dialog'),
                ),
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('Open dialog'));
    await tester.pumpAndSettle();
    expect(find.text('Dialog body'), findsOneWidget);

    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();

    expect(find.text('Dialog body'), findsNothing);
    expect(exits, 0);
    expect(find.text('Press back again to exit'), findsNothing);
  });
}
