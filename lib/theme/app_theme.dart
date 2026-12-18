import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'glass_tokens.dart';

class AppTheme {
  static const List<String> _fontFallback = [
    'Noto Sans Bengali',
    'Nirmala UI',
    'sans-serif',
  ];

  /// Resolves a Space Grotesk [TextStyle] with explicit weight family,
  /// tabular figures, and Bengali/system fallbacks.
  static TextStyle font({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    double? letterSpacing,
    double? height,
    TextDecoration? decoration,
    Color? decorationColor,
    List<FontFeature>? fontFeatures,
  }) {
    final baseStyle = GoogleFonts.spaceGrotesk(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
      decoration: decoration,
      decorationColor: decorationColor,
      fontFeatures: fontFeatures ?? const [FontFeature.tabularFigures()],
    );
    return baseStyle.copyWith(
      fontFamilyFallback: [
        ...?baseStyle.fontFamilyFallback,
        ..._fontFallback,
      ],
    );
  }

  /// Preloads primary Space Grotesk font weights so dialogs, popups, and
  /// badges render immediately without fallback flashes.
  static Future<void> preloadFonts() async {
    try {
      for (final weight in const [
        FontWeight.w400,
        FontWeight.w500,
        FontWeight.w600,
        FontWeight.w700,
      ]) {
        GoogleFonts.spaceGrotesk(fontWeight: weight);
      }
      await GoogleFonts.pendingFonts();
    } catch (_) {}
  }

  static TextStyle _spaceStyle(
    double size,
    FontWeight weight,
    Color color, {
    double? letterSpacing,
    double? height,
  }) {
    return font(
      fontSize: size,
      fontWeight: weight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
    );
  }

  static TextTheme _buildTextTheme(TextTheme base, {required GlassTokens g}) {
    final primaryColor = g.textPrimary;
    final secondaryColor = g.textSecondary;

    return GoogleFonts.spaceGroteskTextTheme(base).copyWith(
      displayLarge: _spaceStyle(32, FontWeight.w800, primaryColor, letterSpacing: -0.5),
      displayMedium: _spaceStyle(28, FontWeight.w700, primaryColor, letterSpacing: -0.3),
      displaySmall: _spaceStyle(26, FontWeight.w700, primaryColor),
      headlineLarge: _spaceStyle(24, FontWeight.w700, primaryColor),
      headlineMedium: _spaceStyle(20, FontWeight.w600, primaryColor),
      headlineSmall: _spaceStyle(22, FontWeight.w700, primaryColor),
      titleLarge: _spaceStyle(18, FontWeight.w600, primaryColor),
      titleMedium: _spaceStyle(16, FontWeight.w500, primaryColor),
      titleSmall: _spaceStyle(14, FontWeight.w600, primaryColor),
      bodyLarge: _spaceStyle(16, FontWeight.w400, primaryColor),
      bodyMedium: _spaceStyle(14, FontWeight.w400, secondaryColor),
      bodySmall: _spaceStyle(12, FontWeight.w400, secondaryColor),
      labelLarge: _spaceStyle(14, FontWeight.w600, primaryColor),
      labelMedium: _spaceStyle(12, FontWeight.w500, secondaryColor),
      labelSmall: _spaceStyle(11, FontWeight.w500, secondaryColor),
    );
  }

  /// Builds a complete Material 3 [ThemeData] for [style] and [isDark].
  static ThemeData themeFor({
    required AppThemeStyle style,
    required bool isDark,
  }) {
    final g = GlassTokens.forStyle(style, isDark: isDark);
    final defaultFont = GoogleFonts.spaceGrotesk();
    final mergedFallback = [
      ...?defaultFont.fontFamilyFallback,
      ..._fontFallback,
    ];
    final base = ThemeData(
      useMaterial3: true,
      brightness: isDark ? Brightness.dark : Brightness.light,
      scaffoldBackgroundColor: g.bg,
      primaryColor: g.primary,
      fontFamily: defaultFont.fontFamily,
      fontFamilyFallback: mergedFallback,
      colorScheme: isDark
          ? ColorScheme.dark(
              primary: g.primary,
              secondary: g.accent,
              tertiary: g.heroAccent,
              surface: g.surface,
              onPrimary: g.onPrimary,
              onSecondary: g.onAccent,
              onSurface: g.textPrimary,
            )
          : ColorScheme.light(
              primary: g.primary,
              secondary: g.accent,
              tertiary: g.heroAccent,
              surface: g.surface,
              onPrimary: g.onPrimary,
              onSecondary: g.onAccent,
              onSurface: g.textPrimary,
            ),
    );
    final textTheme = _buildTextTheme(base.textTheme, g: g);
    final inputRadius = g.isMinimal ? AppRadius.md : 16.0;

    return base.copyWith(
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      extensions: [g],
      cardTheme: CardThemeData(
        color: g.glassFill,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: g.glassBorder, width: 1),
        ),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      ),
      dividerTheme: DividerThemeData(
        color: g.border,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: g.glassFillElevated,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(inputRadius),
          borderSide: BorderSide(color: g.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(inputRadius),
          borderSide: BorderSide(color: g.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(inputRadius),
          borderSide: BorderSide(color: g.primary, width: 2),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: g.primary,
          foregroundColor: g.onPrimary,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 15),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(inputRadius),
          ),
          textStyle: _spaceStyle(15, FontWeight.w600, g.onPrimary),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: g.primary,
          foregroundColor: g.onPrimary,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          textStyle: _spaceStyle(14, FontWeight.w600, g.onPrimary),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: g.glassFill,
          foregroundColor: g.textPrimary,
          side: BorderSide(color: g.glassBorder),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          textStyle: _spaceStyle(14, FontWeight.w600, g.textPrimary),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: g.primary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          textStyle: _spaceStyle(14, FontWeight.w600, g.primary),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: g.primary,
        foregroundColor: g.onPrimary,
        elevation: 4,
        shape: const CircleBorder(),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: g.surface,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: _spaceStyle(18, FontWeight.w700, g.textPrimary),
        contentTextStyle: _spaceStyle(
          14,
          FontWeight.w400,
          g.textSecondary,
          height: 1.4,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: g.glassBorder),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: g.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: g.glassBorder),
        ),
        textStyle: _spaceStyle(14, FontWeight.w600, g.textPrimary),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: g.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: g.glassBorder),
        ),
        headerBackgroundColor: g.primarySoft,
        headerForegroundColor: g.textPrimary,
        headerHeadlineStyle: _spaceStyle(24, FontWeight.w700, g.textPrimary),
        headerHelpStyle: _spaceStyle(12, FontWeight.w600, g.textSecondary),
        weekdayStyle: _spaceStyle(12, FontWeight.w600, g.textSecondary),
        dayStyle: _spaceStyle(13.5, FontWeight.w500, g.textPrimary),
        yearStyle: _spaceStyle(14, FontWeight.w600, g.textPrimary),
        dividerColor: g.border,
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: g.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: g.glassBorder),
        ),
        dialBackgroundColor: g.surfaceSubtle,
        dialHandColor: g.primary,
        dialTextColor: WidgetStateColor.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? g.onPrimary : g.textPrimary,
        ),
        hourMinuteColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? g.primarySoft
              : g.surfaceSubtle,
        ),
        hourMinuteTextColor: WidgetStateColor.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? g.primary : g.textPrimary,
        ),
        hourMinuteTextStyle: _spaceStyle(38, FontWeight.w700, g.textPrimary),
        dayPeriodColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? g.primary
              : g.surfaceSubtle,
        ),
        dayPeriodTextColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? g.onPrimary
              : g.textSecondary,
        ),
        dayPeriodBorderSide: BorderSide(color: g.border),
        dayPeriodTextStyle: _spaceStyle(13, FontWeight.w700, g.textPrimary),
        helpTextStyle: _spaceStyle(12, FontWeight.w700, g.textSecondary),
        dialTextStyle: _spaceStyle(14, FontWeight.w600, g.textPrimary),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return g.primarySoft;
            return g.surfaceSubtle;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return g.primary;
            return g.textPrimary;
          }),
          side: WidgetStatePropertyAll(BorderSide(color: g.border)),
          textStyle: WidgetStatePropertyAll(
            _spaceStyle(13, FontWeight.w600, g.textPrimary),
          ),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: isDark ? g.surfaceSubtle : g.textPrimary,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: isDark ? g.textPrimary : g.surface,
        ),
        behavior: SnackBarBehavior.floating,
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: g.surface,
        selectedItemColor: g.primary,
        unselectedItemColor: g.textSecondary,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
      iconTheme: IconThemeData(color: g.textPrimary),
      listTileTheme: ListTileThemeData(
        iconColor: g.textPrimary,
        textColor: g.textPrimary,
        titleTextStyle: _spaceStyle(14.5, FontWeight.w600, g.textPrimary),
        subtitleTextStyle: _spaceStyle(12.5, FontWeight.w400, g.textSecondary),
        leadingAndTrailingTextStyle:
            _spaceStyle(14, FontWeight.w600, g.textPrimary),
      ),
    );
  }

  static ThemeData lightTheme = themeFor(
    style: AppThemeStyle.forestGlass,
    isDark: false,
  );

  static ThemeData darkTheme = themeFor(
    style: AppThemeStyle.forestGlass,
    isDark: true,
  );
}
