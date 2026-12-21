import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

class LeetCodeProblemInfo {
  const LeetCodeProblemInfo({
    required this.number,
    required this.title,
    required this.slug,
    required this.difficulty,
    required this.topics,
  });

  final String number;
  final String title;
  final String slug;
  final String difficulty; // Easy | Medium | Hard
  final List<String> topics;

  String get url => 'https://leetcode.com/problems/$slug/';
}

/// Resolves LeetCode problem metadata (title, difficulty, topics, URL) solely
/// from a problem number using the bundled 4,143-problem catalog (instant &
/// CORS-safe on Web/offline) plus live LeetCode GraphQL fallback on mobile/desktop.
class LeetCodeLookupService {
  LeetCodeLookupService({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;
  Map<String, dynamic>? _catalogCache;

  static String normalizeNumber(String raw) {
    final trimmed = raw.trim().replaceAll(RegExp(r'[^0-9]'), '');
    if (trimmed.isEmpty) return '';
    final parsed = int.tryParse(trimmed);
    return parsed != null ? parsed.toString() : trimmed;
  }

  Future<Map<String, dynamic>> _loadCatalog() async {
    if (_catalogCache != null) return _catalogCache!;
    final raw = await rootBundle.loadString('assets/leetcode_problems.json');
    final decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic>) {
      _catalogCache = decoded;
      return decoded;
    }
    return const <String, dynamic>{};
  }

  static LeetCodeProblemInfo? parseFromCatalogEntry(
    String number,
    dynamic entry,
  ) {
    if (entry is! List || entry.length < 4) return null;
    final title = entry[0]?.toString() ?? '';
    final slug = entry[1]?.toString() ?? '';
    final diffCode = entry[2]?.toString() ?? 'M';
    final rawTags = entry[3];

    final difficulty = switch (diffCode) {
      'E' => 'Easy',
      'M' => 'Medium',
      'H' => 'Hard',
      _ => 'Medium',
    };

    final topics = rawTags is Iterable
        ? rawTags.map((e) => e.toString()).where((s) => s.isNotEmpty).toList()
        : <String>[];

    if (title.isEmpty) return null;
    return LeetCodeProblemInfo(
      number: number,
      title: title,
      slug: slug,
      difficulty: difficulty,
      topics: topics,
    );
  }

  static LeetCodeProblemInfo? parseFromGraphqlJson(
    String targetNumber,
    String responseBody,
  ) {
    final decoded = jsonDecode(responseBody);
    final questions =
        decoded?['data']?['problemsetQuestionList']?['questions'];
    if (questions is! List) return null;

    for (final item in questions) {
      if (item is! Map) continue;
      final qId = item['frontendQuestionId']?.toString() ?? '';
      if (qId == targetNumber) {
        final rawTags = item['topicTags'];
        final topics = rawTags is Iterable
            ? rawTags
                .map((t) => t is Map ? t['name']?.toString() ?? '' : '')
                .where((s) => s.isNotEmpty)
                .toList()
            : <String>[];
        return LeetCodeProblemInfo(
          number: qId,
          title: item['title']?.toString() ?? '',
          slug: item['titleSlug']?.toString() ?? '',
          difficulty: item['difficulty']?.toString() ?? 'Medium',
          topics: topics,
        );
      }
    }
    return null;
  }

  Future<LeetCodeProblemInfo?> lookupByNumber(String rawNumber) async {
    final number = normalizeNumber(rawNumber);
    if (number.isEmpty) return null;

    // 1. Check bundled 4,143-problem index first (works offline & on Web).
    try {
      final catalog = await _loadCatalog();
      final entry = catalog[number];
      final parsed = parseFromCatalogEntry(number, entry);
      if (parsed != null) return parsed;
    } catch (_) {}

    // 2. Fallback to live LeetCode GraphQL on non-web platforms for newer problems.
    if (!kIsWeb) {
      try {
        final res = await _client
            .post(
              Uri.parse('https://leetcode.com/graphql'),
              headers: const {'Content-Type': 'application/json'},
              body: jsonEncode({
                'query':
                    'query problemsetQuestionList(\$categorySlug: String, \$limit: Int, \$skip: Int, \$filters: QuestionListFilterInput) { problemsetQuestionList: questionList(categorySlug: \$categorySlug limit: \$limit skip: \$skip filters: \$filters) { questions: data { frontendQuestionId: questionFrontendId title titleSlug difficulty topicTags { name } } } }',
                'variables': {
                  'categorySlug': '',
                  'skip': 0,
                  'limit': 25,
                  'filters': {'searchKeywords': number},
                },
              }),
            )
            .timeout(const Duration(seconds: 6));

        if (res.statusCode == 200) {
          return parseFromGraphqlJson(number, res.body);
        }
      } catch (_) {}
    }

    return null;
  }
}
