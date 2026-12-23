import 'package:material_ui/material_ui.dart';

import 'fonte_colors.dart';

/// Noms exacts des familles embarquées localement dans `assets/fonts/`.
abstract final class FonteFontFamily {
  static const String display = 'SpaceGrotesk';
  static const String body = 'Inter';
  static const String mono = 'JetBrainsMono';
}

/// Extension pratique pour appliquer `FontFeature.tabularFigures()` sur
/// n'importe quel [TextStyle] affichant des données numériques.
extension FonteTabularTextStyleX on TextStyle {
  /// Retourne une copie du style avec `FontFeature.tabularFigures()` garanti.
  TextStyle get tabular => FonteTypography.tabular(this);
}

/// Échelle typographique stricte issue de `DESIGN.md`.
///
/// Tous les tokens `mono*` embarquent systématiquement
/// `FontFeature.tabularFigures()`.
@immutable
class FonteTypography extends ThemeExtension<FonteTypography> {
  const FonteTypography({
    required this.displayLg,
    required this.displayLgMobile,
    required this.headlineLg,
    required this.headlineMd,
    required this.titleMd,
    required this.bodyMd,
    required this.bodySm,
    required this.labelLg,
    required this.labelMd,
    required this.labelSm,
    required this.monoLg,
    required this.monoMd,
    required this.monoSm,
    required this.monoDisplayLgMobile,
    required this.monoHeadlineLg,
  });

  final TextStyle displayLg;
  final TextStyle displayLgMobile;
  final TextStyle headlineLg;
  final TextStyle headlineMd;
  final TextStyle titleMd;
  final TextStyle bodyMd;
  final TextStyle bodySm;
  final TextStyle labelLg;
  final TextStyle labelMd;
  final TextStyle labelSm;
  final TextStyle monoLg;
  final TextStyle monoMd;
  final TextStyle monoSm;

  /// Variantes numériques grand format (charge cible calculateur, 1RM héro).
  final TextStyle monoDisplayLgMobile;
  final TextStyle monoHeadlineLg;

  static const List<FontFeature> tabularFeatures = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  /// Helper garantissant `FontFeature.tabularFigures()` sur un [TextStyle],
  /// tout en préservant les éventuelles autres `fontFeatures` existantes.
  static TextStyle tabular(
    TextStyle base, {
    Color? color,
    FontWeight? fontWeight,
    double? fontSize,
  }) {
    final existing = base.fontFeatures ?? const <FontFeature>[];
    final hasTabular = existing.contains(const FontFeature.tabularFigures());
    final mergedFeatures = hasTabular
        ? existing
        : <FontFeature>[...existing, const FontFeature.tabularFigures()];
    return base.copyWith(
      color: color,
      fontWeight: fontWeight,
      fontSize: fontSize,
      fontFeatures: mergedFeatures,
    );
  }

  /// Construit un style `JetBrains Mono` tabulaire personnalisé.
  static TextStyle mono({
    required double fontSize,
    FontWeight fontWeight = FontWeight.w600,
    double? height,
    double letterSpacing = 0.0,
    Color color = const Color(0xFFF4F5F7),
  }) {
    return TextStyle(
      fontFamily: FonteFontFamily.mono,
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: height,
      letterSpacing: letterSpacing,
      color: color,
      fontFeatures: tabularFeatures,
    );
  }

  static const FonteTypography standard = FonteTypography(
    displayLg: TextStyle(
      fontFamily: FonteFontFamily.display,
      fontSize: 36,
      fontWeight: FontWeight.w700,
      height: 42 / 36,
      letterSpacing: -0.5,
      color: Color(0xFFF4F5F7),
    ),
    displayLgMobile: TextStyle(
      fontFamily: FonteFontFamily.display,
      fontSize: 28,
      fontWeight: FontWeight.w700,
      height: 34 / 28,
      letterSpacing: -0.4,
      color: Color(0xFFF4F5F7),
    ),
    headlineLg: TextStyle(
      fontFamily: FonteFontFamily.display,
      fontSize: 22,
      fontWeight: FontWeight.w700,
      height: 28 / 22,
      letterSpacing: -0.3,
      color: Color(0xFFF4F5F7),
    ),
    headlineMd: TextStyle(
      fontFamily: FonteFontFamily.display,
      fontSize: 18,
      fontWeight: FontWeight.w600,
      height: 24 / 18,
      letterSpacing: -0.2,
      color: Color(0xFFF4F5F7),
    ),
    titleMd: TextStyle(
      fontFamily: FonteFontFamily.body,
      fontSize: 16,
      fontWeight: FontWeight.w600,
      height: 22 / 16,
      letterSpacing: 0.0,
      color: Color(0xFFF4F5F7),
    ),
    bodyMd: TextStyle(
      fontFamily: FonteFontFamily.body,
      fontSize: 14,
      fontWeight: FontWeight.w400,
      height: 20 / 14,
      letterSpacing: 0.0,
      color: Color(0xFFF4F5F7),
    ),
    bodySm: TextStyle(
      fontFamily: FonteFontFamily.body,
      fontSize: 13,
      fontWeight: FontWeight.w400,
      height: 18 / 13,
      letterSpacing: 0.0,
      color: Color(0xFF949BA6),
    ),
    labelLg: TextStyle(
      fontFamily: FonteFontFamily.body,
      fontSize: 14,
      fontWeight: FontWeight.w600,
      height: 20 / 14,
      letterSpacing: 0.0,
      color: Color(0xFFF4F5F7),
    ),
    labelMd: TextStyle(
      fontFamily: FonteFontFamily.body,
      fontSize: 12,
      fontWeight: FontWeight.w500,
      height: 16 / 12,
      letterSpacing: 0.1,
      color: Color(0xFFF4F5F7),
    ),
    labelSm: TextStyle(
      fontFamily: FonteFontFamily.body,
      fontSize: 12,
      fontWeight: FontWeight.w500,
      height: 14 / 12,
      letterSpacing: 0.2,
      color: Color(0xFF949BA6),
    ),
    monoLg: TextStyle(
      fontFamily: FonteFontFamily.mono,
      fontSize: 18,
      fontWeight: FontWeight.w700,
      height: 22 / 18,
      letterSpacing: -0.3,
      color: Color(0xFFF4F5F7),
      fontFeatures: tabularFeatures,
    ),
    monoMd: TextStyle(
      fontFamily: FonteFontFamily.mono,
      fontSize: 14,
      fontWeight: FontWeight.w600,
      height: 18 / 14,
      letterSpacing: -0.1,
      color: Color(0xFFF4F5F7),
      fontFeatures: tabularFeatures,
    ),
    monoSm: TextStyle(
      fontFamily: FonteFontFamily.mono,
      fontSize: 12,
      fontWeight: FontWeight.w500,
      height: 16 / 12,
      letterSpacing: 0.0,
      color: Color(0xFF949BA6),
      fontFeatures: tabularFeatures,
    ),
    monoDisplayLgMobile: TextStyle(
      fontFamily: FonteFontFamily.mono,
      fontSize: 28,
      fontWeight: FontWeight.w700,
      height: 34 / 28,
      letterSpacing: -0.4,
      color: Color(0xFFF4F5F7),
      fontFeatures: tabularFeatures,
    ),
    monoHeadlineLg: TextStyle(
      fontFamily: FonteFontFamily.mono,
      fontSize: 22,
      fontWeight: FontWeight.w700,
      height: 28 / 22,
      letterSpacing: -0.3,
      color: Color(0xFFF4F5F7),
      fontFeatures: tabularFeatures,
    ),
  );

  static FonteTypography of(BuildContext context) {
    return Theme.of(context).extension<FonteTypography>() ?? standard;
  }

  TextTheme toMaterialTextTheme({FonteColors colors = FonteColors.dark}) {
    return TextTheme(
      displayLarge: displayLg.copyWith(color: colors.onSurface),
      displayMedium: displayLgMobile.copyWith(color: colors.onSurface),
      headlineLarge: headlineLg.copyWith(color: colors.onSurface),
      headlineMedium: headlineMd.copyWith(color: colors.onSurface),
      titleMedium: titleMd.copyWith(color: colors.onSurface),
      bodyLarge: bodyMd.copyWith(color: colors.onSurface),
      bodyMedium: bodyMd.copyWith(color: colors.onSurface),
      bodySmall: bodySm.copyWith(color: colors.onSurfaceVariant),
      labelLarge: labelLg.copyWith(color: colors.onSurface),
      labelMedium: labelMd.copyWith(color: colors.onSurface),
      labelSmall: labelSm.copyWith(color: colors.onSurfaceVariant),
    );
  }

  @override
  FonteTypography copyWith({
    TextStyle? displayLg,
    TextStyle? displayLgMobile,
    TextStyle? headlineLg,
    TextStyle? headlineMd,
    TextStyle? titleMd,
    TextStyle? bodyMd,
    TextStyle? bodySm,
    TextStyle? labelLg,
    TextStyle? labelMd,
    TextStyle? labelSm,
    TextStyle? monoLg,
    TextStyle? monoMd,
    TextStyle? monoSm,
    TextStyle? monoDisplayLgMobile,
    TextStyle? monoHeadlineLg,
  }) {
    return FonteTypography(
      displayLg: displayLg ?? this.displayLg,
      displayLgMobile: displayLgMobile ?? this.displayLgMobile,
      headlineLg: headlineLg ?? this.headlineLg,
      headlineMd: headlineMd ?? this.headlineMd,
      titleMd: titleMd ?? this.titleMd,
      bodyMd: bodyMd ?? this.bodyMd,
      bodySm: bodySm ?? this.bodySm,
      labelLg: labelLg ?? this.labelLg,
      labelMd: labelMd ?? this.labelMd,
      labelSm: labelSm ?? this.labelSm,
      monoLg: monoLg ?? this.monoLg,
      monoMd: monoMd ?? this.monoMd,
      monoSm: monoSm ?? this.monoSm,
      monoDisplayLgMobile: monoDisplayLgMobile ?? this.monoDisplayLgMobile,
      monoHeadlineLg: monoHeadlineLg ?? this.monoHeadlineLg,
    );
  }

  @override
  FonteTypography lerp(
    covariant ThemeExtension<FonteTypography>? other,
    double t,
  ) {
    if (other is! FonteTypography) return this;
    return FonteTypography(
      displayLg: TextStyle.lerp(displayLg, other.displayLg, t)!,
      displayLgMobile:
          TextStyle.lerp(displayLgMobile, other.displayLgMobile, t)!,
      headlineLg: TextStyle.lerp(headlineLg, other.headlineLg, t)!,
      headlineMd: TextStyle.lerp(headlineMd, other.headlineMd, t)!,
      titleMd: TextStyle.lerp(titleMd, other.titleMd, t)!,
      bodyMd: TextStyle.lerp(bodyMd, other.bodyMd, t)!,
      bodySm: TextStyle.lerp(bodySm, other.bodySm, t)!,
      labelLg: TextStyle.lerp(labelLg, other.labelLg, t)!,
      labelMd: TextStyle.lerp(labelMd, other.labelMd, t)!,
      labelSm: TextStyle.lerp(labelSm, other.labelSm, t)!,
      monoLg: TextStyle.lerp(monoLg, other.monoLg, t)!,
      monoMd: TextStyle.lerp(monoMd, other.monoMd, t)!,
      monoSm: TextStyle.lerp(monoSm, other.monoSm, t)!,
      monoDisplayLgMobile:
          TextStyle.lerp(monoDisplayLgMobile, other.monoDisplayLgMobile, t)!,
      monoHeadlineLg:
          TextStyle.lerp(monoHeadlineLg, other.monoHeadlineLg, t)!,
    );
  }
}
