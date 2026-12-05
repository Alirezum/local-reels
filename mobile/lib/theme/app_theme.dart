import 'package:material_ui/material_ui.dart';

/// Warm, cinema-dark tokens used across the app.
///
/// The palette deliberately avoids pure black and pure white: the ground is a
/// warm near-black, cards are graphite, and linen type keeps long sessions
/// comfortable. Amber is the single active accent; rose is reserved for
/// favorites and destructive actions.
abstract final class AppColors {
  static const canvas = Color(0xFF0C0B0A);
  static const chrome = Color(0xFF1A1816);
  static const chromeStrong = Color(0xFF26231F);
  static const hairline = Color(0xFF3A352F);
  static const textPrimary = Color(0xFFF0EBE3);
  static const textSecondary = Color(0xFFA39B90);
  static const gold = Color(0xFFE8A33D);
  static const pink = Color(0xFFE0627A);
  static const purple = Color(0xFF8A7A64);
  static const danger = Color(0xFFE0627A);
  static const scrim = Color(0xB30C0B0A);

  /// Semantic aliases that match the design language.
  static const ground = canvas;
  static const graphite = chrome;
  static const lacquer = chromeStrong;
  static const linen = textPrimary;
  static const dust = textSecondary;
  static const amber = gold;
  static const rose = pink;

  static const amberSoft = Color(0x1FE8A33D);
  static const amberLine = Color(0x8CE8A33D);
  static const roseSoft = Color(0x1FE0627A);
  static const roseLine = Color(0x99E0627A);
}

abstract final class AppRadii {
  static const card = 24.0;
  static const sheet = 28.0;
  static const field = 16.0;
  static const pill = 999.0;
}

abstract final class AppTheme {
  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: AppColors.gold,
      onPrimary: AppColors.canvas,
      primaryContainer: AppColors.chromeStrong,
      onPrimaryContainer: AppColors.gold,
      secondary: AppColors.chromeStrong,
      onSecondary: AppColors.textPrimary,
      tertiary: AppColors.rose,
      onTertiary: AppColors.canvas,
      surface: AppColors.chrome,
      onSurface: AppColors.textPrimary,
      error: AppColors.danger,
      onError: AppColors.canvas,
      outline: AppColors.hairline,
      outlineVariant: AppColors.chromeStrong,
      surfaceContainerHighest: AppColors.chromeStrong,
      shadow: Color(0xFF000000),
      scrim: AppColors.scrim,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.canvas,
      canvasColor: AppColors.canvas,
      cardColor: AppColors.chrome,
      dividerColor: AppColors.hairline,
      splashFactory: InkSparkle.splashFactory,
    );

    final text = base.textTheme
        .copyWith(
          displayLarge: const TextStyle(
            fontSize: 44,
            fontWeight: FontWeight.w700,
            height: 1.05,
            letterSpacing: -1.0,
          ),
          displayMedium: const TextStyle(
            fontSize: 38,
            fontWeight: FontWeight.w700,
            height: 1.07,
            letterSpacing: -0.9,
          ),
          displaySmall: const TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w700,
            height: 1.1,
            letterSpacing: -0.7,
          ),
          headlineLarge: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            height: 1.15,
            letterSpacing: -0.5,
          ),
          headlineMedium: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            height: 1.2,
            letterSpacing: -0.3,
          ),
          headlineSmall: const TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w700,
            height: 1.25,
            letterSpacing: -0.2,
          ),
          titleLarge: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            height: 1.25,
            letterSpacing: -0.2,
          ),
          titleMedium: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            height: 1.3,
          ),
          titleSmall: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            height: 1.3,
          ),
          bodyLarge: const TextStyle(fontSize: 16, height: 1.45),
          bodyMedium: const TextStyle(fontSize: 15, height: 1.45),
          bodySmall: const TextStyle(fontSize: 13.5, height: 1.4),
          labelLarge: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
          labelMedium: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
          ),
          labelSmall: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.9,
          ),
        )
        .apply(
          bodyColor: AppColors.textPrimary,
          displayColor: AppColors.textPrimary,
          fontFamilyFallback: const ['Inter', 'SF Pro Text', 'Roboto'],
        );

    const stadium = StadiumBorder();

    return base.copyWith(
      textTheme: text,
      primaryTextTheme: text,
      iconTheme: const IconThemeData(color: AppColors.textPrimary, size: 22),
      primaryIconTheme: const IconThemeData(color: AppColors.textPrimary),
      appBarTheme: AppBarThemeData(
        backgroundColor: AppColors.canvas,
        foregroundColor: AppColors.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        toolbarHeight: 64,
        iconTheme: const IconThemeData(color: AppColors.textPrimary, size: 22),
        titleTextStyle: text.titleLarge?.copyWith(fontSize: 20),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(64, 52)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 24),
          ),
          shape: const WidgetStatePropertyAll(stadium),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.disabled)
                ? AppColors.chromeStrong
                : AppColors.gold;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.disabled)
                ? AppColors.textSecondary
                : AppColors.canvas;
          }),
          overlayColor: const WidgetStatePropertyAll(Color(0x1A0C0B0A)),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.1,
            ),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(64, 52)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 24),
          ),
          shape: const WidgetStatePropertyAll(stadium),
          backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.disabled)
                ? AppColors.textSecondary
                : AppColors.textPrimary;
          }),
          side: WidgetStateProperty.resolveWith((states) {
            return BorderSide(
              color: states.contains(WidgetState.disabled)
                  ? AppColors.chromeStrong
                  : AppColors.hairline,
            );
          }),
          overlayColor: const WidgetStatePropertyAll(AppColors.amberSoft),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.1,
            ),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(44, 44)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 10),
          ),
          shape: const WidgetStatePropertyAll(stadium),
          foregroundColor: const WidgetStatePropertyAll(
            AppColors.textSecondary,
          ),
          overlayColor: const WidgetStatePropertyAll(AppColors.amberSoft),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(44, 44)),
          shape: const WidgetStatePropertyAll(CircleBorder()),
          foregroundColor: const WidgetStatePropertyAll(AppColors.textPrimary),
          overlayColor: const WidgetStatePropertyAll(AppColors.amberSoft),
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: AppColors.chromeStrong.withValues(alpha: 0.55),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: _fieldBorder(AppColors.hairline),
        enabledBorder: _fieldBorder(AppColors.hairline),
        focusedBorder: _fieldBorder(AppColors.gold, width: 1.4),
        errorBorder: _fieldBorder(AppColors.rose),
        focusedErrorBorder: _fieldBorder(AppColors.rose, width: 1.4),
        labelStyle: const TextStyle(color: AppColors.textSecondary),
        floatingLabelStyle: const TextStyle(color: AppColors.gold),
        helperStyle: const TextStyle(color: AppColors.textSecondary),
        hintStyle: const TextStyle(color: AppColors.textSecondary),
        errorStyle: const TextStyle(color: AppColors.rose),
      ),
      cardTheme: const CardThemeData(
        color: AppColors.chrome,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppRadii.card)),
          side: BorderSide(color: AppColors.hairline),
        ),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: AppColors.chrome,
        surfaceTintColor: Colors.transparent,
        barrierColor: AppColors.scrim,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppRadii.card)),
          side: BorderSide(color: AppColors.hairline),
        ),
        titleTextStyle: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
        contentTextStyle: TextStyle(
          fontSize: 15,
          height: 1.45,
          color: AppColors.textSecondary,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.chrome,
        modalBackgroundColor: AppColors.chrome,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        modalElevation: 0,
        showDragHandle: false,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadii.sheet),
          ),
          side: BorderSide(color: AppColors.hairline),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.hairline,
        thickness: 1,
        space: 1,
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: AppColors.textSecondary,
        textColor: AppColors.textPrimary,
        subtitleTextStyle: TextStyle(
          fontSize: 13.5,
          height: 1.35,
          color: AppColors.textSecondary,
        ),
        minVerticalPadding: 12,
        contentPadding: EdgeInsets.symmetric(horizontal: 16),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return AppColors.textSecondary.withValues(alpha: 0.5);
          }
          return states.contains(WidgetState.selected)
              ? AppColors.canvas
              : AppColors.textSecondary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return AppColors.chromeStrong.withValues(alpha: 0.5);
          }
          return states.contains(WidgetState.selected)
              ? AppColors.gold
              : AppColors.chromeStrong;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? Colors.transparent
              : AppColors.hairline;
        }),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? AppColors.gold
              : Colors.transparent;
        }),
        checkColor: const WidgetStatePropertyAll(AppColors.canvas),
        side: const BorderSide(color: AppColors.hairline, width: 1.2),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(4)),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(44, 42)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 12),
          ),
          shape: const WidgetStatePropertyAll(stadium),
          side: const WidgetStatePropertyAll(
            BorderSide(color: AppColors.hairline),
          ),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.selected)
                ? AppColors.gold
                : Colors.transparent;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            return states.contains(WidgetState.selected)
                ? AppColors.canvas
                : AppColors.textSecondary;
          }),
          overlayColor: const WidgetStatePropertyAll(AppColors.amberSoft),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AppColors.chromeStrong,
        contentTextStyle: TextStyle(color: AppColors.textPrimary),
        actionTextColor: AppColors.gold,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
          side: BorderSide(color: AppColors.hairline),
        ),
        insetPadding: EdgeInsets.all(16),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.gold,
        linearTrackColor: AppColors.chromeStrong,
        circularTrackColor: AppColors.chromeStrong,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: AppColors.chromeStrong,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.hairline),
        ),
        textStyle: const TextStyle(
          color: AppColors.textPrimary,
          fontSize: 12,
          height: 1.3,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        waitDuration: const Duration(milliseconds: 400),
      ),
      expansionTileTheme: const ExpansionTileThemeData(
        textColor: AppColors.textPrimary,
        collapsedTextColor: AppColors.textPrimary,
        iconColor: AppColors.textSecondary,
        collapsedIconColor: AppColors.textSecondary,
        backgroundColor: Colors.transparent,
        collapsedBackgroundColor: Colors.transparent,
        tilePadding: EdgeInsets.symmetric(horizontal: 4),
        childrenPadding: EdgeInsets.fromLTRB(4, 0, 4, 10),
      ),
      popupMenuTheme: const PopupMenuThemeData(
        color: AppColors.chrome,
        surfaceTintColor: Colors.transparent,
        textStyle: TextStyle(color: AppColors.textPrimary),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
          side: BorderSide(color: AppColors.hairline),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.chromeStrong,
        selectedColor: AppColors.gold,
        disabledColor: AppColors.chromeStrong,
        side: const BorderSide(color: AppColors.hairline),
        labelStyle: const TextStyle(
          color: AppColors.textSecondary,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        secondaryLabelStyle: const TextStyle(
          color: AppColors.canvas,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
    );
  }

  static OutlineInputBorder _fieldBorder(Color color, {double width = 1}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadii.field),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  static BoxDecoration cardDecoration({double radius = AppRadii.card}) {
    return BoxDecoration(
      color: AppColors.chrome,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: AppColors.hairline),
    );
  }
}
