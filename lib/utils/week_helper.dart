/// Utilities for local calendar date keys (`YYYY-MM-DD`) and ISO-8601 week keys (`YYYY-Www`).
abstract final class WeekHelper {
  static const List<String> weekDays = <String>[
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  /// Formats a [DateTime] into a local calendar date string `YYYY-MM-DD`.
  static String toDateKey(DateTime date) {
    final local = date.toLocal();
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Parses a `YYYY-MM-DD` date key into a local [DateTime] at midnight.
  static DateTime? parseDateKey(String? key) {
    if (key == null || key.length != 10) return null;
    final parts = key.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  /// Converts a `YYYY-MM-DD` key into a UTC-normalized midnight date for safe day-diff math.
  static DateTime? parseDateKeyUtc(String? key) {
    final local = parseDateKey(key);
    if (local == null) return null;
    return DateTime.utc(local.year, local.month, local.day);
  }

  static String todayKey([DateTime? now]) => toDateKey(now ?? DateTime.now());

  static String yesterdayKey([DateTime? now]) {
    final base = (now ?? DateTime.now()).toLocal();
    final yesterday = DateTime(base.year, base.month, base.day - 1);
    return toDateKey(yesterday);
  }

  /// Computes the ISO-8601 week key (`YYYY-Www`, e.g. `2026-W51`) for [date].
  static String isoWeekKey([DateTime? date]) {
    final local = (date ?? DateTime.now()).toLocal();
    final utcDate = DateTime.utc(local.year, local.month, local.day);
    final thursday = utcDate.add(Duration(days: DateTime.thursday - utcDate.weekday));
    final isoYear = thursday.year;
    final jan1 = DateTime.utc(isoYear, 1, 1);
    final weekNumber = (thursday.difference(jan1).inDays ~/ 7) + 1;
    return '$isoYear-W${weekNumber.toString().padLeft(2, '0')}';
  }

  /// Returns short weekday label (`Mon`..`Sun`) for a local date.
  static String weekdayShort(DateTime date) {
    final local = date.toLocal();
    return weekDays[local.weekday - 1];
  }

  static Map<String, int> emptyWeeklyDailyCounts() {
    return {for (final day in weekDays) day: 0};
  }

  /// Returns non-negative days elapsed since [lastSolvedDate] (`0` = today, `1` = yesterday).
  /// Returns `null` if [lastSolvedDate] is null or invalid.
  static int? daysSinceLastSolved(String? lastSolvedDate, [DateTime? now]) {
    final solvedUtc = parseDateKeyUtc(lastSolvedDate);
    if (solvedUtc == null) return null;
    final base = (now ?? DateTime.now()).toLocal();
    final todayUtc = DateTime.utc(base.year, base.month, base.day);
    final diff = todayUtc.difference(solvedUtc).inDays;
    return diff < 0 ? 0 : diff;
  }

  /// Normalizes weekly counts: returns `0` if [storedWeeklyKey] does not match [currentWeekKey].
  static int effectiveWeeklyCount({
    required String? storedWeeklyKey,
    required int storedWeeklyCount,
    DateTime? now,
  }) {
    if (storedWeeklyKey != isoWeekKey(now)) return 0;
    return storedWeeklyCount < 0 ? 0 : storedWeeklyCount;
  }

  /// Returns Mon-Sun counts for the current week, resetting cleanly if week rolled over.
  static Map<String, int> effectiveWeeklyDailyCounts({
    required String? storedWeeklyKey,
    required Map<String, int> storedCounts,
    DateTime? now,
  }) {
    if (storedWeeklyKey != isoWeekKey(now)) {
      return emptyWeeklyDailyCounts();
    }
    return {
      for (final day in weekDays) day: storedCounts[day] ?? 0,
    };
  }
}
