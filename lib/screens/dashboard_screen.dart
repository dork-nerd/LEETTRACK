import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/solved_question.dart';
import '../models/user_profile.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../utils/week_helper.dart';
import '../widgets/leetcode_badges.dart';
import '../widgets/leetcode_card.dart';
import '../widgets/leetcode_progress_ring.dart';
import '../widgets/log_question_sheet.dart';
import '../widgets/nothing_primitives.dart';
import '../widgets/weekly_bar_chart.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = context.nothing;
    final profileAsync = ref.watch(currentUserProfileProvider);
    final cohortAsync = ref.watch(cohortConfigProvider);
    final solvedAsync = ref.watch(mySolvedQuestionsProvider);

    final profile = profileAsync.valueOrNull;
    final cohortName = cohortAsync.valueOrNull?.cohortName ?? 'SQUAD // 50';

    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: LeetCodeTopBar(
        title: 'Dashboard',
        subtitle: cohortName,
        actions: [
          if (profile != null)
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: LeetStreakPill(streak: profile.effectiveStreak()),
            ),
        ],
      ),
      floatingActionButton: profile == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(bottom: 64),
              child: FloatingActionButton(
                onPressed: () async {
                  final saved = await LogQuestionSheet.show(
                    context,
                    uid: profile.uid,
                  );
                  if (saved == true && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Submission logged & streak updated.'),
                      ),
                    );
                  }
                },
                backgroundColor: AppColors.nothingRed,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: const CircleBorder(),
                tooltip: 'Log Solved Problem',
                child: const Icon(Icons.add_rounded, size: 26),
              ),
            ),
      body: profileAsync.when(
        loading: () => const LeetCodeLoadingSkeleton(itemCount: 4),
        error: (err, _) => Center(
          child: Text(
            'Error loading progress: $err',
            style: const TextStyle(color: AppColors.dangerRed),
          ),
        ),
        data: (user) {
          if (user == null) {
            return const LeetCodeLoadingSkeleton(itemCount: 3);
          }

          final effectiveStreak = user.effectiveStreak();
          final solvedToday = user.solvedToday();
          final weeklyCount = user.effectiveWeeklyCount();
          final weeklyDaily = user.effectiveWeeklyDailyCounts();
          final todayKey = WeekHelper.todayKey();
          final todaySolvedList = solvedAsync.valueOrNull
              ?.where((q) => q.solvedDateKey == todayKey)
              .length;
          final todayCount =
              todaySolvedList ?? (solvedToday ? 1 : 0);

          return RefreshIndicator(
            color: AppColors.nothingRed,
            onRefresh: () async {
              ref.invalidate(currentUserProfileProvider);
              ref.invalidate(mySolvedQuestionsProvider);
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 164),
              children: [
                NothingSlideIn(
                  delayMs: 0,
                  child: _BentoTopRow(
                    user: user,
                    effectiveStreak: effectiveStreak,
                    solvedToday: solvedToday,
                    todayCount: todayCount,
                  ),
                ),
                const SizedBox(height: 12),
                NothingSlideIn(
                  delayMs: 60,
                  child: NothingCard(
                    showDotGrid: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'DIFFICULTY BREAKDOWN',
                              style: AppTheme.mono(
                                color: n.textSecondary,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '@${user.leetcodeHandle ?? "unknown"}',
                              style: AppTheme.mono(
                                color: n.textMuted,
                                fontSize: 10.5,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        LeetCodeProgressRing(
                          easyCount: user.easyCount,
                          mediumCount: user.mediumCount,
                          hardCount: user.hardCount,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                NothingSlideIn(
                  delayMs: 120,
                  child: NothingCard(
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'WEEKLY PROGRESS',
                                style: AppTheme.mono(
                                  color: n.textSecondary,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: n.recessed,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: n.border),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: const BoxDecoration(
                                      color: AppColors.nothingRed,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '$weeklyCount THIS WK',
                                    style: AppTheme.mono(
                                      color: n.textPrimary,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        WeeklyBarChart(dailyCounts: weeklyDaily),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                LeetCodeSectionHeader(
                  title: 'Recent Activity',
                  count: solvedAsync.valueOrNull?.length,
                ),
                const SizedBox(height: 4),
                solvedAsync.when(
                  loading: () => const LeetCodeLoadingSkeleton(itemCount: 3),
                  error: (err, _) => Text(
                    'Failed to load submissions: $err',
                    style: const TextStyle(color: AppColors.dangerRed),
                  ),
                  data: (questions) {
                    if (questions.isEmpty) {
                      return const NothingCard(
                        child: LeetCodeEmptyState(
                          icon: Icons.grid_view_rounded,
                          title: 'No Activity Yet',
                          subtitle:
                              'Tap + and enter a problem number to start your streak.',
                        ),
                      );
                    }
                    return NothingSlideIn(
                      delayMs: 160,
                      child: NothingCard(
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: List.generate(questions.length, (i) {
                            final q = questions[i];
                            return _RecentAcRow(
                              question: q,
                              showTopBorder: i > 0,
                              onDelete: () =>
                                  _confirmDelete(context, ref, user.uid, q),
                            );
                          }),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    String uid,
    SolvedQuestion question,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Submission?'),
        content: Text(
          'Delete "${question.displayTitle}"? Your totals, weekly count, and streak will be recalculated.',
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
            child: const Text('DELETE'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await ref.read(firebaseServiceProvider).deleteSolvedQuestion(
              uid: uid,
              question: question,
            );
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Submission removed and streak recalculated.'),
            ),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Delete failed: $e')),
          );
        }
      }
    }
  }
}

class _BentoTopRow extends StatelessWidget {
  const _BentoTopRow({
    required this.user,
    required this.effectiveStreak,
    required this.solvedToday,
    required this.todayCount,
  });

  final UserProfile user;
  final int effectiveStreak;
  final bool solvedToday;
  final int todayCount;

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: NothingCard(
              showDotGrid: true,
              borderColor:
                  solvedToday ? n.border : AppColors.nothingRed.withValues(alpha: 0.45),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  DotMetric(
                    value: '$effectiveStreak',
                    label: 'STREAK',
                    valueSize: 38,
                    statusDotColor: solvedToday
                        ? AppColors.solvedGreen
                        : AppColors.nothingRed,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'BEST // ${user.longestStreak}',
                    style: AppTheme.mono(
                      color: n.textMuted,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: NothingCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  DotMetric(
                    value: '$todayCount',
                    label: 'TODAY',
                    valueSize: 38,
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3.5,
                    ),
                    decoration: BoxDecoration(
                      color: solvedToday ? n.recessed : AppColors.nothingRedTint,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: solvedToday
                            ? n.border
                            : AppColors.nothingRed.withValues(alpha: 0.55),
                      ),
                    ),
                    child: Text(
                      solvedToday ? 'DONE' : 'PENDING',
                      style: AppTheme.mono(
                        color: solvedToday
                            ? n.textPrimary
                            : AppColors.nothingRed,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentAcRow extends StatelessWidget {
  const _RecentAcRow({
    required this.question,
    required this.showTopBorder,
    required this.onDelete,
  });

  final SolvedQuestion question;
  final bool showTopBorder;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final n = context.nothing;
    final dateLabel = DateFormat('MMM d').format(question.solvedAt).toUpperCase();
    final hairline = n.isDark ? AppColors.darkHairline : n.border;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        border: showTopBorder ? Border(top: BorderSide(color: hairline)) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  question.displayTitle,
                  style: TextStyle(
                    color: n.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              LeetDifficultyTag(difficulty: question.difficulty, compact: true),
              if (question.url != null)
                IconButton(
                  tooltip: 'Open Problem',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    Icons.open_in_new_rounded,
                    size: 16,
                    color: n.textSecondary,
                  ),
                  onPressed: () async {
                    final uri = Uri.tryParse(question.url!);
                    if (uri != null) {
                      await launchUrl(
                        uri,
                        mode: LaunchMode.externalApplication,
                      );
                    }
                  },
                ),
              IconButton(
                tooltip: 'Delete',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 17,
                  color: n.textMuted,
                ),
                onPressed: onDelete,
              ),
            ],
          ),
          const SizedBox(height: 5),
          if (question.notes != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                question.notes!,
                style: TextStyle(
                  color: n.textSecondary,
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
            ),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '$dateLabel // ${question.solvedDateKey}',
                style: AppTheme.mono(color: n.textMuted, fontSize: 10),
              ),
              ...question.tags.map((t) => LeetTopicTag(label: t)),
            ],
          ),
        ],
      ),
    );
  }
}
