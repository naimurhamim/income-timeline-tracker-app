import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/glass_tokens.dart';
import 'app_animations.dart';
import 'bouncy_tap.dart';
import 'glass_surface.dart';

/// Minimal top navigation bar for receipt-style add/edit screens.
class ReceiptHeaderBar extends StatelessWidget {
  final String title;
  final String? subtitle;
  final VoidCallback? onClose;
  final Widget? trailing;

  const ReceiptHeaderBar({
    super.key,
    required this.title,
    this.subtitle,
    this.onClose,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          GlassCircleButton(
            icon: Icons.close_rounded,
            tooltip: 'Close',
            size: 40,
            onTap: onClose ?? () => Navigator.maybePop(context),
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 1),
                  Text(
                    subtitle!,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: g.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ],
            ),
          ),
          trailing ?? const SizedBox(width: 40, height: 40),
        ],
      ),
    );
  }
}

/// Clean digital receipt slip card that adapts to Forest Glass and B&W themes.
class ReceiptSlipCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool elevated;

  const ReceiptSlipCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.elevated = true,
  });

  @override
  Widget build(BuildContext context) {
    final g = context.glass;

    return GlassContainer(
      borderRadius: AppRadius.lg,
      elevated: elevated,
      padding: padding,
      borderColor: g.isMinimal ? g.border : g.glassBorder,
      child: child,
    );
  }
}

/// Horizontal dashed rule separating sections inside a digital receipt slip.
class DashedReceiptDivider extends StatelessWidget {
  final Color? color;
  final double verticalPadding;
  final double dashWidth;
  final double dashGap;
  final double strokeWidth;

  const DashedReceiptDivider({
    super.key,
    this.color,
    this.verticalPadding = 16,
    this.dashWidth = 5,
    this.dashGap = 4,
    this.strokeWidth = 1,
  });

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final lineColor =
        color ?? g.border.withValues(alpha: g.isMinimal ? 0.95 : 0.75);

    return Padding(
      padding: EdgeInsets.symmetric(vertical: verticalPadding),
      child: SizedBox(
        width: double.infinity,
        height: strokeWidth,
        child: CustomPaint(
          painter: _DashedLinePainter(
            color: lineColor,
            dashWidth: dashWidth,
            dashGap: dashGap,
            strokeWidth: strokeWidth,
          ),
        ),
      ),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  final Color color;
  final double dashWidth;
  final double dashGap;
  final double strokeWidth;

  const _DashedLinePainter({
    required this.color,
    required this.dashWidth,
    required this.dashGap,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final y = size.height / 2;
    var x = 0.0;
    while (x < size.width) {
      final end = (x + dashWidth).clamp(0.0, size.width);
      canvas.drawLine(Offset(x, y), Offset(end, y), paint);
      x += dashWidth + dashGap;
    }
  }

  @override
  bool shouldRepaint(_DashedLinePainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.dashWidth != dashWidth ||
        oldDelegate.dashGap != dashGap ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}

/// Key-value row inside a receipt slip with optional tap chevron and divider.
class ReceiptKeyValueRow extends StatelessWidget {
  final Key? rowKey;
  final String label;
  final Widget value;
  final VoidCallback? onTap;
  final bool showChevron;
  final bool showBottomBorder;
  final EdgeInsetsGeometry padding;

  const ReceiptKeyValueRow({
    super.key,
    this.rowKey,
    required this.label,
    required this.value,
    this.onTap,
    this.showChevron = false,
    this.showBottomBorder = true,
    this.padding = const EdgeInsets.symmetric(horizontal: 2, vertical: 10),
  });

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: rowKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: padding,
          decoration: showBottomBorder
              ? BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: g.border.withValues(alpha: 0.45),
                      width: 0.8,
                    ),
                  ),
                )
              : null,
          child: Row(
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 140),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodyMedium?.copyWith(
                    color: g.textSecondary,
                    fontWeight: FontWeight.w500,
                    fontSize: 13.5,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: DefaultTextStyle.merge(
                    style: textTheme.bodyMedium?.copyWith(
                      color: g.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                    child: value,
                  ),
                ),
              ),
              if (showChevron && onTap != null) ...[
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: g.textSecondary,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Minimal pill chip for horizontal category, account type, or cadence strips.
class ReceiptChoiceChip extends StatelessWidget {
  final Key? chipKey;
  final String label;
  final IconData? icon;
  final Color? iconColor;
  final Color? accentColor;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const ReceiptChoiceChip({
    super.key,
    this.chipKey,
    required this.label,
    this.icon,
    this.iconColor,
    this.accentColor,
    required this.selected,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final useCustomAccent = !g.isMinimal && accentColor != null;
    final selectedBg =
        useCustomAccent ? accentColor!.withValues(alpha: 0.16) : g.primary;
    final selectedBorder = useCustomAccent ? accentColor! : g.primary;
    final selectedFg = useCustomAccent ? accentColor! : g.onPrimary;
    final fg = selected ? selectedFg : g.textPrimary;
    final resolvedIconColor =
        selected ? selectedFg : (g.isMinimal ? g.textPrimary : iconColor ?? g.textSecondary);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: chipKey,
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: EdgeInsets.symmetric(
            horizontal: icon != null ? 12 : 14,
            vertical: 8,
          ),
          decoration: BoxDecoration(
            color: selected ? selectedBg : g.surfaceSubtle,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(
              color: selected ? selectedBorder : g.border,
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 15, color: resolvedIconColor),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: AppTheme.font(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shared borderless [InputDecoration] for fields embedded inside a receipt slip.
InputDecoration receiptBorderlessDecoration({
  required String hintText,
  TextStyle? hintStyle,
  EdgeInsetsGeometry contentPadding = EdgeInsets.zero,
}) {
  return InputDecoration(
    hintText: hintText,
    hintStyle: hintStyle,
    filled: false,
    isDense: true,
    border: InputBorder.none,
    enabledBorder: InputBorder.none,
    focusedBorder: InputBorder.none,
    errorBorder: InputBorder.none,
    focusedErrorBorder: InputBorder.none,
    contentPadding: contentPadding,
  );
}

/// Compact pill showing a calculator trigger badge inside receipt hero blocks.
class ReceiptHeroCalculatorBadge extends StatelessWidget {
  final String label;

  const ReceiptHeroCalculatorBadge({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: g.isMinimal ? g.surfaceSubtle : g.primarySoft,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(
          color: g.isMinimal ? g.border : g.primary.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.calculate_rounded,
            size: 14,
            color: g.isMinimal ? g.textPrimary : g.primary,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: AppTheme.font(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: g.isMinimal ? g.textPrimary : g.primary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Banner pill displaying verified capital addition/removal delta while editing.
class ReceiptEditDeltaPill extends StatelessWidget {
  final bool isAdded;
  final String message;

  const ReceiptEditDeltaPill({
    super.key,
    required this.isAdded,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final tint = g.isMinimal
        ? g.textPrimary
        : (isAdded ? g.success : g.danger);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: g.isMinimal ? g.surfaceSubtle : tint.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: g.isMinimal ? g.border : tint.withValues(alpha: 0.34),
        ),
      ),
      child: Row(
        children: [
          Icon(
            isAdded
                ? Icons.add_circle_outline_rounded
                : Icons.remove_circle_outline_rounded,
            size: 17,
            color: tint,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: AppTheme.font(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: tint,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Receipt key-value row dedicated to picking/clearing an optional expiry date.
class ReceiptExpiryRow extends StatelessWidget {
  final Key? rowKey;
  final String label;
  final DateTime? date;
  final String? formattedDate;
  final String emptyLabel;
  final String? helperText;
  final VoidCallback onPick;
  final VoidCallback? onClear;
  final bool showBottomBorder;

  const ReceiptExpiryRow({
    super.key,
    this.rowKey,
    this.label = 'Expiry Date',
    required this.date,
    this.formattedDate,
    this.emptyLabel = '+ Set Date',
    this.helperText,
    required this.onPick,
    this.onClear,
    this.showBottomBorder = true,
  });

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final hasDate = date != null && formattedDate != null;

    return Container(
      decoration: showBottomBorder
          ? BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: g.border.withValues(alpha: 0.45),
                  width: 0.8,
                ),
              ),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ReceiptKeyValueRow(
            rowKey: rowKey,
            label: label,
            onTap: onPick,
            showChevron: !hasDate,
            showBottomBorder: false,
            value: hasDate
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          formattedDate!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.font(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: g.textPrimary,
                          ),
                        ),
                      ),
                      if (onClear != null) ...[
                        const SizedBox(width: 8),
                        Tooltip(
                          message: 'Clear $label',
                          child: InkWell(
                            onTap: onClear,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: g.surfaceSubtle,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: g.border.withValues(alpha: 0.7),
                                ),
                              ),
                              child: Icon(
                                Icons.close_rounded,
                                size: 13,
                                color: g.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  )
                : Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: g.surfaceSubtle,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(color: g.border),
                    ),
                    child: Text(
                      emptyLabel,
                      style: AppTheme.font(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: g.textSecondary,
                      ),
                    ),
                  ),
          ),
          if (helperText != null && helperText!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 0, 2, 10),
              child: Text(
                helperText!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: g.isMinimal ? g.textSecondary : g.warning,
                      fontSize: 11.5,
                    ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Pinned bottom pill CTA button used across receipt-style entry forms.
class ReceiptPrimaryButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  const ReceiptPrimaryButton({
    super.key,
    required this.label,
    this.icon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final g = context.glass;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: BouncyTap(
        scaleDown: 0.98,
        child: SizedBox(
          width: double.infinity,
          height: 54,
          child: ElevatedButton(
            onPressed: onPressed == null
                ? null
                : () {
                    HapticFeedback.lightImpact();
                    onPressed!();
                  },
            style: ElevatedButton.styleFrom(
              backgroundColor: g.primary,
              foregroundColor: g.onPrimary,
              elevation: 0,
              shape: const StadiumBorder(),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 19),
                  const SizedBox(width: 8),
                ],
                Text(
                  label,
                  style: AppTheme.font(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: g.onPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact inline `+ Custom` pill anchored on the right of a receipt section header.
class ReceiptHeaderCustomChip extends StatelessWidget {
  final Key? chipKey;
  final String label;
  final VoidCallback onTap;

  const ReceiptHeaderCustomChip({
    super.key,
    this.chipKey,
    this.label = 'Custom',
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    final fg = g.isMinimal ? g.textPrimary : g.primary;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: chipKey,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: g.surfaceSubtle,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: g.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add_rounded, size: 13, color: fg),
              const SizedBox(width: 4),
              Text(
                label,
                style: AppTheme.font(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Result returned when creating a custom type preset via [showReceiptCustomTypeDialog].
class ReceiptCustomTypeResult {
  final String name;
  final String icon;
  final String color;

  const ReceiptCustomTypeResult({
    required this.name,
    required this.icon,
    required this.color,
  });
}

/// Opens an animated, controller-safe custom type dialog that adapts to B&W mode.
Future<ReceiptCustomTypeResult?> showReceiptCustomTypeDialog({
  required BuildContext context,
  required String title,
  required String hintText,
  required Map<String, IconData> iconOptions,
  String initialIcon = 'wallet',
  String initialColor = '#1B3A4B',
  Key? inputKey,
}) {
  return showAppAnimatedDialog<ReceiptCustomTypeResult>(
    context: context,
    builder: (_) => _ReceiptCustomTypeDialog(
      title: title,
      hintText: hintText,
      iconOptions: iconOptions,
      initialIcon: initialIcon,
      initialColor: initialColor,
      inputKey: inputKey,
    ),
  );
}

class _ReceiptCustomTypeDialog extends StatefulWidget {
  final String title;
  final String hintText;
  final Map<String, IconData> iconOptions;
  final String initialIcon;
  final String initialColor;
  final Key? inputKey;

  const _ReceiptCustomTypeDialog({
    required this.title,
    required this.hintText,
    required this.iconOptions,
    required this.initialIcon,
    required this.initialColor,
    this.inputKey,
  });

  @override
  State<_ReceiptCustomTypeDialog> createState() =>
      _ReceiptCustomTypeDialogState();
}

class _ReceiptCustomTypeDialogState extends State<_ReceiptCustomTypeDialog> {
  final _nameController = TextEditingController();
  late String _chosenIcon;
  late String _chosenColor;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    _chosenIcon = widget.initialIcon;
    _chosenColor = widget.initialColor;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = 'Type name is required');
      return;
    }
    Navigator.pop(
      context,
      ReceiptCustomTypeResult(
        name: name,
        icon: _chosenIcon,
        color: _chosenColor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = context.glass;

    return AlertDialog(
      backgroundColor: g.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(color: g.glassBorder),
      ),
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: widget.inputKey,
              controller: _nameController,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                hintText: widget.hintText,
                errorText: _nameError,
              ),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 16),
            Text(
              'Icon',
              style: AppTheme.font(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: g.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: widget.iconOptions.entries.map((e) {
                final isSelected = _chosenIcon == e.key;
                return GestureDetector(
                  onTap: () => setState(() => _chosenIcon = e.key),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: isSelected ? g.primary : g.surfaceSubtle,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      e.value,
                      color: isSelected ? g.onPrimary : g.textSecondary,
                      size: 20,
                    ),
                  ),
                );
              }).toList(),
            ),
            if (!g.isMinimal) ...[
              const SizedBox(height: 16),
              Text(
                'Color',
                style: AppTheme.font(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: g.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: AppColors.categoryColors.map((color) {
                  final hex =
                      '#${color.toARGB32().toRadixString(16).substring(2).toUpperCase()}';
                  final isSelected = _chosenColor == hex;
                  return GestureDetector(
                    onTap: () => setState(() => _chosenColor = hex),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: isSelected
                            ? Border.all(color: Colors.white, width: 3)
                            : null,
                        boxShadow: isSelected
                            ? [
                                BoxShadow(
                                  color: color.withValues(alpha: 0.5),
                                  blurRadius: 8,
                                ),
                              ]
                            : null,
                      ),
                      child: isSelected
                          ? const Icon(
                              Icons.check,
                              color: Colors.white,
                              size: 18,
                            )
                          : null,
                    ),
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Add'),
        ),
      ],
    );
  }
}

/// Lightweight Material-chip alternative without importing `RawChip`/`Icons.cancel`,
/// keeping the compiled MaterialIcons font tree-shake subset identical for OTA patches.
class CompactSelectChip extends StatelessWidget {
  const CompactSelectChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final g = context.glass;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? g.primary : g.surfaceSubtle,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(
              color: selected ? g.primary : g.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 14,
                  color: selected ? g.onPrimary : g.primary,
                ),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: AppTheme.font(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: selected ? g.onPrimary : g.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
