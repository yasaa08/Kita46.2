import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Sistem Tipografi Android 16 (Material 3 Expressive)
/// 
/// 1. Display, Headline, Title (Judul halaman, nama kartu, angka besar):
///    - Font: Plus Jakarta Sans
///    - Weight: SemiBold (600) atau Bold (700)
///    - Letter-spacing: Sedikit rapat (-0.2px sampai -0.5px)
///
/// 2. Body text, Label, Button (Teks paragraf, deskripsi, menu item):
///    - Font: Roboto
///    - Weight: Regular (400) dan Medium (500)
///    - Bersih & jernih seperti UI bawaan Android
///
/// 3. Skala Ukuran Material 3:
///    - Judul Utama (Display/Headline): ~24sp - 28sp
///    - Subjudul / Nama Kartu (Title): ~16sp - 18sp
///    - Teks Isi (Body): ~14sp
///    - Caption / Label: ~11sp - 12sp
class AppTypography {
  AppTypography._();

  // ─── Plus Jakarta Sans (Display, Headline, Title) ──────────────────────────

  /// Judul Utama Besar / Angka Jam Sholat (Display: 24sp - 28sp)
  static TextStyle displayLarge({
    Color? color,
    FontWeight weight = FontWeight.w700,
    double letterSpacing = -0.5,
    double? height,
    List<Shadow>? shadows,
  }) =>
      GoogleFonts.plusJakartaSans(
        fontSize: 28,
        fontWeight: weight,
        letterSpacing: letterSpacing,
        color: color,
        height: height,
        shadows: shadows,
      );

  static TextStyle displayMedium({
    Color? color,
    FontWeight weight = FontWeight.w700,
    double letterSpacing = -0.4,
    double? height,
    List<Shadow>? shadows,
  }) =>
      GoogleFonts.plusJakartaSans(
        fontSize: 24,
        fontWeight: weight,
        letterSpacing: letterSpacing,
        color: color,
        height: height,
        shadows: shadows,
      );

  /// Headline (20sp - 24sp)
  static TextStyle headline({
    required double size,
    Color? color,
    FontWeight weight = FontWeight.w700,
    double letterSpacing = -0.4,
    double? height,
    List<Shadow>? shadows,
  }) =>
      GoogleFonts.plusJakartaSans(
        fontSize: size,
        fontWeight: weight,
        letterSpacing: letterSpacing,
        color: color,
        height: height,
        shadows: shadows,
      );

  /// Title & Subjudul / Nama Kartu Menu (16sp - 18sp)
  static TextStyle titleLarge({
    Color? color,
    FontWeight weight = FontWeight.w700,
    double letterSpacing = -0.3,
    double? height,
    List<Shadow>? shadows,
  }) =>
      GoogleFonts.plusJakartaSans(
        fontSize: 18,
        fontWeight: weight,
        letterSpacing: letterSpacing,
        color: color,
        height: height,
        shadows: shadows,
      );

  static TextStyle titleMedium({
    Color? color,
    FontWeight weight = FontWeight.w600,
    double letterSpacing = -0.25,
    double? height,
    List<Shadow>? shadows,
  }) =>
      GoogleFonts.plusJakartaSans(
        fontSize: 16,
        fontWeight: weight,
        letterSpacing: letterSpacing,
        color: color,
        height: height,
        shadows: shadows,
      );

  static TextStyle title({
    required double size,
    Color? color,
    FontWeight weight = FontWeight.w600,
    double letterSpacing = -0.3,
    double? height,
    List<Shadow>? shadows,
  }) =>
      GoogleFonts.plusJakartaSans(
        fontSize: size,
        fontWeight: weight,
        letterSpacing: letterSpacing,
        color: color,
        height: height,
        shadows: shadows,
      );

  // ─── Roboto (Body, Label, Button) ──────────────────────────────────────────

  /// Teks Isi Paragraf (Body: ~14sp)
  static TextStyle bodyLarge({
    Color? color,
    FontWeight weight = FontWeight.w400,
    double? height,
    List<Shadow>? shadows,
  }) =>
      GoogleFonts.roboto(
        fontSize: 15,
        fontWeight: weight,
        letterSpacing: 0.15,
        color: color,
        height: height,
        shadows: shadows,
      );

  static TextStyle bodyMedium({
    Color? color,
    FontWeight weight = FontWeight.w400,
    double? height,
    List<Shadow>? shadows,
  }) =>
      GoogleFonts.roboto(
        fontSize: 14,
        fontWeight: weight,
        letterSpacing: 0.1,
        color: color,
        height: height,
        shadows: shadows,
      );

  static TextStyle bodySmall({
    Color? color,
    FontWeight weight = FontWeight.w400,
    double? height,
    List<Shadow>? shadows,
  }) =>
      GoogleFonts.roboto(
        fontSize: 12.5,
        fontWeight: weight,
        letterSpacing: 0.15,
        color: color,
        height: height,
        shadows: shadows,
      );

  static TextStyle body({
    required double size,
    Color? color,
    FontWeight weight = FontWeight.w400,
    double? letterSpacing,
    double? height,
    List<Shadow>? shadows,
  }) =>
      GoogleFonts.roboto(
        fontSize: size,
        fontWeight: weight,
        letterSpacing: letterSpacing,
        color: color,
        height: height,
        shadows: shadows,
      );

  /// Label, Tombol, Caption (~11sp - 12sp)
  static TextStyle labelLarge({
    Color? color,
    FontWeight weight = FontWeight.w500,
    List<Shadow>? shadows,
  }) =>
      GoogleFonts.roboto(
        fontSize: 14,
        fontWeight: weight,
        letterSpacing: 0.1,
        color: color,
        shadows: shadows,
      );

  static TextStyle labelMedium({
    Color? color,
    FontWeight weight = FontWeight.w500,
    List<Shadow>? shadows,
  }) =>
      GoogleFonts.roboto(
        fontSize: 12,
        fontWeight: weight,
        letterSpacing: 0.2,
        color: color,
        shadows: shadows,
      );

  static TextStyle labelSmall({
    Color? color,
    FontWeight weight = FontWeight.w500,
    List<Shadow>? shadows,
  }) =>
      GoogleFonts.roboto(
        fontSize: 11,
        fontWeight: weight,
        letterSpacing: 0.25,
        color: color,
        shadows: shadows,
      );

  static TextStyle label({
    required double size,
    Color? color,
    FontWeight weight = FontWeight.w500,
    double? letterSpacing,
    double? height,
    List<Shadow>? shadows,
  }) =>
      GoogleFonts.roboto(
        fontSize: size,
        fontWeight: weight,
        letterSpacing: letterSpacing,
        color: color,
        height: height,
        shadows: shadows,
      );

  // ─── Material 3 Expressive TextTheme Generator ─────────────────────────────
  static TextTheme createTextTheme(Color textColor) {
    return TextTheme(
      displayLarge: GoogleFonts.plusJakartaSans(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        color: textColor,
      ),
      displayMedium: GoogleFonts.plusJakartaSans(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        color: textColor,
      ),
      displaySmall: GoogleFonts.plusJakartaSans(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: textColor,
      ),
      headlineLarge: GoogleFonts.plusJakartaSans(
        fontSize: 26,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        color: textColor,
      ),
      headlineMedium: GoogleFonts.plusJakartaSans(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.35,
        color: textColor,
      ),
      headlineSmall: GoogleFonts.plusJakartaSans(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.25,
        color: textColor,
      ),
      titleLarge: GoogleFonts.plusJakartaSans(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: textColor,
      ),
      titleMedium: GoogleFonts.plusJakartaSans(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.25,
        color: textColor,
      ),
      titleSmall: GoogleFonts.plusJakartaSans(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        color: textColor,
      ),
      bodyLarge: GoogleFonts.roboto(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.15,
        color: textColor,
      ),
      bodyMedium: GoogleFonts.roboto(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.1,
        color: textColor,
      ),
      bodySmall: GoogleFonts.roboto(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.15,
        color: textColor.withValues(alpha: 0.7),
      ),
      labelLarge: GoogleFonts.roboto(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.1,
        color: textColor,
      ),
      labelMedium: GoogleFonts.roboto(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.2,
        color: textColor,
      ),
      labelSmall: GoogleFonts.roboto(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.25,
        color: textColor.withValues(alpha: 0.65),
      ),
    );
  }
}
