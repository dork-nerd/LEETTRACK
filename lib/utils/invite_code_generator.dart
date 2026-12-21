import 'dart:math';

/// Generates ambiguous-free 6-character uppercase cohort invite codes
/// (excludes `0`, `O`, `1`, `I`).
abstract final class InviteCodeGenerator {
  static const String _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static final Random _random = Random.secure();

  static String generate({int length = 6}) {
    return List.generate(
      length,
      (_) => _alphabet[_random.nextInt(_alphabet.length)],
    ).join();
  }
}
