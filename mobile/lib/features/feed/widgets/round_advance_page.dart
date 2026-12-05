import 'package:material_ui/material_ui.dart';

import '../../../theme/app_theme.dart';
import '../../../widgets/local_reels_ui.dart';

/// Full-screen page shown after the last real slide of a feed round or batch
/// pass. It owns the transition feedback so the last media page can stay
/// mounted and untouched while the next round is prepared.
class RoundAdvancePage extends StatelessWidget {
  const RoundAdvancePage({
    super.key,
    required this.title,
    required this.message,
    required this.loading,
    required this.error,
    required this.onRetry,
    this.batch = false,
  });

  final String title;
  final String message;
  final bool loading;
  final String? error;
  final VoidCallback onRetry;
  final bool batch;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final failed = error != null;
    return ColoredBox(
      color: AppColors.canvas,
      child: Stack(
        children: [
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: AmbientBeam(height: 360),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 40,
                ),
                child: Semantics(
                  liveRegion: true,
                  container: true,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.chrome,
                          border: Border.all(
                            color: failed
                                ? AppColors.roseLine
                                : AppColors.hairline,
                          ),
                        ),
                        child: Icon(
                          failed
                              ? Icons.refresh_rounded
                              : batch
                              ? Icons.repeat_rounded
                              : Icons.auto_awesome_rounded,
                          size: 28,
                          color: failed ? AppColors.rose : AppColors.gold,
                        ),
                      ),
                      const SizedBox(height: 22),
                      Text(
                        failed
                            ? batch
                                  ? 'Could not start the next pass'
                                  : 'Could not start the next round'
                            : title,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        failed ? error! : message,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: AppColors.textSecondary,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 24),
                      if (failed)
                        FilledButton.icon(
                          key: const Key('round-advance-retry'),
                          onPressed: onRetry,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Try again'),
                        )
                      else
                        Semantics(
                          label: 'Preparing the next set',
                          child: const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.gold,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
