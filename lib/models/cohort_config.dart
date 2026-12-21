import 'package:cloud_firestore/cloud_firestore.dart';

class CohortConfig {
  const CohortConfig({
    required this.cohortName,
    required this.inviteCode,
    required this.maxMembers,
    required this.memberCount,
    required this.isRegistrationOpen,
    this.restrictByEmail = false,
    this.allowedEmails = const [],
  });

  final String cohortName;
  final String inviteCode;
  final int maxMembers;
  final int memberCount;
  final bool isRegistrationOpen;
  final bool restrictByEmail;
  final List<String> allowedEmails;

  bool get isFull => memberCount >= maxMembers;

  static String normalizeEmail(String email) => email.trim().toLowerCase();

  bool isEmailAllowed(String? email) {
    if (!restrictByEmail) return true;
    final normalized = normalizeEmail(email ?? '');
    if (normalized.isEmpty) return false;
    return allowedEmails.contains(normalized);
  }

  factory CohortConfig.fromMap(Map<String, dynamic> map) {
    final rawAllowed = map['allowedEmails'];
    final parsedAllowed = rawAllowed is List
        ? rawAllowed
            .whereType<String>()
            .map(normalizeEmail)
            .where((e) => e.isNotEmpty)
            .toSet()
            .toList()
        : const <String>[];

    return CohortConfig(
      cohortName: (map['cohortName'] as String?)?.trim().isNotEmpty == true
          ? map['cohortName'] as String
          : 'DSA 50 Squad',
      inviteCode: (map['inviteCode'] as String?) ?? '',
      maxMembers: (map['maxMembers'] as num?)?.toInt() ?? 50,
      memberCount: (map['memberCount'] as num?)?.toInt() ?? 0,
      isRegistrationOpen: (map['isRegistrationOpen'] as bool?) ?? true,
      restrictByEmail: (map['restrictByEmail'] as bool?) ?? false,
      allowedEmails: parsedAllowed,
    );
  }

  factory CohortConfig.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    return CohortConfig.fromMap(doc.data() ?? const <String, dynamic>{});
  }

  Map<String, dynamic> toMap() {
    return {
      'cohortName': cohortName,
      'inviteCode': inviteCode,
      'maxMembers': maxMembers,
      'memberCount': memberCount,
      'isRegistrationOpen': isRegistrationOpen,
      'restrictByEmail': restrictByEmail,
      'allowedEmails': allowedEmails,
    };
  }

  CohortConfig copyWith({
    String? cohortName,
    String? inviteCode,
    int? maxMembers,
    int? memberCount,
    bool? isRegistrationOpen,
    bool? restrictByEmail,
    List<String>? allowedEmails,
  }) {
    return CohortConfig(
      cohortName: cohortName ?? this.cohortName,
      inviteCode: inviteCode ?? this.inviteCode,
      maxMembers: maxMembers ?? this.maxMembers,
      memberCount: memberCount ?? this.memberCount,
      isRegistrationOpen: isRegistrationOpen ?? this.isRegistrationOpen,
      restrictByEmail: restrictByEmail ?? this.restrictByEmail,
      allowedEmails: allowedEmails ?? this.allowedEmails,
    );
  }
}
