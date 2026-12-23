import 'package:flutter_test/flutter_test.dart';
import 'package:fonte/core/math/strength_math.dart';
import 'package:fonte/features/active_workout/domain/plate_calculator_engine.dart';

void main() {
  const engine = PlateCalculatorEngine();

  group('PlateCalculatorEngine — Cas standards & maquette Stitch', () {
    test('calcule exactement 87,5 kg sur barre olympique 20 kg (avec et sans disques 25 kg)', () {
      // 87,5 kg - 20 kg = 67,5 kg -> 33,75 kg par côté.
      // Avec disques jusqu'à 25 kg (standardKg) : 1×25 + 1×5 + 1×2,5 + 1×1,25 (4 disques, poids lourds privilégiés).
      final with25 = engine.calculate(
        targetWeight: 87.5,
        barWeight: 20.0,
        inventory: PlateInventory.standardKg(),
      );

      expect(with25.isExact, isTrue);
      expect(with25.achievableWeight, 87.5);
      expect(with25.weightPerSide, 33.75);
      expect(with25.difference, 0.0);
      expect(with25.convertedAchievableWeight, closeTo(192.9, 0.05));
      expect(
        with25.platesPerSide,
        const <PlateLoadEntry>[
          PlateLoadEntry(plateWeight: 25.0, countPerSide: 1),
          PlateLoadEntry(plateWeight: 5.0, countPerSide: 1),
          PlateLoadEntry(plateWeight: 2.5, countPerSide: 1),
          PlateLoadEntry(plateWeight: 1.25, countPerSide: 1),
        ],
      );

      // Avec disques max 20 kg (référence SVG Stitch) : 1×20 + 1×10 + 1×2,5 + 1×1,25.
      final max20Inventory = PlateInventory(
        plates: const <PlateStock>[
          PlateStock(weight: 20.0),
          PlateStock(weight: 15.0),
          PlateStock(weight: 10.0),
          PlateStock(weight: 5.0),
          PlateStock(weight: 2.5),
          PlateStock(weight: 1.25),
        ],
      );
      final stitchMatch = engine.calculate(
        targetWeight: 87.5,
        barWeight: 20.0,
        inventory: max20Inventory,
      );
      expect(stitchMatch.isExact, isTrue);
      expect(
        stitchMatch.platesPerSide,
        const <PlateLoadEntry>[
          PlateLoadEntry(plateWeight: 20.0, countPerSide: 1),
          PlateLoadEntry(plateWeight: 10.0, countPerSide: 1),
          PlateLoadEntry(plateWeight: 2.5, countPerSide: 1),
          PlateLoadEntry(plateWeight: 1.25, countPerSide: 1),
        ],
      );
    });

    test('génère la rampe d’échauffement 50 % / 70 % / 85 % exacte de Stitch pour 87,5 kg', () {
      final ramp = engine.generateWarmupRamp(
        workingWeight: 87.5,
        barWeight: 20.0,
        inventory: PlateInventory.standardKg(),
      );

      expect(ramp.length, 3);

      // 50 % de 87,5 = 43,75 -> arrondi au plus proche (haut sur égalité) = 45 kg × 10
      expect(ramp[0].percentage, 50);
      expect(ramp[0].reps, 10);
      expect(ramp[0].recommendedWeight, 45.0);

      // 70 % de 87,5 = 61,25 -> arrondi = 62,5 kg × 5
      expect(ramp[1].percentage, 70);
      expect(ramp[1].reps, 5);
      expect(ramp[1].recommendedWeight, 62.5);

      // 85 % de 87,5 = 74,375 -> arrondi = 75 kg × 2
      expect(ramp[2].percentage, 85);
      expect(ramp[2].reps, 2);
      expect(ramp[2].recommendedWeight, 75.0);
    });

    test('supporte barre femme 15 kg et barre EZ 10 kg', () {
      final womenBar = engine.calculate(
        targetWeight: 65.0,
        barWeight: 15.0,
        inventory: PlateInventory.standardKg(),
      );
      expect(womenBar.isExact, isTrue);
      expect(
        womenBar.platesPerSide,
        const <PlateLoadEntry>[PlateLoadEntry(plateWeight: 25.0, countPerSide: 1)],
      );

      final ezBar = engine.calculate(
        targetWeight: 35.0,
        barWeight: 10.0,
        inventory: PlateInventory.standardKg(),
      );
      expect(ezBar.isExact, isTrue);
      expect(
        ezBar.platesPerSide,
        const <PlateLoadEntry>[
          PlateLoadEntry(plateWeight: 10.0, countPerSide: 1),
          PlateLoadEntry(plateWeight: 2.5, countPerSide: 1),
        ],
      );
    });
  });

  group('PlateCalculatorEngine — Poids impairs & modes d’arrondi', () {
    test('gère les poids impairs impossibles sans micro-disques (81 kg, 63 kg)', () {
      // 81 kg avec pas de 2,5 kg -> encadré par 80 kg (-1) et 82,5 kg (+1,5) => 80 kg
      final res81 = engine.calculate(
        targetWeight: 81.0,
        barWeight: 20.0,
        inventory: PlateInventory.standardKg(),
      );
      expect(res81.isExact, isFalse);
      expect(res81.achievableWeight, 80.0);
      expect(res81.difference, closeTo(-1.0, 1e-6));

      // 63 kg avec pas de 2,5 kg -> encadré par 62,5 kg (-0,5) et 65 kg (+2) => 62,5 kg
      final res63Floor = engine.calculate(
        targetWeight: 63.0,
        barWeight: 20.0,
        inventory: PlateInventory.standardKg(),
        roundingMode: PlateRoundingMode.floor,
      );
      expect(res63Floor.achievableWeight, 62.5);

      final res63Ceil = engine.calculate(
        targetWeight: 63.0,
        barWeight: 20.0,
        inventory: PlateInventory.standardKg(),
        roundingMode: PlateRoundingMode.ceil,
      );
      expect(res63Ceil.achievableWeight, 65.0);
    });

    test('distingue nearestUp et nearestDown sur une égalité exacte', () {
      // 43,75 kg est exactement à mi-chemin entre 42,5 kg et 45,0 kg
      final up = engine.calculate(
        targetWeight: 43.75,
        barWeight: 20.0,
        inventory: PlateInventory.standardKg(),
        roundingMode: PlateRoundingMode.nearestUp,
      );
      final down = engine.calculate(
        targetWeight: 43.75,
        barWeight: 20.0,
        inventory: PlateInventory.standardKg(),
        roundingMode: PlateRoundingMode.nearestDown,
      );

      expect(up.achievableWeight, 45.0);
      expect(down.achievableWeight, 42.5);
    });
  });

  group('PlateCalculatorEngine — Micro-disques & inventaires finis', () {
    test('atteint exactement les poids impairs et demi-kilos avec micro-disques (0,5 / 0,25 kg)', () {
      // 81 kg -> 30,5 kg par côté : 25 + 5 + 0,5 (3 disques, poids lourds privilégiés)
      final res81 = engine.calculate(
        targetWeight: 81.0,
        barWeight: 20.0,
        inventory: PlateInventory.withMicroPlatesKg(),
      );
      expect(res81.isExact, isTrue);
      expect(res81.achievableWeight, 81.0);
      expect(
        res81.platesPerSide,
        const <PlateLoadEntry>[
          PlateLoadEntry(plateWeight: 25.0, countPerSide: 1),
          PlateLoadEntry(plateWeight: 5.0, countPerSide: 1),
          PlateLoadEntry(plateWeight: 0.5, countPerSide: 1),
        ],
      );

      // 63,5 kg -> 21,75 kg par côté : 20 + 1,25 + 0,5
      final res63_5 = engine.calculate(
        targetWeight: 63.5,
        barWeight: 20.0,
        inventory: PlateInventory.withMicroPlatesKg(),
      );
      expect(res63_5.isExact, isTrue);
      expect(res63_5.achievableWeight, 63.5);
      expect(
        res63_5.platesPerSide,
        const <PlateLoadEntry>[
          PlateLoadEntry(plateWeight: 20.0, countPerSide: 1),
          PlateLoadEntry(plateWeight: 1.25, countPerSide: 1),
          PlateLoadEntry(plateWeight: 0.5, countPerSide: 1),
        ],
      );

      // 20,5 kg -> 0,25 kg par côté
      final res20_5 = engine.calculate(
        targetWeight: 20.5,
        barWeight: 20.0,
        inventory: PlateInventory.withMicroPlatesKg(),
      );
      expect(res20_5.isExact, isTrue);
      expect(
        res20_5.platesPerSide,
        const <PlateLoadEntry>[
          PlateLoadEntry(plateWeight: 0.25, countPerSide: 1),
        ],
      );
    });

    test('trouve la combinaison optimale là où un algorithme glouton échoue', () {
      // Disques disponibles : 10 kg et 6 kg uniquement.
      // Cible : 44 kg sur barre 20 kg => 12 kg par côté.
      // Glouton prendrait 1×10 kg (reste 2 kg impossible).
      // Optimal prend 2×6 kg = 12 kg exact !
      final customInventory = PlateInventory(
        plates: const <PlateStock>[
          PlateStock(weight: 10.0, pairCount: 2),
          PlateStock(weight: 6.0, pairCount: 2),
        ],
      );

      final result = engine.calculate(
        targetWeight: 44.0,
        barWeight: 20.0,
        inventory: customInventory,
      );

      expect(result.isExact, isTrue);
      expect(result.achievableWeight, 44.0);
      expect(
        result.platesPerSide,
        const <PlateLoadEntry>[
          PlateLoadEntry(plateWeight: 6.0, countPerSide: 2),
        ],
      );
    });

    test('respecte strictement les stocks finis de paires', () {
      // Une seule paire de 20 kg, deux paires de 10 kg -> cible 100 kg (40 kg/côté) :
      // doit charger 1×20 + 2×10 au lieu de 2×20.
      final limitedInventory = PlateInventory(
        plates: const <PlateStock>[
          PlateStock(weight: 20.0, pairCount: 1),
          PlateStock(weight: 10.0, pairCount: 2),
        ],
      );

      final result = engine.calculate(
        targetWeight: 100.0,
        barWeight: 20.0,
        inventory: limitedInventory,
      );

      expect(result.isExact, isTrue);
      expect(
        result.platesPerSide,
        const <PlateLoadEntry>[
          PlateLoadEntry(plateWeight: 20.0, countPerSide: 1),
          PlateLoadEntry(plateWeight: 10.0, countPerSide: 2),
        ],
      );
    });
  });

  group('PlateCalculatorEngine — Impérial (lb) & cas limites', () {
    test('calcule 225 lb sur barre 45 lb et convertit en kg', () {
      final result = engine.calculate(
        targetWeight: 225.0,
        barWeight: 45.0,
        inventory: PlateInventory.standardLb(),
      );

      expect(result.unit, WeightUnit.lb);
      expect(result.isExact, isTrue);
      expect(
        result.platesPerSide,
        const <PlateLoadEntry>[
          PlateLoadEntry(plateWeight: 45.0, countPerSide: 2),
        ],
      );
      expect(result.convertedAchievableWeight, closeTo(102.06, 0.05));
    });

    test('atteint 137,5 lb exactement avec micro-disques lb (1,25 lb)', () {
      // 137,5 - 45 = 92,5 -> 46,25 lb par côté : 45 + 1,25
      final result = engine.calculate(
        targetWeight: 137.5,
        barWeight: 45.0,
        inventory: PlateInventory.withMicroPlatesLb(),
      );

      expect(result.isExact, isTrue);
      expect(
        result.platesPerSide,
        const <PlateLoadEntry>[
          PlateLoadEntry(plateWeight: 45.0, countPerSide: 1),
          PlateLoadEntry(plateWeight: 1.25, countPerSide: 1),
        ],
      );
    });

    test('gère cible <= barre, inventaire vide et rampe légère bornée à la barre', () {
      final emptyLoad = engine.calculate(
        targetWeight: 15.0,
        barWeight: 20.0,
        inventory: PlateInventory.standardKg(),
      );
      expect(emptyLoad.platesPerSide, isEmpty);
      expect(emptyLoad.achievableWeight, 20.0);

      final noInventory = engine.calculate(
        targetWeight: 100.0,
        barWeight: 20.0,
        inventory: PlateInventory(plates: const <PlateStock>[]),
      );
      expect(noInventory.platesPerSide, isEmpty);
      expect(noInventory.achievableWeight, 20.0);

      // Rampe pour 30 kg sur barre 20 kg : 50 % (15 kg) borné à 20 kg (barre à vide)
      final lightRamp = engine.generateWarmupRamp(
        workingWeight: 30.0,
        barWeight: 20.0,
        inventory: PlateInventory.standardKg(),
      );
      expect(lightRamp[0].recommendedWeight, 20.0);
      expect(lightRamp[0].calculation.platesPerSide, isEmpty);
    });
  });
}
