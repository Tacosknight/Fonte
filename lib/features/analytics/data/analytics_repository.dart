import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/database/enums.dart';
import '../../../core/math/strength_math.dart';
import '../domain/analytics_models.dart';

/// Requêtes SQL Drift optimisées pour les statistiques locales de l'onglet Progrès.
///
/// Les agrégations (tonnage total, comptage de séries effectives par groupe
/// musculaire, comptage de séances) sont exécutées directement par SQLite en
/// exploitant les index sur `workouts(completed_at)` et `workout_sets`.
class AnalyticsRepository {
  const AnalyticsRepository(this._db);

  final AppDatabase _db;

  /// Retourne l'évolution chronologique du meilleur 1RM estimé par séance
  /// (selon [OneRmFormula.epley] ou [OneRmFormula.brzycki]) pour [exerciseId].
  Future<List<OneRmDataPoint>> getOneRmProgression({
    required int exerciseId,
    required AnalyticsTimeRange range,
    OneRmFormula formula = OneRmFormula.epley,
    DateTime? now,
  }) async {
    final referenceNow = now ?? DateTime.now();
    final cutoff = range.cutoffFrom(referenceNow);

    final variables = <Variable<Object>>[
      Variable.withInt(exerciseId),
      Variable.withString(WorkoutSetType.warmup.name),
    ];

    final cutoffClause = cutoff != null ? 'AND w.completed_at >= ?' : '';
    if (cutoff != null) {
      variables.add(Variable.withDateTime(cutoff));
    }

    final rows = await _db.customSelect(
      '''
      SELECT
        w.id AS workout_id,
        w.completed_at AS completed_at,
        ws.weight_kg AS weight_kg,
        ws.reps AS reps
      FROM workout_sets ws
      INNER JOIN workouts w ON w.id = ws.workout_id
      WHERE ws.exercise_id = ?
        AND ws.is_completed = 1
        AND ws.set_type != ?
        AND ws.weight_kg > 0
        AND ws.reps > 0
        AND w.completed_at IS NOT NULL
        $cutoffClause
      ORDER BY w.completed_at ASC, ws.set_order ASC
      ''',
      variables: variables,
      readsFrom: <TableInfo<Table, Object?>>{_db.workoutSets, _db.workouts},
    ).get();

    final bestPerWorkout = <int, OneRmDataPoint>{};
    final orderedWorkoutIds = <int>[];

    for (final row in rows) {
      final workoutId = row.read<int>('workout_id');
      final completedAt = row.read<DateTime>('completed_at');
      final weightKg = row.read<double>('weight_kg');
      final reps = row.read<int>('reps');

      final oneRm = StrengthMath.estimateOneRm(
        weightKg: weightKg,
        reps: reps,
        formula: formula,
      );

      final existing = bestPerWorkout[workoutId];
      if (existing == null) {
        orderedWorkoutIds.add(workoutId);
        bestPerWorkout[workoutId] = OneRmDataPoint(
          workoutId: workoutId,
          date: completedAt,
          estimatedOneRmKg: oneRm,
          bestSetWeightKg: weightKg,
          bestSetReps: reps,
        );
      } else if (oneRm > existing.estimatedOneRmKg) {
        bestPerWorkout[workoutId] = OneRmDataPoint(
          workoutId: workoutId,
          date: completedAt,
          estimatedOneRmKg: oneRm,
          bestSetWeightKg: weightKg,
          bestSetReps: reps,
        );
      }
    }

    return orderedWorkoutIds
        .map((id) => bestPerWorkout[id]!)
        .toList(growable: false);
  }

  /// Calcule directement en SQL le volume total (tonnage en kg) de toutes les
  /// séries effectives validées sur la fenêtre [range].
  Future<double> getTotalVolumeKg({
    required AnalyticsTimeRange range,
    DateTime? now,
  }) async {
    final referenceNow = now ?? DateTime.now();
    final cutoff = range.cutoffFrom(referenceNow);

    final variables = <Variable<Object>>[
      Variable.withString(WorkoutSetType.warmup.name),
    ];

    final cutoffClause = cutoff != null ? 'AND w.completed_at >= ?' : '';
    if (cutoff != null) {
      variables.add(Variable.withDateTime(cutoff));
    }

    final row = await _db.customSelect(
      '''
      SELECT COALESCE(SUM(ws.weight_kg * ws.reps), 0.0) AS total_volume
      FROM workout_sets ws
      INNER JOIN workouts w ON w.id = ws.workout_id
      WHERE w.completed_at IS NOT NULL
        AND ws.is_completed = 1
        AND ws.set_type != ?
        AND ws.weight_kg > 0
        AND ws.reps > 0
        $cutoffClause
      ''',
      variables: variables,
      readsFrom: <TableInfo<Table, Object?>>{_db.workoutSets, _db.workouts},
    ).getSingle();

    return row.read<double>('total_volume');
  }

  /// Calcule directement en SQL (`GROUP BY e.muscle_group`) le nombre de séries
  /// effectives (hors échauffement) et le tonnage par groupe musculaire.
  Future<List<MuscleEffectiveSets>> getEffectiveSetsByMuscle({
    required AnalyticsTimeRange range,
    DateTime? now,
  }) async {
    final referenceNow = now ?? DateTime.now();
    final cutoff = range.cutoffFrom(referenceNow);

    final variables = <Variable<Object>>[
      Variable.withString(WorkoutSetType.warmup.name),
    ];

    final cutoffClause = cutoff != null ? 'AND w.completed_at >= ?' : '';
    if (cutoff != null) {
      variables.add(Variable.withDateTime(cutoff));
    }

    final rows = await _db.customSelect(
      '''
      SELECT
        e.muscle_group AS muscle_group,
        COUNT(ws.id) AS effective_sets,
        COALESCE(
          SUM(
            CASE
              WHEN ws.weight_kg > 0 AND ws.reps > 0
              THEN ws.weight_kg * ws.reps
              ELSE 0.0
            END
          ),
          0.0
        ) AS total_volume
      FROM workout_sets ws
      INNER JOIN workouts w ON w.id = ws.workout_id
      INNER JOIN exercises e ON e.id = ws.exercise_id
      WHERE w.completed_at IS NOT NULL
        AND ws.is_completed = 1
        AND ws.set_type != ?
        $cutoffClause
      GROUP BY e.muscle_group
      ORDER BY effective_sets DESC, total_volume DESC
      ''',
      variables: variables,
      readsFrom: <TableInfo<Table, Object?>>{
        _db.workoutSets,
        _db.workouts,
        _db.exercises,
      },
    ).get();

    final result = <MuscleEffectiveSets>[];
    for (final row in rows) {
      final rawGroup = row.read<String>('muscle_group');
      final group = MuscleGroup.values.firstWhere(
        (m) => m.name == rawGroup,
        orElse: () => MuscleGroup.pectoraux,
      );
      result.add(
        MuscleEffectiveSets(
          muscleGroup: group,
          effectiveSets: row.read<int>('effective_sets'),
          totalVolumeKg: row.read<double>('total_volume'),
        ),
      );
    }
    return result;
  }

  /// Compte les séances terminées sur [range].
  Future<int> getCompletedWorkoutsCount({
    required AnalyticsTimeRange range,
    DateTime? now,
  }) async {
    final referenceNow = now ?? DateTime.now();
    final cutoff = range.cutoffFrom(referenceNow);

    final variables = <Variable<Object>>[];
    final cutoffClause = cutoff != null ? 'AND completed_at >= ?' : '';
    if (cutoff != null) {
      variables.add(Variable.withDateTime(cutoff));
    }

    final row = await _db.customSelect(
      '''
      SELECT COUNT(id) AS workouts_count
      FROM workouts
      WHERE completed_at IS NOT NULL
        $cutoffClause
      ''',
      variables: variables,
      readsFrom: <TableInfo<Table, Object?>>{_db.workouts},
    ).getSingle();

    return row.read<int>('workouts_count');
  }

  /// Agrège en une synthèse complète séances, tonnage et répartition musculaire.
  Future<AnalyticsSummary> getSummary({
    required AnalyticsTimeRange range,
    DateTime? now,
  }) async {
    final referenceNow = now ?? DateTime.now();
    final results = await Future.wait<Object>(<Future<Object>>[
      getCompletedWorkoutsCount(range: range, now: referenceNow),
      getEffectiveSetsByMuscle(range: range, now: referenceNow),
    ]);

    final workoutsCount = results[0] as int;
    final breakdown = results[1] as List<MuscleEffectiveSets>;

    var totalVolume = 0.0;
    var totalSets = 0;
    for (final item in breakdown) {
      totalVolume += item.totalVolumeKg;
      totalSets += item.effectiveSets;
    }

    return AnalyticsSummary(
      range: range,
      completedWorkoutsCount: workoutsCount,
      totalVolumeKg: totalVolume,
      totalEffectiveSets: totalSets,
      muscleBreakdown: breakdown,
    );
  }

  /// Retourne les records personnels les plus récents.
  Future<List<RecentPersonalRecord>> getRecentPersonalRecords({
    int limit = 10,
    OneRmFormula formula = OneRmFormula.epley,
  }) async {
    final rows = await _db.customSelect(
      '''
      SELECT
        e.id AS exercise_id,
        e.name AS exercise_name,
        ws.weight_kg AS weight_kg,
        ws.reps AS reps,
        COALESCE(ws.completed_at, w.completed_at) AS achieved_at
      FROM workout_sets ws
      INNER JOIN workouts w ON w.id = ws.workout_id
      INNER JOIN exercises e ON e.id = ws.exercise_id
      WHERE ws.is_pr = 1
        AND ws.is_completed = 1
        AND ws.weight_kg > 0
        AND ws.reps > 0
        AND w.completed_at IS NOT NULL
      ORDER BY achieved_at DESC
      LIMIT ?
      ''',
      variables: <Variable<Object>>[Variable.withInt(limit)],
      readsFrom: <TableInfo<Table, Object?>>{
        _db.workoutSets,
        _db.workouts,
        _db.exercises,
      },
    ).get();

    return rows.map((row) {
      final weight = row.read<double>('weight_kg');
      final reps = row.read<int>('reps');
      return RecentPersonalRecord(
        exerciseId: row.read<int>('exercise_id'),
        exerciseName: row.read<String>('exercise_name'),
        weightKg: weight,
        reps: reps,
        estimatedOneRmKg: StrengthMath.estimateOneRm(
          weightKg: weight,
          reps: reps,
          formula: formula,
        ),
        achievedAt: row.read<DateTime>('achieved_at'),
      );
    }).toList(growable: false);
  }

  /// Retourne les exercices disposant d'au moins une série effective validée
  /// dans une séance terminée, triés par fréquence décroissante.
  Future<List<TrackedExerciseOption>> getTrackedExercises() async {
    final rows = await _db.customSelect(
      '''
      SELECT
        e.id AS exercise_id,
        e.name AS exercise_name,
        e.muscle_group AS muscle_group,
        COUNT(DISTINCT w.id) AS workouts_count,
        MAX(w.completed_at) AS last_completed_at
      FROM workout_sets ws
      INNER JOIN workouts w ON w.id = ws.workout_id
      INNER JOIN exercises e ON e.id = ws.exercise_id
      WHERE w.completed_at IS NOT NULL
        AND ws.is_completed = 1
        AND ws.set_type != ?
        AND ws.weight_kg > 0
        AND ws.reps > 0
      GROUP BY e.id, e.name, e.muscle_group
      ORDER BY workouts_count DESC, last_completed_at DESC, e.name ASC
      ''',
      variables: <Variable<Object>>[
        Variable.withString(WorkoutSetType.warmup.name),
      ],
      readsFrom: <TableInfo<Table, Object?>>{
        _db.workoutSets,
        _db.workouts,
        _db.exercises,
      },
    ).get();

    return rows.map((row) {
      final rawGroup = row.read<String>('muscle_group');
      final group = MuscleGroup.values.firstWhere(
        (m) => m.name == rawGroup,
        orElse: () => MuscleGroup.pectoraux,
      );
      return TrackedExerciseOption(
        id: row.read<int>('exercise_id'),
        name: row.read<String>('exercise_name'),
        muscleGroup: group,
        workoutsCount: row.read<int>('workouts_count'),
      );
    }).toList(growable: false);
  }
}

final analyticsRepositoryProvider = Provider<AnalyticsRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return AnalyticsRepository(db);
});
