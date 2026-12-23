import 'package:flutter_test/flutter_test.dart';
import 'package:fonte/core/math/strength_math.dart';

void main() {
  group('StrengthMath — Conversions kg/lb', () {
    test('convertit exactement 87,5 kg en ~192,9 lb (référence Stitch)', () {
      final lb = StrengthMath.kgToLb(87.5);
      expect(lb, closeTo(192.904, 0.01));

      final backToKg = StrengthMath.lbToKg(lb);
      expect(backToKg, closeTo(87.5, 1e-9));
    });

    test('convertWeight gère les deux sens et l’identité', () {
      expect(
        StrengthMath.convertWeight(100, from: WeightUnit.kg, to: WeightUnit.kg),
        100,
      );
      expect(
        StrengthMath.convertWeight(225, from: WeightUnit.lb, to: WeightUnit.kg),
        closeTo(102.058, 0.01),
      );
      expect(
        StrengthMath.convertWeight(100, from: WeightUnit.kg, to: WeightUnit.lb),
        closeTo(220.462, 0.01),
      );
    });
  });

  group('StrengthMath — 1RM estimé (Epley & Brzycki) & Volume', () {
    test('retourne 0 pour des entrées nulles ou négatives', () {
      expect(StrengthMath.estimateOneRm(weightKg: 0, reps: 5), 0.0);
      expect(StrengthMath.estimateOneRm(weightKg: -20, reps: 5), 0.0);
      expect(StrengthMath.estimateOneRm(weightKg: 100, reps: 0), 0.0);
      expect(StrengthMath.estimateOneRm(weightKg: 100, reps: -3), 0.0);
      expect(StrengthMath.setVolume(weightKg: 0, reps: 10), 0.0);
      expect(StrengthMath.setVolume(weightKg: 100, reps: 0), 0.0);
    });

    test('retourne exactement la charge pour 1 répétition', () {
      expect(
        StrengthMath.estimateOneRm(
          weightKg: 120,
          reps: 1,
          formula: OneRmFormula.epley,
        ),
        120.0,
      );
      expect(
        StrengthMath.estimateOneRm(
          weightKg: 120,
          reps: 1,
          formula: OneRmFormula.brzycki,
        ),
        120.0,
      );
    });

    test('calcule Epley et Brzycki avec précision', () {
      // Epley: 100 * (1 + 10/30) = 133.3333...
      expect(
        StrengthMath.estimateOneRm(
          weightKg: 100,
          reps: 10,
          formula: OneRmFormula.epley,
        ),
        closeTo(133.3333, 1e-4),
      );

      // Brzycki: 100 * 36 / (37 - 10) = 100 * 36 / 27 = 133.3333...
      expect(
        StrengthMath.estimateOneRm(
          weightKg: 100,
          reps: 10,
          formula: OneRmFormula.brzycki,
        ),
        closeTo(133.3333, 1e-4),
      );

      // À 5 reps : Epley = 100 * (1 + 5/30) = 116.6667 ; Brzycki = 100 * 36/32 = 112.5
      expect(
        StrengthMath.estimateOneRm(
          weightKg: 100,
          reps: 5,
          formula: OneRmFormula.epley,
        ),
        closeTo(116.6667, 1e-4),
      );
      expect(
        StrengthMath.estimateOneRm(
          weightKg: 100,
          reps: 5,
          formula: OneRmFormula.brzycki,
        ),
        closeTo(112.5, 1e-4),
      );
    });

    test('Brzycki ne divise jamais par zéro au-delà de 36 répétitions', () {
      final at36 = StrengthMath.estimateOneRm(
        weightKg: 50,
        reps: 36,
        formula: OneRmFormula.brzycki,
      );
      final at40 = StrengthMath.estimateOneRm(
        weightKg: 50,
        reps: 40,
        formula: OneRmFormula.brzycki,
      );
      expect(at36, 1800.0);
      expect(at40, 1800.0);
    });

    test('calcule correctement le tonnage d’une série', () {
      expect(StrengthMath.setVolume(weightKg: 82.5, reps: 8), 660.0);
    });
  });
}
