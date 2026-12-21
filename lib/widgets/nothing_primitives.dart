import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

/// Subtle Nothing OS dot-grid texture painter (supports corner fade or full field).
class CornerDotGridPainter extends CustomPainter {
  const CornerDotGridPainter({
    required this.dotColor,
    this.spacing = 10,
    this.radius = 1.0,
    this.cornerOnly = true,
  });

  final Color dotColor;
  final double spacing;
  final double radius;
  final bool cornerOnly;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = dotColor;
    if (!cornerOnly) {
      for (double y = spacing / 2; y < size.height; y += spacing) {
        for (double x = spacing / 2; x < size.width; x += spacing) {
          canvas.drawCircle(Offset(x, y), radius, paint);
        }
      }
      return;
    }

    // Top-right corner triangular dot-matrix flourish signature to Nothing OS widgets
    const maxCols = 7;
    const maxRows = 6;
    for (var r = 0; r < maxRows; r++) {
      for (var c = 0; c < maxCols; c++) {
        if (c < r) continue;
        final x = size.width - 14 - (maxCols - 1 - c) * spacing;
        final y = 14 + r * spacing;
        if (x < 0 || y > size.height) continue;
        final fade = ((c - r + 1) / maxCols).clamp(0.25, 1.0);
        paint.color = dotColor.withValues(alpha: dotColor.a * fade);
        canvas.drawCircle(Offset(x, y), radius, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CornerDotGridPainter oldDelegate) =>
      oldDelegate.dotColor != dotColor ||
      oldDelegate.spacing != spacing ||
      oldDelegate.radius != radius ||
      oldDelegate.cornerOnly != cornerOnly;
}

/// Nothing OS Bento Widget Container: #141414 matte card, 24px radius, 1px #2A2A2A border, zero shadows.
class NothingCard extends StatelessWidget {
  const NothingCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.margin,
    this.borderColor,
    this.backgroundColor,
    this.borderRadius = 24,
    this.showDotGrid = false,
    this.cornerDotGridOnly = true,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final Color? borderColor;
  final Color? backgroundColor;
  final double borderRadius;
  final bool showDotGrid;
  final bool cornerDotGridOnly;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: backgroundColor ?? n.card,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: borderColor ?? n.border, width: 1),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius - 1),
        child: CustomPaint(
          painter: showDotGrid
              ? CornerDotGridPainter(
                  dotColor: n.textMuted.withValues(alpha: 0.35),
                  spacing: 9,
                  radius: 1.0,
                  cornerOnly: cornerDotGridOnly,
                )
              : null,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: padding,
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Signature Nothing OS horizontal row of 5px circular dots for progress display.
class DotProgressBar extends StatelessWidget {
  const DotProgressBar({
    super.key,
    required this.progress,
    this.dotCount = 12,
    this.dotSize = 5.0,
    this.spacing = 4.0,
    this.activeColor,
    this.inactiveColor,
    this.alignment = MainAxisAlignment.start,
  });

  final double progress;
  final int dotCount;
  final double dotSize;
  final double spacing;
  final Color? activeColor;
  final Color? inactiveColor;
  final MainAxisAlignment alignment;

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    final clamped = progress.clamp(0.0, 1.0);
    final litCount = (clamped * dotCount).round().clamp(0, dotCount);
    final onColor = activeColor ?? n.textPrimary;
    final offColor = inactiveColor ?? n.border;

    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: alignment,
      children: List.generate(dotCount, (i) {
        final lit = i < litCount;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          width: dotSize,
          height: dotSize,
          margin: EdgeInsets.only(right: i == dotCount - 1 ? 0 : spacing),
          decoration: BoxDecoration(
            color: lit ? onColor : offColor,
            shape: BoxShape.circle,
          ),
        );
      }),
    );
  }
}

enum NothingPillVariant { primary, accent, secondary }

/// Full-pill (borderRadius: 999) flat Nothing OS button.
class NothingPillButton extends StatelessWidget {
  const NothingPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = NothingPillVariant.primary,
    this.icon,
    this.leading,
    this.loading = false,
    this.expand = true,
    this.height = 48,
    this.fontSize = 12.5,
  });

  final String label;
  final VoidCallback? onPressed;
  final NothingPillVariant variant;
  final IconData? icon;
  final Widget? leading;
  final bool loading;
  final bool expand;
  final double height;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    final disabled = onPressed == null || loading;

    late final Color bgColor;
    late final Color fgColor;
    late final BorderSide borderSide;

    switch (variant) {
      case NothingPillVariant.primary:
        bgColor = n.textPrimary;
        fgColor = n.canvas;
        borderSide = BorderSide.none;
        break;
      case NothingPillVariant.accent:
        bgColor = AppColors.nothingRed;
        fgColor = Colors.white;
        borderSide = BorderSide.none;
        break;
      case NothingPillVariant.secondary:
        bgColor = Colors.transparent;
        fgColor = n.textPrimary;
        borderSide = BorderSide(
          color: n.isDark ? const Color(0xFF333333) : n.border,
          width: 1,
        );
        break;
    }

    final childContent = loading
        ? SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(fgColor),
            ),
          )
        : Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: 10),
              ] else if (icon != null) ...[
                Icon(icon, size: 17, color: fgColor),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label.toUpperCase(),
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.mono(
                    color: fgColor,
                    fontSize: fontSize,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
            ],
          );

    return SizedBox(
      width: expand ? double.infinity : null,
      height: height,
      child: Material(
        color: disabled ? bgColor.withValues(alpha: 0.45) : bgColor,
        shape: StadiumBorder(side: borderSide),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: disabled
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onPressed!();
                },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Center(child: childContent),
          ),
        ),
      ),
    );
  }
}

/// Oversized DotGothic16 number stacked above a 10px tracked uppercase Space Mono label.
class DotMetric extends StatelessWidget {
  const DotMetric({
    super.key,
    required this.value,
    required this.label,
    this.valueColor,
    this.labelColor,
    this.valueSize = 36,
    this.crossAxisAlignment = CrossAxisAlignment.start,
    this.statusDotColor,
  });

  final String value;
  final String label;
  final Color? valueColor;
  final Color? labelColor;
  final double valueSize;
  final CrossAxisAlignment crossAxisAlignment;
  final Color? statusDotColor;

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: crossAxisAlignment,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.pixelDisplay(
                  color: valueColor ?? n.textPrimary,
                  fontSize: valueSize,
                  height: 1.0,
                  letterSpacing: 1.0,
                ),
              ),
            ),
            if (statusDotColor != null) ...[
              const SizedBox(width: 8),
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: statusDotColor,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        Text(
          label.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTheme.mono(
            color: labelColor ?? n.textSecondary,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
        ),
      ],
    );
  }
}

/// Minimalist high-contrast Nothing OS toggle switch (white thumb on #D71921 / #2A2A2A).
class NothingSwitch extends StatelessWidget {
  const NothingSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    final interactive = enabled && onChanged != null;

    return GestureDetector(
      onTap: interactive
          ? () {
              HapticFeedback.selectionClick();
              onChanged!(!value);
            }
          : null,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: interactive ? 1.0 : 0.45,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          width: 48,
          height: 28,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: value ? AppColors.nothingRed : n.border,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: value ? AppColors.nothingRed : n.textMuted.withValues(alpha: 0.4),
              width: 1,
            ),
          ),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 20,
              height: 20,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Crisp vector red-themed LeetCode emblem styled for Nothing OS.
class LeetCodeRedLogo extends StatelessWidget {
  const LeetCodeRedLogo({
    super.key,
    this.size = 36,
    this.secondaryColor,
    this.accentColor = AppColors.nothingRed,
  });

  final double size;
  final Color? secondaryColor;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _LeetCodeRedLogoPainter(
          secondaryColor: secondaryColor ?? n.textPrimary,
          accentColor: accentColor,
        ),
      ),
    );
  }
}

class _LeetCodeRedLogoPainter extends CustomPainter {
  const _LeetCodeRedLogoPainter({
    required this.secondaryColor,
    required this.accentColor,
  });

  final Color secondaryColor;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 100.0;
    final cx = size.width / 2.0;
    final cy = size.height / 2.0;

    Offset pt(double x, double y) => Offset(cx + (x - 50.0) * s, cy + (y - 47.5) * s);

    final redPaint = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9.8 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final cHook = Path()
      ..moveTo(pt(39, 41).dx, pt(39, 41).dy)
      ..lineTo(pt(24, 56).dx, pt(24, 56).dy)
      ..lineTo(pt(47, 79).dx, pt(47, 79).dy)
      ..lineTo(pt(64, 79).dx, pt(64, 79).dy)
      ..lineTo(pt(75, 68).dx, pt(75, 68).dy);
    canvas.drawPath(cHook, redPaint);

    final whitePaint = Paint()
      ..color = secondaryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9.8 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawLine(pt(64, 16), pt(49, 31), whitePaint);

    final dashPaint = Paint()
      ..color = secondaryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9.0 * s
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(pt(46, 52), pt(76, 52), dashPaint);
  }

  @override
  bool shouldRepaint(covariant _LeetCodeRedLogoPainter oldDelegate) =>
      oldDelegate.secondaryColor != secondaryColor ||
      oldDelegate.accentColor != accentColor;
}
