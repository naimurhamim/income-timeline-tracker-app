import 'package:flutter/material.dart';

/// Selectable visual design styles persisted per user preference.
enum AppThemeStyle {
  forestGlass,
  monochrome,
  goldSilver,
}

/// Consistent spacing scale (4/8dp rhythm).
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

/// Consistent corner radii tokens matching soft glassmorphic surfaces.
abstract final class AppRadius {
  static const double sm = 10;
  static const double md = 16;
  static const double lg = 22;
  static const double xl = 28;
  static const double pill = 999;
}

/// Consistent vector icon size tokens.
abstract final class AppIconSize {
  static const double sm = 18;
  static const double md = 20;
  static const double lg = 24;
}

/// Shared layout bounds for phone, tablet, and desktop.
abstract final class AppLayout {
  static const double maxContentWidth = 720;
  static const double railBreakpoint = 720;
  static const double navClearance = 92;

  /// Reliable bottom system navigation bar inset across 3-button, 2-button,
  /// gesture navigation, and Android 15+ edge-to-edge windows.
  static double bottomSystemInset(BuildContext context) {
    final mq = MediaQuery.of(context);
    return mq.viewPadding.bottom > mq.padding.bottom
        ? mq.viewPadding.bottom
        : mq.padding.bottom;
  }

  /// Bottom clearance required by scrollable tab bodies above the floating
  /// navigation dock and Android system navigation bar.
  static double navBottomClearance(
    BuildContext context, {
    double extra = 24,
  }) {
    return navClearance + bottomSystemInset(context) + extra;
  }
}

/// Semantic color, hero gradient, and surface tokens supporting Forest Glass,
/// Black & White monochrome, and Royal Sovereign Gold & Silver theme styles.
@immutable
class GlassTokens extends ThemeExtension<GlassTokens> {
  const GlassTokens({
    required this.style,
    required this.bg,
    required this.bgGradientTop,
    required this.bgGradientBottom,
    required this.orbPrimary,
    required this.orbAccent,
    required this.orbSecondary,
    required this.glassFill,
    required this.glassFillElevated,
    required this.glassBorder,
    required this.glassShadow,
    required this.surface,
    required this.surfaceSubtle,
    required this.primary,
    required this.onPrimary,
    required this.accent,
    required this.onAccent,
    required this.primarySoft,
    required this.textPrimary,
    required this.textSecondary,
    required this.border,
    required this.success,
    required this.warning,
    required this.danger,
    required this.navDockFill,
    required this.navDockBorder,
    required this.navIconInactive,
    required this.navIconActiveBg,
    required this.navIconActiveFg,
    required this.isMinimal,
    required this.heroGradientStart,
    required this.heroGradientMid,
    required this.heroGradientEnd,
    required this.heroFg,
    required this.heroSubFg,
    required this.heroPillBg,
    required this.heroInnerBg,
    required this.heroInnerBorder,
    required this.heroAccent,
  });

  final AppThemeStyle style;
  final Color bg;
  final Color bgGradientTop;
  final Color bgGradientBottom;
  final Color orbPrimary;
  final Color orbAccent;
  final Color orbSecondary;
  final Color glassFill;
  final Color glassFillElevated;
  final Color glassBorder;
  final Color glassShadow;
  final Color surface;
  final Color surfaceSubtle;
  final Color primary;
  final Color onPrimary;
  final Color accent;
  final Color onAccent;
  final Color primarySoft;
  final Color textPrimary;
  final Color textSecondary;
  final Color border;
  final Color success;
  final Color warning;
  final Color danger;
  final Color navDockFill;
  final Color navDockBorder;
  final Color navIconInactive;
  final Color navIconActiveBg;
  final Color navIconActiveFg;
  final bool isMinimal;
  final Color heroGradientStart;
  final Color heroGradientMid;
  final Color heroGradientEnd;
  final Color heroFg;
  final Color heroSubFg;
  final Color heroPillBg;
  final Color heroInnerBg;
  final Color heroInnerBorder;
  final Color heroAccent;

  static const List<Color> monoChartLight = [
    Color(0xFF111111),
    Color(0xFF3F3F46),
    Color(0xFF6B6B73),
    Color(0xFF9A9AA2),
    Color(0xFFC4C4CC),
    Color(0xFFDCDCE2),
  ];

  static const List<Color> monoChartDark = [
    Color(0xFFFFFFFF),
    Color(0xFFD4D4D8),
    Color(0xFFA1A1AA),
    Color(0xFF71717A),
    Color(0xFF52525B),
    Color(0xFF3F3F46),
  ];

  static const List<Color> goldChartLight = [
    Color(0xFF9E7422),
    Color(0xFF4B5563),
    Color(0xFFC59632),
    Color(0xFF6B7280),
    Color(0xFFE0B85A),
    Color(0xFF9CA3AF),
  ];

  static const List<Color> goldChartDark = [
    Color(0xFFE6C26D),
    Color(0xFFD8DDE6),
    Color(0xFFC2963A),
    Color(0xFF94A3B8),
    Color(0xFFF3DC9C),
    Color(0xFF64748B),
  ];

  bool get isForestGlass => style == AppThemeStyle.forestGlass;
  bool get isMonochrome => style == AppThemeStyle.monochrome;
  bool get isGoldSilver => style == AppThemeStyle.goldSilver;

  String get appIconAsset {
    switch (style) {
      case AppThemeStyle.forestGlass:
        return 'assets/images/app_icon.png';
      case AppThemeStyle.monochrome:
        return 'assets/images/app_icon_mono.png';
      case AppThemeStyle.goldSilver:
        return 'assets/images/app_icon_gold.png';
    }
  }

  /// Resolves the appropriate token palette for [style] and [isDark].
  static GlassTokens forStyle(AppThemeStyle style, {required bool isDark}) {
    switch (style) {
      case AppThemeStyle.forestGlass:
        return isDark ? dark : light;
      case AppThemeStyle.monochrome:
        return isDark ? monoDark : monoLight;
      case AppThemeStyle.goldSilver:
        return isDark ? goldDark : goldLight;
    }
  }

  static const GlassTokens light = GlassTokens(
    style: AppThemeStyle.forestGlass,
    bg: Color(0xFFEFF3EF),
    bgGradientTop: Color(0xFFF6F9F5),
    bgGradientBottom: Color(0xFFE5EDE6),
    orbPrimary: Color(0xFF9AC9AF),
    orbAccent: Color(0xFF8BF29C),
    orbSecondary: Color(0xFFC4DFCE),
    glassFill: Color(0xEBFFFFFF),
    glassFillElevated: Color(0xFAFFFFFF),
    glassBorder: Color(0xFFDAE4DC),
    glassShadow: Color(0x1414452F),
    surface: Color(0xFFFFFFFF),
    surfaceSubtle: Color(0xFFE6EFE8),
    primary: Color(0xFF14452F),
    onPrimary: Color(0xFFFFFFFF),
    accent: Color(0xFF14452F),
    onAccent: Color(0xFFFFFFFF),
    primarySoft: Color(0x1814452F),
    textPrimary: Color(0xFF0E1D15),
    textSecondary: Color(0xFF5A6D61),
    border: Color(0xFFCEDBD1),
    success: Color(0xFF1B7A43),
    warning: Color(0xFFD97706),
    danger: Color(0xFFDC2626),
    navDockFill: Color(0xFF14452F),
    navDockBorder: Color(0x28FFFFFF),
    navIconInactive: Color(0xC2E5EFE7),
    navIconActiveBg: Color(0xFFF4F8F4),
    navIconActiveFg: Color(0xFF14452F),
    isMinimal: false,
    heroGradientStart: Color(0xFF14452F),
    heroGradientMid: Color(0xFF1D583D),
    heroGradientEnd: Color(0xFF286C4C),
    heroFg: Color(0xFFFFFFFF),
    heroSubFg: Color(0xCCFFFFFF),
    heroPillBg: Color(0x29FFFFFF),
    heroInnerBg: Color(0xFF0E3422),
    heroInnerBorder: Color(0x24FFFFFF),
    heroAccent: Color(0xFF8BF29C),
  );

  static const GlassTokens dark = GlassTokens(
    style: AppThemeStyle.forestGlass,
    bg: Color(0xFF060C09),
    bgGradientTop: Color(0xFF153E29),
    bgGradientBottom: Color(0xFF050907),
    orbPrimary: Color(0xFF1D5E3C),
    orbAccent: Color(0xFF8BF29C),
    orbSecondary: Color(0xFF123322),
    glassFill: Color(0xB80E1B14),
    glassFillElevated: Color(0xDF13241B),
    glassBorder: Color(0x24FFFFFF),
    glassShadow: Color(0x66000000),
    surface: Color(0xFF0E1B14),
    surfaceSubtle: Color(0xFF15291E),
    primary: Color(0xFF8BF29C),
    onPrimary: Color(0xFF06160C),
    accent: Color(0xFF8BF29C),
    onAccent: Color(0xFF06160C),
    primarySoft: Color(0x248BF29C),
    textPrimary: Color(0xFFF2F7F4),
    textSecondary: Color(0xFF8DA696),
    border: Color(0x1FFFFFFF),
    success: Color(0xFF6EF094),
    warning: Color(0xFFFBBF24),
    danger: Color(0xFFFF6B6B),
    navDockFill: Color(0xEB0C1711),
    navDockBorder: Color(0x24FFFFFF),
    navIconInactive: Color(0xFF8DA696),
    navIconActiveBg: Color(0xFF1B3325),
    navIconActiveFg: Color(0xFFF2F7F4),
    isMinimal: false,
    heroGradientStart: Color(0xFFB5F9AD),
    heroGradientMid: Color(0xFF82EE96),
    heroGradientEnd: Color(0xFFA2F69F),
    heroFg: Color(0xFF06160C),
    heroSubFg: Color(0xCC06160C),
    heroPillBg: Color(0x1F06160C),
    heroInnerBg: Color(0xFF0B1A12),
    heroInnerBorder: Color(0x1FFFFFFF),
    heroAccent: Color(0xFF6EF094),
  );

  static const GlassTokens monoLight = GlassTokens(
    style: AppThemeStyle.monochrome,
    bg: Color(0xFFFFFFFF),
    bgGradientTop: Color(0xFFFFFFFF),
    bgGradientBottom: Color(0xFFF7F7F8),
    orbPrimary: Color(0xFFE4E4E7),
    orbAccent: Color(0xFFD4D4D8),
    orbSecondary: Color(0xFFF4F4F5),
    glassFill: Color(0xFFF5F5F7),
    glassFillElevated: Color(0xFFFAFAFB),
    glassBorder: Color(0xFFE2E2E6),
    glassShadow: Color(0x12000000),
    surface: Color(0xFFFFFFFF),
    surfaceSubtle: Color(0xFFEDEDEF),
    primary: Color(0xFF111111),
    onPrimary: Color(0xFFFFFFFF),
    accent: Color(0xFF1F1F23),
    onAccent: Color(0xFFFFFFFF),
    primarySoft: Color(0x12000000),
    textPrimary: Color(0xFF0A0A0B),
    textSecondary: Color(0xFF6B6B73),
    border: Color(0xFFE4E4E7),
    success: Color(0xFF18181B),
    warning: Color(0xFF52525B),
    danger: Color(0xFF27272A),
    navDockFill: Color(0xFF111111),
    navDockBorder: Color(0x1FFFFFFF),
    navIconInactive: Color(0xFFA1A1AA),
    navIconActiveBg: Color(0xFFFFFFFF),
    navIconActiveFg: Color(0xFF000000),
    isMinimal: true,
    heroGradientStart: Color(0xFF18181B),
    heroGradientMid: Color(0xFF111113),
    heroGradientEnd: Color(0xFF09090B),
    heroFg: Color(0xFFFFFFFF),
    heroSubFg: Color(0xC8D4D4D8),
    heroPillBg: Color(0x24FFFFFF),
    heroInnerBg: Color(0xFF232327),
    heroInnerBorder: Color(0x26FFFFFF),
    heroAccent: Color(0xFFFFFFFF),
  );

  static const GlassTokens monoDark = GlassTokens(
    style: AppThemeStyle.monochrome,
    bg: Color(0xFF000000),
    bgGradientTop: Color(0xFF060606),
    bgGradientBottom: Color(0xFF000000),
    orbPrimary: Color(0xFF1F1F23),
    orbAccent: Color(0xFF141416),
    orbSecondary: Color(0xFF0E0E10),
    glassFill: Color(0xFF0E0E10),
    glassFillElevated: Color(0xFF161618),
    glassBorder: Color(0x26FFFFFF),
    glassShadow: Color(0x99000000),
    surface: Color(0xFF0E0E10),
    surfaceSubtle: Color(0xFF1C1C1F),
    primary: Color(0xFFFFFFFF),
    onPrimary: Color(0xFF000000),
    accent: Color(0xFFE4E4E7),
    onAccent: Color(0xFF09090B),
    primarySoft: Color(0x1FFFFFFF),
    textPrimary: Color(0xFFF5F5F7),
    textSecondary: Color(0xFF9A9AA2),
    border: Color(0x24FFFFFF),
    success: Color(0xFFE4E4E7),
    warning: Color(0xFFB4B4BC),
    danger: Color(0xFFD4D4D8),
    navDockFill: Color(0xF20D0D0F),
    navDockBorder: Color(0x2EFFFFFF),
    navIconInactive: Color(0xFF8A8A93),
    navIconActiveBg: Color(0xFFFFFFFF),
    navIconActiveFg: Color(0xFF000000),
    isMinimal: true,
    heroGradientStart: Color(0xFF18181B),
    heroGradientMid: Color(0xFF111113),
    heroGradientEnd: Color(0xFF09090B),
    heroFg: Color(0xFFFFFFFF),
    heroSubFg: Color(0xB8E4E4E7),
    heroPillBg: Color(0x1FFFFFFF),
    heroInnerBg: Color(0xFF060607),
    heroInnerBorder: Color(0x26FFFFFF),
    heroAccent: Color(0xFFFFFFFF),
  );

  static const GlassTokens goldLight = GlassTokens(
    style: AppThemeStyle.goldSilver,
    bg: Color(0xFFF5F3EC),
    bgGradientTop: Color(0xFFFAF8F3),
    bgGradientBottom: Color(0xFFF1EFEA),
    orbPrimary: Color(0xFFE6D5B0),
    orbAccent: Color(0xFFD8DDE6),
    orbSecondary: Color(0xFFEAE5D8),
    glassFill: Color(0xFFFDFCF9),
    glassFillElevated: Color(0xFFFFFFFF),
    glassBorder: Color(0xFFD2CAB9),
    glassShadow: Color(0x16523C10),
    surface: Color(0xFFFFFFFF),
    surfaceSubtle: Color(0xFFEFECE3),
    primary: Color(0xFF9E7422),
    onPrimary: Color(0xFFFFFFFF),
    accent: Color(0xFF6B7280),
    onAccent: Color(0xFFFFFFFF),
    primarySoft: Color(0x1F9E7422),
    textPrimary: Color(0xFF1A1710),
    textSecondary: Color(0xFF6B6559),
    border: Color(0xFFDDD8CD),
    success: Color(0xFF8B651D),
    warning: Color(0xFFB57D22),
    danger: Color(0xFFC24641),
    navDockFill: Color(0xF51B1812),
    navDockBorder: Color(0x47E6C26D),
    navIconInactive: Color(0xFFABA496),
    navIconActiveBg: Color(0xFFE6C26D),
    navIconActiveFg: Color(0xFF141006),
    isMinimal: false,
    heroGradientStart: Color(0xFFCFA64C),
    heroGradientMid: Color(0xFFAE822C),
    heroGradientEnd: Color(0xFF87611B),
    heroFg: Color(0xFFFFFFFF),
    heroSubFg: Color(0xDBFFFFFF),
    heroPillBg: Color(0x33FFFFFF),
    heroInnerBg: Color(0xED141008),
    heroInnerBorder: Color(0x3DFFE8AE),
    heroAccent: Color(0xFFFFE59D),
  );

  static const GlassTokens goldDark = GlassTokens(
    style: AppThemeStyle.goldSilver,
    bg: Color(0xFF0A0907),
    bgGradientTop: Color(0xFF14110C),
    bgGradientBottom: Color(0xFF070605),
    orbPrimary: Color(0xFF3A2D15),
    orbAccent: Color(0xFF2B2F38),
    orbSecondary: Color(0xFF241D11),
    glassFill: Color(0xFF161411),
    glassFillElevated: Color(0xFF1D1A15),
    glassBorder: Color(0x47E0B966),
    glassShadow: Color(0x88000000),
    surface: Color(0xFF161411),
    surfaceSubtle: Color(0xFF211E18),
    primary: Color(0xFFE6C26D),
    onPrimary: Color(0xFF141006),
    accent: Color(0xFFD8DDE6),
    onAccent: Color(0xFF111318),
    primarySoft: Color(0x29E6C26D),
    textPrimary: Color(0xFFF7F4EC),
    textSecondary: Color(0xFFB3AC9E),
    border: Color(0x26D8DBE2),
    success: Color(0xFFE6C26D),
    warning: Color(0xFFD9A74A),
    danger: Color(0xFFE38D83),
    navDockFill: Color(0xF214120E),
    navDockBorder: Color(0x42E6C26D),
    navIconInactive: Color(0xFFA8A295),
    navIconActiveBg: Color(0xFFE6C26D),
    navIconActiveFg: Color(0xFF141006),
    isMinimal: false,
    heroGradientStart: Color(0xFFDFBF72),
    heroGradientMid: Color(0xFFBE9540),
    heroGradientEnd: Color(0xFF8F6B24),
    heroFg: Color(0xFF141006),
    heroSubFg: Color(0xC7141006),
    heroPillBg: Color(0x2E141006),
    heroInnerBg: Color(0xEB120F0A),
    heroInnerBorder: Color(0x42FFE8AE),
    heroAccent: Color(0xFFFFE596),
  );

  @override
  GlassTokens copyWith({
    AppThemeStyle? style,
    Color? bg,
    Color? bgGradientTop,
    Color? bgGradientBottom,
    Color? orbPrimary,
    Color? orbAccent,
    Color? orbSecondary,
    Color? glassFill,
    Color? glassFillElevated,
    Color? glassBorder,
    Color? glassShadow,
    Color? surface,
    Color? surfaceSubtle,
    Color? primary,
    Color? onPrimary,
    Color? accent,
    Color? onAccent,
    Color? primarySoft,
    Color? textPrimary,
    Color? textSecondary,
    Color? border,
    Color? success,
    Color? warning,
    Color? danger,
    Color? navDockFill,
    Color? navDockBorder,
    Color? navIconInactive,
    Color? navIconActiveBg,
    Color? navIconActiveFg,
    bool? isMinimal,
    Color? heroGradientStart,
    Color? heroGradientMid,
    Color? heroGradientEnd,
    Color? heroFg,
    Color? heroSubFg,
    Color? heroPillBg,
    Color? heroInnerBg,
    Color? heroInnerBorder,
    Color? heroAccent,
  }) {
    return GlassTokens(
      style: style ?? this.style,
      bg: bg ?? this.bg,
      bgGradientTop: bgGradientTop ?? this.bgGradientTop,
      bgGradientBottom: bgGradientBottom ?? this.bgGradientBottom,
      orbPrimary: orbPrimary ?? this.orbPrimary,
      orbAccent: orbAccent ?? this.orbAccent,
      orbSecondary: orbSecondary ?? this.orbSecondary,
      glassFill: glassFill ?? this.glassFill,
      glassFillElevated: glassFillElevated ?? this.glassFillElevated,
      glassBorder: glassBorder ?? this.glassBorder,
      glassShadow: glassShadow ?? this.glassShadow,
      surface: surface ?? this.surface,
      surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
      primary: primary ?? this.primary,
      onPrimary: onPrimary ?? this.onPrimary,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      primarySoft: primarySoft ?? this.primarySoft,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      border: border ?? this.border,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      navDockFill: navDockFill ?? this.navDockFill,
      navDockBorder: navDockBorder ?? this.navDockBorder,
      navIconInactive: navIconInactive ?? this.navIconInactive,
      navIconActiveBg: navIconActiveBg ?? this.navIconActiveBg,
      navIconActiveFg: navIconActiveFg ?? this.navIconActiveFg,
      isMinimal: isMinimal ?? this.isMinimal,
      heroGradientStart: heroGradientStart ?? this.heroGradientStart,
      heroGradientMid: heroGradientMid ?? this.heroGradientMid,
      heroGradientEnd: heroGradientEnd ?? this.heroGradientEnd,
      heroFg: heroFg ?? this.heroFg,
      heroSubFg: heroSubFg ?? this.heroSubFg,
      heroPillBg: heroPillBg ?? this.heroPillBg,
      heroInnerBg: heroInnerBg ?? this.heroInnerBg,
      heroInnerBorder: heroInnerBorder ?? this.heroInnerBorder,
      heroAccent: heroAccent ?? this.heroAccent,
    );
  }

  @override
  GlassTokens lerp(ThemeExtension<GlassTokens>? other, double t) {
    if (other is! GlassTokens) return this;
    return GlassTokens(
      style: t < 0.5 ? style : other.style,
      bg: Color.lerp(bg, other.bg, t)!,
      bgGradientTop: Color.lerp(bgGradientTop, other.bgGradientTop, t)!,
      bgGradientBottom:
          Color.lerp(bgGradientBottom, other.bgGradientBottom, t)!,
      orbPrimary: Color.lerp(orbPrimary, other.orbPrimary, t)!,
      orbAccent: Color.lerp(orbAccent, other.orbAccent, t)!,
      orbSecondary: Color.lerp(orbSecondary, other.orbSecondary, t)!,
      glassFill: Color.lerp(glassFill, other.glassFill, t)!,
      glassFillElevated:
          Color.lerp(glassFillElevated, other.glassFillElevated, t)!,
      glassBorder: Color.lerp(glassBorder, other.glassBorder, t)!,
      glassShadow: Color.lerp(glassShadow, other.glassShadow, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceSubtle: Color.lerp(surfaceSubtle, other.surfaceSubtle, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      border: Color.lerp(border, other.border, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      navDockFill: Color.lerp(navDockFill, other.navDockFill, t)!,
      navDockBorder: Color.lerp(navDockBorder, other.navDockBorder, t)!,
      navIconInactive:
          Color.lerp(navIconInactive, other.navIconInactive, t)!,
      navIconActiveBg:
          Color.lerp(navIconActiveBg, other.navIconActiveBg, t)!,
      navIconActiveFg:
          Color.lerp(navIconActiveFg, other.navIconActiveFg, t)!,
      isMinimal: t < 0.5 ? isMinimal : other.isMinimal,
      heroGradientStart:
          Color.lerp(heroGradientStart, other.heroGradientStart, t)!,
      heroGradientMid: Color.lerp(heroGradientMid, other.heroGradientMid, t)!,
      heroGradientEnd: Color.lerp(heroGradientEnd, other.heroGradientEnd, t)!,
      heroFg: Color.lerp(heroFg, other.heroFg, t)!,
      heroSubFg: Color.lerp(heroSubFg, other.heroSubFg, t)!,
      heroPillBg: Color.lerp(heroPillBg, other.heroPillBg, t)!,
      heroInnerBg: Color.lerp(heroInnerBg, other.heroInnerBg, t)!,
      heroInnerBorder: Color.lerp(heroInnerBorder, other.heroInnerBorder, t)!,
      heroAccent: Color.lerp(heroAccent, other.heroAccent, t)!,
    );
  }
}

/// Shorthand accessor for H-AssetFlow glassmorphism tokens.
extension GlassTokensContext on BuildContext {
  GlassTokens get glass =>
      Theme.of(this).extension<GlassTokens>() ?? GlassTokens.light;
}
