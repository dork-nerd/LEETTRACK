import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/cohort_assignment.dart';
import '../models/user_profile.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import 'cohort_assignment_sheet.dart';
import 'leetcode_badges.dart';
import 'leetcode_card.dart';
import 'nothing_primitives.dart';
import 'presence_avatar.dart';

enum _PlanFilter { all, forAll, targeted, pending }

class CohortPlanAdminSection extends ConsumerStatefulWidget {
  const CohortPlanAdminSection({
    super.key,
    required this.activeMembers,
    required this.adminProfile,
    this.canManage = true,
  });

  final List<UserProfile> activeMembers;
  final UserProfile? adminProfile;
  /// Only Lead (`isAdmin`) can assign, edit, or delete cohort problems.
  final bool canManage;

  @override
  ConsumerState<CohortPlanAdminSection> createState() =>
      _CohortPlanAdminSectionState();
}

class _CohortPlanAdminSectionState
    extends ConsumerState<CohortPlanAdminSection> {
  _PlanFilter _filter = _PlanFilter.all;

  Future<void> _openEditor({CohortAssignment? existing}) async {
    final admin = widget.adminProfile;
    if (admin == null) return;
    final saved = await CohortAssignmentSheet.show(
      context,
      adminProfile: admin,
      activeMembers: widget.activeMembers,
      existing: existing,
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existing == null
                ? 'Problem assigned to cohort study plan.'
                : 'Cohort assignment updated.',
          ),
        ),
      );
    }
  }

  Future<void> _confirmDelete(CohortAssignment assignment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Assignment?'),
        content: Text(
          'Remove "${assignment.displayTitle}" from the Cohort Study Plan?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('CANCEL'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.dangerRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('REMOVE'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      try {
        await ref
            .read(firebaseServiceProvider)
            .deleteCohortAssignment(assignment.id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Assignment removed.')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Delete failed: $e')),
          );
        }
      }
    }
  }

  void _showCompletionSheet(
    CohortAssignment assignment,
    Map<String, UserProfile> memberByUid,
    List<String> activeUids,
  ) {
    final targetUids = assignment.effectiveTargetUids(activeUids);
    final doneMembers = <UserProfile>[];
    final pendingMembers = <UserProfile>[];

    for (final uid in targetUids) {
      final m = memberByUid[uid];
      if (m == null) continue;
      if (assignment.isCompletedBy(uid)) {
        doneMembers.add(m);
      } else {
        pendingMembers.add(m);
      }
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) {
        final n = ctx.nothing;
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.6,
          maxChildSize: 0.88,
          minChildSize: 0.4,
          builder: (_, scrollCtrl) => ListView(
            controller: scrollCtrl,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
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
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      assignment.displayTitle,
                      style: TextStyle(
                        color: n.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  LeetDifficultyTag(
                    difficulty: assignment.difficulty,
                    compact: true,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${doneMembers.length} / ${doneMembers.length + pendingMembers.length} COMPLETED',
                style: AppTheme.mono(
                  color: n.textSecondary,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              LeetCodeSectionHeader(
                title: 'Pending',
                count: pendingMembers.length,
              ),
              if (pendingMembers.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'EVERYONE ASSIGNED HAS COMPLETED THIS.',
                    style: AppTheme.mono(
                      color: AppColors.solvedGreen,
                      fontSize: 10.5,
                    ),
                  ),
                )
              else
                NothingCard(
                  backgroundColor: n.recessed,
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: List.generate(pendingMembers.length, (i) {
                      final m = pendingMembers[i];
                      return _MemberStatusRow(
                        member: m,
                        done: false,
                        showTopBorder: i > 0,
                      );
                    }),
                  ),
                ),
              const SizedBox(height: 14),
              LeetCodeSectionHeader(
                title: 'Completed',
                count: doneMembers.length,
              ),
              if (doneMembers.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'NO COMPLETIONS YET.',
                    style: AppTheme.mono(color: n.textMuted, fontSize: 10.5),
                  ),
                )
              else
                NothingCard(
                  backgroundColor: n.recessed,
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: List.generate(doneMembers.length, (i) {
                      final m = doneMembers[i];
                      return _MemberStatusRow(
                        member: m,
                        done: true,
                        showTopBorder: i > 0,
                      );
                    }),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    final assignmentsAsync = ref.watch(cohortAssignmentsProvider);
    final activeUids = widget.activeMembers.map((m) => m.uid).toList();
    final memberByUid = <String, UserProfile>{
      for (final m in widget.activeMembers) m.uid: m,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: LeetCodeSectionHeader(
                title: 'Cohort Study Plan',
                count: assignmentsAsync.valueOrNull?.length,
              ),
            ),
            if (widget.canManage)
              NothingPillButton(
                label: 'ASSIGN',
                icon: Icons.add_rounded,
                variant: NothingPillVariant.accent,
                expand: false,
                height: 36,
                fontSize: 10.5,
                onPressed:
                    widget.adminProfile == null ? null : () => _openEditor(),
              ),
          ],
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _PlanFilterPill(
                label: 'ALL',
                selected: _filter == _PlanFilter.all,
                onTap: () => setState(() => _filter = _PlanFilter.all),
              ),
              _PlanFilterPill(
                label: 'FOR ALL',
                selected: _filter == _PlanFilter.forAll,
                onTap: () => setState(() => _filter = _PlanFilter.forAll),
              ),
              _PlanFilterPill(
                label: 'TARGETED',
                selected: _filter == _PlanFilter.targeted,
                onTap: () => setState(() => _filter = _PlanFilter.targeted),
              ),
              _PlanFilterPill(
                label: 'PENDING',
                selected: _filter == _PlanFilter.pending,
                onTap: () => setState(() => _filter = _PlanFilter.pending),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        assignmentsAsync.when(
          loading: () => const LeetCodeLoadingSkeleton(itemCount: 2),
          error: (err, _) => NothingCard(
            child: Text(
              'Error loading cohort study plan: $err',
              style: const TextStyle(color: AppColors.dangerRed),
            ),
          ),
          data: (assignments) {
            final filtered = assignments.where((a) {
              switch (_filter) {
                case _PlanFilter.all:
                  return true;
                case _PlanFilter.forAll:
                  return a.isForAll;
                case _PlanFilter.targeted:
                  return !a.isForAll;
                case _PlanFilter.pending:
                  return a.pendingCountFor(activeUids) > 0;
              }
            }).toList();

            if (filtered.isEmpty) {
              return NothingCard(
                showDotGrid: true,
                child: LeetCodeEmptyState(
                  icon: Icons.assignment_outlined,
                  title: assignments.isEmpty
                      ? 'No Assigned Problems'
                      : 'No Matching Assignments',
                  subtitle: assignments.isEmpty
                      ? (widget.canManage
                          ? 'Tap ASSIGN to give different LeetCode problems to specific members or the whole squad.'
                          : 'No cohort problems have been assigned by the Lead yet.')
                      : 'Try another filter chip above.',
                ),
              );
            }

            return Column(
              children: List.generate(filtered.length, (i) {
                final a = filtered[i];
                final targets = a.effectiveTargetUids(activeUids);
                final done = a.completedCountFor(activeUids);
                final total = targets.length;
                final progress = total > 0 ? done / total : 0.0;

                return Padding(
                  padding: EdgeInsets.only(bottom: i == filtered.length - 1 ? 0 : 10),
                  child: NothingCard(
                    padding: const EdgeInsets.all(14),
                    onTap: () => _showCompletionSheet(a, memberByUid, activeUids),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                a.displayTitle,
                                style: TextStyle(
                                  color: n.textPrimary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            LeetDifficultyTag(
                              difficulty: a.difficulty,
                              compact: true,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _MetaPill(
                              label: a.isForAll
                                  ? 'ALL ($total)'
                                  : '$total MEMBER${total == 1 ? '' : 'S'}',
                              color: a.isForAll
                                  ? n.textSecondary
                                  : AppColors.nothingRed,
                            ),
                            if (a.dueDateKey != null)
                              _MetaPill(
                                label: a.isOverdue
                                    ? 'DUE ${a.dueDateKey} • LATE'
                                    : 'DUE ${a.dueDateKey}',
                                color: a.isOverdue
                                    ? AppColors.nothingRed
                                    : n.textSecondary,
                              ),
                          ],
                        ),
                        if (a.note != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            a.note!,
                            style: TextStyle(
                              color: n.textSecondary,
                              fontSize: 12,
                              height: 1.35,
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: DotProgressBar(
                                  progress: progress,
                                  dotCount: 14,
                                  dotSize: 5,
                                  spacing: 4,
                                  activeColor: done == total && total > 0
                                      ? AppColors.solvedGreen
                                      : AppColors.nothingRed,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              '$done/$total DONE',
                              style: AppTheme.mono(
                                color: done == total && total > 0
                                    ? AppColors.solvedGreen
                                    : n.textSecondary,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        if (!a.isForAll && targets.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: targets.take(8).map((uid) {
                              final m = memberByUid[uid];
                              final isDone = a.isCompletedBy(uid);
                              final name = m?.username ?? 'Removed';
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3.5,
                                ),
                                decoration: BoxDecoration(
                                  color: n.recessed,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: isDone
                                        ? AppColors.solvedGreen
                                            .withValues(alpha: 0.5)
                                        : n.border,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 5,
                                      height: 5,
                                      decoration: BoxDecoration(
                                        color: isDone
                                            ? AppColors.solvedGreen
                                            : AppColors.nothingRed,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      name,
                                      style: AppTheme.mono(
                                        color: isDone
                                            ? n.textPrimary
                                            : n.textSecondary,
                                        fontSize: 9.5,
                                        letterSpacing: 0.4,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton.icon(
                              onPressed: () =>
                                  _showCompletionSheet(a, memberByUid, activeUids),
                              icon: Icon(
                                Icons.people_outline_rounded,
                                size: 15,
                                color: n.textSecondary,
                              ),
                              label: Text(
                                'STATUS',
                                style: AppTheme.mono(
                                  color: n.textSecondary,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (a.url != null)
                              IconButton(
                                tooltip: 'Open Problem',
                                visualDensity: VisualDensity.compact,
                                icon: Icon(
                                  Icons.open_in_new_rounded,
                                  size: 16,
                                  color: n.textSecondary,
                                ),
                                onPressed: () async {
                                  final uri = Uri.tryParse(a.url!);
                                  if (uri != null) {
                                    await launchUrl(
                                      uri,
                                      mode: LaunchMode.externalApplication,
                                    );
                                  }
                                },
                              ),
                            if (widget.canManage) ...[
                              IconButton(
                                tooltip: 'Edit Assignment',
                                visualDensity: VisualDensity.compact,
                                icon: Icon(
                                  Icons.edit_outlined,
                                  size: 16,
                                  color: n.textSecondary,
                                ),
                                onPressed: () => _openEditor(existing: a),
                              ),
                              IconButton(
                                tooltip: 'Delete Assignment',
                                visualDensity: VisualDensity.compact,
                                icon: Icon(
                                  Icons.delete_outline_rounded,
                                  size: 17,
                                  color: n.textMuted,
                                ),
                                onPressed: () => _confirmDelete(a),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
            );
          },
        ),
      ],
    );
  }
}

class _PlanFilterPill extends StatelessWidget {
  const _PlanFilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? n.accentTint : n.recessed,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? n.accent.withValues(alpha: 0.7) : n.border,
            ),
          ),
          child: Text(
            label,
            style: AppTheme.mono(
              color: selected ? n.accent : n.textSecondary,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: n.recessed,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: AppTheme.mono(
          color: color,
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _MemberStatusRow extends StatelessWidget {
  const _MemberStatusRow({
    required this.member,
    required this.done,
    required this.showTopBorder,
  });

  final UserProfile member;
  final bool done;
  final bool showTopBorder;

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        border: showTopBorder ? Border(top: BorderSide(color: n.border)) : null,
      ),
      child: Row(
        children: [
          PresenceAvatar(
            initials: member.initials,
            status: member.presenceStatus(),
            radius: 16,
            cutoutColor: n.recessed,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  member.username,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: n.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (member.leetcodeHandle != null)
                  Text(
                    '@${member.leetcodeHandle}',
                    style: AppTheme.mono(color: n.textMuted, fontSize: 9.5),
                  ),
              ],
            ),
          ),
          Icon(
            done
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked_rounded,
            size: 19,
            color: done ? AppColors.solvedGreen : AppColors.nothingRed,
          ),
        ],
      ),
    );
  }
}
