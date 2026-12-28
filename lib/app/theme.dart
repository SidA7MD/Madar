import 'package:flutter/material.dart';

/// Design tokens from the build documentation.
abstract final class AppColors {
  static const night = Color(0xFF0D1420);
  static const sand = Color(0xFFF4EEE2);
  static const gold = Color(0xFFE9B763);
  static const ink = Color(0xFF172033);
  static const card = Color(0xFFFFFBF3);

  static const mutedLight = Color(0xFF5B6274);
  static const mutedDark = Color(0xFF9DA9BF);
  static const borderLight = Color(0xFFE3D9C6);
  static const borderDark = Color(0xFF27334A);

  static const danger = Color(0xFFB3261E);
}

/// Icon colour for each fixed prayer, keyed by its id (1-6); custom times use [custom].
abstract final class PrayerColors {
  static const fajr = Color(0xFF4B4F93);
  static const shuruq = Color(0xFFA8561C);
  static const dhuhr = Color(0xFF1F6F9C);
  static const asr = Color(0xFF8F5420);
  static const maghrib = Color(0xFF96304F);
  static const isha = Color(0xFF2C3A78);
  static const custom = Color(0xFF1F6B5F);

  static Color forId(int id) => switch (id) {
        1 => fajr,
        2 => shuruq,
        3 => dhuhr,
        4 => asr,
        5 => maghrib,
        6 => isha,
        _ => custom,
      };
}

/// Spacing in steps of 4.
abstract final class Space {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

abstract final class Radii {
  static const sheet = 28.0;
  static const row = 20.0;
  static const chip = 14.0;
}

abstract final class Motion {
  static const fast = Duration(milliseconds: 200);
  static const normal = Duration(milliseconds: 250);
  static const slow = Duration(milliseconds: 300);
}

const _ui = 'ReadexPro';
const adhkarFont = 'Amiri';

/// Readex Pro is a variable font: set the `wght` axis as well as [FontWeight].
TextStyle readex(double size, FontWeight weight, {Color? color, double? height}) {
  return TextStyle(
    fontFamily: _ui,
    fontSize: size,
    fontWeight: weight,
    fontVariations: [FontVariation('wght', weight.value.toDouble())],
    color: color,
    height: height,
  );
}

abstract final class AppText {
  static TextStyle title({Color color = AppColors.ink}) =>
      readex(22, FontWeight.w600, color: color);
  static TextStyle body({Color color = AppColors.ink}) =>
      readex(16, FontWeight.w500, color: color);
  static TextStyle caption({Color color = AppColors.mutedLight}) =>
      readex(12, FontWeight.w400, color: color);
  static TextStyle countdown({Color color = AppColors.sand}) =>
      readex(60, FontWeight.w300, color: color, height: 1.1)
          .copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
  static TextStyle time({Color color = AppColors.ink, double size = 16}) =>
      readex(size, FontWeight.w500, color: color)
          .copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
}

abstract final class AppTheme {
  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.gold,
      brightness: Brightness.light,
    ).copyWith(
      primary: AppColors.ink,
      onPrimary: AppColors.sand,
      secondary: AppColors.gold,
      onSecondary: AppColors.ink,
      surface: AppColors.sand,
      onSurface: AppColors.ink,
      surfaceContainerHighest: AppColors.card,
      outline: AppColors.borderLight,
      error: AppColors.danger,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: _ui,
      scaffoldBackgroundColor: AppColors.night,
      splashFactory: InkSparkle.splashFactory,
    );

    return base.copyWith(
      textTheme: base.textTheme.copyWith(
        titleLarge: AppText.title(),
        bodyLarge: AppText.body(),
        bodyMedium: readex(14, FontWeight.w400, color: AppColors.ink),
        labelLarge: readex(14, FontWeight.w600, color: AppColors.ink),
        bodySmall: AppText.caption(),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.sand,
        indicatorColor: AppColors.gold,
        surfaceTintColor: Colors.transparent,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => readex(
            12,
            s.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w400,
            color: s.contains(WidgetState.selected)
                ? AppColors.ink
                : AppColors.mutedLight,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            color: s.contains(WidgetState.selected)
                ? AppColors.ink
                : AppColors.mutedLight,
          ),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? AppColors.ink : AppColors.card,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? AppColors.gold
              : AppColors.borderLight,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.gold,
          foregroundColor: AppColors.ink,
          minimumSize: const Size(44, 48),
          textStyle: readex(16, FontWeight.w600),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Radii.chip),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.ink,
          minimumSize: const Size(44, 44),
          textStyle: readex(14, FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        hintStyle: readex(16, FontWeight.w400, color: AppColors.mutedLight.withValues(alpha: 0.6)),
        fillColor: AppColors.card,
        contentPadding: const EdgeInsetsDirectional.symmetric(
          horizontal: Space.lg,
          vertical: Space.md,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.chip),
          borderSide: const BorderSide(color: AppColors.borderLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.chip),
          borderSide: const BorderSide(color: AppColors.borderLight),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.chip),
          borderSide: const BorderSide(color: AppColors.ink, width: 1.5),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.sand,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: AppColors.borderLight,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.sheet)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.ink,
        contentTextStyle: readex(14, FontWeight.w500, color: AppColors.sand),
      ),
    );
  }
}
