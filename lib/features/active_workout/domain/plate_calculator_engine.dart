import '../../../core/math/strength_math.dart';

/// Mode d'arrondi lorsqu'une charge cible exacte est impossible avec l'inventaire.
enum PlateRoundingMode {
  /// Choisit la charge réalisable la plus proche (arrondi supérieur en cas d'égalité).
  nearestUp,

  /// Choisit la charge réalisable la plus proche (arrondi inférieur en cas d'égalité).
  nearestDown,

  /// Ne dépasse jamais la charge cible.
  floor,

  /// Toujours supérieur ou égal à la charge cible (si l'inventaire le permet).
  ceil,
}

/// Stock disponible pour un type de disque donné.
///
/// [pairCount] correspond au nombre de **paires** disponibles (donc au nombre
/// maximal de ce disque que l'on peut charger d'un seul côté de la barre).
/// Une valeur `null` signifie un stock illimité.
class PlateStock {
  const PlateStock({
    required this.weight,
    this.pairCount,
  }) : assert(weight > 0, 'Le poids d’un disque doit être strictement positif.');

  final double weight;
  final int? pairCount;

  @override
  bool operator ==(Object other) {
    return other is PlateStock &&
        (other.weight - weight).abs() < 1e-9 &&
        other.pairCount == pairCount;
  }

  @override
  int get hashCode => Object.hash((weight * 1000).round(), pairCount);

  @override
  String toString() => 'PlateStock(weight: $weight, pairCount: $pairCount)';
}

/// Inventaire de disques disponibles dans la salle (exprimé dans [unit]).
class PlateInventory {
  PlateInventory({
    required List<PlateStock> plates,
    this.unit = WeightUnit.kg,
  }) : plates = List<PlateStock>.unmodifiable(
          plates.where((p) => p.weight > 0 && (p.pairCount == null || p.pairCount! > 0))
            ..toList(),
        );

  final List<PlateStock> plates;
  final WeightUnit unit;

  /// Inventaire standard en kg (1,25 à 25 kg, stock illimité).
  factory PlateInventory.standardKg() {
    return PlateInventory(
      unit: WeightUnit.kg,
      plates: const <PlateStock>[
        PlateStock(weight: 25.0),
        PlateStock(weight: 20.0),
        PlateStock(weight: 15.0),
        PlateStock(weight: 10.0),
        PlateStock(weight: 5.0),
        PlateStock(weight: 2.5),
        PlateStock(weight: 1.25),
      ],
    );
  }

  /// Inventaire en kg incluant les micro-disques (0,5 kg et 0,25 kg).
  factory PlateInventory.withMicroPlatesKg() {
    return PlateInventory(
      unit: WeightUnit.kg,
      plates: const <PlateStock>[
        PlateStock(weight: 25.0),
        PlateStock(weight: 20.0),
        PlateStock(weight: 15.0),
        PlateStock(weight: 10.0),
        PlateStock(weight: 5.0),
        PlateStock(weight: 2.5),
        PlateStock(weight: 1.25),
        PlateStock(weight: 0.5),
        PlateStock(weight: 0.25),
      ],
    );
  }

  /// Inventaire standard en lb (2,5 à 45 lb, stock illimité).
  factory PlateInventory.standardLb() {
    return PlateInventory(
      unit: WeightUnit.lb,
      plates: const <PlateStock>[
        PlateStock(weight: 45.0),
        PlateStock(weight: 35.0),
        PlateStock(weight: 25.0),
        PlateStock(weight: 10.0),
        PlateStock(weight: 5.0),
        PlateStock(weight: 2.5),
      ],
    );
  }

  /// Inventaire en lb incluant les micro-disques (1,25 lb et 0,5 lb).
  factory PlateInventory.withMicroPlatesLb() {
    return PlateInventory(
      unit: WeightUnit.lb,
      plates: const <PlateStock>[
        PlateStock(weight: 45.0),
        PlateStock(weight: 35.0),
        PlateStock(weight: 25.0),
        PlateStock(weight: 10.0),
        PlateStock(weight: 5.0),
        PlateStock(weight: 2.5),
        PlateStock(weight: 1.25),
        PlateStock(weight: 0.5),
      ],
    );
  }
}

/// Une entrée de chargement pour un poids de disque d'un seul côté de la barre.
class PlateLoadEntry {
  const PlateLoadEntry({
    required this.plateWeight,
    required this.countPerSide,
  });

  final double plateWeight;
  final int countPerSide;

  @override
  bool operator ==(Object other) {
    return other is PlateLoadEntry &&
        (other.plateWeight - plateWeight).abs() < 1e-9 &&
        other.countPerSide == countPerSide;
  }

  @override
  int get hashCode => Object.hash((plateWeight * 1000).round(), countPerSide);

  @override
  String toString() => '$countPerSide×$plateWeight';
}

/// Résultat complet d'un calcul de répartition de disques.
class PlateCalculationResult {
  const PlateCalculationResult({
    required this.targetWeight,
    required this.barWeight,
    required this.achievableWeight,
    required this.platesPerSide,
    required this.unit,
  });

  final double targetWeight;
  final double barWeight;
  final double achievableWeight;

  /// Disques à charger d'un seul côté, triés du plus lourd au plus léger.
  final List<PlateLoadEntry> platesPerSide;
  final WeightUnit unit;

  /// Poids chargé d'un seul côté (hors barre).
  double get weightPerSide => (achievableWeight - barWeight) / 2.0;

  /// Écart entre la charge réalisable et la charge cible (`0.0` si exact).
  double get difference => achievableWeight - targetWeight;

  /// `true` si la charge cible est atteinte exactement.
  bool get isExact => difference.abs() < 1e-6;

  /// Nombre total de disques d'un seul côté.
  int get totalPlatesPerSide =>
      platesPerSide.fold<int>(0, (sum, e) => sum + e.countPerSide);

  /// Charge réalisable convertie dans l'unité opposée (`kg <-> lb`).
  double get convertedAchievableWeight => StrengthMath.convertWeight(
        achievableWeight,
        from: unit,
        to: unit == WeightUnit.kg ? WeightUnit.lb : WeightUnit.kg,
      );

  /// Charge cible convertie dans l'unité opposée (`kg <-> lb`).
  double get convertedTargetWeight => StrengthMath.convertWeight(
        targetWeight,
        from: unit,
        to: unit == WeightUnit.kg ? WeightUnit.lb : WeightUnit.kg,
      );
}

/// Suggestion d'une série d'échauffement (50 %, 70 % ou 85 %).
class WarmupSetSuggestion {
  const WarmupSetSuggestion({
    required this.percentage,
    required this.reps,
    required this.rawTargetWeight,
    required this.calculation,
  });

  final int percentage;
  final int reps;
  final double rawTargetWeight;
  final PlateCalculationResult calculation;

  double get recommendedWeight => calculation.achievableWeight;
}

/// Moteur pur de calcul de répartition optimale des disques et de rampe d'échauffement.
///
/// Aucune dépendance Flutter ni SQLite. Utilise une programmation dynamique exacte
/// en milli-unités entières pour éviter les erreurs de flottants, respecter les
/// limites finies de paires par disque, et minimiser le nombre total de disques.
class PlateCalculatorEngine {
  const PlateCalculatorEngine();

  static const int _scale = 1000;

  /// Pourcentages et répétitions canoniques de la rampe d'échauffement (`DESIGN.md`).
  static const List<({int percentage, int reps})> defaultWarmupScheme =
      <({int percentage, int reps})>[
    (percentage: 50, reps: 10),
    (percentage: 70, reps: 5),
    (percentage: 85, reps: 2),
  ];

  /// Calcule la combinaison optimale de disques par côté pour atteindre [targetWeight].
  PlateCalculationResult calculate({
    required double targetWeight,
    required double barWeight,
    required PlateInventory inventory,
    PlateRoundingMode roundingMode = PlateRoundingMode.nearestUp,
  }) {
    final safeBar = barWeight < 0 ? 0.0 : barWeight;
    final safeTarget = targetWeight < 0 ? 0.0 : targetWeight;

    if (safeTarget <= safeBar || inventory.plates.isEmpty) {
      return PlateCalculationResult(
        targetWeight: safeTarget,
        barWeight: safeBar,
        achievableWeight: safeBar,
        platesPerSide: const <PlateLoadEntry>[],
        unit: inventory.unit,
      );
    }

    // Tri décroissant et fusion d'éventuels doublons de dénomination.
    final merged = <int, int?>{};
    for (final stock in inventory.plates) {
      final key = (stock.weight * _scale).round();
      if (key <= 0) continue;
      if (!merged.containsKey(key)) {
        merged[key] = stock.pairCount;
      } else {
        final existing = merged[key];
        if (existing == null || stock.pairCount == null) {
          merged[key] = null;
        } else {
          merged[key] = existing + stock.pairCount!;
        }
      }
    }

    final denominations = merged.entries.toList()
      ..sort((a, b) => b.key.compareTo(a.key));

    if (denominations.isEmpty) {
      return PlateCalculationResult(
        targetWeight: safeTarget,
        barWeight: safeBar,
        achievableWeight: safeBar,
        platesPerSide: const <PlateLoadEntry>[],
        unit: inventory.unit,
      );
    }

    final targetPerSideScaled = ((safeTarget - safeBar) / 2.0 * _scale).round();
    final maxSinglePlate = denominations.first.key;
    final searchLimit = targetPerSideScaled + maxSinglePlate;

    // DP sur les sommes atteignables d'un côté : sumScaled -> meilleur état.
    var reachable = <int, _DpState>{
      0: const _DpState(totalPlates: 0, counts: <int, int>{}),
    };

    for (final denom in denominations) {
      final plateWeight = denom.key;
      final maxPairs = denom.value;
      final maxUsable = maxPairs == null
          ? (searchLimit ~/ plateWeight)
          : maxPairs.clamp(0, searchLimit ~/ plateWeight);

      if (maxUsable <= 0) continue;

      final next = Map<int, _DpState>.of(reachable);

      for (final entry in reachable.entries) {
        final baseSum = entry.key;
        final baseState = entry.value;

        for (var count = 1; count <= maxUsable; count++) {
          final candidateSum = baseSum + plateWeight * count;
          if (candidateSum > searchLimit) break;

          final candidateTotal = baseState.totalPlates + count;
          final existing = next[candidateSum];

          if (existing == null ||
              _isBetterChoice(
                candidateTotal: candidateTotal,
                candidateCounts: _withPlate(baseState.counts, plateWeight, count),
                existing: existing,
                sortedWeights: denominations.map((e) => e.key).toList(growable: false),
              )) {
            next[candidateSum] = _DpState(
              totalPlates: candidateTotal,
              counts: _withPlate(baseState.counts, plateWeight, count),
            );
          }
        }
      }

      reachable = next;
    }

    final bestSum = _pickBestSum(
      reachable.keys,
      targetPerSideScaled,
      roundingMode,
    );
    final bestState = reachable[bestSum]!;

    final entries = <PlateLoadEntry>[];
    for (final denom in denominations) {
      final count = bestState.counts[denom.key] ?? 0;
      if (count > 0) {
        entries.add(
          PlateLoadEntry(
            plateWeight: denom.key / _scale,
            countPerSide: count,
          ),
        );
      }
    }

    final achievable = safeBar + (2.0 * bestSum / _scale);
    return PlateCalculationResult(
      targetWeight: safeTarget,
      barWeight: safeBar,
      achievableWeight: achievable,
      platesPerSide: List<PlateLoadEntry>.unmodifiable(entries),
      unit: inventory.unit,
    );
  }

  /// Génère la rampe d'échauffement à 50 %, 70 % et 85 % de [workingWeight],
  /// chaque palier étant arrondi à la combinaison réalisable la plus proche
  /// (au minimum le poids de la barre à vide).
  List<WarmupSetSuggestion> generateWarmupRamp({
    required double workingWeight,
    required double barWeight,
    required PlateInventory inventory,
    PlateRoundingMode roundingMode = PlateRoundingMode.nearestUp,
  }) {
    final safeBar = barWeight < 0 ? 0.0 : barWeight;
    final safeWorking = workingWeight < 0 ? 0.0 : workingWeight;

    return defaultWarmupScheme.map((step) {
      final raw = safeWorking * (step.percentage / 100.0);
      final effectiveTarget = raw < safeBar ? safeBar : raw;
      final calc = calculate(
        targetWeight: effectiveTarget,
        barWeight: safeBar,
        inventory: inventory,
        roundingMode: roundingMode,
      );
      return WarmupSetSuggestion(
        percentage: step.percentage,
        reps: step.reps,
        rawTargetWeight: raw,
        calculation: calc,
      );
    }).toList(growable: false);
  }

  static Map<int, int> _withPlate(
    Map<int, int> base,
    int plateWeight,
    int count,
  ) {
    final copy = Map<int, int>.of(base);
    copy[plateWeight] = (copy[plateWeight] ?? 0) + count;
    return copy;
  }

  /// Préfère strictement moins de disques ; en cas d'égalité, préfère les disques les plus lourds.
  static bool _isBetterChoice({
    required int candidateTotal,
    required Map<int, int> candidateCounts,
    required _DpState existing,
    required List<int> sortedWeights,
  }) {
    if (candidateTotal != existing.totalPlates) {
      return candidateTotal < existing.totalPlates;
    }
    for (final w in sortedWeights) {
      final cCount = candidateCounts[w] ?? 0;
      final eCount = existing.counts[w] ?? 0;
      if (cCount != eCount) {
        return cCount > eCount;
      }
    }
    return false;
  }

  static int _pickBestSum(
    Iterable<int> candidates,
    int target,
    PlateRoundingMode mode,
  ) {
    if (candidates.contains(target)) return target;

    int? bestBelow;
    int? bestAbove;

    for (final sum in candidates) {
      if (sum < target) {
        if (bestBelow == null || sum > bestBelow) {
          bestBelow = sum;
        }
      } else if (sum > target) {
        if (bestAbove == null || sum < bestAbove) {
          bestAbove = sum;
        }
      }
    }

    switch (mode) {
      case PlateRoundingMode.floor:
        return bestBelow ?? bestAbove ?? 0;
      case PlateRoundingMode.ceil:
        return bestAbove ?? bestBelow ?? 0;
      case PlateRoundingMode.nearestUp:
        if (bestBelow == null) return bestAbove ?? 0;
        if (bestAbove == null) return bestBelow;
        final diffBelow = target - bestBelow;
        final diffAbove = bestAbove - target;
        return diffAbove <= diffBelow ? bestAbove : bestBelow;
      case PlateRoundingMode.nearestDown:
        if (bestBelow == null) return bestAbove ?? 0;
        if (bestAbove == null) return bestBelow;
        final diffBelow = target - bestBelow;
        final diffAbove = bestAbove - target;
        return diffBelow <= diffAbove ? bestBelow : bestAbove;
    }
  }
}

class _DpState {
  const _DpState({
    required this.totalPlates,
    required this.counts,
  });

  final int totalPlates;
  final Map<int, int> counts;
}
