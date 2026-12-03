import 'package:material_ui/material_ui.dart';

/// Tokens mirrored from the web app's visual language.
abstract final class AppColors {
  static const canvas = Color(0xFF09090E);
  static const chrome = Color(0xFF15151F);
  static const chromeStrong = Color(0xFF1E1E2A);
  static const textPrimary = Color(0xFFF5F5F7);
  static const textSecondary = Color(0xFFB0B0C2);
  static const purple = Color(0xFF9465DB);
  static const pink = Color(0xFFFC466B);
  static const gold = Color(0xFFF7B733);
  static const danger = Color(0xFFFF6B81);
  static const scrim = Color(0x99000000);
}

abstract final class AppTheme {
  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: AppColors.pink,
      onPrimary: Colors.white,
      secondary: AppColors.purple,
      onSecondary: Colors.white,
      tertiary: AppColors.gold,
      onTertiary: AppColors.canvas,
      surface: AppColors.chrome,
      onSurface: AppColors.textPrimary,
      error: AppColors.danger,
      onError: Colors.white,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.canvas,
      splashFactory: InkSparkle.splashFactory,
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: AppColors.textPrimary,
        displayColor: AppColors.textPrimary,
        fontFamilyFallback: const ['SF Pro Text', 'Roboto'],
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.canvas,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        centerTitle: false,
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: AppColors.textSecondary,
        textColor: AppColors.textPrimary,
        minVerticalPadding: 14,
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.chromeStrong,
        thickness: 1,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? AppColors.textPrimary
              : AppColors.textSecondary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? AppColors.pink
              : AppColors.chromeStrong;
        }),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.selected)
                ? AppColors.textPrimary
                : AppColors.textSecondary;
          }),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.selected)
                ? AppColors.chromeStrong
                : Colors.transparent;
          }),
          side: const WidgetStatePropertyAll(
            BorderSide(color: AppColors.chromeStrong),
          ),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AppColors.chromeStrong,
        contentTextStyle: TextStyle(color: AppColors.textPrimary),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

/// A subtle three-stop accent used for the wordmark and the active progress.
const LinearGradient accentGradient = LinearGradient(
  colors: [AppColors.purple, AppColors.pink, AppColors.gold],
);
