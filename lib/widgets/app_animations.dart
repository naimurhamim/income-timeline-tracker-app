import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/glass_tokens.dart';
import 'glass_surface.dart';

/// Captures a mounted widget's screen-space [Rect] for anchored animations.
Rect? rectFromKey(GlobalKey key) {
  final ctx = key.currentContext;
  if (ctx == null) return null;
  final render = ctx.findRenderObject();
  if (render is! RenderBox || !render.hasSize) return null;
  final offset = render.localToGlobal(Offset.zero);
  return offset & render.size;
}

/// Computes the expanding circular clip radius from [originRect]'s center to
/// cover all four corners of [screenSize].
@visibleForTesting
double computeCircularRevealRadius({
  required Size screenSize,
  required Rect originRect,
  required double progress,
}) {
  final startRadius = originRect.shortestSide / 2;
  final cx = originRect.center.dx;
  final cy = originRect.center.dy;
  final maxDx = math.max(cx.abs(), (screenSize.width - cx).abs());
  final maxDy = math.max(cy.abs(), (screenSize.height - cy).abs());
  final maxRadius = math.max(startRadius, _hypot(maxDx, maxDy));
  return ui.lerpDouble(startRadius, maxRadius, progress.clamp(0.0, 1.0))!;
}

double _hypot(double x, double y) => math.sqrt(x * x + y * y);

/// Circular Ripple Bloom expand / minimize route originating from [originRect].
class BubbleRevealPageRoute<T> extends PageRouteBuilder<T> {
  final Rect? originRect;
  final Color? bubbleColor;
  final IconData? originIcon;
  final Color? originIconColor;
  final double originIconEndTurns;

  BubbleRevealPageRoute({
    required WidgetBuilder builder,
    this.originRect,
    this.bubbleColor,
    this.originIcon,
    this.originIconColor,
    this.originIconEndTurns = 0.375,
    super.transitionDuration = const Duration(milliseconds: 660),
    super.reverseTransitionDuration = const Duration(milliseconds: 600),
  }) : super(
          opaque: false,
          pageBuilder: (context, animation, secondaryAnimation) =>
              builder(context),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final reduceMotion = MediaQuery.disableAnimationsOf(context);
            final rect = originRect;

            if (reduceMotion || rect == null || rect.isEmpty) {
              final fade = CurvedAnimation(
                parent: animation,
                curve: Curves.easeOut,
                reverseCurve: Curves.easeIn,
              );
              final scale = Tween<double>(begin: 0.96, end: 1.0).animate(
                CurvedAnimation(
                  parent: animation,
                  curve: Curves.easeOutCubic,
                  reverseCurve: Curves.easeInCubic,
                ),
              );
              return FadeTransition(
                opacity: fade,
                child: ScaleTransition(scale: scale, child: child),
              );
            }

            final g = context.glass;
            final resolvedBubbleColor = bubbleColor ?? g.primary;
            final resolvedIconColor = originIconColor ?? g.onPrimary;
            final rimColor = g.isMinimal
                ? g.textPrimary
                : (g.primary.computeLuminance() > 0.55 ? g.accent : g.primary);

            return AnimatedBuilder(
              animation: animation,
              child: child,
              builder: (context, pageChild) {
                final t = animation.value.clamp(0.0, 1.0);
                final isSettled =
                    t >= 0.999 && animation.status != AnimationStatus.reverse;
                if (isSettled) {
                  return pageChild!;
                }

                final screenSize = MediaQuery.sizeOf(context);
                final curvedT = CurvedAnimation(
                  parent: animation,
                  curve: Curves.easeOutCubic,
                  reverseCurve: Curves.easeInCubic,
                ).value.clamp(0.0, 1.0);

                final radius = computeCircularRevealRadius(
                  screenSize: screenSize,
                  originRect: rect,
                  progress: curvedT,
                );

                final rimEnvelope = math.sin(math.pi * curvedT);
                final iconMorphT = Curves.easeOutCubic.transform(
                  (t / 0.38).clamp(0.0, 1.0),
                );
                final badgeOpacity = 1.0 -
                    Curves.easeOut.transform(
                      ((t - 0.08) / 0.28).clamp(0.0, 1.0),
                    );
                final iconScale = ui.lerpDouble(1.0, 1.24, iconMorphT)!;
                final iconAngle =
                    originIconEndTurns * 2 * math.pi * iconMorphT;

                return IgnorePointer(
                  ignoring: animation.status == AnimationStatus.reverse,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipPath(
                        clipper: _CircularRevealClipper(
                          center: rect.center,
                          radius: radius,
                        ),
                        child: pageChild!,
                      ),
                      if (rimEnvelope > 0.01)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: CustomPaint(
                              painter: _CircularRippleRimPainter(
                                center: rect.center,
                                radius: radius,
                                color: rimColor,
                                opacity: rimEnvelope * 0.38,
                              ),
                            ),
                          ),
                        ),
                      if (originIcon != null && badgeOpacity > 0.005)
                        Positioned.fromRect(
                          rect: rect,
                          child: IgnorePointer(
                            child: Opacity(
                              opacity: badgeOpacity,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: resolvedBubbleColor,
                                  shape: BoxShape.circle,
                                ),
                                child: Center(
                                  child: Transform.scale(
                                    scale: iconScale,
                                    child: Transform.rotate(
                                      angle: iconAngle,
                                      child: Icon(
                                        originIcon,
                                        size: originIcon == Icons.search_rounded
                                            ? 22
                                            : 24,
                                        color: resolvedIconColor,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            );
          },
        );
}

class _CircularRevealClipper extends CustomClipper<Path> {
  final Offset center;
  final double radius;

  const _CircularRevealClipper({
    required this.center,
    required this.radius,
  });

  @override
  Path getClip(Size size) {
    return Path()
      ..addOval(Rect.fromCircle(center: center, radius: math.max(0.0, radius)));
  }

  @override
  bool shouldReclip(_CircularRevealClipper oldClipper) {
    return oldClipper.center != center || oldClipper.radius != radius;
  }
}

class _CircularRippleRimPainter extends CustomPainter {
  final Offset center;
  final double radius;
  final Color color;
  final double opacity;

  const _CircularRippleRimPainter({
    required this.center,
    required this.radius,
    required this.color,
    required this.opacity,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (radius <= 0 || opacity <= 0.005) return;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..color = color.withValues(alpha: opacity * 0.25),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = color.withValues(alpha: opacity),
    );
  }

  @override
  bool shouldRepaint(_CircularRippleRimPainter oldDelegate) {
    return oldDelegate.center != center ||
        oldDelegate.radius != radius ||
        oldDelegate.color != color ||
        oldDelegate.opacity != opacity;
  }
}

Future<T?> _showBlurredGeneralDialog<T>({
  required BuildContext context,
  required WidgetBuilder pageBuilder,
  required double maxSigma,
  required Color barrierColor,
  required Duration transitionDuration,
  required Widget Function(
    BuildContext ctx,
    Animation<double> animation,
    Animation<double> fade,
    Widget child,
  ) transitionChildBuilder,
  bool barrierDismissible = true,
  bool useRootNavigator = true,
}) {
  final reduceMotion = MediaQuery.disableAnimationsOf(context);
  final barrierLabel =
      MaterialLocalizations.of(context).modalBarrierDismissLabel;

  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: barrierLabel,
    barrierColor: barrierColor,
    useRootNavigator: useRootNavigator,
    transitionDuration: reduceMotion ? Duration.zero : transitionDuration,
    pageBuilder: (dialogContext, animation, secondaryAnimation) =>
        pageBuilder(dialogContext),
    transitionBuilder: (ctx, animation, secondaryAnimation, child) {
      if (reduceMotion) {
        return Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: BackdropFilter(
                  filter: ui.ImageFilter.blur(
                    sigmaX: maxSigma,
                    sigmaY: maxSigma,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
            child,
          ],
        );
      }

      final fade = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOut,
        reverseCurve: Curves.easeIn,
      );
      final sigma = maxSigma * fade.value;

      return Stack(
        children: [
          if (sigma > 0.1)
            Positioned.fill(
              child: IgnorePointer(
                child: BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          transitionChildBuilder(ctx, animation, fade, child),
        ],
      );
    },
  );
}

/// Shows a dialog with subtle backdrop blur and a crisp spring-pop transition.
Future<T?> showAppAnimatedDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  bool useRootNavigator = true,
}) {
  final g = context.glass;
  return _showBlurredGeneralDialog<T>(
    context: context,
    pageBuilder: builder,
    maxSigma: g.isMinimal ? 6.0 : 8.5,
    barrierColor: Colors.black.withValues(alpha: g.isMinimal ? 0.48 : 0.44),
    transitionDuration: const Duration(milliseconds: 260),
    barrierDismissible: barrierDismissible,
    useRootNavigator: useRootNavigator,
    transitionChildBuilder: (ctx, animation, fade, child) {
      final scale = Tween<double>(begin: 0.88, end: 1.0).animate(
        CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutBack,
          reverseCurve: Curves.easeInCubic,
        ),
      );
      return FadeTransition(
        opacity: fade,
        child: ScaleTransition(
          scale: scale,
          child: child,
        ),
      );
    },
  );
}

/// Shows a bottom sheet over a smoothly blurred backdrop with a slide-up motion.
Future<T?> showAppBlurredBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  bool useRootNavigator = true,
}) {
  final g = context.glass;
  return _showBlurredGeneralDialog<T>(
    context: context,
    pageBuilder: (dialogCtx) => Align(
      alignment: Alignment.bottomCenter,
      child: Material(
        type: MaterialType.transparency,
        child: builder(dialogCtx),
      ),
    ),
    maxSigma: g.isMinimal ? 6.0 : 8.5,
    barrierColor: Colors.black.withValues(alpha: 0.44),
    transitionDuration: const Duration(milliseconds: 280),
    barrierDismissible: barrierDismissible,
    useRootNavigator: useRootNavigator,
    transitionChildBuilder: (ctx, animation, fade, child) {
      final slide = Tween<Offset>(
        begin: const Offset(0, 1),
        end: Offset.zero,
      ).animate(
        CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        ),
      );
      return FadeTransition(
        opacity: fade,
        child: SlideTransition(
          position: slide,
          child: child,
        ),
      );
    },
  );
}

/// Shows an anchored overlay card over a dimmed blurred backdrop with smooth
/// fade/scale/slide motion and automatic outside-tap & back-button dismissal.
Future<T?> showAppAnchoredPopup<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  Alignment scaleAlignment = Alignment.topRight,
  bool barrierDismissible = true,
  bool useRootNavigator = true,
}) {
  final g = context.glass;
  return _showBlurredGeneralDialog<T>(
    context: context,
    pageBuilder: builder,
    maxSigma: g.isMinimal ? 5.5 : 7.5,
    barrierColor: Colors.black.withValues(alpha: 0.34),
    transitionDuration: const Duration(milliseconds: 230),
    barrierDismissible: barrierDismissible,
    useRootNavigator: useRootNavigator,
    transitionChildBuilder: (ctx, animation, fade, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      final slide = Tween<Offset>(
        begin: const Offset(0, -0.03),
        end: Offset.zero,
      ).animate(curved);
      final scale = Tween<double>(begin: 0.92, end: 1.0).animate(curved);

      return FadeTransition(
        opacity: fade,
        child: SlideTransition(
          position: slide,
          child: ScaleTransition(
            scale: scale,
            alignment: scaleAlignment,
            child: child,
          ),
        ),
      );
    },
  );
}

/// Shows a themed date picker inside [showAppAnimatedDialog].
Future<DateTime?> showAppDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
}) {
  return showAppAnimatedDialog<DateTime>(
    context: context,
    builder: (_) => DatePickerDialog(
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
    ),
  );
}

/// Shows a themed time picker inside [showAppAnimatedDialog].
Future<TimeOfDay?> showAppTimePicker({
  required BuildContext context,
  required TimeOfDay initialTime,
}) {
  return showAppAnimatedDialog<TimeOfDay>(
    context: context,
    builder: (_) => TimePickerDialog(
      initialTime: initialTime,
    ),
  );
}

/// Smoothly interpolates displayed monetary numbers when values change.
class AnimatedCurrencyText extends StatelessWidget {
  final double value;
  final String Function(double value) formatter;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;
  final Duration duration;

  const AnimatedCurrencyText({
    super.key,
    required this.value,
    required this.formatter,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.duration = const Duration(milliseconds: 520),
  });

  @override
  Widget build(BuildContext context) {
    final resolvedStyle = (style ?? const TextStyle()).copyWith(
      fontFeatures: [
        ...?style?.fontFeatures,
        const ui.FontFeature.tabularFigures(),
      ],
    );

    if (MediaQuery.disableAnimationsOf(context)) {
      return Text(
        formatter(value),
        style: resolvedStyle,
        textAlign: textAlign,
        maxLines: maxLines,
        overflow: overflow,
      );
    }

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: value),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, animatedValue, _) {
        return Text(
          formatter(animatedValue),
          style: resolvedStyle,
          textAlign: textAlign,
          maxLines: maxLines,
          overflow: overflow,
        );
      },
    );
  }
}

/// Segmented pill switcher with a sliding highlight indicator matching the nav dock.
class SlidingSegmentedPill extends StatelessWidget {
  final List<({String label, IconData icon})> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final Key? indicatorKey;

  const SlidingSegmentedPill({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    this.indicatorKey,
  });

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final activeBg = g.isMinimal ? g.primary : g.glassFillElevated;
    final activeFg = g.isMinimal ? g.onPrimary : g.textPrimary;
    final activeIconColor = g.isMinimal ? g.onPrimary : g.primary;
    final count = items.length;
    if (count == 0) return const SizedBox.shrink();

    final safeIndex = selectedIndex.clamp(0, count - 1);

    return GlassContainer(
      borderRadius: AppRadius.pill,
      blur: 0,
      padding: const EdgeInsets.all(4),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final slotWidth = constraints.maxWidth / count;

          return SizedBox(
            height: 40,
            child: Stack(
              children: [
                AnimatedPositioned(
                  key: indicatorKey,
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  left: safeIndex * slotWidth,
                  top: 0,
                  bottom: 0,
                  width: slotWidth,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      color: activeBg,
                      border: !g.isMinimal
                          ? Border.all(color: g.glassBorder)
                          : null,
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (var i = 0; i < count; i++)
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          onTap: () {
                            if (i != selectedIndex) {
                              HapticFeedback.selectionClick();
                            }
                            onSelected(i);
                          },
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    items[i].icon,
                                    size: 16,
                                    color: i == safeIndex
                                        ? activeIconColor
                                        : g.textSecondary,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: AnimatedDefaultTextStyle(
                                      duration:
                                          const Duration(milliseconds: 180),
                                      style: Theme.of(context)
                                              .textTheme
                                              .labelLarge
                                              ?.copyWith(
                                                color: i == safeIndex
                                                    ? activeFg
                                                    : g.textSecondary,
                                                fontWeight: i == safeIndex
                                                    ? FontWeight.w700
                                                    : FontWeight.w500,
                                              ) ??
                                          const TextStyle(),
                                      child: Text(
                                        items[i].label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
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
              ],
            ),
          );
        },
      ),
    );
  }
}
