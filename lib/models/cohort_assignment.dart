import 'package:cloud_firestore/cloud_firestore.dart';

import '../utils/week_helper.dart';

class CohortAssignment {
  const CohortAssignment({
    required this.id,
    required this.questionNumber,
    required this.title,
    required this.difficulty,
    this.url,
    this.topics = const [],
    this.note,
    required this.isForAll,
    this.assignedToUids = const [],
    this.completedByUids = const [],
    this.dueDateKey,
    required this.createdByUid,
    required this.createdByName,
    required this.createdAt,
  });

  final String id;
  final String questionNumber;
  final String title;
  final String difficulty; // Easy | Medium | Hard
  final String? url;
  final List<String> topics;
  final String? note;
  final bool isForAll;
  final List<String> assignedToUids;
  final List<String> completedByUids;
  final String? dueDateKey; // YYYY-MM-DD
  final String createdByUid;
  final String createdByName;
  final DateTime createdAt;

  String get displayTitle =>
      questionNumber.isNotEmpty && !title.startsWith('$questionNumber.')
          ? '$questionNumber. $title'
          : title;

  bool isAssignedTo(String uid) => isForAll || assignedToUids.contains(uid);

  bool isCompletedBy(String uid) => completedByUids.contains(uid);

  bool get isOverdue {
    if (dueDateKey == null || dueDateKey!.isEmpty) return false;
    return dueDateKey!.compareTo(WeekHelper.todayKey()) < 0;
  }

  List<String> effectiveTargetUids(Iterable<String> activeMemberUids) {
    if (isForAll) {
      return activeMemberUids.toSet().toList();
    }
    return assignedToUids.toSet().toList();
  }

  int completedCountFor(Iterable<String> activeMemberUids) {
    final targets = effectiveTargetUids(activeMemberUids).toSet();
    final completed = completedByUids.toSet();
    return targets.intersection(completed).length;
  }

  int pendingCountFor(Iterable<String> activeMemberUids) {
    final targets = effectiveTargetUids(activeMemberUids).toSet();
    final completed = completedByUids.toSet();
    return targets.difference(completed).length;
  }

  factory CohortAssignment.fromMap(
    Map<String, dynamic> map, {
    required String id,
  }) {
    final rawCreatedAt = map['createdAt'];
    DateTime createdAt;
    if (rawCreatedAt is Timestamp) {
      createdAt = rawCreatedAt.toDate();
    } else if (rawCreatedAt is DateTime) {
      createdAt = rawCreatedAt;
    } else {
      createdAt = DateTime.now();
    }

    final rawTopics = map['topics'];
    final topics = rawTopics is Iterable
        ? rawTopics.map((e) => e.toString()).where((s) => s.isNotEmpty).toList()
        : const <String>[];

    final rawAssigned = map['assignedToUids'];
    final assigned = rawAssigned is Iterable
        ? rawAssigned
            .map((e) => e.toString())
            .where((s) => s.isNotEmpty)
            .toSet()
            .toList()
        : const <String>[];

    final rawCompleted = map['completedByUids'];
    final completed = rawCompleted is Iterable
        ? rawCompleted
            .map((e) => e.toString())
            .where((s) => s.isNotEmpty)
            .toSet()
            .toList()
        : const <String>[];

    final rawNote = (map['note'] as String?)?.trim();
    final rawUrl = (map['url'] as String?)?.trim();
    final rawDue = (map['dueDateKey'] as String?)?.trim();

    return CohortAssignment(
      id: id,
      questionNumber: (map['questionNumber'] as String?)?.trim() ?? '',
      title: (map['title'] as String?)?.trim() ?? '',
      difficulty: (map['difficulty'] as String?) ?? 'Medium',
      url: (rawUrl != null && rawUrl.isNotEmpty) ? rawUrl : null,
      topics: topics,
      note: (rawNote != null && rawNote.isNotEmpty) ? rawNote : null,
      isForAll: (map['isForAll'] as bool?) ?? assigned.isEmpty,
      assignedToUids: assigned,
      completedByUids: completed,
      dueDateKey: (rawDue != null && rawDue.isNotEmpty) ? rawDue : null,
      createdByUid: (map['createdByUid'] as String?) ?? '',
      createdByName: (map['createdByName'] as String?) ?? 'Admin',
      createdAt: createdAt,
    );
  }

  factory CohortAssignment.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    return CohortAssignment.fromMap(
      doc.data() ?? const <String, dynamic>{},
      id: doc.id,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'questionNumber': questionNumber,
      'title': title,
      'difficulty': difficulty,
      'url': url,
      'topics': topics,
      'note': note,
      'isForAll': isForAll,
      'assignedToUids': isForAll ? const <String>[] : assignedToUids,
      'completedByUids': completedByUids,
      'dueDateKey': dueDateKey,
      'createdByUid': createdByUid,
      'createdByName': createdByName,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}
