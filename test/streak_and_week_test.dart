import 'package:flutter_test/flutter_test.dart';
import 'package:leettrack/models/cohort_config.dart';
import 'package:leettrack/models/user_profile.dart';
import 'package:leettrack/utils/invite_code_generator.dart';
import 'package:leettrack/utils/report_formatter.dart';
import 'package:leettrack/utils/streak_calculator.dart';
import 'package:leettrack/utils/week_helper.dart';

void main() {
  group('WeekHelper', () {
    test('formats local date keys as YYYY-MM-DD', () {
      expect(WeekHelper.toDateKey(DateTime(2026, 3, 5)), '2026-03-05');
      expect(WeekHelper.toDateKey(DateTime(2026, 12, 17)), '2026-12-17');
    });

    test('computes ISO-8601 week keys accurately including year boundaries', () {
      expect(WeekHelper.isoWeekKey(DateTime(2026, 12, 17)), '2026-W51');
      expect(WeekHelper.isoWeekKey(DateTime(2026, 12, 31)), '2026-W53');
      expect(WeekHelper.isoWeekKey(DateTime(2025, 12, 29)), '2026-W01');
    });

    test('resets effective weekly count when stored week key does not match', () {
      final now = DateTime(2026, 12, 17);
      expect(
        WeekHelper.effectiveWeeklyCount(
          storedWeeklyKey: '2026-W50',
          storedWeeklyCount: 9,
          now: now,
        ),
        0,
      );
      expect(
        WeekHelper.effectiveWeeklyCount(
          storedWeeklyKey: '2026-W51',
          storedWeeklyCount: 9,
          now: now,
        ),
        9,
      );
    });
  });

  group('StreakCalculator', () {
    test('effectiveCurrentStreak returns 0 when lastSolvedDate is 2+ days old', () {
      final now = DateTime(2026, 12, 17, 22, 0);
      expect(
        StreakCalculator.effectiveCurrentStreak(
          storedStreak: 5,
          lastSolvedDate: '2026-12-17',
          now: now,
        ),
        5,
      );
      expect(
        StreakCalculator.effectiveCurrentStreak(
          storedStreak: 5,
          lastSolvedDate: '2026-12-16',
          now: now,
        ),
        5,
      );
      expect(
        StreakCalculator.effectiveCurrentStreak(
          storedStreak: 5,
          lastSolvedDate: '2026-12-15',
          now: now,
        ),
        0,
      );
    });

    test('recomputes streak from distinct dates and handles multiple solves/day & backdates', () {
      final now = DateTime(2026, 12, 17);
      final result = StreakCalculator.computeFromDateKeys(
        [
          '2026-12-01',
          '2026-12-02',
          '2026-12-03',
          '2026-12-04',
          '2026-12-15',
          '2026-12-16',
          '2026-12-16',
          '2026-12-17',
          '2026-12-17',
        ],
        now: now,
      );

      expect(result.currentStreak, 3);
      expect(result.longestStreak, 4);
      expect(result.lastSolvedDate, '2026-12-17');
    });

    test('restores broken streak when missing yesterday log is backdated', () {
      final now = DateTime(2026, 12, 17);
      final beforeBackdate = StreakCalculator.computeFromDateKeys(
        ['2026-12-15', '2026-12-17'],
        now: now,
      );
      expect(beforeBackdate.currentStreak, 1);

      final afterBackdate = StreakCalculator.computeFromDateKeys(
        ['2026-12-15', '2026-12-16', '2026-12-17'],
        now: now,
      );
      expect(afterBackdate.currentStreak, 3);
      expect(afterBackdate.longestStreak, 3);
    });
  });

  group('InviteCodeGenerator & ReportFormatter', () {
    test('generates 6-char uppercase code excluding 0, O, 1, I', () {
      for (var i = 0; i < 40; i++) {
        final code = InviteCodeGenerator.generate();
        expect(code.length, 6);
        expect(code, code.toUpperCase());
        expect(RegExp(r'[0O1I]').hasMatch(code), isFalse);
      }
    });

    test('formats Discord weekly report and CSV cleanly', () {
      final now = DateTime(2026, 12, 17);
      final user = UserProfile(
        uid: 'u1',
        username: 'Aarav',
        email: 'aarav@example.com',
        leetcodeHandle: 'aarav_lc',
        role: 'admin',
        isActive: true,
        easyCount: 10,
        mediumCount: 8,
        hardCount: 2,
        totalCount: 20,
        currentStreak: 4,
        longestStreak: 6,
        lastSolvedDate: '2026-12-17',
        weeklyKey: '2026-W51',
        weeklyCount: 5,
        weeklyDailyCounts: WeekHelper.emptyWeeklyDailyCounts(),
        checklistPendingCount: 3,
        createdAt: now,
      );
      const cohort = CohortConfig(
        cohortName: 'DSA 50 Squad',
        inviteCode: 'DSA50X',
        maxMembers: 50,
        memberCount: 1,
        isRegistrationOpen: true,
      );

      final report = ReportFormatter.buildDiscordWeeklyReport(
        [user],
        cohort: cohort,
        now: now,
      );
      expect(report, contains('DSA 50 Squad — Weekly Report (2026-W51)'));
      expect(report, contains('Aarav'));

      final csvNoEmail = ReportFormatter.buildWeeklyCsv([user], now: now);
      expect(csvNoEmail, contains('Username,LeetCodeHandle,Role'));
      expect(csvNoEmail, isNot(contains('aarav@example.com')));

      final csvWithEmail = ReportFormatter.buildWeeklyCsv(
        [user],
        includeEmail: true,
        now: now,
      );
      expect(csvWithEmail, contains('Username,Email,LeetCodeHandle'));
      expect(csvWithEmail, contains('Aarav,aarav@example.com,aarav_lc,admin,true,5,4'));
    });
  });
}
