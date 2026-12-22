import 'package:flutter/material.dart';
import '../theme/glass_tokens.dart';

enum AppToastType { info, success, error }

class AppToast {
  static OverlayEntry? _activeEntry;

  static void dismissCurrent() {
    final current = _activeEntry;
    _activeEntry = null;
    if (current != null && current.mounted) {
      current.remove();
    }
  }
}

void showAppToast(
  BuildContext context,
  String message, {
  AppToastType type = AppToastType.info,
  Duration duration = const Duration(milliseconds: 2800),
  OverlayState? overlay,
}) {
  final targetOverlay = overlay ?? Overlay.maybeOf(context, rootOverlay: true);
  if (targetOverlay == null || !targetOverlay.mounted) return;

  final effectiveCtx = context.mounted ? context : targetOverlay.context;
  final g = effectiveCtx.glass;
  final textTheme = Theme.of(effectiveCtx).textTheme;
  final isDark = Theme.of(effectiveCtx).brightness == Brightness.dark;
  final topInset = MediaQuery.maybeViewPaddingOf(effectiveCtx)?.top ??
      MediaQuery.viewPaddingOf(targetOverlay.context).top;

  AppToast.dismissCurrent();

  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _TopToastWidget(
      message: message,
      type: type,
      duration: duration,
      topInset: topInset,
      glass: g,
      textTheme: textTheme,
      isDark: isDark,
      onDismissed: () {
        if (AppToast._activeEntry == entry) {
          AppToast._activeEntry = null;
        }
        if (entry.mounted) {
          entry.remove();
        }
      },
    ),
  );

  AppToast._activeEntry = entry;
  targetOverlay.insert(entry);
}

class _TopToastWidget extends StatefulWidget {
  final String message;
  final AppToastType type;
  final Duration duration;
  final double topInset;
  final GlassTokens glass;
  final TextTheme textTheme;
  final bool isDark;
  final VoidCallback onDismissed;

  const _TopToastWidget({
    required this.message,
    required this.type,
    required this.duration,
    required this.topInset,
    required this.glass,
    required this.textTheme,
    required this.isDark,
    required this.onDismissed,
  });

  @override
  State<_TopToastWidget> createState() => _TopToastWidgetState();
}

class _TopToastWidgetState extends State<_TopToastWidget>
    with TickerProviderStateMixin {
  late final AnimationController _morphController;
  late final AnimationController _progressController;

  late final Animation<double> _dropFade;
  late final Animation<Offset> _dropSlide;
  late final Animation<double> _pillScale;
  late final Animation<double> _iconPop;
  late final Animation<double> _expandWidth;
  late final Animation<double> _labelOpacity;

  bool _isDismissing = false;

  @override
  void initState() {
    super.initState();

    _morphController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 440),
      reverseDuration: const Duration(milliseconds: 220),
    );

    _dropFade = CurvedAnimation(
      parent: _morphController,
      curve: const Interval(0.0, 0.35, curve: Curves.easeOut),
      reverseCurve: Curves.easeIn,
    );

    _dropSlide = Tween<Offset>(
      begin: const Offset(0, -0.55),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _morphController,
        curve: const Interval(0.0, 0.5, curve: Curves.easeOutCubic),
        reverseCurve: Curves.easeInCubic,
      ),
    );

    _pillScale = Tween<double>(begin: 0.72, end: 1.0).animate(
      CurvedAnimation(
        parent: _morphController,
        curve: const Interval(0.0, 0.48, curve: Curves.easeOutBack),
        reverseCurve: Curves.easeIn,
      ),
    );

    _iconPop = Tween<double>(begin: 0.35, end: 1.0).animate(
      CurvedAnimation(
        parent: _morphController,
        curve: const Interval(0.08, 0.58, curve: Curves.easeOutBack),
        reverseCurve: Curves.easeIn,
      ),
    );

    _expandWidth = CurvedAnimation(
      parent: _morphController,
      curve: const Interval(0.16, 0.92, curve: Curves.easeOutCubic),
      reverseCurve: Curves.easeInCubic,
    );

    _labelOpacity = CurvedAnimation(
      parent: _morphController,
      curve: const Interval(0.28, 1.0, curve: Curves.easeOut),
      reverseCurve: Curves.easeIn,
    );

    _progressController = AnimationController(
      vsync: this,
      duration: widget.duration,
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          _dismiss();
        }
      });

    _morphController.forward();
    _progressController.forward();
  }

  @override
  void dispose() {
    _progressController.dispose();
    _morphController.dispose();
    super.dispose();
  }

  Future<void> _dismiss() async {
    if (_isDismissing) return;
    _isDismissing = true;
    if (_progressController.isAnimating) {
      _progressController.stop();
    }
    try {
      await _morphController.reverse();
    } catch (_) {
      // Ignore if unmounted mid-reverse.
    }
    if (mounted) {
      widget.onDismissed();
    }
  }

  void _finishImmediate() {
    if (_isDismissing) return;
    _isDismissing = true;
    _progressController.stop();
    widget.onDismissed();
  }

  IconData _resolveIcon() {
    switch (widget.type) {
      case AppToastType.success:
        return Icons.check_rounded;
      case AppToastType.error:
        return Icons.error_outline_rounded;
      case AppToastType.info:
        return Icons.info_outline_rounded;
    }
  }

  _ToastPalette _resolvePalette() {
    final g = widget.glass;
    if (g.isMinimal) {
      // Strict 100% black/white/gray palette for Black & White theme.
      if (widget.isDark) {
        return const _ToastPalette(
          background: Color(0xFFF4F4F4),
          border: Color(0xFFD0D0D0),
          text: Color(0xFF111111),
          badgeBg: Color(0xFF111111),
          badgeIcon: Color(0xFFF4F4F4),
          progressFill: Color(0xFF111111),
          progressTrack: Color(0x22111111),
          shadow: Color(0x55000000),
        );
      }
      return const _ToastPalette(
        background: Color(0xFF111111),
        border: Color(0xFF2D2D2D),
        text: Color(0xFFFFFFFF),
        badgeBg: Color(0xFFFFFFFF),
        badgeIcon: Color(0xFF111111),
        progressFill: Color(0xFFFFFFFF),
        progressTrack: Color(0x2EFFFFFF),
        shadow: Color(0x38000000),
      );
    }

    if (g.isGoldSilver) {
      final Color goldAccent;
      switch (widget.type) {
        case AppToastType.success:
          goldAccent = const Color(0xFFE6C26D);
          break;
        case AppToastType.error:
          goldAccent = const Color(0xFFE38D83);
          break;
        case AppToastType.info:
          goldAccent = const Color(0xFFD8DDE6);
          break;
      }
      final bg = widget.isDark
          ? const Color(0xFF18140E)
          : const Color(0xFF19150F);
      return _ToastPalette(
        background: bg,
        border: goldAccent.withValues(alpha: 0.44),
        text: const Color(0xFFFAF6EB),
        badgeBg: goldAccent,
        badgeIcon: const Color(0xFF141006),
        progressFill: goldAccent,
        progressTrack: goldAccent.withValues(alpha: 0.2),
        shadow: const Color(0x55000000),
      );
    }

    final Color accent;
    switch (widget.type) {
      case AppToastType.success:
        accent = g.success;
        break;
      case AppToastType.error:
        accent = g.danger;
        break;
      case AppToastType.info:
        accent = g.primary;
        break;
    }

    final Color bg;
    if (widget.type == AppToastType.error) {
      bg = widget.isDark ? const Color(0xFF281316) : const Color(0xFF2B1316);
    } else {
      bg = widget.isDark ? const Color(0xFF12231C) : const Color(0xFF0E241C);
    }

    return _ToastPalette(
      background: bg,
      border: accent.withValues(alpha: 0.34),
      text: const Color(0xFFF4FAF6),
      badgeBg: accent,
      badgeIcon: accent.computeLuminance() > 0.55
          ? const Color(0xFF0D1B15)
          : const Color(0xFFFFFFFF),
      progressFill: accent,
      progressTrack: accent.withValues(alpha: 0.2),
      shadow: Colors.black.withValues(alpha: widget.isDark ? 0.48 : 0.26),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = _resolvePalette();
    final topPos = widget.topInset + 36;

    return Positioned(
      top: topPos,
      left: 16,
      right: 16,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Dismissible(
            key: const ValueKey('app_top_toast_dismissible'),
            direction: DismissDirection.up,
            onDismissed: (_) => _finishImmediate(),
            child: GestureDetector(
              onTap: _dismiss,
              child: SlideTransition(
                position: _dropSlide,
                child: FadeTransition(
                  opacity: _dropFade,
                  child: ScaleTransition(
                    scale: _pillScale,
                    child: Material(
                      color: Colors.transparent,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: [
                            BoxShadow(
                              color: palette.shadow,
                              blurRadius: 20,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(22),
                          child: Container(
                            key: const Key('app_top_toast'),
                            decoration: BoxDecoration(
                              color: palette.background,
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(color: palette.border),
                            ),
                            child: Stack(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    10,
                                    9,
                                    16,
                                    11,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      ScaleTransition(
                                        scale: _iconPop,
                                        child: Container(
                                          width: 26,
                                          height: 26,
                                          decoration: BoxDecoration(
                                            color: palette.badgeBg,
                                            shape: BoxShape.circle,
                                          ),
                                          alignment: Alignment.center,
                                          child: Icon(
                                            _resolveIcon(),
                                            size: 15,
                                            color: palette.badgeIcon,
                                          ),
                                        ),
                                      ),
                                      Flexible(
                                        child: SizeTransition(
                                          sizeFactor: _expandWidth,
                                          axis: Axis.horizontal,
                                          axisAlignment: -1.0,
                                          child: FadeTransition(
                                            opacity: _labelOpacity,
                                            child: Padding(
                                              padding: const EdgeInsets.only(
                                                left: 10,
                                              ),
                                              child: ConstrainedBox(
                                                constraints:
                                                    const BoxConstraints(
                                                  maxWidth: 310,
                                                ),
                                                child: Text(
                                                  widget.message,
                                                  maxLines: 3,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: widget
                                                      .textTheme.bodyMedium
                                                      ?.copyWith(
                                                    color: palette.text,
                                                    fontWeight: FontWeight.w600,
                                                    height: 1.25,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  bottom: 0,
                                  child: SizedBox(
                                    height: 2.2,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: palette.progressTrack,
                                      ),
                                      child: AnimatedBuilder(
                                        animation: _progressController,
                                        builder: (context, _) {
                                          final remaining =
                                              (1.0 - _progressController.value)
                                                  .clamp(0.0, 1.0);
                                          return FractionallySizedBox(
                                            alignment: Alignment.centerLeft,
                                            widthFactor: remaining,
                                            child: Container(
                                              key: const Key(
                                                'app_toast_progress',
                                              ),
                                              color: palette.progressFill,
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ToastPalette {
  final Color background;
  final Color border;
  final Color text;
  final Color badgeBg;
  final Color badgeIcon;
  final Color progressFill;
  final Color progressTrack;
  final Color shadow;

  const _ToastPalette({
    required this.background,
    required this.border,
    required this.text,
    required this.badgeBg,
    required this.badgeIcon,
    required this.progressFill,
    required this.progressTrack,
    required this.shadow,
  });
}
