import 'package:cloud_firestore/cloud_firestore.dart';

class SolvedQuestion {
  const SolvedQuestion({
    required this.id,
    required this.title,
    this.questionNumber,
    required this.difficulty,
    required this.tags,
    this.url,
    this.notes,
    required this.solvedDateKey,
    required this.solvedAt,
  });

  final String id;
  final String title;
  final String? questionNumber;
  final String difficulty; // Easy | Medium | Hard
  final List<String> tags;
  final String? url;
  final String? notes;
  final String solvedDateKey; // YYYY-MM-DD
  final DateTime solvedAt;

  String get displayTitle {
    final num = questionNumber?.trim();
    if (num != null && num.isNotEmpty) {
      return '$num. $title';
    }
    return title;
  }

  factory SolvedQuestion.fromMap(Map<String, dynamic> map, {required String id}) {
    final rawSolvedAt = map['solvedAt'];
    DateTime solvedAt;
    if (rawSolvedAt is Timestamp) {
      solvedAt = rawSolvedAt.toDate();
    } else if (rawSolvedAt is DateTime) {
      solvedAt = rawSolvedAt;
    } else {
      solvedAt = DateTime.now();
    }

    final rawTags = map['tags'];
    final tags = rawTags is Iterable
        ? rawTags.map((e) => e.toString()).toList()
        : <String>[];

    return SolvedQuestion(
      id: id,
      title: (map['title'] as String?) ?? '',
      questionNumber: (map['questionNumber'] as String?)?.trim().isNotEmpty == true
          ? (map['questionNumber'] as String).trim()
          : null,
      difficulty: (map['difficulty'] as String?) ?? 'Medium',
      tags: tags,
      url: (map['url'] as String?)?.trim().isNotEmpty == true
          ? (map['url'] as String).trim()
          : null,
      notes: (map['notes'] as String?)?.trim().isNotEmpty == true
          ? (map['notes'] as String).trim()
          : null,
      solvedDateKey: (map['solvedDateKey'] as String?) ?? '',
      solvedAt: solvedAt,
    );
  }

  factory SolvedQuestion.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    return SolvedQuestion.fromMap(
      doc.data() ?? const <String, dynamic>{},
      id: doc.id,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'questionNumber': questionNumber,
      'difficulty': difficulty,
      'tags': tags,
      'url': url,
      'notes': notes,
      'solvedDateKey': solvedDateKey,
      'solvedAt': Timestamp.fromDate(solvedAt),
    };
  }
}
