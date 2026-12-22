import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Minimalist Nothing OS difficulty pill (`#1C1C1E` with `1px #2A2A2A` border + `6px` micro-dot).
class LeetDifficultyTag extends StatelessWidget {
  const LeetDifficultyTag({
    super.key,
    required this.difficulty,
    this.count,
    this.compact = false,
  });

  final String difficulty;
  final int? count;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    final color = AppColors.difficultyColor(difficulty);
    final label = count != null
        ? '${difficulty.toUpperCase()} $count'
        : difficulty.toUpperCase();

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 9 : 11,
        vertical: compact ? 3.5 : 4.5,
      ),
      decoration: BoxDecoration(
        color: n.recessed,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: n.border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: AppTheme.mono(
              color: n.textPrimary,
              fontSize: compact ? 9.5 : 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.0,
            ),
          ),
        ],
      ),
    );
  }
}

class LeetTopicTag extends StatelessWidget {
  const LeetTopicTag({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
      decoration: BoxDecoration(
        color: n.pill,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: n.border),
      ),
      child: Text(
        label.toUpperCase(),
        style: AppTheme.mono(
          color: n.textSecondary,
          fontSize: 9.5,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

class LeetAdminBadge extends StatelessWidget {
  const LeetAdminBadge({super.key, this.compact = true});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 2.5 : 3.5,
      ),
      decoration: BoxDecoration(
        color: n.accentTint,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: n.accent.withValues(alpha: 0.6)),
      ),
      child: Text(
        'LEAD',
        style: AppTheme.mono(
          color: n.accent,
          fontSize: compact ? 9.5 : 10.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.7,
        ),
      ),
    );
  }
}

class LeetCoLeadBadge extends StatelessWidget {
  const LeetCoLeadBadge({super.key, this.compact = true});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 2.5 : 3.5,
      ),
      decoration: BoxDecoration(
        color: n.recessed,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.atRiskYellow.withValues(alpha: 0.7)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: const BoxDecoration(
              color: AppColors.atRiskYellow,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            'CO-LEAD',
            style: AppTheme.mono(
              color: n.textPrimary,
              fontSize: compact ? 9.0 : 10.0,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }
}

class LeetRoleBadge extends StatelessWidget {
  const LeetRoleBadge({
    super.key,
    required this.role,
    this.compact = true,
  });

  final String role;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (role == 'admin') return LeetAdminBadge(compact: compact);
    if (role == 'colead') return LeetCoLeadBadge(compact: compact);
    return const SizedBox.shrink();
  }
}

class LeetStreakPill extends StatelessWidget {
  const LeetStreakPill({
    super.key,
    required this.streak,
    this.compact = true,
  });

  final int streak;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    final active = streak > 0;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 9 : 11,
        vertical: compact ? 3.5 : 4.5,
      ),
      decoration: BoxDecoration(
        color: active ? n.accentTint : n.pill,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: active ? n.accent.withValues(alpha: 0.55) : n.border,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: active ? n.accent : n.textMuted,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            '${streak}D',
            style: AppTheme.mono(
              color: active ? n.accent : n.textMuted,
              fontSize: compact ? 10.5 : 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
