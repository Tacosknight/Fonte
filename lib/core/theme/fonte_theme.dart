import 'package:material_ui/material_ui.dart';

import 'fonte_colors.dart';
import 'fonte_spacing.dart';
import 'fonte_typography.dart';

/// Thème sombre natif exclusif de **Fonte** (« Chronographe Industriel »),
/// fidèle à `DESIGN.md` : `elevation: 0` partout, bordures nettes `1 dp`,
/// cibles tactiles ≥ `48×48 dp` et chiffres tabulaires monospace.
abstract final class FonteTheme {
  static ThemeData dark() {
    const colors = FonteColors.dark;
    const typography = FonteTypography.standard;

    final colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: colors.primary,
      onPrimary: colors.onPrimary,
      secondary: colors.surfaceContainerHigh,
      onSecondary: colors.onSurface,
      error: colors.error,
      onError: colors.onError,
      surface: colors.surface,
      onSurface: colors.onSurface,
      onSurfaceVariant: colors.onSurfaceVariant,
      surfaceContainerLowest: colors.surface,
      surfaceContainerLow: colors.surfaceContainer,
      surfaceContainer: colors.surfaceContainer,
      surfaceContainerHigh: colors.surfaceContainerHigh,
      surfaceContainerHighest: colors.surfaceContainerHigh,
      outline: colors.outline,
      outlineVariant: colors.outlineVariant,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colors.surface,
      canvasColor: colors.surface,
      fontFamily: FonteFontFamily.body,
      textTheme: typography.toMaterialTextTheme(colors: colors),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      splashFactory: InkRipple.splashFactory,
      dividerColor: colors.outlineVariant,
      dividerTheme: DividerThemeData(
        color: colors.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colors.surface,
        foregroundColor: colors.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: typography.headlineMd,
        shape: Border(
          bottom: BorderSide(color: colors.outlineVariant, width: 1),
        ),
      ),
      cardTheme: CardThemeData(
        color: colors.surfaceContainer,
        elevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: FonteRadius.borderMd,
          side: BorderSide(color: colors.outlineVariant, width: 1),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colors.primary,
          foregroundColor: colors.onPrimary,
          elevation: 0,
          shadowColor: Colors.transparent,
          minimumSize: const Size(0, FonteSpacing.minTouchTarget),
          padding: const EdgeInsets.symmetric(
            horizontal: FonteSpacing.lg,
            vertical: FonteSpacing.md,
          ),
          shape: const RoundedRectangleBorder(
            borderRadius: FonteRadius.borderMd,
          ),
          textStyle: typography.labelLg,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: colors.surfaceContainer,
          foregroundColor: colors.onSurface,
          elevation: 0,
          shadowColor: Colors.transparent,
          minimumSize: const Size(0, FonteSpacing.minTouchTarget),
          padding: const EdgeInsets.symmetric(
            horizontal: FonteSpacing.lg,
            vertical: FonteSpacing.sm,
          ),
          side: BorderSide(color: colors.outline, width: 1),
          shape: const RoundedRectangleBorder(
            borderRadius: FonteRadius.borderMd,
          ),
          textStyle: typography.labelLg,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colors.primary,
          minimumSize: const Size(
            FonteSpacing.minTouchTarget,
            FonteSpacing.minTouchTarget,
          ),
          shape: const RoundedRectangleBorder(
            borderRadius: FonteRadius.borderBase,
          ),
          textStyle: typography.labelLg,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(
            FonteSpacing.minTouchTarget,
            FonteSpacing.minTouchTarget,
          ),
          foregroundColor: colors.onSurfaceVariant,
          shape: const RoundedRectangleBorder(
            borderRadius: FonteRadius.borderBase,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surfaceContainer,
        hintStyle: typography.bodyMd.copyWith(color: colors.onSurfaceVariant),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: FonteSpacing.md,
          vertical: FonteSpacing.sm,
        ),
        border: OutlineInputBorder(
          borderRadius: FonteRadius.borderMd,
          borderSide: BorderSide(color: colors.outlineVariant, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: FonteRadius.borderMd,
          borderSide: BorderSide(color: colors.outlineVariant, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: FonteRadius.borderMd,
          borderSide: BorderSide(color: colors.primary, width: 1),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: FonteRadius.borderMd,
          borderSide: BorderSide(color: colors.error, width: 1),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colors.onPrimary;
          }
          return colors.onSurfaceVariant;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colors.primary;
          }
          return colors.surfaceContainerHigh;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return Colors.transparent;
          }
          return colors.outlineVariant;
        }),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surface,
        elevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(FonteRadius.lg),
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colors.surfaceContainer,
        elevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return typography.labelSm.copyWith(
            color: selected ? colors.primary : colors.onSurfaceVariant,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? colors.primary : colors.onSurfaceVariant,
          );
        }),
      ),
      extensions: const <ThemeExtension<dynamic>>[
        colors,
        typography,
      ],
    );
  }
}
