import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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

/// Computes horizontal funnel slices `(left, right, y)` for a 2-phase macOS
/// Genie Effect warp from full [screenSize] into [originRect].
///
/// `collapseProgress = 0.0` produces full-screen bounds; `1.0` converges into
/// the dock target mouth centered at `originRect.center`.
@visibleForTesting
List<({double left, double right, double y})> computeGenieSlices({
  required Size screenSize,
  required Rect originRect,
  required double collapseProgress,
  int rows = 32,
}) {
  final p = collapseProgress.clamp(0.0, 1.0);
  final mouthWidth = (originRect.width * 0.72).clamp(16.0, screenSize.width);
  final dockCenterX = originRect.center.dx.clamp(
    mouthWidth / 2,
    screenSize.width - mouthWidth / 2,
  );
  final dockLeft = dockCenterX - mouthWidth / 2;
  final dockRight = dockCenterX + mouthWidth / 2;
  final dockY = originRect.center.dy.clamp(0.0, screenSize.height);

  // Phase 1: Pull lower side edges inward into an S-curve funnel toward the button.
  final pinchT = Curves.easeInOutCubic.transform((p / 0.42).clamp(0.0, 1.0));

  // Phase 2: Slide the page down through that curved funnel into the dock target.
  final bottomT = Curves.easeOutCubic.transform((p / 0.36).clamp(0.0, 1.0));
  final bottomY = ui.lerpDouble(screenSize.height, dockY, bottomT)!;
  final topT = Curves.easeInCubic.transform(((p - 0.22) / 0.78).clamp(0.0, 1.0));
  final topY = ui.lerpDouble(0.0, dockY, topT)!;

  final safeRows = math.max(1, rows);
  return List<({double left, double right, double y})>.generate(
    safeRows + 1,
    (i) {
      final v = i / safeRows;
      final y = ui.lerpDouble(topY, bottomY, v)!;
      final s = dockY > 0 ? (y / dockY).clamp(0.0, 1.0) : 1.0;
      final curve = 0.5 - 0.5 * math.cos(math.pi * s);
      final w = pinchT * curve;
      final left = ui.lerpDouble(0.0, dockLeft, w)!;
      final right = ui.lerpDouble(screenSize.width, dockRight, w)!;
      return (left: left, right: right, y: y);
    },
    growable: false,
  );
}

/// Mac dock-style curved Genie Effect expand / minimize route from [originRect].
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
    super.transitionDuration = const Duration(milliseconds: 520),
    super.reverseTransitionDuration = const Duration(milliseconds: 480),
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

            return _GenieTransitionHost(
              animation: animation,
              originRect: rect,
              bubbleColor: bubbleColor,
              originIcon: originIcon,
              originIconColor: originIconColor,
              originIconEndTurns: originIconEndTurns,
              child: child,
            );
          },
        );
}

class _GenieTransitionHost extends StatefulWidget {
  final Animation<double> animation;
  final Rect originRect;
  final Color? bubbleColor;
  final IconData? originIcon;
  final Color? originIconColor;
  final double originIconEndTurns;
  final Widget child;

  const _GenieTransitionHost({
    required this.animation,
    required this.originRect,
    required this.bubbleColor,
    required this.originIcon,
    required this.originIconColor,
    required this.originIconEndTurns,
    required this.child,
  });

  @override
  State<_GenieTransitionHost> createState() => _GenieTransitionHostState();
}

class _GenieTransitionHostState extends State<_GenieTransitionHost> {
  final GlobalKey _boundaryKey = GlobalKey();
  ui.Image? _snapshot;
  AnimationStatus? _lastStatus;
  bool _pendingCapture = false;

  @override
  void initState() {
    super.initState();
    _lastStatus = widget.animation.status;
    widget.animation.addStatusListener(_handleAnimationStatus);
    _scheduleCapture();
  }

  @override
  void didUpdateWidget(covariant _GenieTransitionHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation) {
      oldWidget.animation.removeStatusListener(_handleAnimationStatus);
      widget.animation.addStatusListener(_handleAnimationStatus);
    }
  }

  @override
  void dispose() {
    widget.animation.removeStatusListener(_handleAnimationStatus);
    _snapshot?.dispose();
    _snapshot = null;
    super.dispose();
  }

  void _handleAnimationStatus(AnimationStatus status) {
    if (status == _lastStatus) return;
    _lastStatus = status;
    if (status == AnimationStatus.reverse) {
      _captureSnapshot();
    }
  }

  void _scheduleCapture() {
    if (_pendingCapture) return;
    _pendingCapture = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pendingCapture = false;
      if (mounted) {
        _captureSnapshot();
      }
    });
  }

  void _captureSnapshot() {
    if (!mounted) return;
    final render = _boundaryKey.currentContext?.findRenderObject();
    if (render is! RenderRepaintBoundary || render.debugNeedsPaint) {
      _scheduleCapture();
      return;
    }

    try {
      final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;
      final image = render.toImageSync(pixelRatio: dpr.clamp(1.0, 1.5));
      _snapshot?.dispose();
      _snapshot = image;
    } catch (_) {
      // Safe fallback in headless tests or unsupported renderers: path-fill draws cleanly.
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final resolvedBubbleColor = widget.bubbleColor ?? g.primary;
    final resolvedIconColor = widget.originIconColor ?? g.onPrimary;
    final liveBoundary = RepaintBoundary(
      key: _boundaryKey,
      child: widget.child,
    );

    return AnimatedBuilder(
      animation: widget.animation,
      child: liveBoundary,
      builder: (context, boundaryWidget) {
        final t = widget.animation.value.clamp(0.0, 1.0);
        final isSettled =
            t >= 0.999 && widget.animation.status != AnimationStatus.reverse;
        if (isSettled) {
          return boundaryWidget!;
        }

        final collapseProgress = (1.0 - t).clamp(0.0, 1.0);
        final iconMorphT = Curves.easeOutCubic.transform(
          (t / 0.42).clamp(0.0, 1.0),
        );
        final badgeOpacity =
            1.0 - Curves.easeOut.transform(((t - 0.14) / 0.34).clamp(0.0, 1.0));
        final iconAngle =
            widget.originIconEndTurns * 2 * math.pi * iconMorphT;
        final iconScale = ui.lerpDouble(1.0, 1.25, iconMorphT)!;

        return IgnorePointer(
          ignoring: widget.animation.status == AnimationStatus.reverse,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Keep live subtree mounted and painted at full layer opacity
              // underneath for crisp snapshot capture while visibly hidden.
              Positioned.fill(
                child: Opacity(
                  opacity: 0.004,
                  child: boundaryWidget!,
                ),
              ),
              Positioned.fill(
                child: CustomPaint(
                  painter: _GenieWarpPainter(
                    snapshot: _snapshot,
                    originRect: widget.originRect,
                    collapseProgress: collapseProgress,
                    fallbackFillColor: g.bg,
                    edgeHighlightColor: g.border.withValues(alpha: 0.55),
                    bubbleTintColor: resolvedBubbleColor,
                  ),
                ),
              ),
              if (widget.originIcon != null && badgeOpacity > 0.005)
                Positioned.fromRect(
                  rect: widget.originRect,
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
                                widget.originIcon,
                                size: widget.originIcon == Icons.search_rounded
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
  }
}

class _GenieWarpPainter extends CustomPainter {
  static const int _rowCount = 32;
  static final Float64List _identityMatrix = Float64List.fromList(
    const <double>[
      1, 0, 0, 0,
      0, 1, 0, 0,
      0, 0, 1, 0,
      0, 0, 0, 1,
    ],
  );

  final ui.Image? snapshot;
  final Rect originRect;
  final double collapseProgress;
  final Color fallbackFillColor;
  final Color edgeHighlightColor;
  final Color bubbleTintColor;

  const _GenieWarpPainter({
    required this.snapshot,
    required this.originRect,
    required this.collapseProgress,
    required this.fallbackFillColor,
    required this.edgeHighlightColor,
    required this.bubbleTintColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final slices = computeGenieSlices(
      screenSize: size,
      originRect: originRect,
      collapseProgress: collapseProgress,
      rows: _rowCount,
    );

    final funnelHeight = (slices.last.y - slices.first.y).abs();
    if (funnelHeight < 1.0) return;

    final path = Path()..moveTo(slices.first.left, slices.first.y);
    for (var i = 1; i < slices.length; i++) {
      path.lineTo(slices[i].left, slices[i].y);
    }
    for (var i = slices.length - 1; i >= 0; i--) {
      path.lineTo(slices[i].right, slices[i].y);
    }
    path.close();

    final shadowOpacity =
        (0.28 * Curves.easeOut.transform((1.0 - collapseProgress * 0.7).clamp(0.0, 1.0)))
            .clamp(0.0, 0.28);
    if (shadowOpacity > 0.01) {
      canvas.drawPath(
        path,
        Paint()
          ..color = Colors.black.withValues(alpha: shadowOpacity)
          ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 14),
      );
    }

    final img = snapshot;
    if (img != null && img.width > 0 && img.height > 0) {
      final positions = <Offset>[];
      final texCoords = <Offset>[];
      final indices = <int>[];
      final imgW = img.width.toDouble();
      final imgH = img.height.toDouble();

      for (var i = 0; i < slices.length; i++) {
        final s = slices[i];
        final v = i / _rowCount;
        positions.add(Offset(s.left, s.y));
        positions.add(Offset(s.right, s.y));
        texCoords.add(Offset(0, v * imgH));
        texCoords.add(Offset(imgW, v * imgH));
      }

      for (var i = 0; i < _rowCount; i++) {
        final tl = i * 2;
        final tr = tl + 1;
        final bl = (i + 1) * 2;
        final br = bl + 1;
        indices.addAll([tl, tr, bl, tr, br, bl]);
      }

      final vertices = ui.Vertices(
        ui.VertexMode.triangles,
        positions,
        textureCoordinates: texCoords,
        indices: indices,
      );

      final shader = ui.ImageShader(
        img,
        TileMode.clamp,
        TileMode.clamp,
        _identityMatrix,
        filterQuality: FilterQuality.medium,
      );

      canvas.drawVertices(
        vertices,
        BlendMode.srcOver,
        Paint()..shader = shader,
      );
    } else {
      canvas.drawPath(path, Paint()..color = fallbackFillColor);
    }

    // Subtle bubble tint blend near the button mouth as it swallows/emerges.
    final tintAlpha = Curves.easeInCubic.transform(collapseProgress) * 0.28;
    if (tintAlpha > 0.01) {
      canvas.drawPath(
        path,
        Paint()..color = bubbleTintColor.withValues(alpha: tintAlpha),
      );
    }

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = edgeHighlightColor,
    );
  }

  @override
  bool shouldRepaint(_GenieWarpPainter oldDelegate) {
    return oldDelegate.snapshot != snapshot ||
        oldDelegate.originRect != originRect ||
        oldDelegate.collapseProgress != collapseProgress ||
        oldDelegate.fallbackFillColor != fallbackFillColor ||
        oldDelegate.edgeHighlightColor != edgeHighlightColor ||
        oldDelegate.bubbleTintColor != bubbleTintColor;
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
    transitionDuration:
        reduceMotion ? Duration.zero : const Duration(milliseconds: 240),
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
                  filter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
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
