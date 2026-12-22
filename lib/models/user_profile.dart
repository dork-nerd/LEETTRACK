import 'package:cloud_firestore/cloud_firestore.dart';

import '../utils/streak_calculator.dart';
import '../utils/week_helper.dart';

enum PresenceStatus {
  online, // Solved today (#23A55A)
  idle, // Solved yesterday (#F0B232)
  dnd, // Inactive 2+ days or never (#F23F43)
}

class UserProfile {
  const UserProfile({
    required this.uid,
    required this.username,
    required this.email,
    this.leetcodeHandle,
    required this.role,
    required this.isActive,
    required this.easyCount,
    required this.mediumCount,
    required this.hardCount,
    required this.totalCount,
    required this.currentStreak,
    required this.longestStreak,
    this.lastSolvedDate,
    required this.weeklyKey,
    required this.weeklyCount,
    required this.weeklyDailyCounts,
    required this.checklistPendingCount,
    required this.createdAt,
  });

  final String uid;
  final String username;
  final String email;
  final String? leetcodeHandle;
  final String role; // "admin" (Lead) | "colead" | "member"
  final bool isActive;
  final int easyCount;
  final int mediumCount;
  final int hardCount;
  final int totalCount;
  final int currentStreak;
  final int longestStreak;
  final String? lastSolvedDate;
  final String weeklyKey;
  final int weeklyCount;
  final Map<String, int> weeklyDailyCounts;
  final int checklistPendingCount;
  final DateTime createdAt;

  /// Lead (stored as `"admin"` for backward compatibility).
  bool get isAdmin => role == 'admin';

  bool get isLead => role == 'admin';

  bool get isCoLead => role == 'colead';

  /// Both Lead and Co-Lead can access the Console tab (with different permissions).
  bool get hasConsoleAccess => isAdmin || isCoLead;

  String get roleLabel => isAdmin
      ? 'LEAD'
      : (isCoLead ? 'CO-LEAD' : 'MEMBER');

  int effectiveStreak([DateTime? now]) => StreakCalculator.effectiveCurrentStreak(
        storedStreak: currentStreak,
        lastSolvedDate: lastSolvedDate,
        now: now,
      );

  int effectiveWeeklyCount([DateTime? now]) => WeekHelper.effectiveWeeklyCount(
        storedWeeklyKey: weeklyKey,
        storedWeeklyCount: weeklyCount,
        now: now,
      );

  Map<String, int> effectiveWeeklyDailyCounts([DateTime? now]) =>
      WeekHelper.effectiveWeeklyDailyCounts(
        storedWeeklyKey: weeklyKey,
        storedCounts: weeklyDailyCounts,
        now: now,
      );

  bool solvedToday([DateTime? now]) =>
      lastSolvedDate == WeekHelper.todayKey(now);

  PresenceStatus presenceStatus([DateTime? now]) {
    if (lastSolvedDate == WeekHelper.todayKey(now)) {
      return PresenceStatus.online;
    }
    if (lastSolvedDate == WeekHelper.yesterdayKey(now)) {
      return PresenceStatus.idle;
    }
    return PresenceStatus.dnd;
  }

  int? daysInactive([DateTime? now]) =>
      WeekHelper.daysSinceLastSolved(lastSolvedDate, now);

  bool isInactive3PlusDays([DateTime? now]) {
    final days = daysInactive(now);
    return days == null || days >= 3;
  }

  String get initials {
    final parts = username.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'LT';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  factory UserProfile.fromMap(Map<String, dynamic> map, {String? id}) {
    final rawDaily = map['weeklyDailyCounts'];
    final parsedDaily = WeekHelper.emptyWeeklyDailyCounts();
    if (rawDaily is Map) {
      for (final day in WeekHelper.weekDays) {
        final v = rawDaily[day];
        if (v is num) parsedDaily[day] = v.toInt();
      }
    }

    final rawCreatedAt = map['createdAt'];
    DateTime createdAt;
    if (rawCreatedAt is Timestamp) {
      createdAt = rawCreatedAt.toDate();
    } else if (rawCreatedAt is DateTime) {
      createdAt = rawCreatedAt;
    } else {
      createdAt = DateTime.now();
    }

    return UserProfile(
      uid: (map['uid'] as String?) ?? id ?? '',
      username: (map['username'] as String?) ?? 'Member',
      email: (map['email'] as String?) ?? '',
      leetcodeHandle: (map['leetcodeHandle'] as String?)?.trim().isNotEmpty == true
          ? (map['leetcodeHandle'] as String).trim()
          : null,
      role: (map['role'] as String?) ?? 'member',
      isActive: (map['isActive'] as bool?) ?? true,
      easyCount: (map['easyCount'] as num?)?.toInt() ?? 0,
      mediumCount: (map['mediumCount'] as num?)?.toInt() ?? 0,
      hardCount: (map['hardCount'] as num?)?.toInt() ?? 0,
      totalCount: (map['totalCount'] as num?)?.toInt() ?? 0,
      currentStreak: (map['currentStreak'] as num?)?.toInt() ?? 0,
      longestStreak: (map['longestStreak'] as num?)?.toInt() ?? 0,
      lastSolvedDate: map['lastSolvedDate'] as String?,
      weeklyKey: (map['weeklyKey'] as String?) ?? WeekHelper.isoWeekKey(),
      weeklyCount: (map['weeklyCount'] as num?)?.toInt() ?? 0,
      weeklyDailyCounts: parsedDaily,
      checklistPendingCount:
          (map['checklistPendingCount'] as num?)?.toInt() ?? 0,
      createdAt: createdAt,
    );
  }

  factory UserProfile.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    return UserProfile.fromMap(
      doc.data() ?? const <String, dynamic>{},
      id: doc.id,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'username': username,
      'email': email,
      'leetcodeHandle': leetcodeHandle,
      'role': role,
      'isActive': isActive,
      'easyCount': easyCount,
      'mediumCount': mediumCount,
      'hardCount': hardCount,
      'totalCount': totalCount,
      'currentStreak': currentStreak,
      'longestStreak': longestStreak,
      'lastSolvedDate': lastSolvedDate,
      'weeklyKey': weeklyKey,
      'weeklyCount': weeklyCount,
      'weeklyDailyCounts': weeklyDailyCounts,
      'checklistPendingCount': checklistPendingCount,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
