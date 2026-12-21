import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'nothing_primitives.dart';

/// Nothing OS / Pixel-matrix segmented 270-degree circular gauge + difficulty rows.
class LeetCodeProgressRing extends StatelessWidget {
  const LeetCodeProgressRing({
    super.key,
    required this.easyCount,
    required this.mediumCount,
    required this.hardCount,
    this.ringSize = 114,
  });

  final int easyCount;
  final int mediumCount;
  final int hardCount;
  final double ringSize;

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    final total = easyCount + mediumCount + hardCount;

    return Row(
      children: [
        SizedBox(
          width: ringSize,
          height: ringSize,
          child: CustomPaint(
            painter: _PixelMatrixGaugePainter(
              easy: easyCount,
              medium: mediumCount,
              hard: hardCount,
              trackColor: n.pill,
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$total',
                    style: AppTheme.pixelDisplay(
                      color: n.textPrimary,
                      fontSize: 27,
                      height: 1.0,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'SOLVED',
                    style: AppTheme.mono(
                      color: n.textMuted,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 18),
        Expanded(
          child: Column(
            children: [
              _PixelStatRow(
                label: 'EASY',
                count: easyCount,
                total: total,
                color: AppColors.easy,
              ),
              const SizedBox(height: 8),
              _PixelStatRow(
                label: 'MED',
                count: mediumCount,
                total: total,
                color: AppColors.medium,
              ),
              const SizedBox(height: 8),
              _PixelStatRow(
                label: 'HARD',
                count: hardCount,
                total: total,
                color: AppColors.hard,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PixelStatRow extends StatelessWidget {
  const _PixelStatRow({
    required this.label,
    required this.count,
    required this.total,
    required this.color,
  });

  final String label;
  final int count;
  final int total;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    final progress = total > 0 ? (count / total) : 0.0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: n.recessed,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: n.border),
      ),
      child: Row(
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 7),
          SizedBox(
            width: 40,
            child: Text(
              label,
              style: AppTheme.mono(
                color: n.textSecondary,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.0,
              ),
            ),
          ),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: DotProgressBar(
                  progress: progress,
                  dotCount: 10,
                  dotSize: 5.0,
                  spacing: 3.5,
                  activeColor: n.textPrimary,
                  inactiveColor: n.border,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 28,
            child: Text(
              '$count',
              textAlign: TextAlign.end,
              style: AppTheme.mono(
                color: n.textPrimary,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PixelMatrixGaugePainter extends CustomPainter {
  const _PixelMatrixGaugePainter({
    required this.easy,
    required this.medium,
    required this.hard,
    required this.trackColor,
  });

  final int easy;
  final int medium;
  final int hard;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    const totalPixels = 32;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 7;

    const startDeg = 135.0;
    const sweepDeg = 270.0;

    final total = easy + medium + hard;
    int easyPixels = 0;
    int medPixels = 0;
    int hardPixels = 0;

    if (total > 0) {
      easyPixels = easy > 0 ? math.max(1, ((easy / total) * totalPixels).round()) : 0;
      medPixels = medium > 0 ? math.max(1, ((medium / total) * totalPixels).round()) : 0;
      hardPixels = hard > 0 ? math.max(1, ((hard / total) * totalPixels).round()) : 0;
      while (easyPixels + medPixels + hardPixels > totalPixels) {
        if (easyPixels >= medPixels && easyPixels >= hardPixels && easyPixels > 1) {
          easyPixels--;
        } else if (medPixels >= hardPixels && medPixels > 1) {
          medPixels--;
        } else if (hardPixels > 1) {
          hardPixels--;
        } else {
          break;
        }
      }
    }

    for (var i = 0; i < totalPixels; i++) {
      final t = i / (totalPixels - 1);
      final angleRad = (startDeg + sweepDeg * t) * math.pi / 180;
      final px = center.dx + radius * math.cos(angleRad);
      final py = center.dy + radius * math.sin(angleRad);

      Color pixelColor = trackColor;
      if (total > 0) {
        if (i < easyPixels) {
          pixelColor = AppColors.easy;
        } else if (i < easyPixels + medPixels) {
          pixelColor = AppColors.medium;
        } else if (i < easyPixels + medPixels + hardPixels) {
          pixelColor = AppColors.hard;
        }
      }

      canvas.drawCircle(Offset(px, py), 3.1, Paint()..color = pixelColor);
    }
  }

  @override
  bool shouldRepaint(covariant _PixelMatrixGaugePainter oldDelegate) {
    return oldDelegate.easy != easy ||
        oldDelegate.medium != medium ||
        oldDelegate.hard != hard ||
        oldDelegate.trackColor != trackColor;
  }
}
