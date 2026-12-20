import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'quire_colors.dart';

/// Shared geometry tokens for Quire's calm, tactile UI.
abstract final class QuireRadius {
  static const double card = 18;
  static const double cardCompact = 16;
  static const double modal = 20;
  static const double pill = 999;
}

/// Editorial and monospace typography helpers paired with Plus Jakarta Sans UI.
abstract final class QuireTypography {
  /// Cormorant Garamond Italic for the Quire wordmark, subtle accent phrases,
  /// and the Pages tab title.
  static TextStyle editorial({
    required Color color,
    double fontSize = 26,
    FontWeight fontWeight = FontWeight.w500,
    double height = 1.1,
    double letterSpacing = -0.2,
  }) {
    return GoogleFonts.cormorantGaramond(
      color: color,
      fontSize: fontSize,
      fontWeight: fontWeight,
      fontStyle: FontStyle.italic,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  /// JetBrains Mono strictly for dates, page numbers, and sync timestamps.
  static TextStyle mono({
    required Color color,
    double fontSize = 12,
    FontWeight fontWeight = FontWeight.w500,
    double letterSpacing = 0.1,
    double height = 1.25,
  }) {
    return GoogleFonts.jetBrainsMono(
      color: color,
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
      height: height,
    );
  }
}

/// Material 3 themes implementing Obsidian Sage (dark) and Mist Forest (light).
abstract final class QuireTheme {
  static ThemeData dark() => _buildTheme(
    brightness: Brightness.dark,
    palette: QuireColors.dark,
  );

  static ThemeData light() => _buildTheme(
    brightness: Brightness.light,
    palette: QuireColors.light,
  );

  static ThemeData _buildTheme({
    required Brightness brightness,
    required QuireColors palette,
  }) {
    final baseTheme = brightness == Brightness.dark
        ? ThemeData.dark(useMaterial3: true)
        : ThemeData.light(useMaterial3: true);

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: palette.accent,
      onPrimary: palette.onAccent,
      primaryContainer: palette.accentSoft,
      onPrimaryContainer: palette.accent,
      secondary: palette.textMuted,
      onSecondary: palette.canvas,
      secondaryContainer: palette.elevated,
      onSecondaryContainer: palette.textPrimary,
      tertiary: palette.warning,
      onTertiary: palette.canvas,
      error: palette.danger,
      onError: brightness == Brightness.dark
          ? const Color(0xFF1A0E0F)
          : Colors.white,
      surface: palette.surface,
      onSurface: palette.textPrimary,
      surfaceContainerLowest: palette.canvas,
      surfaceContainerLow: palette.surface,
      surfaceContainer: palette.surface,
      surfaceContainerHigh: palette.elevated,
      surfaceContainerHighest: palette.elevated,
      onSurfaceVariant: palette.textMuted,
      outline: palette.border,
      outlineVariant: palette.subtleDivider,
    );

    final textTheme = GoogleFonts.plusJakartaSansTextTheme(baseTheme.textTheme)
        .apply(
          bodyColor: palette.textPrimary,
          displayColor: palette.textPrimary,
        )
        .copyWith(
          headlineLarge: GoogleFonts.plusJakartaSans(
            fontSize: 30,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.7,
            height: 1.15,
            color: palette.textPrimary,
          ),
          headlineMedium: GoogleFonts.plusJakartaSans(
            fontSize: 24,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.5,
            height: 1.2,
            color: palette.textPrimary,
          ),
          titleMedium: GoogleFonts.plusJakartaSans(
            fontSize: 15.5,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.15,
            color: palette.textPrimary,
          ),
          titleSmall: GoogleFonts.plusJakartaSans(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: palette.textPrimary,
          ),
          bodyLarge: GoogleFonts.plusJakartaSans(
            fontSize: 15,
            fontWeight: FontWeight.w400,
            height: 1.45,
            color: palette.textPrimary,
          ),
          bodyMedium: GoogleFonts.plusJakartaSans(
            fontSize: 13.5,
            fontWeight: FontWeight.w400,
            height: 1.45,
            color: palette.textMuted,
          ),
          labelLarge: GoogleFonts.plusJakartaSans(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.05,
            color: palette.textPrimary,
          ),
          labelMedium: GoogleFonts.plusJakartaSans(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: palette.textMuted,
          ),
        );

    return baseTheme.copyWith(
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.canvas,
      canvasColor: palette.canvas,
      textTheme: textTheme,
      dividerColor: palette.border,
      splashFactory: InkSparkle.splashFactory,
      extensions: <ThemeExtension<dynamic>>[palette],
      cardTheme: CardThemeData(
        color: palette.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(QuireRadius.card),
          side: BorderSide(color: palette.border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.elevated,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(QuireRadius.modal),
          side: BorderSide(color: palette.border),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.elevated,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: palette.elevated,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(QuireRadius.modal),
          ),
          side: BorderSide(color: palette.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surface,
        hintStyle: textTheme.bodyLarge?.copyWith(color: palette.textMuted),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(QuireRadius.cardCompact),
          borderSide: BorderSide(color: palette.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(QuireRadius.cardCompact),
          borderSide: BorderSide(color: palette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(QuireRadius.cardCompact),
          borderSide: BorderSide(color: palette.accent, width: 1.25),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: palette.accent,
          foregroundColor: palette.onAccent,
          shape: const StadiumBorder(),
          elevation: 0,
          textStyle: GoogleFonts.plusJakartaSans(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: palette.textMuted,
          shape: const StadiumBorder(),
          textStyle: GoogleFonts.plusJakartaSans(
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.textPrimary,
          side: BorderSide(color: palette.border),
          shape: const StadiumBorder(),
          textStyle: GoogleFonts.plusJakartaSans(
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: palette.elevated,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: palette.textPrimary,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(QuireRadius.cardCompact),
          side: BorderSide(color: palette.border),
        ),
        elevation: 0,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: palette.elevated,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: palette.border),
        ),
        textStyle: textTheme.labelMedium?.copyWith(color: palette.textPrimary),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: palette.elevated,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: palette.surface,
        headerForegroundColor: palette.textPrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(QuireRadius.modal),
          side: BorderSide(color: palette.border),
        ),
        dividerColor: palette.border,
      ),
    );
  }
}
