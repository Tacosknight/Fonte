import 'package:material_ui/material_ui.dart';

/// Tokens de couleurs exacts extraits de `DESIGN.md` (mode sombre natif exclusif).
@immutable
class FonteColors extends ThemeExtension<FonteColors> {
  const FonteColors({
    required this.primary,
    required this.onPrimary,
    required this.surface,
    required this.onSurface,
    required this.onSurfaceVariant,
    required this.surfaceContainer,
    required this.surfaceContainerHigh,
    required this.outline,
    required this.outlineVariant,
    required this.success,
    required this.onSuccess,
    required this.goldPr,
    required this.onGoldPr,
    required this.error,
    required this.onError,
    required this.successTint10,
    required this.successTint15,
    required this.primaryTint15,
    required this.plate25,
    required this.plate20,
    required this.plate15,
    required this.plate10,
    required this.plate5,
    required this.plate2_5,
    required this.plate1_25,
  });

  final Color primary;
  final Color onPrimary;
  final Color surface;
  final Color onSurface;
  final Color onSurfaceVariant;
  final Color surfaceContainer;
  final Color surfaceContainerHigh;
  final Color outline;
  final Color outlineVariant;
  final Color success;
  final Color onSuccess;
  final Color goldPr;
  final Color onGoldPr;
  final Color error;
  final Color onError;

  // Surfaces teintées
  final Color successTint10;
  final Color successTint15;
  final Color primaryTint15;

  // Palette technique des disques olympiques
  final Color plate25;
  final Color plate20;
  final Color plate15;
  final Color plate10;
  final Color plate5;
  final Color plate2_5;
  final Color plate1_25;

  static const FonteColors dark = FonteColors(
    primary: Color(0xFFFF5A1F),
    onPrimary: Color(0xFF0E1012),
    surface: Color(0xFF0E1012),
    onSurface: Color(0xFFF4F5F7),
    onSurfaceVariant: Color(0xFF949BA6),
    surfaceContainer: Color(0xFF181B20),
    surfaceContainerHigh: Color(0xFF1F2329),
    outline: Color(0xFF3A404D),
    outlineVariant: Color(0xFF272B33),
    success: Color(0xFF22C55E),
    onSuccess: Color(0xFF0E1012),
    goldPr: Color(0xFFEAB308),
    onGoldPr: Color(0xFF0E1012),
    error: Color(0xFFFF5449),
    onError: Color(0xFF0E1012),
    successTint10: Color(0x1A22C55E),
    successTint15: Color(0x2622C55E),
    primaryTint15: Color(0x26FF5A1F),
    plate25: Color(0xFFFF5449),
    plate20: Color(0xFF3B82F6),
    plate15: Color(0xFFEAB308),
    plate10: Color(0xFF22C55E),
    plate5: Color(0xFFF4F5F7),
    plate2_5: Color(0xFFFF5A1F),
    plate1_25: Color(0xFF949BA6),
  );

  static FonteColors of(BuildContext context) {
    return Theme.of(context).extension<FonteColors>() ?? dark;
  }

  @override
  FonteColors copyWith({
    Color? primary,
    Color? onPrimary,
    Color? surface,
    Color? onSurface,
    Color? onSurfaceVariant,
    Color? surfaceContainer,
    Color? surfaceContainerHigh,
    Color? outline,
    Color? outlineVariant,
    Color? success,
    Color? onSuccess,
    Color? goldPr,
    Color? onGoldPr,
    Color? error,
    Color? onError,
    Color? successTint10,
    Color? successTint15,
    Color? primaryTint15,
    Color? plate25,
    Color? plate20,
    Color? plate15,
    Color? plate10,
    Color? plate5,
    Color? plate2_5,
    Color? plate1_25,
  }) {
    return FonteColors(
      primary: primary ?? this.primary,
      onPrimary: onPrimary ?? this.onPrimary,
      surface: surface ?? this.surface,
      onSurface: onSurface ?? this.onSurface,
      onSurfaceVariant: onSurfaceVariant ?? this.onSurfaceVariant,
      surfaceContainer: surfaceContainer ?? this.surfaceContainer,
      surfaceContainerHigh: surfaceContainerHigh ?? this.surfaceContainerHigh,
      outline: outline ?? this.outline,
      outlineVariant: outlineVariant ?? this.outlineVariant,
      success: success ?? this.success,
      onSuccess: onSuccess ?? this.onSuccess,
      goldPr: goldPr ?? this.goldPr,
      onGoldPr: onGoldPr ?? this.onGoldPr,
      error: error ?? this.error,
      onError: onError ?? this.onError,
      successTint10: successTint10 ?? this.successTint10,
      successTint15: successTint15 ?? this.successTint15,
      primaryTint15: primaryTint15 ?? this.primaryTint15,
      plate25: plate25 ?? this.plate25,
      plate20: plate20 ?? this.plate20,
      plate15: plate15 ?? this.plate15,
      plate10: plate10 ?? this.plate10,
      plate5: plate5 ?? this.plate5,
      plate2_5: plate2_5 ?? this.plate2_5,
      plate1_25: plate1_25 ?? this.plate1_25,
    );
  }

  @override
  FonteColors lerp(covariant ThemeExtension<FonteColors>? other, double t) {
    if (other is! FonteColors) return this;
    return FonteColors(
      primary: Color.lerp(primary, other.primary, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      onSurface: Color.lerp(onSurface, other.onSurface, t)!,
      onSurfaceVariant: Color.lerp(onSurfaceVariant, other.onSurfaceVariant, t)!,
      surfaceContainer: Color.lerp(surfaceContainer, other.surfaceContainer, t)!,
      surfaceContainerHigh:
          Color.lerp(surfaceContainerHigh, other.surfaceContainerHigh, t)!,
      outline: Color.lerp(outline, other.outline, t)!,
      outlineVariant: Color.lerp(outlineVariant, other.outlineVariant, t)!,
      success: Color.lerp(success, other.success, t)!,
      onSuccess: Color.lerp(onSuccess, other.onSuccess, t)!,
      goldPr: Color.lerp(goldPr, other.goldPr, t)!,
      onGoldPr: Color.lerp(onGoldPr, other.onGoldPr, t)!,
      error: Color.lerp(error, other.error, t)!,
      onError: Color.lerp(onError, other.onError, t)!,
      successTint10: Color.lerp(successTint10, other.successTint10, t)!,
      successTint15: Color.lerp(successTint15, other.successTint15, t)!,
      primaryTint15: Color.lerp(primaryTint15, other.primaryTint15, t)!,
      plate25: Color.lerp(plate25, other.plate25, t)!,
      plate20: Color.lerp(plate20, other.plate20, t)!,
      plate15: Color.lerp(plate15, other.plate15, t)!,
      plate10: Color.lerp(plate10, other.plate10, t)!,
      plate5: Color.lerp(plate5, other.plate5, t)!,
      plate2_5: Color.lerp(plate2_5, other.plate2_5, t)!,
      plate1_25: Color.lerp(plate1_25, other.plate1_25, t)!,
    );
  }
}
