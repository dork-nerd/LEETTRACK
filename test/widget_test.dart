import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leettrack/main.dart';
import 'package:leettrack/models/cohort_assignment.dart';
import 'package:leettrack/models/cohort_config.dart';
import 'package:leettrack/screens/auth_screen.dart';
import 'package:leettrack/services/leetcode_lookup_service.dart';
import 'package:leettrack/theme/app_theme.dart';
import 'package:leettrack/widgets/leetcode_badges.dart';
import 'package:leettrack/widgets/leetcode_progress_ring.dart';
import 'package:leettrack/widgets/nothing_primitives.dart';

void main() {
  testWidgets('renders Firebase setup guidance when unconfigured', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: LeetTrackApp(firebaseReady: false),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Firebase Setup Required'), findsOneWidget);
    expect(find.textContaining('flutterfire configure'), findsOneWidget);
  });

  testWidgets('AuthScreen renders Nothing OS LEETTRACK (1) and Google Sign-In only', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const AuthScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('LEETTRACK (1)'), findsOneWidget);
    expect(find.text('DAILY CODING COHORT'), findsOneWidget);
    expect(find.text('CONTINUE WITH GOOGLE'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(TextFormField), findsNothing);
  });

  testWidgets('Nothing OS primitives render accurately', (
    WidgetTester tester,
  ) async {
    bool toggled = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return Padding(
                padding: const EdgeInsets.all(16),
                child: NothingCard(
                  showDotGrid: true,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const DotMetric(
                        value: '14',
                        label: 'DAY STREAK',
                        statusDotColor: AppColors.nothingRed,
                      ),
                      const SizedBox(height: 12),
                      const DotProgressBar(progress: 0.5, dotCount: 10),
                      const SizedBox(height: 12),
                      NothingSwitch(
                        value: toggled,
                        onChanged: (v) => setState(() => toggled = v),
                      ),
                      const SizedBox(height: 12),
                      NothingPillButton(
                        label: 'ACTION',
                        onPressed: () {},
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );

    expect(find.text('14'), findsOneWidget);
    expect(find.text('DAY STREAK'), findsOneWidget);
    expect(find.text('ACTION'), findsOneWidget);
    await tester.tap(find.byType(NothingSwitch));
    await tester.pumpAndSettle();
  });

  testWidgets('LeetCodeProgressRing and LeetDifficultyTag render pixel counts', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: const Scaffold(
          body: Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              children: [
                LeetCodeProgressRing(
                  easyCount: 12,
                  mediumCount: 8,
                  hardCount: 3,
                ),
                SizedBox(height: 12),
                LeetDifficultyTag(difficulty: 'Medium', count: 8),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.text('23'), findsOneWidget);
    expect(find.text('SOLVED'), findsOneWidget);
    expect(find.text('MEDIUM 8'), findsOneWidget);
  });

  test('LeetCodeLookupService resolves problem #1 and #146 from catalog asset',
      () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final service = LeetCodeLookupService();

    final p1 = await service.lookupByNumber('001');
    expect(p1, isNotNull);
    expect(p1!.number, '1');
    expect(p1.title, 'Two Sum');
    expect(p1.difficulty, 'Easy');
    expect(p1.topics, containsAll(['Array', 'Hash Table']));
    expect(p1.url, 'https://leetcode.com/problems/two-sum/');

    final p146 = await service.lookupByNumber('146');
    expect(p146, isNotNull);
    expect(p146!.title, 'LRU Cache');
    expect(p146.difficulty, 'Medium');

    final p4148 = await service.lookupByNumber('4148');
    expect(p4148, isNotNull);
    expect(p4148!.title, 'Total Character Score');
    expect(p4148.difficulty, 'Easy');
    expect(p4148.url, 'https://leetcode.com/problems/total-character-score/');
  });

  test('CohortConfig.isEmailAllowed enforces normalized allowlist when enabled',
      () {
    final openCohort = CohortConfig.fromMap({
      'cohortName': 'DSA 50',
      'inviteCode': 'ABCD23',
      'maxMembers': 50,
      'memberCount': 1,
      'isRegistrationOpen': true,
      'restrictByEmail': false,
      'allowedEmails': ['only@gmail.com'],
    });
    expect(openCohort.isEmailAllowed('anyone@gmail.com'), isTrue);

    final restricted = CohortConfig.fromMap({
      'cohortName': 'DSA 50',
      'inviteCode': 'ABCD23',
      'maxMembers': 50,
      'memberCount': 1,
      'isRegistrationOpen': true,
      'restrictByEmail': true,
      'allowedEmails': ['  Alice@Gmail.com ', 'bob@example.com'],
    });
    expect(restricted.isEmailAllowed('alice@gmail.com'), isTrue);
    expect(restricted.isEmailAllowed('BOB@EXAMPLE.COM '), isTrue);
    expect(restricted.isEmailAllowed('intruder@gmail.com'), isFalse);
    expect(restricted.isEmailAllowed(null), isFalse);
  });

  test('CohortAssignment handles targeted vs all-member targeting & progress',
      () {
    final activeUids = ['u1', 'u2', 'u3'];
    final allTask = CohortAssignment.fromMap({
      'questionNumber': '1',
      'title': 'Two Sum',
      'difficulty': 'Easy',
      'isForAll': true,
      'assignedToUids': <String>[],
      'completedByUids': ['u1', 'u3'],
      'createdByUid': 'u1',
      'createdByName': 'Mohit',
    }, id: 'a1');

    expect(allTask.displayTitle, '1. Two Sum');
    expect(allTask.isAssignedTo('u2'), isTrue);
    expect(allTask.completedCountFor(activeUids), 2);
    expect(allTask.pendingCountFor(activeUids), 1);

    final targeted = CohortAssignment.fromMap({
      'questionNumber': '146',
      'title': 'LRU Cache',
      'difficulty': 'Medium',
      'isForAll': false,
      'assignedToUids': ['u1', 'u2'],
      'completedByUids': ['u1'],
      'dueDateKey': '2020-01-01',
      'createdByUid': 'u1',
      'createdByName': 'Mohit',
    }, id: 'a2');

    expect(targeted.isAssignedTo('u2'), isTrue);
    expect(targeted.isAssignedTo('u3'), isFalse);
    expect(targeted.isCompletedBy('u1'), isTrue);
    expect(targeted.isCompletedBy('u2'), isFalse);
    expect(targeted.completedCountFor(activeUids), 1);
    expect(targeted.pendingCountFor(activeUids), 1);
    expect(targeted.isOverdue, isTrue);
  });
}
