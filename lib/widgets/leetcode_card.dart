import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'nothing_primitives.dart';

/// Smooth cubic slide-and-fade entrance animation for Nothing OS UI cards.
class NothingSlideIn extends StatelessWidget {
  const NothingSlideIn({
    super.key,
    required this.child,
    this.delayMs = 0,
    this.offsetY = 14,
  });

  final Widget child;
  final int delayMs;
  final double offsetY;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 420 + delayMs),
      curve: Curves.easeOutQuart,
      builder: (context, value, _) {
        final eased = value.clamp(0.0, 1.0);
        return Opacity(
          opacity: eased,
          child: Transform.translate(
            offset: Offset(0, (1 - eased) * offsetY),
            child: Transform.scale(
              scale: 0.985 + (0.015 * eased),
              child: child,
            ),
          ),
        );
      },
    );
  }
}

/// Subtle Nothing OS dot-matrix background texture for hero cards.
class DotMatrixPainter extends CustomPainter {
  const DotMatrixPainter({
    required this.dotColor,
    this.spacing = 12,
    this.radius = 1.0,
  });

  final Color dotColor;
  final double spacing;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = dotColor;
    for (double y = spacing / 2; y < size.height; y += spacing) {
      for (double x = spacing / 2; x < size.width; x += spacing) {
        canvas.drawCircle(Offset(x, y), radius, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant DotMatrixPainter oldDelegate) =>
      oldDelegate.dotColor != dotColor ||
      oldDelegate.spacing != spacing ||
      oldDelegate.radius != radius;
}

class LeetCodeCard extends StatelessWidget {
  const LeetCodeCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.borderColor,
    this.backgroundColor,
    this.borderRadius = 24,
    this.showDotMatrix = false,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final Color? borderColor;
  final Color? backgroundColor;
  final double borderRadius;
  final bool showDotMatrix;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return NothingCard(
      padding: padding,
      margin: margin,
      borderColor: borderColor,
      backgroundColor: backgroundColor,
      borderRadius: borderRadius,
      showDotGrid: showDotMatrix,
      onTap: onTap,
      child: child,
    );
  }
}

class LeetCodeTopBar extends StatelessWidget implements PreferredSizeWidget {
  const LeetCodeTopBar({
    super.key,
    required this.title,
    this.subtitle,
    this.actions,
  });

  final String title;
  final String? subtitle;
  final List<Widget>? actions;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    return AppBar(
      backgroundColor: n.canvas,
      titleSpacing: 16,
      title: Row(
        children: [
          // Red-themed LeetCode circular emblem
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: n.card,
              shape: BoxShape.circle,
              border: Border.all(color: n.border),
            ),
            child: const Center(
              child: LeetCodeRedLogo(size: 17),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title.toUpperCase(),
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.pixelDisplay(
                    color: n.textPrimary,
                    fontSize: 17.5,
                    letterSpacing: 1.2,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!.toUpperCase(),
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.mono(
                      color: n.textMuted,
                      fontSize: 10,
                      letterSpacing: 0.8,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      actions: actions,
    );
  }
}

class LeetCodeSectionHeader extends StatelessWidget {
  const LeetCodeSectionHeader({
    super.key,
    required this.title,
    this.count,
    this.trailing,
  });

  final String title;
  final int? count;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    final label = count != null
        ? '${title.toUpperCase()} [$count]'
        : title.toUpperCase();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
      child: Row(
        children: [
          Container(
            width: 5,
            height: 5,
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              color: n.accent,
              shape: BoxShape.circle,
            ),
          ),
          Expanded(
            child: Text(
              label,
              style: AppTheme.mono(
                color: n.textSecondary,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.0,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class LeetCodeEmptyState extends StatelessWidget {
  const LeetCodeEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.action,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: n.accentTint,
                shape: BoxShape.circle,
                border: Border.all(color: n.accent.withValues(alpha: 0.45)),
              ),
              child: Icon(icon, size: 25, color: n.accent),
            ),
            const SizedBox(height: 14),
            Text(
              title.toUpperCase(),
              textAlign: TextAlign.center,
              style: AppTheme.pixelDisplay(
                color: n.textPrimary,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: n.textMuted,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            if (action != null) ...[
              const SizedBox(height: 16),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

class LeetCodeLoadingSkeleton extends StatelessWidget {
  const LeetCodeLoadingSkeleton({super.key, this.itemCount = 4});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      itemCount: itemCount,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, index) {
        return Container(
          height: index == 0 ? 116 : 74,
          decoration: BoxDecoration(
            color: n.card,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: n.border),
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: index == 0 ? 150 : 110,
                height: 11,
                decoration: BoxDecoration(
                  color: n.pill,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                height: 9,
                decoration: BoxDecoration(
                  color: n.recessed,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
