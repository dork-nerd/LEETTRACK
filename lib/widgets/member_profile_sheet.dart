import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/user_profile.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import 'leetcode_badges.dart';
import 'leetcode_card.dart';
import 'leetcode_progress_ring.dart';
import 'nothing_primitives.dart';
import 'presence_avatar.dart';
import 'weekly_bar_chart.dart';

class MemberProfileSheet extends ConsumerStatefulWidget {
  const MemberProfileSheet({
    super.key,
    required this.member,
    this.isAdminInspector = false,
  });

  final UserProfile member;
  final bool isAdminInspector;

  static Future<void> show(
    BuildContext context, {
    required UserProfile member,
    bool isAdminInspector = false,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => MemberProfileSheet(
        member: member,
        isAdminInspector: isAdminInspector,
      ),
    );
  }

  @override
  ConsumerState<MemberProfileSheet> createState() => _MemberProfileSheetState();
}

class _MemberProfileSheetState extends ConsumerState<MemberProfileSheet> {
  bool _busyAction = false;

  String _presenceLabel(UserProfile member) {
    switch (member.presenceStatus()) {
      case PresenceStatus.online:
        return 'SOLVED TODAY';
      case PresenceStatus.idle:
        return 'SOLVED YESTERDAY';
      case PresenceStatus.dnd:
        final days = member.daysInactive();
        return days == null ? 'NO SUBMISSIONS' : 'INACTIVE ${days}D';
    }
  }

  Color _presenceColor(PresenceStatus status) {
    switch (status) {
      case PresenceStatus.online:
        return AppColors.solvedGreen;
      case PresenceStatus.idle:
        return AppColors.atRiskYellow;
      case PresenceStatus.dnd:
        return AppColors.inactiveRed;
    }
  }

  Future<void> _toggleCoLead(UserProfile member) async {
    final service = ref.read(firebaseServiceProvider);
    if (member.isCoLead) {
      setState(() => _busyAction = true);
      try {
        await service.removeCoLead(targetUid: member.uid);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('${member.username} is now a Member.')),
          );
          Navigator.of(context).pop();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to update role: $e')),
          );
        }
      } finally {
        if (mounted) setState(() => _busyAction = false);
      }
      return;
    }

    // Check if another member currently holds the single Co-Lead slot.
    final allMembers =
        ref.read(allMembersForAdminProvider).valueOrNull ?? const [];
    UserProfile? currentCoLead;
    for (final m in allMembers) {
      if (m.isCoLead && m.uid != member.uid) {
        currentCoLead = m;
        break;
      }
    }

    if (currentCoLead != null) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Replace Current Co-Lead?'),
          content: Text(
            'Only one Co-Lead is allowed at a time.\n\n'
            '${currentCoLead!.username} will be changed back to Member and '
            '${member.username} will become the new Co-Lead.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('CANCEL'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('REPLACE CO-LEAD'),
            ),
          ],
        ),
      );
      if (confirm != true) return;
    }

    setState(() => _busyAction = true);
    try {
      final replaced = await service.assignCoLead(targetUid: member.uid);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              replaced != null
                  ? '${member.username} is now Co-Lead (replaced $replaced).'
                  : '${member.username} promoted to Co-Lead.',
            ),
          ),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to assign Co-Lead: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  Future<void> _toggleActive(UserProfile member) async {
    setState(() => _busyAction = true);
    try {
      await ref.read(firebaseServiceProvider).setMemberActive(
            targetUid: member.uid,
            isActive: !member.isActive,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              member.isActive
                  ? '${member.username} deactivated'
                  : '${member.username} reactivated',
            ),
          ),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update status: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    final member = widget.member;
    final currentUid = ref.watch(authStateProvider).valueOrNull?.uid;
    final solvedAsync = ref.watch(memberSolvedQuestionsProvider(member.uid));
    final effectiveStreak = member.effectiveStreak();
    final effectiveWeekly = member.effectiveWeeklyCount();
    final presence = member.presenceStatus();

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return ListView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: n.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                PresenceAvatar(
                  initials: member.initials,
                  status: presence,
                  radius: 28,
                  isInactiveMember: !member.isActive,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              member.username.toUpperCase(),
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.pixelDisplay(
                                color: n.textPrimary,
                                fontSize: 19,
                              ),
                            ),
                          ),
                          if (member.hasConsoleAccess) ...[
                            const SizedBox(width: 8),
                            LeetRoleBadge(role: member.role),
                          ],
                          if (!member.isActive) ...[
                            const SizedBox(width: 8),
                            const LeetDifficultyTag(
                              difficulty: 'INACTIVE',
                              compact: true,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      if (member.leetcodeHandle != null)
                        Text(
                          '@${member.leetcodeHandle}',
                          style: AppTheme.mono(
                            color: n.accent,
                            fontSize: 12,
                          ),
                        ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: _presenceColor(presence),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              _presenceLabel(member),
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.mono(
                                color: n.textSecondary,
                                fontSize: 10.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            LeetCodeCard(
              backgroundColor: n.recessed,
              showDotMatrix: true,
              child: LeetCodeProgressRing(
                easyCount: member.easyCount,
                mediumCount: member.mediumCount,
                hardCount: member.hardCount,
              ),
            ),
            const SizedBox(height: 12),
            NothingCard(
              backgroundColor: n.recessed,
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  DotMetric(
                    label: 'THIS WEEK',
                    value: '$effectiveWeekly',
                    valueSize: 24,
                    valueColor: n.accent,
                    crossAxisAlignment: CrossAxisAlignment.center,
                  ),
                  DotMetric(
                    label: 'STREAK',
                    value: '${effectiveStreak}D',
                    valueSize: 24,
                    valueColor: AppColors.solvedGreen,
                    crossAxisAlignment: CrossAxisAlignment.center,
                  ),
                  DotMetric(
                    label: 'MAX',
                    value: '${member.longestStreak}D',
                    valueSize: 24,
                    valueColor: n.textPrimary,
                    crossAxisAlignment: CrossAxisAlignment.center,
                  ),
                ],
              ),
            ),
            if (widget.isAdminInspector) ...[
              const SizedBox(height: 14),
              Builder(
                builder: (_) {
                  final viewer =
                      ref.watch(currentUserProfileProvider).valueOrNull;
                  final viewerIsLead = viewer?.isAdmin ?? false;
                  final canSeeEmail =
                      viewerIsLead || member.uid == currentUid;

                  return LeetCodeCard(
                    backgroundColor: n.recessed,
                    borderColor: n.accent.withValues(alpha: 0.45),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          viewerIsLead
                              ? 'LEAD INSPECTOR'
                              : 'CO-LEAD INSPECTOR',
                          style: AppTheme.mono(
                            color: n.accent,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (canSeeEmail) ...[
                          const SizedBox(height: 6),
                          Text(
                            'EMAIL: ${member.email}',
                            style: AppTheme.mono(
                              color: n.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                        const SizedBox(height: 4),
                        Builder(
                          builder: (_) {
                            final assignments = ref
                                    .watch(cohortAssignmentsProvider)
                                    .valueOrNull ??
                                const [];
                            final assigned = assignments
                                .where((a) => a.isAssignedTo(member.uid))
                                .toList();
                            final doneCount = assigned
                                .where((a) => a.isCompletedBy(member.uid))
                                .length;
                            return Text(
                              'COHORT PLAN: $doneCount/${assigned.length} DONE  •  LAST AC: ${member.lastSolvedDate ?? "NEVER"}',
                              style: AppTheme.mono(
                                color: n.textSecondary,
                                fontSize: 11,
                              ),
                            );
                          },
                        ),
                        if (viewerIsLead &&
                            member.uid != currentUid &&
                            !member.isAdmin) ...[
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: NothingPillButton(
                                  label: member.isCoLead
                                      ? 'REMOVE CO-LEAD'
                                      : 'MAKE CO-LEAD',
                                  icon: member.isCoLead
                                      ? Icons.shield_outlined
                                      : Icons.shield_rounded,
                                  variant: NothingPillVariant.secondary,
                                  height: 42,
                                  fontSize: 10,
                                  onPressed: _busyAction
                                      ? null
                                      : () => _toggleCoLead(member),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: NothingPillButton(
                                  label: member.isActive
                                      ? 'DEACTIVATE'
                                      : 'REACTIVATE',
                                  icon: member.isActive
                                      ? Icons.person_off_rounded
                                      : Icons.person_add_alt_1_rounded,
                                  variant: member.isActive
                                      ? NothingPillVariant.accent
                                      : NothingPillVariant.primary,
                                  height: 42,
                                  fontSize: 10,
                                  onPressed: _busyAction
                                      ? null
                                      : () => _toggleActive(member),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ],
            const SizedBox(height: 16),
            const LeetCodeSectionHeader(title: 'Weekly Submissions'),
            const SizedBox(height: 4),
            LeetCodeCard(
              backgroundColor: n.recessed,
              padding: const EdgeInsets.fromLTRB(12, 16, 12, 10),
              child: WeeklyBarChart(
                dailyCounts: member.effectiveWeeklyDailyCounts(),
                height: 145,
              ),
            ),
            const SizedBox(height: 16),
            const LeetCodeSectionHeader(title: 'Recent AC'),
            const SizedBox(height: 4),
            solvedAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (err, _) => Text(
                'Could not load recent AC: $err',
                style: const TextStyle(color: AppColors.hard),
              ),
              data: (questions) {
                if (questions.isEmpty) {
                  return LeetCodeCard(
                    backgroundColor: n.recessed,
                    child: Center(
                      child: Text(
                        'NO SUBMISSIONS YET',
                        style: AppTheme.mono(
                          color: n.textMuted,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  );
                }
                return LeetCodeCard(
                  backgroundColor: n.recessed,
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: List.generate(
                      questions.take(8).length,
                      (i) {
                        final q = questions[i];
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            border: i == 0
                                ? null
                                : Border(top: BorderSide(color: n.border)),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: const BoxDecoration(
                                  color: AppColors.solvedGreen,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      q.displayTitle,
                                      style: TextStyle(
                                        color: n.textPrimary,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      q.solvedDateKey,
                                      style: AppTheme.mono(
                                        color: n.textMuted,
                                        fontSize: 10.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              LeetDifficultyTag(
                                difficulty: q.difficulty,
                                compact: true,
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }
}
