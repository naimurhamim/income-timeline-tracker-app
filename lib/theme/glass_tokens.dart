import 'package:flutter/material.dart';

/// Selectable visual design styles persisted per user preference.
enum AppThemeStyle {
  nordicMinimal,
  forestGlass,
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

/// Semantic color, hero gradient, and surface tokens supporting both
/// Nordic Minimal and Forest Glass theme styles.
@immutable
class GlassTokens extends ThemeExtension<GlassTokens> {
  const GlassTokens({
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

  /// Resolves the appropriate token palette for [style] and [isDark].
  static GlassTokens forStyle(AppThemeStyle style, {required bool isDark}) {
    switch (style) {
      case AppThemeStyle.nordicMinimal:
        return isDark ? nordicDark : nordicLight;
      case AppThemeStyle.forestGlass:
        return isDark ? dark : light;
    }
  }

  static const GlassTokens light = GlassTokens(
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

  static const GlassTokens nordicLight = GlassTokens(
    bg: Color(0xFFE9EEF6),
    bgGradientTop: Color(0xFFEDF2F8),
    bgGradientBottom: Color(0xFFE3EAF4),
    orbPrimary: Color(0xFFD6E2F0),
    orbAccent: Color(0xFF0E8A98),
    orbSecondary: Color(0xFFCFDCEB),
    glassFill: Color(0xFFF7F9FD),
    glassFillElevated: Color(0xFFFFFFFF),
    glassBorder: Color(0xFFD6DFED),
    glassShadow: Color(0x180B2545),
    surface: Color(0xFFFFFFFF),
    surfaceSubtle: Color(0xFFEAF0F7),
    primary: Color(0xFF0E8A98),
    onPrimary: Color(0xFFFFFFFF),
    accent: Color(0xFF0B2545),
    onAccent: Color(0xFFFFFFFF),
    primarySoft: Color(0x180E8A98),
    textPrimary: Color(0xFF0B2545),
    textSecondary: Color(0xFF5D708A),
    border: Color(0xFFD6DFED),
    success: Color(0xFF0F8B78),
    warning: Color(0xFFD97706),
    danger: Color(0xFFDC2626),
    navDockFill: Color(0xFF0B2545),
    navDockBorder: Color(0x28FFFFFF),
    navIconInactive: Color(0xB8D6E4F4),
    navIconActiveBg: Color(0xFF0E8A98),
    navIconActiveFg: Color(0xFFFFFFFF),
    isMinimal: true,
    heroGradientStart: Color(0xFF0B2545),
    heroGradientMid: Color(0xFF0F3159),
    heroGradientEnd: Color(0xFF133B66),
    heroFg: Color(0xFFFFFFFF),
    heroSubFg: Color(0xC8D6E4F4),
    heroPillBg: Color(0x24FFFFFF),
    heroInnerBg: Color(0x4506172C),
    heroInnerBorder: Color(0x2AFFFFFF),
    heroAccent: Color(0xFF1CC5D4),
  );

  static const GlassTokens nordicDark = GlassTokens(
    bg: Color(0xFF071324),
    bgGradientTop: Color(0xFF0B1C34),
    bgGradientBottom: Color(0xFF050E1C),
    orbPrimary: Color(0xFF102A4A),
    orbAccent: Color(0xFF1CC5D4),
    orbSecondary: Color(0xFF0B1E36),
    glassFill: Color(0xFF0E2038),
    glassFillElevated: Color(0xFF132A48),
    glassBorder: Color(0x26A8C8EC),
    glassShadow: Color(0x66000000),
    surface: Color(0xFF0F233E),
    surfaceSubtle: Color(0xFF163050),
    primary: Color(0xFF1CC5D4),
    onPrimary: Color(0xFF051824),
    accent: Color(0xFF1CC5D4),
    onAccent: Color(0xFF051824),
    primarySoft: Color(0x241CC5D4),
    textPrimary: Color(0xFFF1F5FB),
    textSecondary: Color(0xFF8EA7C4),
    border: Color(0x26A8C8EC),
    success: Color(0xFF2DD4BF),
    warning: Color(0xFFFBBF24),
    danger: Color(0xFFFF6B6B),
    navDockFill: Color(0xF00B1C33),
    navDockBorder: Color(0x26A8C8EC),
    navIconInactive: Color(0xFF8EA7C4),
    navIconActiveBg: Color(0xFF1CC5D4),
    navIconActiveFg: Color(0xFF051824),
    isMinimal: true,
    heroGradientStart: Color(0xFF0F2C4F),
    heroGradientMid: Color(0xFF0D3A57),
    heroGradientEnd: Color(0xFF0E5369),
    heroFg: Color(0xFFF4F8FC),
    heroSubFg: Color(0xC8C9DFF2),
    heroPillBg: Color(0x241CC5D4),
    heroInnerBg: Color(0x55061426),
    heroInnerBorder: Color(0x331CC5D4),
    heroAccent: Color(0xFF1CC5D4),
  );

  @override
  GlassTokens copyWith({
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
