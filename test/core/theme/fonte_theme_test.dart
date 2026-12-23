import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fonte/core/theme/fonte_colors.dart';
import 'package:fonte/core/theme/fonte_spacing.dart';
import 'package:fonte/core/theme/fonte_theme.dart';
import 'package:fonte/core/theme/fonte_typography.dart';

void main() {
  group('FonteTheme & DESIGN.md compliance', () {
    test('dark theme exposes exact hex palette and zero elevation', () {
      final theme = FonteTheme.dark();
      final colors = theme.extension<FonteColors>();

      expect(colors, isNotNull);
      expect(theme.brightness, Brightness.dark);
      expect(theme.scaffoldBackgroundColor, const Color(0xFF0E1012));
      expect(theme.colorScheme.primary, const Color(0xFFFF5A1F));
      expect(theme.colorScheme.onPrimary, const Color(0xFF0E1012));
      expect(theme.colorScheme.surface, const Color(0xFF0E1012));
      expect(theme.colorScheme.onSurface, const Color(0xFFF4F5F7));
      expect(theme.colorScheme.onSurfaceVariant, const Color(0xFF949BA6));
      expect(theme.colorScheme.surfaceContainer, const Color(0xFF181B20));
      expect(theme.colorScheme.surfaceContainerHigh, const Color(0xFF1F2329));
      expect(theme.colorScheme.outline, const Color(0xFF3A404D));
      expect(theme.colorScheme.outlineVariant, const Color(0xFF272B33));
      expect(theme.colorScheme.error, const Color(0xFFFF5449));

      expect(colors!.success, const Color(0xFF22C55E));
      expect(colors.goldPr, const Color(0xFFEAB308));
      expect(colors.plate20, const Color(0xFF3B82F6));

      expect(theme.cardTheme.elevation, 0);
      expect(theme.appBarTheme.elevation, 0);
      expect(theme.bottomSheetTheme.elevation, 0);
      expect(theme.navigationBarTheme.elevation, 0);
      expect(theme.materialTapTargetSize, MaterialTapTargetSize.padded);
    });

    test('all monospace tokens enforce FontFeature.tabularFigures()', () {
      const typography = FonteTypography.standard;
      final monoStyles = <TextStyle>[
        typography.monoLg,
        typography.monoMd,
        typography.monoSm,
        typography.monoDisplayLgMobile,
        typography.monoHeadlineLg,
      ];

      for (final style in monoStyles) {
        expect(style.fontFamily, FonteFontFamily.mono);
        expect(
          style.fontFeatures,
          contains(const FontFeature.tabularFigures()),
        );
      }
    });

    test('tabular helper and extension apply tabularFigures idempotently', () {
      const base = TextStyle(fontSize: 16);
      final tabular = FonteTypography.tabular(base, color: const Color(0xFFFF5A1F));
      expect(tabular.fontFeatures, contains(const FontFeature.tabularFigures()));
      expect(tabular.color, const Color(0xFFFF5A1F));

      // Calling tabular twice does not duplicate the feature.
      final twice = tabular.tabular;
      expect(
        twice.fontFeatures!
            .where((f) => f == const FontFeature.tabularFigures())
            .length,
        1,
      );
    });

    test('spacing and touch target constants match DESIGN.md', () {
      expect(FonteSpacing.minTouchTarget, 48);
      expect(FonteSpacing.heroButtonHeight, 56);
      expect(FonteSpacing.page, 16);
      expect(FonteSpacing.section, 24);
      expect(FonteRadius.md, 12);
    });
  });
}
