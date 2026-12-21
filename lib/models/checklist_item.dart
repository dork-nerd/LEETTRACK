import 'package:cloud_firestore/cloud_firestore.dart';

class ChecklistItem {
  const ChecklistItem({
    required this.id,
    required this.title,
    required this.difficulty,
    this.url,
    this.tag,
    required this.isCompleted,
    required this.addedAt,
  });

  final String id;
  final String title;
  final String difficulty; // Easy | Medium | Hard
  final String? url;
  final String? tag;
  final bool isCompleted;
  final DateTime addedAt;

  factory ChecklistItem.fromMap(Map<String, dynamic> map, {required String id}) {
    final rawAddedAt = map['addedAt'];
    DateTime addedAt;
    if (rawAddedAt is Timestamp) {
      addedAt = rawAddedAt.toDate();
    } else if (rawAddedAt is DateTime) {
      addedAt = rawAddedAt;
    } else {
      addedAt = DateTime.now();
    }

    return ChecklistItem(
      id: id,
      title: (map['title'] as String?) ?? '',
      difficulty: (map['difficulty'] as String?) ?? 'Medium',
      url: (map['url'] as String?)?.trim().isNotEmpty == true
          ? (map['url'] as String).trim()
          : null,
      tag: (map['tag'] as String?)?.trim().isNotEmpty == true
          ? (map['tag'] as String).trim()
          : null,
      isCompleted: (map['isCompleted'] as bool?) ?? false,
      addedAt: addedAt,
    );
  }

  factory ChecklistItem.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    return ChecklistItem.fromMap(
      doc.data() ?? const <String, dynamic>{},
      id: doc.id,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'difficulty': difficulty,
      'url': url,
      'tag': tag,
      'isCompleted': isCompleted,
      'addedAt': Timestamp.fromDate(addedAt),
    };
  }

  ChecklistItem copyWith({
    String? title,
    String? difficulty,
    String? url,
    String? tag,
    bool? isCompleted,
  }) {
    return ChecklistItem(
      id: id,
      title: title ?? this.title,
      difficulty: difficulty ?? this.difficulty,
      url: url ?? this.url,
      tag: tag ?? this.tag,
      isCompleted: isCompleted ?? this.isCompleted,
      addedAt: addedAt,
    );
  }
}
