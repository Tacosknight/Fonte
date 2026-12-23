import '../../../core/database/enums.dart';
import '../../../core/math/strength_math.dart';

/// Catégories de records personnels détectés sur une série validée.
enum PrType {
  /// Record de charge maximale soulevée (en kg).
  maxWeight,

  /// Record de volume sur une série (`charge × répétitions`).
  maxVolume,

  /// Record de 1RM estimé (Epley ou Brzycki).
  maxEstimatedOneRm,
}

/// Meilleures performances historiques enregistrées pour un exercice donné.
class ExerciseHistoricalBests {
  const ExerciseHistoricalBests({
    this.maxWeightKg,
    this.maxVolumeKg,
    this.maxEstimatedOneRmKg,
  });

  const ExerciseHistoricalBests.empty()
      : maxWeightKg = null,
        maxVolumeKg = null,
        maxEstimatedOneRmKg = null;

  final double? maxWeightKg;
  final double? maxVolumeKg;
  final double? maxEstimatedOneRmKg;

  bool get hasHistory =>
      maxWeightKg != null ||
      maxVolumeKg != null ||
      maxEstimatedOneRmKg != null;
}

/// Résultat d'une évaluation de PR pour une série donnée.
class PrDetectionResult {
  const PrDetectionResult({
    required this.achievedPrs,
    required this.weightKg,
    required this.volumeKg,
    required this.estimatedOneRmKg,
    required this.previousBests,
  });

  const PrDetectionResult.none({
    required this.previousBests,
    this.weightKg = 0.0,
    this.volumeKg = 0.0,
    this.estimatedOneRmKg = 0.0,
  }) : achievedPrs = const <PrType>{};

  final Set<PrType> achievedPrs;
  final double weightKg;
  final double volumeKg;
  final double estimatedOneRmKg;
  final ExerciseHistoricalBests previousBests;

  bool get isAnyPr => achievedPrs.isNotEmpty;
  bool get isWeightPr => achievedPrs.contains(PrType.maxWeight);
  bool get isVolumePr => achievedPrs.contains(PrType.maxVolume);
  bool get isOneRmPr => achievedPrs.contains(PrType.maxEstimatedOneRm);
}

/// Évaluateur pur (zéro dépendance Flutter / SQLite) des records personnels.
abstract final class PrEvaluator {
  static const double _epsilon = 1e-6;

  /// Compare une série candidate aux [previousBests] d'un exercice.
  ///
  /// - Les séries d'échauffement ([WorkoutSetType.warmup]) ne déclenchent jamais de PR.
  /// - Les séries sans charge ou sans répétitions positives ne déclenchent jamais de PR.
  /// - Si [previousBests] est vide, la première série établit la référence sans
  ///   déclencher de PR sauf si [treatFirstSetAsPr] vaut `true`.
  static PrDetectionResult evaluate({
    required double? weightKg,
    required int? reps,
    required WorkoutSetType setType,
    required ExerciseHistoricalBests previousBests,
    OneRmFormula formula = OneRmFormula.epley,
    bool treatFirstSetAsPr = false,
  }) {
    if (setType == WorkoutSetType.warmup ||
        weightKg == null ||
        weightKg <= 0 ||
        reps == null ||
        reps <= 0) {
      return PrDetectionResult.none(previousBests: previousBests);
    }

    final volume = StrengthMath.setVolume(weightKg: weightKg, reps: reps);
    final oneRm = StrengthMath.estimateOneRm(
      weightKg: weightKg,
      reps: reps,
      formula: formula,
    );

    if (!previousBests.hasHistory) {
      if (!treatFirstSetAsPr) {
        return PrDetectionResult(
          achievedPrs: const <PrType>{},
          weightKg: weightKg,
          volumeKg: volume,
          estimatedOneRmKg: oneRm,
          previousBests: previousBests,
        );
      }
      return PrDetectionResult(
        achievedPrs: const <PrType>{
          PrType.maxWeight,
          PrType.maxVolume,
          PrType.maxEstimatedOneRm,
        },
        weightKg: weightKg,
        volumeKg: volume,
        estimatedOneRmKg: oneRm,
        previousBests: previousBests,
      );
    }

    final achieved = <PrType>{};

    if (previousBests.maxWeightKg != null &&
        weightKg > previousBests.maxWeightKg! + _epsilon) {
      achieved.add(PrType.maxWeight);
    }

    if (previousBests.maxVolumeKg != null &&
        volume > previousBests.maxVolumeKg! + _epsilon) {
      achieved.add(PrType.maxVolume);
    }

    if (previousBests.maxEstimatedOneRmKg != null &&
        oneRm > previousBests.maxEstimatedOneRmKg! + _epsilon) {
      achieved.add(PrType.maxEstimatedOneRm);
    }

    return PrDetectionResult(
      achievedPrs: Set<PrType>.unmodifiable(achieved),
      weightKg: weightKg,
      volumeKg: volume,
      estimatedOneRmKg: oneRm,
      previousBests: previousBests,
    );
  }
}
