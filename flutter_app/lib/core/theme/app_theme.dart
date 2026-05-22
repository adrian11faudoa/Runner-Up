import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  // ── Brand Colors ──────────────────────────────────────────────
  static const Color primary = Color(0xFF00D46A);       // Neon green
  static const Color primaryDark = Color(0xFF00A851);
  static const Color secondary = Color(0xFF1A1F2E);     // Deep navy
  static const Color accent = Color(0xFFFF6B35);        // Energy orange
  static const Color accentBlue = Color(0xFF4FACFE);    // Electric blue
  static const Color surface = Color(0xFF12151E);
  static const Color surfaceLight = Color(0xFFF0F4F8);

  // ── Heart Rate Zone Colors ─────────────────────────────────────
  static const Color zone1 = Color(0xFF6B7280);
  static const Color zone2 = Color(0xFF3B82F6);
  static const Color zone3 = Color(0xFF10B981);
  static const Color zone4 = Color(0xFFF59E0B);
  static const Color zone5 = Color(0xFFEF4444);

  // ── Activity Colors ────────────────────────────────────────────
  static const Map<String, Color> activityColors = {
    'running':      Color(0xFF00D46A),
    'walking':      Color(0xFF4FACFE),
    'hiking':       Color(0xFF43E97B),
    'cycling':      Color(0xFFFF6B35),
    'gym_cardio':   Color(0xFFB721FF),
    'hiit':         Color(0xFFEF4444),
    'martial_arts': Color(0xFFF59E0B),
    'aerobics':     Color(0xFFEC4899),
  };

  // ── Dark Theme ─────────────────────────────────────────────────
  static ThemeData dark() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: Brightness.dark,
      primary: primary,
      secondary: accent,
      surface: const Color(0xFF12151E),
      background: const Color(0xFF0A0D14),
      onPrimary: Colors.black,
      onSecondary: Colors.white,
      onSurface: Colors.white,
      onBackground: Colors.white,
      tertiary: accentBlue,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: const Color(0xFF0A0D14),
      textTheme: _buildTextTheme(Colors.white),
      appBarTheme: AppBarTheme(
        backgroundColor: const Color(0xFF0A0D14),
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        titleTextStyle: GoogleFonts.rajdhani(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: Colors.white,
          letterSpacing: 0.5,
        ),
      ),
      cardTheme: CardTheme(
        color: const Color(0xFF1A1F2E),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.black,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: GoogleFonts.rajdhani(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primary,
          side: const BorderSide(color: primary, width: 1.5),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF1A1F2E),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: primary, width: 2),
        ),
        labelStyle: const TextStyle(color: Color(0xFF9CA3AF)),
        hintStyle: const TextStyle(color: Color(0xFF6B7280)),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: Color(0xFF12151E),
        selectedItemColor: primary,
        unselectedItemColor: Color(0xFF6B7280),
        elevation: 0,
        type: BottomNavigationBarType.fixed,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xFF12151E),
        indicatorColor: primary.withOpacity(0.15),
        iconTheme: MaterialStateProperty.resolveWith((states) {
          if (states.contains(MaterialState.selected)) {
            return const IconThemeData(color: primary);
          }
          return const IconThemeData(color: Color(0xFF6B7280));
        }),
        labelTextStyle: MaterialStateProperty.resolveWith((states) {
          if (states.contains(MaterialState.selected)) {
            return GoogleFonts.rajdhani(
              color: primary,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            );
          }
          return GoogleFonts.rajdhani(
            color: const Color(0xFF6B7280),
            fontSize: 12,
          );
        }),
      ),
      dividerTheme: const DividerThemeData(
        color: Color(0xFF1F2937),
        thickness: 1,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: const Color(0xFF1A1F2E),
        selectedColor: primary.withOpacity(0.2),
        labelStyle: const TextStyle(color: Colors.white),
        side: const BorderSide(color: Color(0xFF374151)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  // ── Light Theme ────────────────────────────────────────────────
  static ThemeData light() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: Brightness.light,
      primary: primaryDark,
      secondary: accent,
      surface: Colors.white,
      background: surfaceLight,
      onPrimary: Colors.white,
      onSurface: const Color(0xFF111827),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      brightness: Brightness.light,
      scaffoldBackgroundColor: surfaceLight,
      textTheme: _buildTextTheme(const Color(0xFF111827)),
      appBarTheme: AppBarTheme(
        backgroundColor: surfaceLight,
        elevation: 0,
        scrolledUnderElevation: 1,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Color(0xFF111827)),
        titleTextStyle: GoogleFonts.rajdhani(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: const Color(0xFF111827),
        ),
      ),
      cardTheme: CardTheme(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFE5E7EB), width: 1),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryDark,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: GoogleFonts.rajdhani(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
          ),
        ),
      ),
    );
  }

  static TextTheme _buildTextTheme(Color color) {
    return TextTheme(
      displayLarge: GoogleFonts.rajdhani(
        fontSize: 57, fontWeight: FontWeight.w700, color: color, letterSpacing: -1,
      ),
      displayMedium: GoogleFonts.rajdhani(
        fontSize: 45, fontWeight: FontWeight.w700, color: color,
      ),
      displaySmall: GoogleFonts.rajdhani(
        fontSize: 36, fontWeight: FontWeight.w600, color: color,
      ),
      headlineLarge: GoogleFonts.rajdhani(
        fontSize: 32, fontWeight: FontWeight.w700, color: color,
      ),
      headlineMedium: GoogleFonts.rajdhani(
        fontSize: 28, fontWeight: FontWeight.w600, color: color,
      ),
      headlineSmall: GoogleFonts.rajdhani(
        fontSize: 24, fontWeight: FontWeight.w600, color: color,
      ),
      titleLarge: GoogleFonts.rajdhani(
        fontSize: 20, fontWeight: FontWeight.w600, color: color,
      ),
      titleMedium: GoogleFonts.nunito(
        fontSize: 16, fontWeight: FontWeight.w600, color: color,
      ),
      titleSmall: GoogleFonts.nunito(
        fontSize: 14, fontWeight: FontWeight.w600, color: color,
      ),
      bodyLarge: GoogleFonts.nunito(
        fontSize: 16, fontWeight: FontWeight.w400, color: color,
      ),
      bodyMedium: GoogleFonts.nunito(
        fontSize: 14, fontWeight: FontWeight.w400, color: color,
      ),
      bodySmall: GoogleFonts.nunito(
        fontSize: 12, fontWeight: FontWeight.w400, color: color,
      ),
      labelLarge: GoogleFonts.rajdhani(
        fontSize: 14, fontWeight: FontWeight.w600, color: color, letterSpacing: 0.5,
      ),
    );
  }
}
