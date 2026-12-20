import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  // Luxury Editorial Base Tokens
  static const Color creamBg = Color(0xFFFAF9F6);
  static const Color cardSurface = Color(0xFFFFFFFF);
  static const Color stoneBorder = Color(0xFFE7E5E4);
  static const Color charcoal = Color(0xFF18181B);
  static const Color charcoalSoft = Color(0xFF27272A);
  static const Color warmGray = Color(0xFF71717A);
  static const Color mutedIcon = Color(0xFFA1A1AA);

  // Role Accents
  static const Color champagneGold = Color(0xFFC5A059);
  static const Color champagneBright = Color(0xFFE5C17B);
  static const Color adminGold = Color(0xFFD4AF37);
  static const Color forestGreen = Color(0xFF15803D);
  static const Color creamYellow = Color(0xFFFEFCE8);

  // Aliases for clean migration
  static const Color primaryColor = charcoal;
  static const Color customerPrimary = charcoal;
  static const Color customerViolet = champagneGold;
  static const Color goldAccent = champagneGold;
  static const Color staffPrimary = forestGreen;
  static const Color staffEmerald = Color(0xFF166534);
  static const Color adminNavy = charcoal;
  static const Color adminSlate = charcoalSoft;
  static const Color adminBlue = adminGold;

  static const LinearGradient editorialDarkGradient = LinearGradient(
    colors: [charcoal, charcoalSoft],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient staffGradient = LinearGradient(
    colors: [Color(0xFF14532D), forestGreen],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient adminGradient = editorialDarkGradient;
  static const LinearGradient primaryGradient = editorialDarkGradient;
  static const LinearGradient customerGradient = editorialDarkGradient;

  static TextStyle serifTitle({
    double fontSize = 22,
    Color color = charcoal,
    FontWeight fontWeight = FontWeight.w700,
  }) {
    return GoogleFonts.playfairDisplay(
      fontSize: fontSize,
      color: color,
      fontWeight: fontWeight,
      letterSpacing: -0.2,
    );
  }

  static TextTheme _buildTextTheme(Color primaryText, Color secondaryText) {
    final base = GoogleFonts.beVietnamProTextTheme();
    return base.copyWith(
      displayLarge: GoogleFonts.playfairDisplay(color: primaryText, fontWeight: FontWeight.w700),
      displayMedium: GoogleFonts.playfairDisplay(color: primaryText, fontWeight: FontWeight.w700),
      headlineLarge: GoogleFonts.playfairDisplay(color: primaryText, fontWeight: FontWeight.w700),
      headlineMedium: GoogleFonts.playfairDisplay(color: primaryText, fontWeight: FontWeight.w700),
      headlineSmall: GoogleFonts.playfairDisplay(color: primaryText, fontWeight: FontWeight.w600),
      titleLarge: GoogleFonts.playfairDisplay(
        color: primaryText,
        fontWeight: FontWeight.w700,
        fontSize: 20,
      ),
      titleMedium: GoogleFonts.beVietnamPro(color: primaryText, fontWeight: FontWeight.w600),
      bodyLarge: GoogleFonts.beVietnamPro(color: primaryText),
      bodyMedium: GoogleFonts.beVietnamPro(color: primaryText),
      bodySmall: GoogleFonts.beVietnamPro(color: secondaryText),
    );
  }

  static ThemeData _buildEditorialLight({required Color accent}) {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: creamBg,
      colorScheme: ColorScheme.light(
        primary: charcoal,
        onPrimary: Colors.white,
        secondary: accent,
        onSecondary: Colors.white,
        surface: cardSurface,
        onSurface: charcoal,
        outline: stoneBorder,
        primaryContainer: creamYellow,
        onPrimaryContainer: charcoal,
      ),
      textTheme: _buildTextTheme(charcoal, warmGray),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: creamBg,
        foregroundColor: charcoal,
        titleTextStyle: GoogleFonts.playfairDisplay(
          color: charcoal,
          fontSize: 22,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: cardSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: stoneBorder, width: 1),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: charcoal,
        unselectedLabelColor: warmGray,
        indicatorColor: accent,
        labelStyle: GoogleFonts.beVietnamPro(fontWeight: FontWeight.w700, fontSize: 13.5),
        unselectedLabelStyle: GoogleFonts.beVietnamPro(fontWeight: FontWeight.w500, fontSize: 13.5),
        dividerColor: stoneBorder,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cardSurface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        labelStyle: GoogleFonts.beVietnamPro(color: warmGray, fontSize: 13.5),
        hintStyle: GoogleFonts.beVietnamPro(color: mutedIcon, fontSize: 13.5),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: stoneBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: stoneBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: accent, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: charcoal,
          foregroundColor: champagneBright,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: GoogleFonts.beVietnamPro(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: charcoal,
          side: const BorderSide(color: stoneBorder, width: 1.2),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: GoogleFonts.beVietnamPro(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  static ThemeData lightTheme = _buildEditorialLight(accent: champagneGold);
  static ThemeData staffLightTheme = _buildEditorialLight(accent: forestGreen);
  static ThemeData adminLightTheme = _buildEditorialLight(accent: adminGold);

  static ThemeData darkTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: const Color(0xFF09090B),
    colorScheme: const ColorScheme.dark(
      primary: champagneGold,
      onPrimary: charcoal,
      secondary: champagneBright,
      surface: Color(0xFF18181B),
      onSurface: Color(0xFFFAFAFA),
      outline: Color(0xFF27272A),
    ),
    textTheme: _buildTextTheme(const Color(0xFFFAFAFA), const Color(0xFFA1A1AA)),
    appBarTheme: AppBarTheme(
      centerTitle: false,
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: const Color(0xFF09090B),
      foregroundColor: const Color(0xFFFAFAFA),
      titleTextStyle: GoogleFonts.playfairDisplay(
        color: const Color(0xFFFAFAFA),
        fontSize: 22,
        fontWeight: FontWeight.w700,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: const Color(0xFF18181B),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFF27272A), width: 1),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFF18181B),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFF27272A)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFF27272A)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: champagneGold, width: 1.5),
      ),
    ),
  );
}
