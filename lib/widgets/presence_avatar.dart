import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../theme/app_theme.dart';

class PresenceAvatar extends StatelessWidget {
  const PresenceAvatar({
    super.key,
    required this.initials,
    required this.status,
    this.radius = 22,
    this.cutoutColor,
    this.showStatus = true,
    this.isInactiveMember = false,
  });

  final String initials;
  final PresenceStatus status;
  final double radius;
  final Color? cutoutColor;
  final bool showStatus;
  final bool isInactiveMember;

  Color get _statusColor {
    switch (status) {
      case PresenceStatus.online:
        return AppColors.solvedGreen;
      case PresenceStatus.idle:
        return AppColors.atRiskYellow;
      case PresenceStatus.dnd:
        return AppColors.inactiveRed;
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    final diameter = radius * 2;
    final dotSize = (radius * 0.52).clamp(9.0, 16.0);
    const cutoutWidth = 2.0;

    return SizedBox(
      width: diameter,
      height: diameter,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: diameter,
            height: diameter,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isInactiveMember ? n.pill : n.recessed,
              border: Border.all(
                color: isInactiveMember ? n.border : n.textSecondary.withValues(alpha: 0.45),
                width: 1.2,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              initials,
              style: AppTheme.mono(
                color: isInactiveMember ? n.textMuted : n.textPrimary,
                fontSize: radius * 0.66,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (showStatus)
            Positioned(
              right: -1,
              bottom: -1,
              child: Container(
                width: dotSize + cutoutWidth * 2,
                height: dotSize + cutoutWidth * 2,
                decoration: BoxDecoration(
                  color: cutoutColor ?? n.card,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Container(
                  width: dotSize,
                  height: dotSize,
                  decoration: BoxDecoration(
                    color: _statusColor,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
