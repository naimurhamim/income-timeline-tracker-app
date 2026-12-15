import 'dart:math' as math;
import 'dart:ui' show ImageFilter, lerpDouble;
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

/// Mac dock-style bubble expansion / minimize route originating from [originRect].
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
    super.transitionDuration = const Duration(milliseconds: 420),
    super.reverseTransitionDuration = const Duration(milliseconds: 340),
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

            return AnimatedBuilder(
              animation: animation,
              child: child,
              builder: (context, pageChild) {
                final size = MediaQuery.sizeOf(context);
                final screenRect = Offset.zero & size;
                final t = animation.value.clamp(0.0, 1.0);

                final rectProgress = CurvedAnimation(
                  parent: animation,
                  curve: Curves.easeOutExpo,
                  reverseCurve: Curves.easeInOutCubic,
                ).value.clamp(0.0, 1.0);

                final currentRect = Rect.lerp(rect, screenRect, rectProgress)!;

                final radiusProgress = Curves.easeOutCubic.transform(
                  ((t - 0.14) / 0.72).clamp(0.0, 1.0),
                );
                final currentRadius = lerpDouble(
                  rect.shortestSide / 2,
                  0.0,
                  radiusProgress,
                )!;

                final contentFade = Curves.easeOut.transform(
                  ((t - 0.12) / 0.34).clamp(0.0, 1.0),
                );
                final scaleProgress = Curves.easeOutCubic.transform(
                  ((t - 0.08) / 0.92).clamp(0.0, 1.0),
                );
                final contentScale = lerpDouble(0.90, 1.0, scaleProgress)!;

                final alignX = screenRect.width > 0
                    ? ((rect.center.dx / screenRect.width) * 2 - 1)
                        .clamp(-1.0, 1.0)
                    : 0.0;
                final alignY = screenRect.height > 0
                    ? ((rect.center.dy / screenRect.height) * 2 - 1)
                        .clamp(-1.0, 1.0)
                    : 0.0;

                final bubbleOverlayOpacity = 1.0 -
                    Curves.easeOut.transform(
                      ((t - 0.08) / 0.36).clamp(0.0, 1.0),
                    );

                final iconSlideT = Curves.easeOutCubic.transform(
                  (t / 0.45).clamp(0.0, 1.0),
                );
                final iconCenter = Offset.lerp(
                  rect.center,
                  currentRect.center,
                  iconSlideT * 0.35,
                )!;
                final iconScale = lerpDouble(1.0, 1.35, iconSlideT)!;
                final iconAngle =
                    originIconEndTurns * 2 * math.pi * iconSlideT;

                return IgnorePointer(
                  ignoring: animation.status == AnimationStatus.reverse,
                  child: ClipRRect(
                    clipper: _BubbleRectClipper(
                      rect: currentRect,
                      radius: currentRadius,
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Transform.scale(
                          scale: contentScale,
                          alignment: Alignment(alignX, alignY),
                          child: Opacity(
                            opacity: contentFade,
                            child: pageChild,
                          ),
                        ),
                        if (bubbleOverlayOpacity > 0.005)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: Opacity(
                                opacity: bubbleOverlayOpacity,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: resolvedBubbleColor,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (originIcon != null && bubbleOverlayOpacity > 0.005)
                          Positioned(
                            left: iconCenter.dx - 16,
                            top: iconCenter.dy - 16,
                            width: 32,
                            height: 32,
                            child: IgnorePointer(
                              child: Opacity(
                                opacity: bubbleOverlayOpacity,
                                child: Transform.scale(
                                  scale: iconScale,
                                  child: Transform.rotate(
                                    angle: iconAngle,
                                    child: Icon(
                                      originIcon,
                                      size: 24,
                                      color: resolvedIconColor,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
}

class _BubbleRectClipper extends CustomClipper<RRect> {
  final Rect rect;
  final double radius;

  const _BubbleRectClipper({
    required this.rect,
    required this.radius,
  });

  @override
  RRect getClip(Size size) {
    return RRect.fromRectAndRadius(rect, Radius.circular(radius));
  }

  @override
  bool shouldReclip(_BubbleRectClipper oldClipper) {
    return oldClipper.rect != rect || oldClipper.radius != radius;
  }
}

/// Shows a dialog with subtle backdrop blur and a crisp spring-pop transition.
Future<T?> showAppAnimatedDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  bool useRootNavigator = true,
}) {
  final g = context.glass;
  final reduceMotion = MediaQuery.disableAnimationsOf(context);
  final maxSigma = g.isMinimal ? 3.5 : 5.5;
  final barrierLabel =
      MaterialLocalizations.of(context).modalBarrierDismissLabel;

  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: barrierLabel,
    barrierColor: Colors.black.withValues(alpha: 0.44),
    useRootNavigator: useRootNavigator,
    transitionDuration: reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 240),
    pageBuilder: (dialogContext, animation, secondaryAnimation) =>
        builder(dialogContext),
    transitionBuilder: (ctx, animation, secondaryAnimation, child) {
      if (reduceMotion) return child;

      final fade = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOut,
        reverseCurve: Curves.easeIn,
      );
      final scale = Tween<double>(begin: 0.88, end: 1.0).animate(
        CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutBack,
          reverseCurve: Curves.easeInCubic,
        ),
      );
      final sigma = maxSigma * fade.value;

      return Stack(
        children: [
          if (sigma > 0.1)
            Positioned.fill(
              child: IgnorePointer(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          FadeTransition(
            opacity: fade,
            child: ScaleTransition(
              scale: scale,
              child: child,
            ),
          ),
        ],
      );
    },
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
    if (MediaQuery.disableAnimationsOf(context)) {
      return Text(
        formatter(value),
        style: style,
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
          style: style,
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
