import '../models/cohort_config.dart';
import '../models/user_profile.dart';
import 'week_helper.dart';

abstract final class ReportFormatter {
  static String buildDiscordWeeklyReport(
    List<UserProfile> members, {
    CohortConfig? cohort,
    DateTime? now,
  }) {
    final active = members.where((m) => m.isActive).toList()
      ..sort((a, b) {
        final wkCompare =
            b.effectiveWeeklyCount(now).compareTo(a.effectiveWeeklyCount(now));
        if (wkCompare != 0) return wkCompare;
        final streakCompare =
            b.effectiveStreak(now).compareTo(a.effectiveStreak(now));
        if (streakCompare != 0) return streakCompare;
        return b.totalCount.compareTo(a.totalCount);
      });

    final weekKey = WeekHelper.isoWeekKey(now);
    final squadName = cohort?.cohortName ?? 'DSA 50 Squad';
    final totalWeekly = active.fold<int>(
      0,
      (sum, m) => sum + m.effectiveWeeklyCount(now),
    );
    final solvedTodayCount = active.where((m) => m.solvedToday(now)).length;

    final buf = StringBuffer()
      ..writeln('**$squadName — Weekly Report ($weekKey)**')
      ..writeln(
        'Members: ${active.length}/${cohort?.maxMembers ?? 50} | '
        'Solved Today: $solvedTodayCount | Group Weekly Solves: $totalWeekly',
      )
      ..writeln('```');

    for (var i = 0; i < active.length; i++) {
      final m = active[i];
      final rank = (i + 1).toString().padLeft(2, ' ');
      final wk = m.effectiveWeeklyCount(now);
      final streak = m.effectiveStreak(now);
      final name = m.username.padRight(16).substring(0, m.username.length > 16 ? 16 : m.username.length).padRight(16);
      buf.writeln(
        '#$rank $name | Wk: ${wk.toString().padLeft(2)} | '
        'Streak: ${streak.toString().padLeft(2)}d | '
        'Total: ${m.totalCount.toString().padLeft(3)} (E:${m.easyCount}/M:${m.mediumCount}/H:${m.hardCount})',
      );
    }

    buf.writeln('```');
    return buf.toString().trimRight();
  }

  static String buildWeeklyCsv(
    List<UserProfile> members, {
    bool includeEmail = false,
    DateTime? now,
  }) {
    final sorted = [...members]..sort(
        (a, b) =>
            b.effectiveWeeklyCount(now).compareTo(a.effectiveWeeklyCount(now)),
      );

    final buf = StringBuffer()
      ..writeln(
        includeEmail
            ? 'Username,Email,LeetCodeHandle,Role,IsActive,WeeklyCount,CurrentStreak,LongestStreak,Easy,Medium,Hard,Total,LastSolvedDate'
            : 'Username,LeetCodeHandle,Role,IsActive,WeeklyCount,CurrentStreak,LongestStreak,Easy,Medium,Hard,Total,LastSolvedDate',
      );

    for (final m in sorted) {
      buf.writeln([
        _csvEscape(m.username),
        if (includeEmail) _csvEscape(m.email),
        _csvEscape(m.leetcodeHandle ?? ''),
        m.role,
        m.isActive,
        m.effectiveWeeklyCount(now),
        m.effectiveStreak(now),
        m.longestStreak,
        m.easyCount,
        m.mediumCount,
        m.hardCount,
        m.totalCount,
        m.lastSolvedDate ?? '',
      ].join(','));
    }

    return buf.toString().trimRight();
  }

  static String _csvEscape(String value) {
    if (value.contains(',') || value.contains('"') || value.contains('\n')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }
}
