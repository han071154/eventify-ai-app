import 'package:flutter/material.dart';

class AppTheme {
  // Customer: Indigo - Violet + Gold
  static const Color customerPrimary = Color(0xFF4F46E5);
  static const Color customerViolet = Color(0xFF7C3AED);
  static const Color goldAccent = Color(0xFFF59E0B);
  static const LinearGradient customerGradient = LinearGradient(
    colors: [customerPrimary, customerViolet],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // Staff: Teal - Emerald
  static const Color staffPrimary = Color(0xFF0D9488);
  static const Color staffEmerald = Color(0xFF059669);
  static const LinearGradient staffGradient = LinearGradient(
    colors: [staffPrimary, staffEmerald],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // Admin: Slate Navy + Blue
  static const Color adminNavy = Color(0xFF0F172A);
  static const Color adminSlate = Color(0xFF1E293B);
  static const Color adminBlue = Color(0xFF3B82F6);
  static const LinearGradient adminGradient = LinearGradient(
    colors: [adminNavy, adminSlate],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // Backward-compatible aliases
  static const Color primaryColor = customerPrimary;
  static const LinearGradient primaryGradient = customerGradient;

  static ThemeData _buildLightTheme({
    required Color seed,
    required Color scaffoldBg,
    Color secondary = goldAccent,
  }) {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: seed,
        secondary: secondary,
        brightness: Brightness.light,
      ),
      scaffoldBackgroundColor: scaffoldBg,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: scaffoldBg,
        foregroundColor: const Color(0xFF0F172A),
        titleTextStyle: const TextStyle(
          color: Color(0xFF0F172A),
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFFE5E7EB), width: 1),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: seed.withValues(alpha: 0.14),
        elevation: 4,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: seed, width: 1.5),
        ),
      ),
    );
  }

  static ThemeData lightTheme = _buildLightTheme(
    seed: customerPrimary,
    scaffoldBg: const Color(0xFFF8FAFC),
  );

  static ThemeData staffLightTheme = _buildLightTheme(
    seed: staffPrimary,
    scaffoldBg: const Color(0xFFF4F7F6),
    secondary: staffEmerald,
  );

  static ThemeData adminLightTheme = _buildLightTheme(
    seed: adminBlue,
    scaffoldBg: const Color(0xFFF1F5F9),
    secondary: adminBlue,
  );

  static ThemeData darkTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: ColorScheme.fromSeed(
      seedColor: customerPrimary,
      secondary: goldAccent,
      brightness: Brightness.dark,
    ),
    scaffoldBackgroundColor: const Color(0xFF0B1120),
    appBarTheme: const AppBarTheme(
      centerTitle: false,
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: Color(0xFF0B1120),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: const Color(0xFF1E293B),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFF334155), width: 1),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFF1E293B),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFF334155)),
      ),
    ),
  );
}
