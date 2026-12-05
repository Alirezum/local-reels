import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// The quiet uppercase wordmark used at the top of every screen.
class LocalReelsWordmark extends StatelessWidget {
  const LocalReelsWordmark({super.key, this.color});

  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Text(
      'LOCAL REELS',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.6,
        color: color ?? AppColors.textPrimary,
      ),
    );
  }
}

/// 44dp circular control with a hairline border and a translucent lacquer
/// fill. Active controls glow amber; destructive controls use rose.
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
    this.active = false,
    this.destructive = false,
    this.size = 44,
    this.iconSize = 21,
    this.showTooltip = true,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onTap;
  final bool active;
  final bool destructive;
  final double size;
  final double iconSize;
  final bool showTooltip;

  @override
  Widget build(BuildContext context) {
    final borderColor = destructive
        ? AppColors.roseLine
        : active
        ? AppColors.amberLine
        : AppColors.hairline;
    final foreground = destructive
        ? AppColors.rose
        : active
        ? AppColors.gold
        : AppColors.textPrimary;

    final button = Semantics(
      button: true,
      label: semanticLabel,
      child: Material(
        color: AppColors.chromeStrong.withValues(alpha: 0.72),
        shape: CircleBorder(side: BorderSide(color: borderColor)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(icon, size: iconSize, color: foreground),
          ),
        ),
      ),
    );
    if (!showTooltip) {
      return button;
    }
    return Tooltip(message: semanticLabel, child: button);
  }
}

/// Circular action plus its uppercase caption, as used in the feed rails.
class CircleAction extends StatelessWidget {
  const CircleAction({
    super.key,
    required this.icon,
    required this.label,
    required this.semanticLabel,
    required this.onTap,
    this.active = false,
    this.destructive = false,
    this.buttonKey,
  });

  final IconData icon;
  final String label;
  final String semanticLabel;
  final VoidCallback? onTap;
  final bool active;
  final bool destructive;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleIconButton(
          key: buttonKey,
          icon: icon,
          semanticLabel: semanticLabel,
          onTap: onTap,
          active: active,
          destructive: destructive,
        ),
        const SizedBox(height: 4),
        Text(
          label.toUpperCase(),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.8,
            color: destructive
                ? AppColors.rose
                : active
                ? AppColors.gold
                : AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

/// Small filmstrip position indicator. Long batches show a sliding window of
/// five frames so the control stays compact.
class FilmstripIndicator extends StatelessWidget {
  const FilmstripIndicator({
    super.key,
    required this.count,
    required this.index,
    this.maxFrames = 5,
  });

  final int count;
  final int index;
  final int maxFrames;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) {
      return const SizedBox.shrink();
    }
    final frames = count < maxFrames ? count : maxFrames;
    final start = count <= maxFrames
        ? 0
        : (index - maxFrames ~/ 2).clamp(0, count - maxFrames);
    final current = (index - start).clamp(0, frames - 1);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < frames; i++)
          Container(
            width: 14,
            height: 10,
            margin: const EdgeInsets.only(right: 3),
            decoration: BoxDecoration(
              color: i == current
                  ? AppColors.gold
                  : i < current
                  ? AppColors.chromeStrong
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(2),
              border: Border.all(
                color: i == current
                    ? AppColors.gold
                    : i < current
                    ? AppColors.chromeStrong
                    : AppColors.hairline,
              ),
            ),
          ),
      ],
    );
  }
}

/// Graphite card with a hairline border and the design's 24dp radius.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.onTap,
    this.radius = AppRadii.card,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: const BorderSide(color: AppColors.hairline),
    );
    final content = Padding(padding: padding, child: child);
    return Material(
      color: AppColors.chrome,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
  }
}

class AppSectionLabel extends StatelessWidget {
  const AppSectionLabel(this.label, {super.key, this.trailing});

  final String label;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label.toUpperCase(),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.2,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// Soft amber wash used behind cinematic empty and onboarding screens.
class AmbientBeam extends StatelessWidget {
  const AmbientBeam({super.key, this.height = 280});

  final double height;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        height: height,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.amberSoft, Color(0x00E8A33D)],
          ),
        ),
      ),
    );
  }
}

/// Centered status content for loading, empty, error, and permission states.
class StatusPanel extends StatelessWidget {
  const StatusPanel({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.actions = const [],
    this.showProgress = false,
    this.progressValue,
    this.iconColor,
  });

  final IconData icon;
  final String title;
  final String body;
  final List<Widget> actions;
  final bool showProgress;
  final double? progressValue;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: AppColors.chrome,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.hairline),
              ),
              child: Icon(icon, size: 28, color: iconColor ?? AppColors.gold),
            ),
            const SizedBox(height: 22),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 10),
            Text(
              body,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
            if (showProgress) ...[
              const SizedBox(height: 22),
              SizedBox(
                width: 180,
                child: LinearProgressIndicator(
                  value: progressValue,
                  minHeight: 2,
                  color: AppColors.gold,
                  backgroundColor: AppColors.chromeStrong,
                ),
              ),
            ],
            if (actions.isNotEmpty) ...[const SizedBox(height: 26), ...actions],
          ],
        ),
      ),
    );
  }
}

/// A thin progress rail with an amber playhead.
class HairlineProgress extends StatelessWidget {
  const HairlineProgress({super.key, required this.value, this.height = 2});

  final double value;
  final double height;

  @override
  Widget build(BuildContext context) {
    final clamped = value.clamp(0.0, 1.0).toDouble();
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final maxLeft = (width - 3).clamp(0.0, double.infinity);
        final headLeft = (width * clamped - 1.5).clamp(0.0, maxLeft).toDouble();
        return SizedBox(
          height: 12,
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              Positioned(
                left: 0,
                right: 0,
                child: Container(
                  height: height,
                  decoration: BoxDecoration(
                    color: AppColors.hairline,
                    borderRadius: BorderRadius.circular(height),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                width: width * clamped,
                child: Container(
                  height: height,
                  decoration: BoxDecoration(
                    color: AppColors.gold,
                    borderRadius: BorderRadius.circular(height),
                  ),
                ),
              ),
              Positioned(
                left: headLeft,
                child: Container(
                  width: 3,
                  height: 12,
                  decoration: BoxDecoration(
                    color: AppColors.gold,
                    borderRadius: BorderRadius.circular(1),
                    boxShadow: const [
                      BoxShadow(color: AppColors.canvas, spreadRadius: 2),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
