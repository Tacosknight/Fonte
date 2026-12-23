import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';

/// Liste réactive de tous les exercices locaux (120 standards + personnalisés)
/// utilisée par le sélecteur d'exercice en séance active.
final allExercisesProvider = FutureProvider<List<Exercise>>((ref) async {
  final db = ref.watch(appDatabaseProvider);
  return (db.select(db.exercises)
        ..orderBy([(t) => OrderingTerm.asc(t.name)]))
      .get();
});

/// Charge les séries de la dernière séance terminée pour un exercice donné
/// afin d'afficher la colonne « Précédent » (ex. `80 × 8`).
final previousExerciseSetsProvider =
    FutureProvider.family<List<WorkoutSet>, int>((ref, exerciseId) async {
  final db = ref.watch(appDatabaseProvider);

  final lastWorkoutRow = await db.customSelect(
    '''
    SELECT w.id AS workout_id
    FROM workouts w
    INNER JOIN workout_sets ws ON ws.workout_id = w.id
    WHERE w.completed_at IS NOT NULL
      AND ws.exercise_id = ?
      AND ws.is_completed = 1
    ORDER BY w.completed_at DESC
    LIMIT 1
    ''',
    variables: <Variable<Object>>[Variable.withInt(exerciseId)],
    readsFrom: <TableInfo<Table, Object?>>{db.workouts, db.workoutSets},
  ).getSingleOrNull();

  if (lastWorkoutRow == null) return const <WorkoutSet>[];

  final workoutId = lastWorkoutRow.read<int>('workout_id');
  return (db.select(db.workoutSets)
        ..where(
          (t) =>
              t.workoutId.equals(workoutId) &
              t.exerciseId.equals(exerciseId) &
              t.isCompleted.equals(true),
        )
        ..orderBy([(t) => OrderingTerm.asc(t.setOrder)]))
      .get();
});
