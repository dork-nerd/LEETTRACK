import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/cohort_assignment.dart';
import '../models/solved_question.dart';
import '../models/user_profile.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/cohort_assignment_sheet.dart';
import '../widgets/cohort_plan_section.dart';
import '../widgets/leetcode_badges.dart';
import '../widgets/leetcode_card.dart';
import '../widgets/log_question_sheet.dart';
import '../widgets/nothing_primitives.dart';

/// Combined Cohort Study Plan screen.
///
/// - **Admins** assign problems to specific members or everyone and track
///   cohort-wide completion right from this screen (and the Admin Console).
/// - **Members** view only the problems assigned to them (or the whole cohort)
///   and mark them complete (optionally logging to Recent AC & streak).
class ChecklistScreen extends ConsumerStatefulWidget {
  const ChecklistScreen({super.key});

  @override
  ConsumerState<ChecklistScreen> createState() => _ChecklistScreenState();
}

class _ChecklistScreenState extends ConsumerState<ChecklistScreen> {
  String _difficultyFilter = 'All';
  String _statusFilter = 'Todo';

  Future<void> _onToggleAssignment(
    String uid,
    CohortAssignment assignment,
  ) async {
    final alreadyDone = assignment.isCompletedBy(uid);
    if (alreadyDone) {
      await ref.read(firebaseServiceProvider).toggleCohortAssignmentCompletion(
            assignmentId: assignment.id,
            uid: uid,
            isCompleted: false,
          );
      return;
    }

    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Complete Cohort Problem?'),
        content: Text(
          'Log "${assignment.displayTitle}" to Recent AC so your totals, weekly activity, and streak update?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop('cancel'),
            child: const Text('CANCEL'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop('mark_only'),
            child: const Text('CHECK ONLY'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop('log'),
            child: const Text('LOG & COMPLETE'),
          ),
        ],
      ),
    );

    if (!mounted || choice == null || choice == 'cancel') return;

    if (choice == 'mark_only') {
      await ref.read(firebaseServiceProvider).toggleCohortAssignmentCompletion(
            assignmentId: assignment.id,
            uid: uid,
            isCompleted: true,
          );
    } else if (choice == 'log') {
      final logged = await LogQuestionSheet.show(
        context,
        uid: uid,
        fromCohortAssignment: assignment,
      );
      if (logged == true && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Assigned problem logged & marked complete!'),
          ),
        );
      }
    }
  }

  void _openAssignSheet(
    UserProfile adminProfile,
    List<UserProfile> activeMembers,
  ) {
    CohortAssignmentSheet.show(
      context,
      adminProfile: adminProfile,
      activeMembers: activeMembers,
    );
  }

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    final uid = ref.watch(authStateProvider).valueOrNull?.uid;
    final profile = ref.watch(currentUserProfileProvider).valueOrNull;
    final isAdmin = profile?.isAdmin ?? false;
    final assignmentsAsync = ref.watch(cohortAssignmentsProvider);
    final solvedQuestions =
        ref.watch(mySolvedQuestionsProvider).valueOrNull ?? const <SolvedQuestion>[];
    final activeMembers = ref.watch(activeMembersProvider).valueOrNull ?? const [];

    final pendingCount = (uid != null && assignmentsAsync.valueOrNull != null)
        ? assignmentsAsync.valueOrNull!
            .where((a) => a.isAssignedTo(uid) && !a.isCompletedBy(uid))
            .length
        : 0;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: LeetCodeTopBar(
        title: 'Study Plan',
        subtitle: isAdmin
            ? 'Cohort Assignments'
            : (pendingCount > 0 ? '$pendingCount Pending' : 'Cohort Plan'),
        actions: [
          if (isAdmin && profile != null)
            IconButton(
              tooltip: 'Assign Problem',
              icon: const Icon(
                Icons.add_circle_outline_rounded,
                color: AppColors.nothingRed,
              ),
              onPressed: () => _openAssignSheet(profile, activeMembers),
            ),
        ],
      ),
      floatingActionButton: (isAdmin && profile != null)
          ? Padding(
              padding: const EdgeInsets.only(bottom: 64),
              child: FloatingActionButton(
                onPressed: () => _openAssignSheet(profile, activeMembers),
                backgroundColor: AppColors.nothingRed,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: const CircleBorder(),
                tooltip: 'Assign Cohort Problem',
                child: const Icon(Icons.add_rounded, size: 26),
              ),
            )
          : null,
      body: isAdmin
          ? ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 164),
              children: [
                CohortPlanAdminSection(
                  activeMembers: activeMembers,
                  adminProfile: profile,
                ),
              ],
            )
          : Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                  decoration: BoxDecoration(
                    color: n.canvas,
                    border: Border(bottom: BorderSide(color: n.border)),
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ...['Todo', 'Solved', 'All'].map((status) {
                          final selected = _statusFilter == status;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: _PixelFilterPill(
                              label: status,
                              selected: selected,
                              onTap: () =>
                                  setState(() => _statusFilter = status),
                            ),
                          );
                        }),
                        Container(
                          width: 1,
                          height: 20,
                          margin: const EdgeInsets.symmetric(horizontal: 6),
                          color: n.border,
                        ),
                        ...['All', 'Easy', 'Medium', 'Hard'].map((diff) {
                          final selected = _difficultyFilter == diff;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: _PixelFilterPill(
                              label: diff,
                              selected: selected,
                              accentColor: diff == 'All'
                                  ? null
                                  : AppColors.difficultyColor(diff),
                              onTap: () =>
                                  setState(() => _difficultyFilter = diff),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: _buildMemberCohortPlanBody(
                    uid: uid,
                    assignmentsAsync: assignmentsAsync,
                    solvedQuestions: solvedQuestions,
                  ),
                ),
              ],
            ),
    );
  }

  DateTime _completedTimestampFor(
    CohortAssignment assignment,
    List<SolvedQuestion> solvedQuestions,
  ) {
    final targetNum = assignment.questionNumber.trim();
    final targetTitle = assignment.title.trim().toLowerCase();
    for (final q in solvedQuestions) {
      if (targetNum.isNotEmpty &&
          q.questionNumber != null &&
          q.questionNumber!.trim() == targetNum) {
        return q.solvedAt;
      }
      if (q.title.trim().toLowerCase() == targetTitle) {
        return q.solvedAt;
      }
    }
    return assignment.createdAt;
  }

  Widget _buildMemberCohortPlanBody({
    required String? uid,
    required AsyncValue<List<CohortAssignment>> assignmentsAsync,
    required List<SolvedQuestion> solvedQuestions,
  }) {
    final n = context.nothing;
    return assignmentsAsync.when(
      loading: () => const LeetCodeLoadingSkeleton(itemCount: 3),
      error: (err, _) => Center(
        child: Text(
          'Error loading cohort plan: $err',
          style: const TextStyle(color: AppColors.dangerRed),
        ),
      ),
      data: (allAssignments) {
        if (uid == null) return const SizedBox.shrink();
        final mine = allAssignments.where((a) => a.isAssignedTo(uid)).toList();

        // Build recently completed list sorted by latest solve timestamp.
        final completedMine = mine.where((a) => a.isCompletedBy(uid)).toList()
          ..sort(
            (a, b) => _completedTimestampFor(b, solvedQuestions)
                .compareTo(_completedTimestampFor(a, solvedQuestions)),
          );

        final filtered = mine.where((a) {
          final done = a.isCompletedBy(uid);
          if (_statusFilter == 'Todo' && done) return false;
          if (_statusFilter == 'Solved' && !done) return false;
          if (_difficultyFilter != 'All' && a.difficulty != _difficultyFilter) {
            return false;
          }
          return true;
        }).toList();

        if (_statusFilter == 'Solved') {
          filtered.sort(
            (a, b) => _completedTimestampFor(b, solvedQuestions)
                .compareTo(_completedTimestampFor(a, solvedQuestions)),
          );
        }

        final showRecentSection =
            _statusFilter == 'Todo' && completedMine.isNotEmpty;

        if (filtered.isEmpty && !showRecentSection) {
          return LeetCodeEmptyState(
            icon: Icons.assignment_turned_in_outlined,
            title: mine.isEmpty ? 'No Assigned Problems' : 'No Matching Tasks',
            subtitle: mine.isEmpty
                ? 'Problems assigned to you or the whole squad by your admin will appear here.'
                : 'Try adjusting the status or difficulty filters above.',
          );
        }

        final recentPreview = completedMine.take(5).toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 164),
          children: [
            if (filtered.isEmpty)
              const NothingCard(
                showDotGrid: true,
                child: LeetCodeEmptyState(
                  icon: Icons.check_circle_outline_rounded,
                  title: 'All Caught Up',
                  subtitle:
                      'You have finished all pending problems matching this filter.',
                ),
              )
            else
              ...List.generate(filtered.length, (index) {
                final a = filtered[index];
                return Padding(
                  padding: EdgeInsets.only(
                    bottom: index == filtered.length - 1 ? 0 : 10,
                  ),
                  child: _buildAssignmentCard(uid, a, n),
                );
              }),
            if (showRecentSection) ...[
              const SizedBox(height: 22),
              LeetCodeSectionHeader(
                title: 'Recently Completed',
                count: completedMine.length,
                trailing: completedMine.length > recentPreview.length
                    ? TextButton(
                        onPressed: () =>
                            setState(() => _statusFilter = 'Solved'),
                        child: Text(
                          'VIEW ALL',
                          style: AppTheme.mono(
                            color: AppColors.nothingRed,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      )
                    : null,
              ),
              const SizedBox(height: 6),
              NothingCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: List.generate(recentPreview.length, (i) {
                    final a = recentPreview[i];
                    final completedAt =
                        _completedTimestampFor(a, solvedQuestions);
                    final dateLabel =
                        DateFormat('MMM d').format(completedAt).toUpperCase();
                    final hairline =
                        n.isDark ? AppColors.darkHairline : n.border;

                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        border: i == 0
                            ? null
                            : Border(top: BorderSide(color: hairline)),
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: 'Mark as Todo',
                            visualDensity: VisualDensity.compact,
                            onPressed: () => _onToggleAssignment(uid, a),
                            icon: const Icon(
                              Icons.check_circle_rounded,
                              size: 20,
                              color: AppColors.solvedGreen,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  a.displayTitle,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: n.textPrimary,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      '$dateLabel // ${a.isForAll ? "COHORT ALL" : "ASSIGNED"}',
                                      style: AppTheme.mono(
                                        color: n.textMuted,
                                        fontSize: 9.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          LeetDifficultyTag(
                            difficulty: a.difficulty,
                            compact: true,
                          ),
                          if (a.url != null)
                            IconButton(
                              tooltip: 'Open Problem',
                              visualDensity: VisualDensity.compact,
                              icon: Icon(
                                Icons.open_in_new_rounded,
                                size: 15,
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
                        ],
                      ),
                    );
                  }),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildAssignmentCard(
    String uid,
    CohortAssignment a,
    NothingPalette n,
  ) {
    final done = a.isCompletedBy(uid);
    return NothingCard(
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
      borderColor: !done && a.isOverdue
          ? AppColors.nothingRed.withValues(alpha: 0.55)
          : n.border,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: () => _onToggleAssignment(uid, a),
            icon: Icon(
              done
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 21,
              color: done ? AppColors.solvedGreen : n.textMuted,
            ),
          ),
          const SizedBox(width: 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        a.displayTitle,
                        style: TextStyle(
                          color: done ? n.textMuted : n.textPrimary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          decoration: done ? TextDecoration.lineThrough : null,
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
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    LeetTopicTag(
                      label: a.isForAll ? 'COHORT ALL' : 'ASSIGNED',
                    ),
                    if (a.dueDateKey != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: !done && a.isOverdue
                              ? AppColors.nothingRedTint
                              : n.pill,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: !done && a.isOverdue
                                ? AppColors.nothingRed.withValues(alpha: 0.55)
                                : n.border,
                          ),
                        ),
                        child: Text(
                          !done && a.isOverdue
                              ? 'DUE ${a.dueDateKey} • LATE'
                              : 'DUE ${a.dueDateKey}',
                          style: AppTheme.mono(
                            color: !done && a.isOverdue
                                ? AppColors.nothingRed
                                : n.textSecondary,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ...a.topics.take(2).map((t) => LeetTopicTag(label: t)),
                  ],
                ),
                if (a.note != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    a.note!,
                    style: TextStyle(
                      color: n.textSecondary,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (a.url != null)
            IconButton(
              tooltip: 'Open Problem',
              visualDensity: VisualDensity.compact,
              icon: Icon(
                Icons.open_in_new_rounded,
                size: 16,
                color: n.accent,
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
        ],
      ),
    );
  }
}

class _PixelFilterPill extends StatelessWidget {
  const _PixelFilterPill({
    required this.label,
    required this.selected,
    this.accentColor,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color? accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    final activeColor = accentColor ?? n.accent;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? activeColor.withValues(alpha: 0.16) : n.recessed,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? activeColor.withValues(alpha: 0.75) : n.border,
          ),
        ),
        child: Text(
          label.toUpperCase(),
          style: AppTheme.mono(
            color: selected ? activeColor : n.textSecondary,
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
