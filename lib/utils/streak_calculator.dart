import 'week_helper.dart';

class StreakResult {
  const StreakResult({
    required this.currentStreak,
    required this.longestStreak,
    required this.lastSolvedDate,
  });

  final int currentStreak;
  final int longestStreak;
  final String? lastSolvedDate;
}

/// Computes and validates streaks strictly by local calendar dates (`YYYY-MM-DD`).
abstract final class StreakCalculator {
  /// Returns the effective current streak for display without requiring server writes.
  /// If [lastSolvedDate] is neither today nor yesterday, the streak is broken (`0`).
  static int effectiveCurrentStreak({
    required int storedStreak,
    required String? lastSolvedDate,
    DateTime? now,
  }) {
    if (storedStreak <= 0 || lastSolvedDate == null) return 0;
    final today = WeekHelper.todayKey(now);
    final yesterday = WeekHelper.yesterdayKey(now);
    if (lastSolvedDate == today || lastSolvedDate == yesterday) {
      return storedStreak;
    }
    return 0;
  }

  /// Recomputes `currentStreak`, `longestStreak`, and `lastSolvedDate` from distinct
  /// `solvedDateKey` values so backdated logs and deletions stay exact.
  static StreakResult computeFromDateKeys(
    Iterable<String> dateKeys, {
    DateTime? now,
  }) {
    final uniqueUtcDates = <DateTime>{};
    for (final key in dateKeys) {
      final parsed = WeekHelper.parseDateKeyUtc(key);
      if (parsed != null) {
        uniqueUtcDates.add(parsed);
      }
    }

    if (uniqueUtcDates.isEmpty) {
      return const StreakResult(
        currentStreak: 0,
        longestStreak: 0,
        lastSolvedDate: null,
      );
    }

    final sorted = uniqueUtcDates.toList()..sort();

    // Compute longest streak across all distinct days.
    var longest = 1;
    var run = 1;
    for (var i = 1; i < sorted.length; i++) {
      final diff = sorted[i].difference(sorted[i - 1]).inDays;
      if (diff == 1) {
        run += 1;
        if (run > longest) longest = run;
      } else {
        run = 1;
      }
    }

    final lastDate = sorted.last;
    final lastSolvedDate = _utcToDateKey(lastDate);

    final base = (now ?? DateTime.now()).toLocal();
    final todayUtc = DateTime.utc(base.year, base.month, base.day);
    final yesterdayUtc = todayUtc.subtract(const Duration(days: 1));

    // Only count active streak up to today/yesterday.
    final eligibleDates = sorted.where((d) => !d.isAfter(todayUtc)).toList();
    var current = 0;
    if (eligibleDates.isNotEmpty) {
      final latestEligible = eligibleDates.last;
      if (latestEligible == todayUtc || latestEligible == yesterdayUtc) {
        current = 1;
        for (var i = eligibleDates.length - 1; i > 0; i--) {
          final diff = eligibleDates[i].difference(eligibleDates[i - 1]).inDays;
          if (diff == 1) {
            current += 1;
          } else {
            break;
          }
        }
      }
    }

    return StreakResult(
      currentStreak: current,
      longestStreak: longest,
      lastSolvedDate: lastSolvedDate,
    );
  }

  static String _utcToDateKey(DateTime utcDate) {
    final y = utcDate.year.toString().padLeft(4, '0');
    final m = utcDate.month.toString().padLeft(2, '0');
    final d = utcDate.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}
