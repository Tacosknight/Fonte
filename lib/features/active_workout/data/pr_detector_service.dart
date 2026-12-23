import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/database/enums.dart';
import '../../../core/math/strength_math.dart';
import '../domain/pr_models.dart';

/// Service de détection de PR temps réel comparant chaque série validée
/// à l'historique local SQLite (`workout_sets`).
class PrDetectorService {
  const PrDetectorService(
    this._db, {
    this.defaultFormula = OneRmFormula.epley,
  });

  final AppDatabase _db;
  final OneRmFormula defaultFormula;

  /// Calcule les meilleures performances historiques en base pour [exerciseId],
  /// en excluant éventuellement [excludeSetId] (la série en cours d'évaluation)
  /// ainsi que les séries d'échauffement ou non validées.
  Future<ExerciseHistoricalBests> getHistoricalBests(
    int exerciseId, {
    int? excludeSetId,
    OneRmFormula? formula,
  }) async {
    final activeFormula = formula ?? defaultFormula;

    final query = _db.select(_db.workoutSets)
      ..where((t) {
        Expression<bool> condition = t.exerciseId.equals(exerciseId) &
            t.isCompleted.equals(true) &
            t.setType.equalsValue(WorkoutSetType.warmup).not() &
            t.weightKg.isNotNull() &
            t.weightKg.isBiggerThanValue(0) &
            t.reps.isNotNull() &
            t.reps.isBiggerThanValue(0);

        if (excludeSetId != null) {
          condition = condition & t.id.equals(excludeSetId).not();
        }
        return condition;
      });

    final historicalSets = await query.get();
    if (historicalSets.isEmpty) {
      return const ExerciseHistoricalBests.empty();
    }

    double? bestWeight;
    double? bestVolume;
    double? bestOneRm;

    for (final set in historicalSets) {
      final weight = set.weightKg!;
      final reps = set.reps!;
      final volume = StrengthMath.setVolume(weightKg: weight, reps: reps);
      final oneRm = StrengthMath.estimateOneRm(
        weightKg: weight,
        reps: reps,
        formula: activeFormula,
      );

      if (bestWeight == null || weight > bestWeight) bestWeight = weight;
      if (bestVolume == null || volume > bestVolume) bestVolume = volume;
      if (bestOneRm == null || oneRm > bestOneRm) bestOneRm = oneRm;
    }

    return ExerciseHistoricalBests(
      maxWeightKg: bestWeight,
      maxVolumeKg: bestVolume,
      maxEstimatedOneRmKg: bestOneRm,
    );
  }

  /// Évalue en temps réel si une série constitue un PR de charge, de volume
  /// et/ou de 1RM estimé par rapport à l'historique SQLite.
  Future<PrDetectionResult> detectForSet({
    required int exerciseId,
    required double? weightKg,
    required int? reps,
    required WorkoutSetType setType,
    int? excludeSetId,
    OneRmFormula? formula,
    bool treatFirstSetAsPr = false,
  }) async {
    final activeFormula = formula ?? defaultFormula;
    final bests = await getHistoricalBests(
      exerciseId,
      excludeSetId: excludeSetId,
      formula: activeFormula,
    );

    return PrEvaluator.evaluate(
      weightKg: weightKg,
      reps: reps,
      setType: setType,
      previousBests: bests,
      formula: activeFormula,
      treatFirstSetAsPr: treatFirstSetAsPr,
    );
  }
}

final prDetectorServiceProvider = Provider<PrDetectorService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return PrDetectorService(db);
});
