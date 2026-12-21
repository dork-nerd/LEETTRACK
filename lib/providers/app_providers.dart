import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/checklist_item.dart';
import '../models/cohort_assignment.dart';
import '../models/cohort_config.dart';
import '../models/solved_question.dart';
import '../models/user_profile.dart';
import '../services/firebase_service.dart';
import '../services/leetcode_lookup_service.dart';

enum AppSection {
  progress,
  problems,
  ranking,
  admin,
  profile,
}

final activeSectionProvider = StateProvider<AppSection>(
  (ref) => AppSection.progress,
);

final leetcodeLookupServiceProvider = Provider<LeetCodeLookupService>(
  (ref) => LeetCodeLookupService(),
);

/// Persisted ThemeMode controller (Dark Mode by default, optional Light Mode toggle).
class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier() : super(ThemeMode.dark) {
    _load();
  }

  static const String _prefKey = 'leettrack_theme_mode';

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefKey);
      if (saved == 'light') {
        state = ThemeMode.light;
      } else {
        state = ThemeMode.dark;
      }
    } catch (_) {}
  }

  Future<void> toggle() async {
    final next = state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    state = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, next == ThemeMode.light ? 'light' : 'dark');
    } catch (_) {}
  }
}

final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>(
  (ref) => ThemeModeNotifier(),
);

final firebaseServiceProvider = Provider<FirebaseService>(
  (ref) => FirebaseService(),
);

final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(firebaseServiceProvider).authStateChanges();
});

final currentUserProfileProvider = StreamProvider<UserProfile?>((ref) {
  final authAsync = ref.watch(authStateProvider);
  final user = authAsync.valueOrNull;
  if (user == null) return Stream.value(null);
  return ref.watch(firebaseServiceProvider).watchUserProfile(user.uid);
});

final cohortConfigProvider = StreamProvider<CohortConfig?>((ref) {
  final authAsync = ref.watch(authStateProvider);
  if (authAsync.valueOrNull == null) return Stream.value(null);
  return ref.watch(firebaseServiceProvider).watchCohortConfig();
});

/// Single collection read for all active members (Friends Leaderboard).
final activeMembersProvider = StreamProvider<List<UserProfile>>((ref) {
  final authAsync = ref.watch(authStateProvider);
  if (authAsync.valueOrNull == null) return Stream.value(const []);
  return ref.watch(firebaseServiceProvider).watchAllMembers(includeInactive: false);
});

/// Single collection read for all members including deactivated (Admin Console).
final allMembersForAdminProvider = StreamProvider<List<UserProfile>>((ref) {
  final authAsync = ref.watch(authStateProvider);
  if (authAsync.valueOrNull == null) return Stream.value(const []);
  return ref.watch(firebaseServiceProvider).watchAllMembers(includeInactive: true);
});

final mySolvedQuestionsProvider = StreamProvider<List<SolvedQuestion>>((ref) {
  final authAsync = ref.watch(authStateProvider);
  final user = authAsync.valueOrNull;
  if (user == null) return Stream.value(const []);
  return ref.watch(firebaseServiceProvider).watchSolvedQuestions(user.uid, limit: 25);
});

final memberSolvedQuestionsProvider =
    StreamProvider.family<List<SolvedQuestion>, String>((ref, uid) {
  return ref.watch(firebaseServiceProvider).watchSolvedQuestions(uid, limit: 15);
});

final myChecklistProvider = StreamProvider<List<ChecklistItem>>((ref) {
  final authAsync = ref.watch(authStateProvider);
  final user = authAsync.valueOrNull;
  if (user == null) return Stream.value(const []);
  return ref.watch(firebaseServiceProvider).watchChecklist(user.uid);
});

/// Single collection stream for the combined cohort study plan.
final cohortAssignmentsProvider = StreamProvider<List<CohortAssignment>>((ref) {
  final authAsync = ref.watch(authStateProvider);
  if (authAsync.valueOrNull == null) return Stream.value(const []);
  return ref.watch(firebaseServiceProvider).watchCohortAssignments();
});
