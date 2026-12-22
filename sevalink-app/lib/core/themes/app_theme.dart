import 'package:flutter/material.dart';

class AppTheme {
  // ─── Brand Accent (Vermilion-Terracotta, derived from logo.png) ──────────
  static const Color primaryColor = Color(0xFFD94111); // 4.7:1+ contrast on white
  static const Color primaryHover = Color(0xFFB8350C);
  static const Color primaryDark = Color(0xFFE85A2C);
  static const Color copperLight = Color(0xFFE86F2C);
  static const Color copperDark = Color(0xFFF28749);
  static const Color accentColor = Color(0xFFD94111);
  static const Color accentSoftLight = Color(0xFFFFF1EB);
  static const Color accentSoftDark = Color(0xFF2C1812);

  // ─── Canopy & Surface Tokens (v5) ────────────────────────────────────────
  static const Color canopyBgLight = Color(0xFF1C1917);
  static const Color canopyBgDark = Color(0xFF171514);
  static const Color surface2Light = Color(0xFFFAF8F4);
  static const Color surface2Dark = Color(0xFF222227);
  static const Color insetWellLight = Color(0xFFEAE4DA);
  static const Color insetWellDark = Color(0xFF26262C);

  static const String fontFamily = 'DMSans';
  static const String monoFontFamily = 'JetBrainsMono';

  // ─── Semantic Status Colors (meaning only, never decorative) ─────────────
  static const Color positiveLight = Color(0xFF15803D);
  static const Color positiveBgLight = Color(0xFFEDF7F0);
  static const Color positiveDark = Color(0xFF4CC38A);
  static const Color positiveBgDark = Color(0xFF14291E);

  static const Color warningLight = Color(0xFFB45309);
  static const Color warningBgLight = Color(0xFFFEF7E6);
  static const Color warningDark = Color(0xFFF59E0B);
  static const Color warningBgDark = Color(0xFF2B2110);

  static const Color dangerLight = Color(0xFFDC2626);
  static const Color dangerBgLight = Color(0xFFFEF2F2);
  static const Color dangerDark = Color(0xFFF87171);
  static const Color dangerBgDark = Color(0xFF2C1616);

  static const Color infoLight = Color(0xFF1D4ED8);
  static const Color infoBgLight = Color(0xFFEFF6FF);
  static const Color infoDark = Color(0xFF60A5FA);
  static const Color infoBgDark = Color(0xFF152033);

  // ─── Backward-compatible aliases (auth & legacy callers) ─────────────────
  static const Color textColor = Color(0xFF18181B);
  static const Color subtitleColor = Color(0xFF52525B);
  static const Color mutedColor = Color(0xFF71717A);
  static const Color inputBackgroundColor = Color(0xFFEAE4DA);
  static const Color backgroundColor = Color(0xFFF3EFE8);
  static const Color borderColor = Color(0xFFDFD8CC);

  // ─── Radii (4px nested scale) ────────────────────────────────────────────
  static const double radiusTag = 6;
  static const double radiusControl = 10;
  static const double radiusCard = 14;
  static const double radiusSheet = 18;

  // ─── Light Warm Stone Ramp ───────────────────────────────────────────────
  static const Color _lightBg = Color(0xFFF3EFE8);
  static const Color _lightSurface = Color(0xFFFFFFFF);
  static const Color _lightText = Color(0xFF18181B);
  static const Color _lightSubtext = Color(0xFF52525B);
  static const Color _lightMuted = Color(0xFF71717A);
  static const Color _lightBorder = Color(0xFFDFD8CC);

  // ─── Dark Warm Graphite Ramp ─────────────────────────────────────────────
  static const Color _darkBg = Color(0xFF111113);
  static const Color _darkSurface = Color(0xFF1B1B1F);
  static const Color _darkRaised = Color(0xFF222227);
  static const Color _darkText = Color(0xFFF4F4F5);
  static const Color _darkSubtext = Color(0xFFA1A1AA);
  static const Color _darkMuted = Color(0xFF71717A);
  static const Color _darkBorder = Color(0xFF2D2D34);

  static const List<FontFeature> tabularFigures = [FontFeature.tabularFigures()];

  static TextStyle monoTextStyle({
    double fontSize = 14,
    FontWeight fontWeight = FontWeight.w500,
    Color? color,
    double? height,
  }) {
    return TextStyle(
      fontFamily: monoFontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
      fontFeatures: tabularFigures,
    );
  }

  // ─── Light Theme ─────────────────────────────────────────────────────────
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: fontFamily,
      primaryColor: primaryColor,
      scaffoldBackgroundColor: _lightBg,
      colorScheme: const ColorScheme.light(
        primary: primaryColor,
        secondary: primaryColor,
        surface: _lightSurface,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: _lightText,
        outline: _lightBorder,
        error: dangerLight,
      ),
      cardColor: _lightSurface,
      dividerColor: _lightBorder,
      appBarTheme: const AppBarTheme(
        backgroundColor: _lightSurface,
        foregroundColor: _lightText,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          color: _lightText,
          fontSize: 18,
          fontWeight: FontWeight.w500,
          letterSpacing: -0.2,
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: _lightSurface,
        selectedItemColor: primaryColor,
        unselectedItemColor: _lightMuted,
        elevation: 0,
        type: BottomNavigationBarType.fixed,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryColor,
          foregroundColor: Colors.white,
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusControl),
          ),
          minimumSize: const Size(double.infinity, 48),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: _lightText,
          side: const BorderSide(color: _lightBorder),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusControl),
          ),
          minimumSize: const Size(double.infinity, 48),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _lightSurface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusControl),
          borderSide: const BorderSide(color: _lightBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusControl),
          borderSide: const BorderSide(color: _lightBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusControl),
          borderSide: const BorderSide(color: primaryColor, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusControl),
          borderSide: const BorderSide(color: dangerLight),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle: const TextStyle(color: _lightMuted, fontSize: 14),
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          color: _lightText,
          fontSize: 26,
          fontWeight: FontWeight.w500,
          letterSpacing: -0.4,
        ),
        titleLarge: TextStyle(
          color: _lightText,
          fontSize: 20,
          fontWeight: FontWeight.w500,
          letterSpacing: -0.2,
        ),
        titleMedium: TextStyle(
          color: _lightText,
          fontSize: 16,
          fontWeight: FontWeight.w500,
        ),
        bodyLarge: TextStyle(color: _lightText, fontSize: 15, fontWeight: FontWeight.w400),
        bodyMedium: TextStyle(color: _lightText, fontSize: 14, fontWeight: FontWeight.w400),
        bodySmall: TextStyle(color: _lightSubtext, fontSize: 13, fontWeight: FontWeight.w400),
        labelMedium: TextStyle(color: _lightMuted, fontSize: 12, fontWeight: FontWeight.w500),
      ),
      iconTheme: const IconThemeData(color: _lightSubtext, size: 20),
      extensions: const [SevaLinkColors.light],
    );
  }

  // ─── Dark Theme ──────────────────────────────────────────────────────────
  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: fontFamily,
      primaryColor: primaryDark,
      scaffoldBackgroundColor: _darkBg,
      colorScheme: const ColorScheme.dark(
        primary: primaryDark,
        secondary: primaryDark,
        surface: _darkSurface,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: _darkText,
        outline: _darkBorder,
        error: dangerDark,
      ),
      cardColor: _darkSurface,
      dividerColor: _darkBorder,
      appBarTheme: const AppBarTheme(
        backgroundColor: _darkSurface,
        foregroundColor: _darkText,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          color: _darkText,
          fontSize: 18,
          fontWeight: FontWeight.w500,
          letterSpacing: -0.2,
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: _darkSurface,
        selectedItemColor: primaryDark,
        unselectedItemColor: _darkMuted,
        elevation: 0,
        type: BottomNavigationBarType.fixed,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryDark,
          foregroundColor: Colors.white,
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusControl),
          ),
          minimumSize: const Size(double.infinity, 48),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: _darkText,
          side: const BorderSide(color: _darkBorder),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusControl),
          ),
          minimumSize: const Size(double.infinity, 48),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _darkRaised,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusControl),
          borderSide: const BorderSide(color: _darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusControl),
          borderSide: const BorderSide(color: _darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusControl),
          borderSide: const BorderSide(color: primaryDark, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle: const TextStyle(color: _darkMuted, fontSize: 14),
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          color: _darkText,
          fontSize: 26,
          fontWeight: FontWeight.w500,
          letterSpacing: -0.4,
        ),
        titleLarge: TextStyle(
          color: _darkText,
          fontSize: 20,
          fontWeight: FontWeight.w500,
          letterSpacing: -0.2,
        ),
        titleMedium: TextStyle(
          color: _darkText,
          fontSize: 16,
          fontWeight: FontWeight.w500,
        ),
        bodyLarge: TextStyle(color: _darkText, fontSize: 15, fontWeight: FontWeight.w400),
        bodyMedium: TextStyle(color: _darkText, fontSize: 14, fontWeight: FontWeight.w400),
        bodySmall: TextStyle(color: _darkSubtext, fontSize: 13, fontWeight: FontWeight.w400),
        labelMedium: TextStyle(color: _darkMuted, fontSize: 12, fontWeight: FontWeight.w500),
      ),
      iconTheme: const IconThemeData(color: _darkSubtext, size: 20),
      extensions: const [SevaLinkColors.dark],
    );
  }
}

// ─── Custom Theme Extension (semantic colour tokens) ─────────────────────────
@immutable
class SevaLinkColors extends ThemeExtension<SevaLinkColors> {
  const SevaLinkColors({
    required this.accent,
    required this.accentSoft,
    required this.copper,
    required this.canopyBg,
    required this.cardBg,
    required this.cardBg2,
    required this.surface2,
    required this.insetWell,
    required this.bodyBg,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.border,
    required this.inputFill,
    required this.divider,
    required this.positive,
    required this.positiveBg,
    required this.warning,
    required this.warningBg,
    required this.danger,
    required this.dangerBg,
    required this.info,
    required this.infoBg,
  });

  final Color accent;
  final Color accentSoft;
  final Color copper;
  final Color canopyBg;
  final Color cardBg;
  final Color cardBg2;
  final Color surface2;
  final Color insetWell;
  final Color bodyBg;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color border;
  final Color inputFill;
  final Color divider;
  final Color positive;
  final Color positiveBg;
  final Color warning;
  final Color warningBg;
  final Color danger;
  final Color dangerBg;
  final Color info;
  final Color infoBg;

  static const light = SevaLinkColors(
    accent: AppTheme.primaryColor,
    accentSoft: AppTheme.accentSoftLight,
    copper: AppTheme.copperLight,
    canopyBg: AppTheme.canopyBgLight,
    cardBg: Color(0xFFFFFFFF),
    cardBg2: AppTheme.surface2Light,
    surface2: AppTheme.surface2Light,
    insetWell: AppTheme.insetWellLight,
    bodyBg: Color(0xFFF3EFE8),
    textPrimary: Color(0xFF18181B),
    textSecondary: Color(0xFF52525B),
    textMuted: Color(0xFF71717A),
    border: Color(0xFFDFD8CC),
    inputFill: Color(0xFFFFFFFF),
    divider: Color(0xFFDFD8CC),
    positive: AppTheme.positiveLight,
    positiveBg: AppTheme.positiveBgLight,
    warning: AppTheme.warningLight,
    warningBg: AppTheme.warningBgLight,
    danger: AppTheme.dangerLight,
    dangerBg: AppTheme.dangerBgLight,
    info: AppTheme.infoLight,
    infoBg: AppTheme.infoBgLight,
  );

  static const dark = SevaLinkColors(
    accent: AppTheme.primaryDark,
    accentSoft: AppTheme.accentSoftDark,
    copper: AppTheme.copperDark,
    canopyBg: AppTheme.canopyBgDark,
    cardBg: Color(0xFF1B1B1F),
    cardBg2: AppTheme.surface2Dark,
    surface2: AppTheme.surface2Dark,
    insetWell: AppTheme.insetWellDark,
    bodyBg: Color(0xFF111113),
    textPrimary: Color(0xFFF4F4F5),
    textSecondary: Color(0xFFA1A1AA),
    textMuted: Color(0xFF71717A),
    border: Color(0xFF2D2D34),
    inputFill: AppTheme.surface2Dark,
    divider: Color(0xFF2D2D34),
    positive: AppTheme.positiveDark,
    positiveBg: AppTheme.positiveBgDark,
    warning: AppTheme.warningDark,
    warningBg: AppTheme.warningBgDark,
    danger: AppTheme.dangerDark,
    dangerBg: AppTheme.dangerBgDark,
    info: AppTheme.infoDark,
    infoBg: AppTheme.infoBgDark,
  );

  @override
  SevaLinkColors copyWith({
    Color? accent,
    Color? accentSoft,
    Color? copper,
    Color? canopyBg,
    Color? cardBg,
    Color? cardBg2,
    Color? surface2,
    Color? insetWell,
    Color? bodyBg,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? border,
    Color? inputFill,
    Color? divider,
    Color? positive,
    Color? positiveBg,
    Color? warning,
    Color? warningBg,
    Color? danger,
    Color? dangerBg,
    Color? info,
    Color? infoBg,
  }) {
    return SevaLinkColors(
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      copper: copper ?? this.copper,
      canopyBg: canopyBg ?? this.canopyBg,
      cardBg: cardBg ?? this.cardBg,
      cardBg2: cardBg2 ?? this.cardBg2,
      surface2: surface2 ?? this.surface2,
      insetWell: insetWell ?? this.insetWell,
      bodyBg: bodyBg ?? this.bodyBg,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      border: border ?? this.border,
      inputFill: inputFill ?? this.inputFill,
      divider: divider ?? this.divider,
      positive: positive ?? this.positive,
      positiveBg: positiveBg ?? this.positiveBg,
      warning: warning ?? this.warning,
      warningBg: warningBg ?? this.warningBg,
      danger: danger ?? this.danger,
      dangerBg: dangerBg ?? this.dangerBg,
      info: info ?? this.info,
      infoBg: infoBg ?? this.infoBg,
    );
  }

  @override
  SevaLinkColors lerp(SevaLinkColors? other, double t) {
    if (other is! SevaLinkColors) return this;
    return SevaLinkColors(
      accent: Color.lerp(accent, other.accent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      copper: Color.lerp(copper, other.copper, t)!,
      canopyBg: Color.lerp(canopyBg, other.canopyBg, t)!,
      cardBg: Color.lerp(cardBg, other.cardBg, t)!,
      cardBg2: Color.lerp(cardBg2, other.cardBg2, t)!,
      surface2: Color.lerp(surface2, other.surface2, t)!,
      insetWell: Color.lerp(insetWell, other.insetWell, t)!,
      bodyBg: Color.lerp(bodyBg, other.bodyBg, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      border: Color.lerp(border, other.border, t)!,
      inputFill: Color.lerp(inputFill, other.inputFill, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      positive: Color.lerp(positive, other.positive, t)!,
      positiveBg: Color.lerp(positiveBg, other.positiveBg, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningBg: Color.lerp(warningBg, other.warningBg, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerBg: Color.lerp(dangerBg, other.dangerBg, t)!,
      info: Color.lerp(info, other.info, t)!,
      infoBg: Color.lerp(infoBg, other.infoBg, t)!,
    );
  }
}

// ─── Convenience extension on BuildContext ───────────────────────────────────
extension SevaLinkThemeX on BuildContext {
  SevaLinkColors get sevaColors =>
      Theme.of(this).extension<SevaLinkColors>() ?? SevaLinkColors.light;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}
