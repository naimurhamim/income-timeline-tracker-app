import 'dart:async';
import 'package:flutter/material.dart';
import '../theme/glass_tokens.dart';

enum AppToastType { info, success, error }

/// Coordinates a single sleek floating notification banner at the top of the screen
/// so feedback never collides with Android's 3-button navigation bar or bottom dock.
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
  final targetOverlay =
      overlay ?? (context.mounted ? Overlay.maybeOf(context, rootOverlay: true) : null);
  if (targetOverlay == null) return;

  final effectiveCtx = context.mounted ? context : targetOverlay.context;
  final g = effectiveCtx.glass;
  final textTheme = Theme.of(effectiveCtx).textTheme;
  final topInset = MediaQuery.viewPaddingOf(effectiveCtx).top;

  AppToast.dismissCurrent();

  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _TopToastWidget(
      message: message,
      type: type,
      duration: duration,
      topOffset: topInset + 12,
      glass: g,
      textTheme: textTheme,
      onRemoved: () {
        if (entry.mounted) {
          entry.remove();
        }
        if (identical(AppToast._activeEntry, entry)) {
          AppToast._activeEntry = null;
        }
      },
    ),
  );

  AppToast._activeEntry = entry;
  targetOverlay.insert(entry);
}

class _TopToastWidget extends StatefulWidget {
  const _TopToastWidget({
    required this.message,
    required this.type,
    required this.duration,
    required this.topOffset,
    required this.glass,
    required this.textTheme,
    required this.onRemoved,
  });

  final String message;
  final AppToastType type;
  final Duration duration;
  final double topOffset;
  final GlassTokens glass;
  final TextTheme textTheme;
  final VoidCallback onRemoved;

  @override
  State<_TopToastWidget> createState() => _TopToastWidgetState();
}

class _TopToastWidgetState extends State<_TopToastWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _slide;
  late final Animation<double> _fade;
  Timer? _timer;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      reverseDuration: const Duration(milliseconds: 160),
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, -0.35),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);

    _controller.forward();
    _timer = Timer(widget.duration, _dismiss);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _dismiss() async {
    if (_dismissing || !mounted) return;
    _dismissing = true;
    _timer?.cancel();
    try {
      await _controller.reverse();
    } catch (_) {}
    if (mounted) {
      widget.onRemoved();
    }
  }

  void _dismissImmediately() {
    if (_dismissing) return;
    _dismissing = true;
    _timer?.cancel();
    widget.onRemoved();
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.glass;
    final Color accent;
    final IconData icon;
    switch (widget.type) {
      case AppToastType.success:
        accent = g.success;
        icon = Icons.check_circle_rounded;
        break;
      case AppToastType.error:
        accent = g.danger;
        icon = Icons.error_outline_rounded;
        break;
      case AppToastType.info:
        accent = g.primary;
        icon = Icons.info_outline_rounded;
        break;
    }

    return Positioned(
      top: widget.topOffset,
      left: AppSpacing.lg,
      right: AppSpacing.lg,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: SlideTransition(
            position: _slide,
            child: FadeTransition(
              opacity: _fade,
              child: Material(
                color: Colors.transparent,
                child: Dismissible(
                  key: const ValueKey('app_top_toast_dismissible'),
                  direction: DismissDirection.up,
                  onDismissed: (_) => _dismissImmediately(),
                  child: Container(
                    key: const Key('app_top_toast'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: g.surface,
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.5),
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: g.glassShadow,
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Icon(icon, size: 19, color: accent),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            widget.message,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: widget.textTheme.bodySmall?.copyWith(
                              color: g.textPrimary,
                              fontWeight: FontWeight.w600,
                              height: 1.3,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: _dismiss,
                          icon: Icon(
                            Icons.close_rounded,
                            size: 16,
                            color: g.textSecondary,
                          ),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 28,
                            minHeight: 28,
                          ),
                          visualDensity: VisualDensity.compact,
                          tooltip: 'Dismiss',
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
    );
  }
}
