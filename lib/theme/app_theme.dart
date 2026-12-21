import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Minimalist Nothing OS monochrome palette with Nothing Red (#D71921) accent.
abstract final class AppColors {
  // Primary Signature Accent (Nothing Red)
  static const Color nothingRed = Color(0xFFD71921);
  static const Color nothingRedBright = Color(0xFFFF3B42);
  static const Color nothingRedTint = Color(0x24D71921);

  // Minimalist Difficulty & Daily Activity Status Micro-Dots
  static const Color easy = Color(0xFF4ADE80);
  static const Color medium = Color(0xFFFACC15);
  static const Color hard = Color(0xFFD71921);

  static const Color solvedGreen = Color(0xFF4ADE80);
  static const Color atRiskYellow = Color(0xFFFACC15);
  static const Color inactiveRed = Color(0xFFD71921);
  static const Color dangerRed = Color(0xFFD71921);

  // Nothing OS Dark Mode Surfaces (AMOLED True Black + Matte Dark)
  static const Color darkCanvas = Color(0xFF000000);
  static const Color darkCard = Color(0xFF141414);
  static const Color darkRecessed = Color(0xFF1C1C1E);
  static const Color darkPill = Color(0xFF1C1C1E);
  static const Color darkBorder = Color(0xFF2A2A2A);
  static const Color darkHairline = Color(0xFF1F1F1F);
  static const Color darkTextPrimary = Color(0xFFFFFFFF);
  static const Color darkTextSecondary = Color(0xFF8E8E93);
  static const Color darkTextMuted = Color(0xFF5A5A5E);

  // Nothing OS Light Mode Surfaces (Matte Paper White)
  static const Color lightCanvas = Color(0xFFF4F4F5);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightRecessed = Color(0xFFEEEEF0);
  static const Color lightPill = Color(0xFFE4E4E7);
  static const Color lightBorder = Color(0xFFD4D4D8);
  static const Color lightTextPrimary = Color(0xFF09090B);
  static const Color lightTextSecondary = Color(0xFF52525B);
  static const Color lightTextMuted = Color(0xFF8E8E93);

  static Color difficultyColor(String difficulty) {
    switch (difficulty.toLowerCase()) {
      case 'easy':
        return easy;
      case 'medium':
        return medium;
      case 'hard':
        return hard;
      default:
        return nothingRed;
    }
  }
}

@immutable
class NothingPalette extends ThemeExtension<NothingPalette> {
  const NothingPalette({
    required this.canvas,
    required this.card,
    required this.recessed,
    required this.pill,
    required this.border,
    required this.accent,
    required this.accentTint,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.isDark,
  });

  final Color canvas;
  final Color card;
  final Color recessed;
  final Color pill;
  final Color border;
  final Color accent;
  final Color accentTint;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final bool isDark;

  static const NothingPalette dark = NothingPalette(
    canvas: AppColors.darkCanvas,
    card: AppColors.darkCard,
    recessed: AppColors.darkRecessed,
    pill: AppColors.darkPill,
    border: AppColors.darkBorder,
    accent: AppColors.nothingRed,
    accentTint: AppColors.nothingRedTint,
    textPrimary: AppColors.darkTextPrimary,
    textSecondary: AppColors.darkTextSecondary,
    textMuted: AppColors.darkTextMuted,
    isDark: true,
  );

  static const NothingPalette light = NothingPalette(
    canvas: AppColors.lightCanvas,
    card: AppColors.lightCard,
    recessed: AppColors.lightRecessed,
    pill: AppColors.lightPill,
    border: AppColors.lightBorder,
    accent: AppColors.nothingRed,
    accentTint: AppColors.nothingRedTint,
    textPrimary: AppColors.lightTextPrimary,
    textSecondary: AppColors.lightTextSecondary,
    textMuted: AppColors.lightTextMuted,
    isDark: false,
  );

  @override
  NothingPalette copyWith({
    Color? canvas,
    Color? card,
    Color? recessed,
    Color? pill,
    Color? border,
    Color? accent,
    Color? accentTint,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    bool? isDark,
  }) {
    return NothingPalette(
      canvas: canvas ?? this.canvas,
      card: card ?? this.card,
      recessed: recessed ?? this.recessed,
      pill: pill ?? this.pill,
      border: border ?? this.border,
      accent: accent ?? this.accent,
      accentTint: accentTint ?? this.accentTint,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      isDark: isDark ?? this.isDark,
    );
  }

  @override
  NothingPalette lerp(ThemeExtension<NothingPalette>? other, double t) {
    if (other is! NothingPalette) return this;
    return NothingPalette(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      card: Color.lerp(card, other.card, t)!,
      recessed: Color.lerp(recessed, other.recessed, t)!,
      pill: Color.lerp(pill, other.pill, t)!,
      border: Color.lerp(border, other.border, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentTint: Color.lerp(accentTint, other.accentTint, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      isDark: t < 0.5 ? isDark : other.isDark,
    );
  }
}

extension NothingThemeX on BuildContext {
  NothingPalette get nothing =>
      Theme.of(this).extension<NothingPalette>() ?? NothingPalette.dark;
}

abstract final class AppTheme {
  /// Dot-matrix pixel display typography (Nothing OS NDot-inspired).
  static TextStyle pixelDisplay({
    double fontSize = 18,
    Color? color,
    double? letterSpacing,
    double? height,
  }) {
    return GoogleFonts.dotGothic16(
      fontSize: fontSize,
      color: color,
      letterSpacing: letterSpacing ?? 0.8,
      height: height,
    );
  }

  /// Crisp technical monospace typography for numbers, tags, and telemetry.
  static TextStyle mono({
    double fontSize = 12,
    FontWeight fontWeight = FontWeight.w500,
    Color? color,
    double? letterSpacing,
  }) {
    return GoogleFonts.spaceMono(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing ?? 1.2,
    );
  }

  static ThemeData get darkTheme => _buildTheme(NothingPalette.dark);

  static ThemeData get lightTheme => _buildTheme(NothingPalette.light);

  static ThemeData _buildTheme(NothingPalette p) {
    final brightness = p.isDark ? Brightness.dark : Brightness.light;
    final baseText = GoogleFonts.interTextTheme(
      ThemeData(brightness: brightness).textTheme,
    ).apply(
      bodyColor: p.textPrimary,
      displayColor: p.textPrimary,
    );

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: p.accent,
      onPrimary: Colors.white,
      secondary: AppColors.nothingRedBright,
      onSecondary: Colors.white,
      error: AppColors.dangerRed,
      onError: Colors.white,
      surface: p.card,
      onSurface: p.textPrimary,
      surfaceContainerHighest: p.recessed,
      outline: p.border,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: p.canvas,
      textTheme: baseText,
      extensions: [p],
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: p.canvas,
        foregroundColor: p.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: GoogleFonts.dotGothic16(
          fontSize: 18,
          color: p.textPrimary,
          letterSpacing: 1.0,
        ),
        shape: Border(
          bottom: BorderSide(color: p.border, width: 1),
        ),
      ),
      cardTheme: CardThemeData(
        color: p.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: p.border, width: 1),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: p.isDark ? AppColors.darkHairline : p.border,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.recessed,
        hintStyle: TextStyle(color: p.textMuted, fontSize: 13.5),
        labelStyle: GoogleFonts.spaceMono(
          color: p.textSecondary,
          fontSize: 11.5,
          letterSpacing: 1.0,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 15,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide(color: p.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide(color: p.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide(color: p.accent, width: 1.4),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: const BorderSide(color: AppColors.dangerRed, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: const BorderSide(color: AppColors.dangerRed, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: p.accent,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(double.infinity, 48),
          shape: const StadiumBorder(),
          textStyle: GoogleFonts.spaceMono(
            fontWeight: FontWeight.w700,
            fontSize: 13.5,
            letterSpacing: 0.6,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.accent,
          foregroundColor: Colors.white,
          shape: const StadiumBorder(),
          textStyle: GoogleFonts.spaceMono(
            fontWeight: FontWeight.w700,
            fontSize: 12.5,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.textPrimary,
          side: BorderSide(color: p.border),
          shape: const StadiumBorder(),
          textStyle: GoogleFonts.spaceMono(
            fontWeight: FontWeight.w600,
            fontSize: 12.5,
          ),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          side: BorderSide(color: p.border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: BorderSide(color: p.border),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.pill,
        contentTextStyle: TextStyle(color: p.textPrimary, fontSize: 13.5),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: p.border),
        ),
      ),
    );
  }
}
