import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';

import '../models/checklist_item.dart';
import '../models/cohort_assignment.dart';
import '../models/cohort_config.dart';
import '../models/solved_question.dart';
import '../models/user_profile.dart';
import '../utils/invite_code_generator.dart';
import '../utils/streak_calculator.dart';
import '../utils/week_helper.dart';

class LeetTrackException implements Exception {
  const LeetTrackException(this.message);
  final String message;

  @override
  String toString() => message;
}

class FirebaseService {
  FirebaseService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    GoogleSignIn? googleSignIn,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _db = firestore ?? FirebaseFirestore.instance,
        _googleSignIn =
            googleSignIn ?? GoogleSignIn(scopes: const ['email', 'profile']);

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  final GoogleSignIn _googleSignIn;

  DocumentReference<Map<String, dynamic>> get _cohortRef =>
      _db.collection('app_config').doc('cohort');

  CollectionReference<Map<String, dynamic>> get _usersRef =>
      _db.collection('users');

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _usersRef.doc(uid);

  CollectionReference<Map<String, dynamic>> _solvedRef(String uid) =>
      _userDoc(uid).collection('solved_questions');

  CollectionReference<Map<String, dynamic>> _checklistRef(String uid) =>
      _userDoc(uid).collection('saved_checklist');

  CollectionReference<Map<String, dynamic>> get _assignmentsRef =>
      _db.collection('cohort_assignments');

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  User? get currentAuthUser => _auth.currentUser;

  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw LeetTrackException(_mapAuthError(e));
    }
  }

  Future<void> signUpWithEmailAndInviteCode({
    required String email,
    required String password,
    required String username,
    String? leetcodeHandle,
    required String inviteCode,
  }) async {
    UserCredential? cred;
    try {
      cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      await completeCohortRegistration(
        username: username,
        leetcodeHandle: leetcodeHandle ?? '',
        inviteCode: inviteCode,
      );
    } on FirebaseAuthException catch (e) {
      throw LeetTrackException(_mapAuthError(e));
    } catch (e) {
      final createdUser = cred?.user;
      if (createdUser != null) {
        try {
          await createdUser.delete();
        } catch (_) {
          await _auth.signOut();
        }
      }
      if (e is LeetTrackException) rethrow;
      throw LeetTrackException(e.toString());
    }
  }

  /// Signs in with Google across Web (popup) and Android/iOS (native GoogleSignIn).
  /// Returns `false` if the user cancelled the sign-in flow.
  Future<bool> signInWithGoogle() async {
    try {
      if (kIsWeb) {
        final provider = GoogleAuthProvider()
          ..setCustomParameters({'prompt': 'select_account'});
        await _auth.signInWithPopup(provider);
        await _verifyEmailAccessAfterSignIn();
        return _auth.currentUser != null;
      }

      final googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return false;

      final googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      await _auth.signInWithCredential(credential);
      await _verifyEmailAccessAfterSignIn();
      return _auth.currentUser != null;
    } on FirebaseAuthException catch (e) {
      throw LeetTrackException(_mapAuthError(e));
    } catch (e) {
      if (e is LeetTrackException) rethrow;
      throw LeetTrackException('Google Sign-In failed: $e');
    }
  }

  Future<void> _verifyEmailAccessAfterSignIn() async {
    final user = _auth.currentUser;
    if (user == null) return;
    try {
      final cohortSnap = await _cohortRef.get();
      if (!cohortSnap.exists) return;
      final cohort = CohortConfig.fromDoc(cohortSnap);
      if (!cohort.restrictByEmail) return;

      final existingProfileSnap = await _userDoc(user.uid).get();
      if (existingProfileSnap.exists) {
        final existing = UserProfile.fromDoc(existingProfileSnap);
        if (existing.isAdmin) return;
      }

      if (!cohort.isEmailAllowed(user.email)) {
        final emailLabel = user.email ?? 'this Google account';
        await signOut();
        throw LeetTrackException(
          'Access denied for $emailLabel. Ask your cohort admin to add your email to the allowlist.',
        );
      }
    } on LeetTrackException {
      rethrow;
    } catch (_) {
      // Allow _AuthGate to evaluate access reactively if offline.
    }
  }

  static String _normalizeHandle(String? raw) {
    final cleaned = (raw ?? '').trim().replaceFirst(RegExp(r'^@+'), '');
    if (cleaned.length < 2) {
      throw const LeetTrackException(
        'Please enter a valid LeetCode profile username (2+ characters).',
      );
    }
    return cleaned;
  }

  /// Creates `app_config/cohort` and registers the signed-in Google user as the
  /// initial Squad Admin in one atomic transaction (when no cohort exists yet).
  Future<void> createCohortAsFirstAdmin({
    required String cohortName,
    required int maxMembers,
    required String inviteCode,
    required String username,
    required String leetcodeHandle,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const LeetTrackException('Please sign in with Google first.');
    }

    final normalizedCode = inviteCode.trim().toUpperCase();
    final trimmedUsername = username.trim();
    final trimmedHandle = _normalizeHandle(leetcodeHandle);
    final trimmedCohortName = cohortName.trim();

    try {
      final txError = await _db.runTransaction<String?>((tx) async {
        final existingUser = await tx.get(_userDoc(user.uid));
        if (existingUser.exists) return null;

        final cohortSnap = await tx.get(_cohortRef);
        if (cohortSnap.exists) {
          return 'Cohort already exists! Please enter its invite code instead.';
        }

        final now = DateTime.now();
        final profile = UserProfile(
          uid: user.uid,
          username: trimmedUsername,
          email: user.email ?? '',
          leetcodeHandle: trimmedHandle,
          role: 'admin',
          isActive: true,
          easyCount: 0,
          mediumCount: 0,
          hardCount: 0,
          totalCount: 0,
          currentStreak: 0,
          longestStreak: 0,
          lastSolvedDate: null,
          weeklyKey: WeekHelper.isoWeekKey(now),
          weeklyCount: 0,
          weeklyDailyCounts: WeekHelper.emptyWeeklyDailyCounts(),
          checklistPendingCount: 0,
          createdAt: now,
        );

        final adminEmail = CohortConfig.normalizeEmail(user.email ?? '');
        tx.set(_cohortRef, {
          'cohortName': trimmedCohortName,
          'inviteCode': normalizedCode,
          'maxMembers': maxMembers,
          'memberCount': 1,
          'isRegistrationOpen': true,
          'restrictByEmail': false,
          'allowedEmails': adminEmail.isNotEmpty ? [adminEmail] : <String>[],
        });

        tx.set(_userDoc(user.uid), {
          ...profile.toMap(),
          'createdAt': FieldValue.serverTimestamp(),
        });

        return null;
      });

      if (txError != null) {
        throw LeetTrackException(txError);
      }

      try {
        await user.updateDisplayName(trimmedUsername);
      } catch (_) {}
    } on FirebaseAuthException catch (e) {
      throw LeetTrackException(_mapAuthError(e));
    } on FirebaseException catch (e) {
      throw LeetTrackException(e.message ?? 'Firestore error (${e.code}).');
    } catch (e) {
      if (e is LeetTrackException) rethrow;
      throw LeetTrackException(e.toString());
    }
  }

  /// Completes onboarding for an already Google-authenticated user by validating
  /// the 6-char cohort invite code and atomically creating their profile.
  Future<void> completeCohortRegistration({
    required String username,
    required String leetcodeHandle,
    required String inviteCode,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const LeetTrackException('Please sign in with Google first.');
    }

    final normalizedCode = inviteCode.trim().toUpperCase();
    final trimmedUsername = username.trim();
    final trimmedHandle = _normalizeHandle(leetcodeHandle);

    try {
      final txError = await _db.runTransaction<String?>((tx) async {
        final existingUser = await tx.get(_userDoc(user.uid));
        if (existingUser.exists) return null;

        final cohortSnap = await tx.get(_cohortRef);
        if (!cohortSnap.exists) {
          return 'Cohort config not found. Ask your admin to create app_config/cohort in Firestore.';
        }

        final cohort = CohortConfig.fromDoc(cohortSnap);
        if (!cohort.isEmailAllowed(user.email)) {
          return 'Access denied for ${user.email ?? 'this account'}. Ask your cohort admin to add your email to the allowlist.';
        }
        if (!cohort.isRegistrationOpen) {
          return 'Registration is currently closed by the cohort admin.';
        }
        if (cohort.memberCount >= cohort.maxMembers) {
          return 'This cohort is full (${cohort.maxMembers}/${cohort.maxMembers} members).';
        }
        if (cohort.inviteCode.trim().toUpperCase() != normalizedCode) {
          return 'Invalid cohort invite code. Double-check with your squad admin.';
        }

        final assignedRole = cohort.memberCount == 0 ? 'admin' : 'member';
        final now = DateTime.now();

        final profile = UserProfile(
          uid: user.uid,
          username: trimmedUsername,
          email: user.email ?? '',
          leetcodeHandle: trimmedHandle,
          role: assignedRole,
          isActive: true,
          easyCount: 0,
          mediumCount: 0,
          hardCount: 0,
          totalCount: 0,
          currentStreak: 0,
          longestStreak: 0,
          lastSolvedDate: null,
          weeklyKey: WeekHelper.isoWeekKey(now),
          weeklyCount: 0,
          weeklyDailyCounts: WeekHelper.emptyWeeklyDailyCounts(),
          checklistPendingCount: 0,
          createdAt: now,
        );

        tx.set(_userDoc(user.uid), {
          ...profile.toMap(),
          'createdAt': FieldValue.serverTimestamp(),
        });
        tx.update(_cohortRef, {
          'memberCount': FieldValue.increment(1),
        });
        return null;
      });

      if (txError != null) {
        throw LeetTrackException(txError);
      }

      try {
        await user.updateDisplayName(trimmedUsername);
      } catch (_) {}
    } on FirebaseAuthException catch (e) {
      throw LeetTrackException(_mapAuthError(e));
    } on FirebaseException catch (e) {
      throw LeetTrackException(e.message ?? 'Firestore error (${e.code}).');
    } catch (e) {
      if (e is LeetTrackException) rethrow;
      throw LeetTrackException(e.toString());
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
    if (!kIsWeb) {
      try {
        await _googleSignIn.signOut();
      } catch (_) {}
    }
  }

  Stream<CohortConfig?> watchCohortConfig() {
    return _cohortRef.snapshots().map((snap) {
      if (!snap.exists) return null;
      return CohortConfig.fromDoc(snap);
    });
  }

  Stream<UserProfile?> watchUserProfile(String uid) {
    return _userDoc(uid).snapshots().map((snap) {
      if (!snap.exists) return null;
      return UserProfile.fromDoc(snap);
    });
  }

  /// Single collection stream optimized for <= 50 cohort members.
  Stream<List<UserProfile>> watchAllMembers({bool includeInactive = false}) {
    Query<Map<String, dynamic>> query = _usersRef;
    if (!includeInactive) {
      query = query.where('isActive', isEqualTo: true);
    }
    return query.snapshots().map(
          (snap) => snap.docs.map(UserProfile.fromDoc).toList(),
        );
  }

  Stream<List<SolvedQuestion>> watchSolvedQuestions(
    String uid, {
    int? limit,
  }) {
    Query<Map<String, dynamic>> query =
        _solvedRef(uid).orderBy('solvedAt', descending: true);
    if (limit != null) {
      query = query.limit(limit);
    }
    return query.snapshots().map(
          (snap) => snap.docs.map(SolvedQuestion.fromDoc).toList(),
        );
  }

  Stream<List<ChecklistItem>> watchChecklist(String uid) {
    return _checklistRef(uid)
        .orderBy('addedAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(ChecklistItem.fromDoc).toList());
  }

  Stream<List<CohortAssignment>> watchCohortAssignments() {
    return _assignmentsRef
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(CohortAssignment.fromDoc).toList());
  }

  Future<void> logSolvedQuestion({
    required String uid,
    required String title,
    String? questionNumber,
    required String difficulty,
    List<String> tags = const [],
    String? url,
    String? notes,
    required DateTime solvedDate,
    String? checklistItemIdToComplete,
    String? cohortAssignmentIdToComplete,
  }) async {
    final normalizedDateKey = WeekHelper.toDateKey(solvedDate);
    final existingSnap = await _solvedRef(uid).get();
    final allDateKeys = <String>[
      for (final doc in existingSnap.docs)
        if ((doc.data()['solvedDateKey'] as String?) != null)
          doc.data()['solvedDateKey'] as String,
      normalizedDateKey,
    ];
    final streak = StreakCalculator.computeFromDateKeys(allDateKeys);

    final now = DateTime.now();
    final currentWeekKey = WeekHelper.isoWeekKey(now);
    final solvedWeekKey = WeekHelper.isoWeekKey(solvedDate);
    final solvedWeekday = WeekHelper.weekdayShort(solvedDate);

    final txError = await _db.runTransaction<String?>((tx) async {
      final userSnap = await tx.get(_userDoc(uid));
      if (!userSnap.exists) {
        return 'User profile does not exist.';
      }
      final user = UserProfile.fromDoc(userSnap);

      DocumentSnapshot<Map<String, dynamic>>? checklistSnap;
      if (checklistItemIdToComplete != null) {
        checklistSnap =
            await tx.get(_checklistRef(uid).doc(checklistItemIdToComplete));
      }

      DocumentSnapshot<Map<String, dynamic>>? assignmentSnap;
      if (cohortAssignmentIdToComplete != null) {
        assignmentSnap =
            await tx.get(_assignmentsRef.doc(cohortAssignmentIdToComplete));
      }

      var easy = user.easyCount;
      var medium = user.mediumCount;
      var hard = user.hardCount;
      switch (difficulty) {
        case 'Easy':
          easy += 1;
          break;
        case 'Medium':
          medium += 1;
          break;
        case 'Hard':
          hard += 1;
          break;
      }

      var weeklyCount = user.weeklyKey == currentWeekKey ? user.weeklyCount : 0;
      final weeklyDaily = user.weeklyKey == currentWeekKey
          ? Map<String, int>.from(user.weeklyDailyCounts)
          : WeekHelper.emptyWeeklyDailyCounts();

      if (solvedWeekKey == currentWeekKey) {
        weeklyCount += 1;
        weeklyDaily[solvedWeekday] = (weeklyDaily[solvedWeekday] ?? 0) + 1;
      }

      var pendingCount = user.checklistPendingCount;
      if (checklistSnap != null && checklistSnap.exists) {
        final item = ChecklistItem.fromDoc(checklistSnap);
        if (!item.isCompleted) {
          pendingCount = pendingCount > 0 ? pendingCount - 1 : 0;
        }
        tx.update(checklistSnap.reference, {'isCompleted': true});
      }

      if (assignmentSnap != null && assignmentSnap.exists) {
        tx.update(assignmentSnap.reference, {
          'completedByUids': FieldValue.arrayUnion([uid]),
        });
      }

      final newQuestionRef = _solvedRef(uid).doc();
      final solvedAtTimestamp = _combineDateWithCurrentTime(solvedDate, now);

      tx.set(newQuestionRef, {
        'title': title.trim(),
        'questionNumber': questionNumber?.trim().isNotEmpty == true
            ? questionNumber!.trim()
            : null,
        'difficulty': difficulty,
        'tags': tags,
        'url': url?.trim().isNotEmpty == true ? url!.trim() : null,
        'notes': notes?.trim().isNotEmpty == true ? notes!.trim() : null,
        'solvedDateKey': normalizedDateKey,
        'solvedAt': Timestamp.fromDate(solvedAtTimestamp),
      });

      tx.update(_userDoc(uid), {
        'easyCount': easy,
        'mediumCount': medium,
        'hardCount': hard,
        'totalCount': easy + medium + hard,
        'currentStreak': streak.currentStreak,
        'longestStreak': streak.longestStreak,
        'lastSolvedDate': streak.lastSolvedDate,
        'weeklyKey': currentWeekKey,
        'weeklyCount': weeklyCount,
        'weeklyDailyCounts': weeklyDaily,
        'checklistPendingCount': pendingCount,
      });
      return null;
    });
    if (txError != null) {
      throw LeetTrackException(txError);
    }
  }

  Future<void> deleteSolvedQuestion({
    required String uid,
    required SolvedQuestion question,
  }) async {
    final existingSnap = await _solvedRef(uid).get();
    final remainingKeys = <String>[
      for (final doc in existingSnap.docs)
        if (doc.id != question.id &&
            (doc.data()['solvedDateKey'] as String?) != null)
          doc.data()['solvedDateKey'] as String,
    ];
    final streak = StreakCalculator.computeFromDateKeys(remainingKeys);

    final now = DateTime.now();
    final currentWeekKey = WeekHelper.isoWeekKey(now);
    final parsedSolvedDate = WeekHelper.parseDateKey(question.solvedDateKey);
    final solvedInCurrentWeek = parsedSolvedDate != null &&
        WeekHelper.isoWeekKey(parsedSolvedDate) == currentWeekKey;

    await _db.runTransaction((tx) async {
      final userSnap = await tx.get(_userDoc(uid));
      if (!userSnap.exists) return;
      final user = UserProfile.fromDoc(userSnap);

      var easy = user.easyCount;
      var medium = user.mediumCount;
      var hard = user.hardCount;
      switch (question.difficulty) {
        case 'Easy':
          easy = easy > 0 ? easy - 1 : 0;
          break;
        case 'Medium':
          medium = medium > 0 ? medium - 1 : 0;
          break;
        case 'Hard':
          hard = hard > 0 ? hard - 1 : 0;
          break;
      }

      var weeklyCount = user.weeklyKey == currentWeekKey ? user.weeklyCount : 0;
      final weeklyDaily = user.weeklyKey == currentWeekKey
          ? Map<String, int>.from(user.weeklyDailyCounts)
          : WeekHelper.emptyWeeklyDailyCounts();

      if (solvedInCurrentWeek) {
        final day = WeekHelper.weekdayShort(parsedSolvedDate);
        weeklyCount = weeklyCount > 0 ? weeklyCount - 1 : 0;
        final currentDayCount = weeklyDaily[day] ?? 0;
        weeklyDaily[day] = currentDayCount > 0 ? currentDayCount - 1 : 0;
      }

      tx.delete(_solvedRef(uid).doc(question.id));
      tx.update(_userDoc(uid), {
        'easyCount': easy,
        'mediumCount': medium,
        'hardCount': hard,
        'totalCount': easy + medium + hard,
        'currentStreak': streak.currentStreak,
        'longestStreak': streak.longestStreak,
        'lastSolvedDate': streak.lastSolvedDate,
        'weeklyKey': currentWeekKey,
        'weeklyCount': weeklyCount,
        'weeklyDailyCounts': weeklyDaily,
      });
    });
  }

  Future<void> addChecklistItem({
    required String uid,
    required String title,
    required String difficulty,
    String? url,
    String? tag,
  }) async {
    final txError = await _db.runTransaction<String?>((tx) async {
      final userSnap = await tx.get(_userDoc(uid));
      if (!userSnap.exists) {
        return 'User profile not found.';
      }
      final newItemRef = _checklistRef(uid).doc();
      tx.set(newItemRef, {
        'title': title.trim(),
        'difficulty': difficulty,
        'url': url?.trim().isNotEmpty == true ? url!.trim() : null,
        'tag': tag?.trim().isNotEmpty == true ? tag!.trim() : null,
        'isCompleted': false,
        'addedAt': FieldValue.serverTimestamp(),
      });
      tx.update(_userDoc(uid), {
        'checklistPendingCount': FieldValue.increment(1),
      });
      return null;
    });
    if (txError != null) {
      throw LeetTrackException(txError);
    }
  }

  Future<void> updateChecklistItem({
    required String uid,
    required ChecklistItem item,
  }) async {
    await _checklistRef(uid).doc(item.id).update({
      'title': item.title.trim(),
      'difficulty': item.difficulty,
      'url': item.url?.trim().isNotEmpty == true ? item.url!.trim() : null,
      'tag': item.tag?.trim().isNotEmpty == true ? item.tag!.trim() : null,
    });
  }

  Future<void> toggleChecklistCompletion({
    required String uid,
    required ChecklistItem item,
    required bool isCompleted,
  }) async {
    if (item.isCompleted == isCompleted) return;
    await _db.runTransaction((tx) async {
      final userSnap = await tx.get(_userDoc(uid));
      if (!userSnap.exists) return;
      final user = UserProfile.fromDoc(userSnap);
      var pending = user.checklistPendingCount;
      if (isCompleted) {
        pending = pending > 0 ? pending - 1 : 0;
      } else {
        pending += 1;
      }
      tx.update(_checklistRef(uid).doc(item.id), {'isCompleted': isCompleted});
      tx.update(_userDoc(uid), {'checklistPendingCount': pending});
    });
  }

  Future<void> deleteChecklistItem({
    required String uid,
    required ChecklistItem item,
  }) async {
    await _db.runTransaction((tx) async {
      final userSnap = await tx.get(_userDoc(uid));
      final itemSnap = await tx.get(_checklistRef(uid).doc(item.id));
      if (!itemSnap.exists) return;
      final current = ChecklistItem.fromDoc(itemSnap);
      tx.delete(itemSnap.reference);

      if (userSnap.exists && !current.isCompleted) {
        final user = UserProfile.fromDoc(userSnap);
        final pending = user.checklistPendingCount > 0
            ? user.checklistPendingCount - 1
            : 0;
        tx.update(_userDoc(uid), {'checklistPendingCount': pending});
      }
    });
  }

  Future<void> updateProfile({
    required String uid,
    required String username,
    required String leetcodeHandle,
  }) async {
    final trimmed = username.trim();
    final handle = _normalizeHandle(leetcodeHandle);
    await _userDoc(uid).update({
      'username': trimmed,
      'leetcodeHandle': handle,
    });
    try {
      await _auth.currentUser?.updateDisplayName(trimmed);
    } catch (_) {}
  }

  Future<void> updateLeetCodeHandle({
    required String uid,
    required String leetcodeHandle,
  }) async {
    final handle = _normalizeHandle(leetcodeHandle);
    await _userDoc(uid).update({'leetcodeHandle': handle});
  }

  // --- Admin Operations ---

  Future<void> updateMemberRole({
    required String targetUid,
    required String newRole,
  }) async {
    await _userDoc(targetUid).update({'role': newRole});
  }

  Future<void> setMemberActive({
    required String targetUid,
    required bool isActive,
  }) async {
    await _userDoc(targetUid).update({'isActive': isActive});
  }

  Future<void> updateCohortSettings({
    required bool isRegistrationOpen,
    required int maxMembers,
    String? cohortName,
  }) async {
    final updates = <String, dynamic>{
      'isRegistrationOpen': isRegistrationOpen,
      'maxMembers': maxMembers,
    };
    if (cohortName != null && cohortName.trim().isNotEmpty) {
      updates['cohortName'] = cohortName.trim();
    }
    await _cohortRef.update(updates);
  }

  Future<String> regenerateInviteCode() async {
    final code = InviteCodeGenerator.generate();
    await _cohortRef.update({'inviteCode': code});
    return code;
  }

  // --- Combined Cohort Study Plan Operations ---

  Future<void> createCohortAssignment({
    required String questionNumber,
    required String title,
    required String difficulty,
    String? url,
    List<String> topics = const [],
    String? note,
    required bool isForAll,
    List<String> assignedToUids = const [],
    String? dueDateKey,
    required String createdByUid,
    required String createdByName,
  }) async {
    final normalizedUids = isForAll
        ? const <String>[]
        : assignedToUids.where((e) => e.trim().isNotEmpty).toSet().toList();
    if (!isForAll && normalizedUids.isEmpty) {
      throw const LeetTrackException(
        'Select at least one member or choose All Members.',
      );
    }

    await _assignmentsRef.add({
      'questionNumber': questionNumber.trim(),
      'title': title.trim(),
      'difficulty': difficulty,
      'url': url?.trim().isNotEmpty == true ? url!.trim() : null,
      'topics': topics,
      'note': note?.trim().isNotEmpty == true ? note!.trim() : null,
      'isForAll': isForAll,
      'assignedToUids': normalizedUids,
      'completedByUids': const <String>[],
      'dueDateKey':
          dueDateKey?.trim().isNotEmpty == true ? dueDateKey!.trim() : null,
      'createdByUid': createdByUid,
      'createdByName': createdByName,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateCohortAssignment({
    required String assignmentId,
    required String questionNumber,
    required String title,
    required String difficulty,
    String? url,
    List<String> topics = const [],
    String? note,
    required bool isForAll,
    List<String> assignedToUids = const [],
    String? dueDateKey,
  }) async {
    final normalizedUids = isForAll
        ? const <String>[]
        : assignedToUids.where((e) => e.trim().isNotEmpty).toSet().toList();
    if (!isForAll && normalizedUids.isEmpty) {
      throw const LeetTrackException(
        'Select at least one member or choose All Members.',
      );
    }

    await _assignmentsRef.doc(assignmentId).update({
      'questionNumber': questionNumber.trim(),
      'title': title.trim(),
      'difficulty': difficulty,
      'url': url?.trim().isNotEmpty == true ? url!.trim() : null,
      'topics': topics,
      'note': note?.trim().isNotEmpty == true ? note!.trim() : null,
      'isForAll': isForAll,
      'assignedToUids': normalizedUids,
      'dueDateKey':
          dueDateKey?.trim().isNotEmpty == true ? dueDateKey!.trim() : null,
    });
  }

  Future<void> deleteCohortAssignment(String assignmentId) async {
    await _assignmentsRef.doc(assignmentId).delete();
  }

  Future<void> toggleCohortAssignmentCompletion({
    required String assignmentId,
    required String uid,
    required bool isCompleted,
  }) async {
    await _assignmentsRef.doc(assignmentId).update({
      'completedByUids': isCompleted
          ? FieldValue.arrayUnion([uid])
          : FieldValue.arrayRemove([uid]),
    });
  }

  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  Future<void> setEmailAllowlistEnabled({
    required bool enabled,
    String? ensureAdminEmail,
  }) async {
    final updates = <String, dynamic>{
      'restrictByEmail': enabled,
    };
    final normalizedAdmin = CohortConfig.normalizeEmail(ensureAdminEmail ?? '');
    if (enabled && normalizedAdmin.isNotEmpty) {
      updates['allowedEmails'] = FieldValue.arrayUnion([normalizedAdmin]);
    }
    await _cohortRef.update(updates);
  }

  Future<List<String>> addAllowedEmails(
    List<String> rawEmails, {
    String? ensureAdminEmail,
    bool autoEnable = true,
  }) async {
    final valid = <String>[];
    final invalid = <String>[];

    for (final raw in rawEmails) {
      final email = CohortConfig.normalizeEmail(raw);
      if (email.isEmpty) continue;
      if (_emailRegex.hasMatch(email)) {
        if (!valid.contains(email)) valid.add(email);
      } else {
        invalid.add(raw.trim());
      }
    }

    if (invalid.isNotEmpty) {
      throw LeetTrackException(
        'Invalid email format: ${invalid.take(2).join(', ')}',
      );
    }
    if (valid.isEmpty) {
      throw const LeetTrackException('Enter at least one valid email address.');
    }

    final toUnion = <String>[...valid];
    final adminEmail = CohortConfig.normalizeEmail(ensureAdminEmail ?? '');
    if (adminEmail.isNotEmpty && !toUnion.contains(adminEmail)) {
      toUnion.add(adminEmail);
    }

    final updates = <String, dynamic>{
      'allowedEmails': FieldValue.arrayUnion(toUnion),
    };
    if (autoEnable) {
      updates['restrictByEmail'] = true;
    }

    await _cohortRef.update(updates);
    return valid;
  }

  Future<void> removeAllowedEmail(
    String email, {
    String? protectAdminEmail,
  }) async {
    final normalized = CohortConfig.normalizeEmail(email);
    final protected = CohortConfig.normalizeEmail(protectAdminEmail ?? '');
    if (protected.isNotEmpty && normalized == protected) {
      throw const LeetTrackException(
        'You cannot remove your own admin email from the allowlist.',
      );
    }
    await _cohortRef.update({
      'allowedEmails': FieldValue.arrayRemove([normalized]),
    });
  }

  DateTime _combineDateWithCurrentTime(DateTime date, DateTime now) {
    final local = date.toLocal();
    if (WeekHelper.toDateKey(local) == WeekHelper.toDateKey(now)) {
      return now;
    }
    return DateTime(local.year, local.month, local.day, 12, 0, 0);
  }

  String _mapAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
      case 'invalid-credential':
        return 'Incorrect email or password.';
      case 'wrong-password':
        return 'Incorrect password.';
      case 'email-already-in-use':
        return 'An account with this email already exists.';
      case 'weak-password':
        return 'Password must be at least 6 characters.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'account-exists-with-different-credential':
        return 'An account already exists with a different sign-in method.';
      case 'popup-closed-by-user':
      case 'cancelled-popup-request':
        return 'Google sign-in popup was closed before completing.';
      case 'popup-blocked':
        return 'Sign-in popup was blocked by your browser. Allow popups for this site.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      case 'network-request-failed':
        return 'Network error. Check your internet connection.';
      default:
        return e.message ?? 'Authentication failed (${e.code}).';
    }
  }
}
