import 'package:material_ui/material_ui.dart';

/// Custom semantic color tokens for Obsidian Sage (dark) and Mist Forest (light).
@immutable
class QuireColors extends ThemeExtension<QuireColors> {
  const QuireColors({
    required this.canvas,
    required this.surface,
    required this.elevated,
    required this.border,
    required this.subtleDivider,
    required this.textPrimary,
    required this.textMuted,
    required this.accent,
    required this.onAccent,
    required this.accentSoft,
    required this.warning,
    required this.warningSoft,
    required this.danger,
    required this.dangerSoft,
    required this.shadow,
  });

  final Color canvas;
  final Color surface;
  final Color elevated;
  final Color border;
  final Color subtleDivider;
  final Color textPrimary;
  final Color textMuted;
  final Color accent;
  final Color onAccent;
  final Color accentSoft;
  final Color warning;
  final Color warningSoft;
  final Color danger;
  final Color dangerSoft;
  final Color shadow;

  /// Obsidian Sage — default dark palette.
  static const QuireColors dark = QuireColors(
    canvas: Color(0xFF0D110F),
    surface: Color(0xFF151B18),
    elevated: Color(0xFF1D2521),
    border: Color.fromRGBO(255, 255, 255, 0.08),
    subtleDivider: Color.fromRGBO(255, 255, 255, 0.05),
    textPrimary: Color(0xFFECF2EE),
    textMuted: Color(0xFF8FA197),
    accent: Color(0xFF86EFAC),
    onAccent: Color(0xFF0B1A11),
    accentSoft: Color(0x1F86EFAC),
    warning: Color(0xFFE5C07B),
    warningSoft: Color(0x1AE5C07B),
    danger: Color(0xFFE5989B),
    dangerSoft: Color(0x1AE5989B),
    shadow: Color(0x66000000),
  );

  /// Mist Forest — calm light palette.
  static const QuireColors light = QuireColors(
    canvas: Color(0xFFF4F7F5),
    surface: Color(0xFFFFFFFF),
    elevated: Color(0xFFEAF0EC),
    border: Color.fromRGBO(15, 30, 22, 0.09),
    subtleDivider: Color.fromRGBO(15, 30, 22, 0.06),
    textPrimary: Color(0xFF14221B),
    textMuted: Color(0xFF5A6E63),
    accent: Color(0xFF1F6E43),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0x171F6E43),
    warning: Color(0xFF9A6700),
    warningSoft: Color(0x149A6700),
    danger: Color(0xFFB43E3E),
    dangerSoft: Color(0x14B43E3E),
    shadow: Color(0x1414221B),
  );

  /// Convenience accessor for the active [QuireColors] extension.
  static QuireColors of(BuildContext context) {
    final extension = Theme.of(context).extension<QuireColors>();
    if (extension != null) {
      return extension;
    }
    return Theme.of(context).brightness == Brightness.dark ? dark : light;
  }

  @override
  QuireColors copyWith({
    Color? canvas,
    Color? surface,
    Color? elevated,
    Color? border,
    Color? subtleDivider,
    Color? textPrimary,
    Color? textMuted,
    Color? accent,
    Color? onAccent,
    Color? accentSoft,
    Color? warning,
    Color? warningSoft,
    Color? danger,
    Color? dangerSoft,
    Color? shadow,
  }) {
    return QuireColors(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      elevated: elevated ?? this.elevated,
      border: border ?? this.border,
      subtleDivider: subtleDivider ?? this.subtleDivider,
      textPrimary: textPrimary ?? this.textPrimary,
      textMuted: textMuted ?? this.textMuted,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      accentSoft: accentSoft ?? this.accentSoft,
      warning: warning ?? this.warning,
      warningSoft: warningSoft ?? this.warningSoft,
      danger: danger ?? this.danger,
      dangerSoft: dangerSoft ?? this.dangerSoft,
      shadow: shadow ?? this.shadow,
    );
  }

  @override
  QuireColors lerp(covariant ThemeExtension<QuireColors>? other, double t) {
    if (other is! QuireColors) {
      return this;
    }
    return QuireColors(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      elevated: Color.lerp(elevated, other.elevated, t)!,
      border: Color.lerp(border, other.border, t)!,
      subtleDivider: Color.lerp(subtleDivider, other.subtleDivider, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      warningSoft: Color.lerp(warningSoft, other.warningSoft, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t)!,
      shadow: Color.lerp(shadow, other.shadow, t)!,
    );
  }
}
