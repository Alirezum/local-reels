import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Requires a second system Back press before the app is allowed to exit.
///
/// The guard belongs on the root route. A first Back press shows a short hint
/// and keeps the app open; a second press inside [window] exits through
/// [SystemNavigator.pop] (or [onExit] when provided). Pushed routes and modal
/// surfaces are separate routes, so they keep their normal single-Back
/// dismissal.
class ExitGuard extends StatefulWidget {
  const ExitGuard({
    super.key,
    required this.child,
    this.onExit,
    this.window = const Duration(seconds: 2),
    this.message = 'Press back again to exit',
  });

  final Widget child;

  /// Test/integration hook. When null, the guard calls [SystemNavigator.pop].
  final VoidCallback? onExit;

  /// How long the second Back press remains valid.
  final Duration window;

  /// Hint shown after the first Back press.
  final String message;

  @override
  State<ExitGuard> createState() => _ExitGuardState();
}

class _ExitGuardState extends State<ExitGuard> {
  Timer? _resetTimer;
  bool _armed = false;

  void _handlePop(bool didPop, Object? result) {
    if (didPop) {
      return;
    }
    if (_armed) {
      _resetTimer?.cancel();
      _resetTimer = null;
      _armed = false;
      final exit = widget.onExit;
      if (exit != null) {
        exit();
      } else {
        unawaited(SystemNavigator.pop());
      }
      return;
    }

    _armed = true;
    _resetTimer?.cancel();
    _resetTimer = Timer(widget.window, () {
      _armed = false;
    });

    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(widget.message), duration: widget.window),
      );
  }

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: _handlePop,
      child: widget.child,
    );
  }
}
