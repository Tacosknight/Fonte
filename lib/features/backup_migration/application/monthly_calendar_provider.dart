import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/database/enums.dart';
import '../../routines/application/routines_home_provider.dart';

/// Groupe d'exercices et de séries appartenant à une séance passée.
class PastWorkoutExerciseGroup {
  const PastWorkoutExerciseGroup({
    required this.exercise,
    required this.exerciseOrder,
    required this.supersetGroupId,
    required this.sets,
  });

  final Exercise exercise;
  final int exerciseOrder;
  final String? supersetGroupId;
  final List<WorkoutSet> sets;
}

/// Détail complet d'une séance terminée consultée depuis le calendrier mensuel.
class PastWorkoutDetail {
  const PastWorkoutDetail({
    required this.workout,
    required this.exercises,
  });

  final Workout workout;
  final List<PastWorkoutExerciseGroup> exercises;
}

/// État du calendrier mensuel d'entraînement (onglet Profil & Données).
class MonthlyCalendarState {
  const MonthlyCalendarState({
    required this.displayedMonth,
    required this.workoutsByDay,
    required this.totalCompletedWorkoutsCount,
  });

  /// Premier jour du mois affiché (`DateTime(year, month, 1)`).
  final DateTime displayedMonth;

  /// Séances terminées indexées par numéro de jour du mois (`1..31`).
  final Map<int, List<Workout>> workoutsByDay;

  /// Nombre total de séances terminées enregistrées localement (tous mois confondus).
  final int totalCompletedWorkoutsCount;

  /// Nombre total de séances terminées au cours de [displayedMonth].
  int get monthWorkoutsCount {
    var count = 0;
    for (final list in workoutsByDay.values) {
      count += list.length;
    }
    return count;
  }
}

/// Contrôleur du calendrier mensuel local et de la duplication d'une séance en routine.
class MonthlyCalendarNotifier extends AsyncNotifier<MonthlyCalendarState> {
  late DateTime _displayedMonth;

  AppDatabase get _db => ref.read(appDatabaseProvider);

  @override
  Future<MonthlyCalendarState> build() async {
    final now = DateTime.now();
    _displayedMonth = DateTime(now.year, now.month, 1);
    return _loadMonth(_displayedMonth);
  }

  /// Affiche le mois précédent.
  Future<void> previousMonth() async {
    _displayedMonth = DateTime(_displayedMonth.year, _displayedMonth.month - 1, 1);
    state = await AsyncValue.guard(() => _loadMonth(_displayedMonth));
  }

  /// Affiche le mois suivant.
  Future<void> nextMonth() async {
    _displayedMonth = DateTime(_displayedMonth.year, _displayedMonth.month + 1, 1);
    state = await AsyncValue.guard(() => _loadMonth(_displayedMonth));
  }

  /// Navigue directement vers le mois de [month].
  Future<void> goToMonth(DateTime month) async {
    _displayedMonth = DateTime(month.year, month.month, 1);
    state = await AsyncValue.guard(() => _loadMonth(_displayedMonth));
  }

  /// Recharge le mois courant depuis Drift.
  Future<void> refresh() async {
    state = await AsyncValue.guard(() => _loadMonth(_displayedMonth));
  }

  /// Charge le détail complet (exercices groupés + séries) d'une séance passée.
  Future<PastWorkoutDetail?> loadWorkoutDetail(int workoutId) async {
    final workout = await (_db.select(_db.workouts)
          ..where((t) => t.id.equals(workoutId)))
        .getSingleOrNull();
    if (workout == null) return null;

    final joinedRows = await (_db.select(_db.workoutSets).join(<Join>[
      innerJoin(
        _db.exercises,
        _db.exercises.id.equalsExp(_db.workoutSets.exerciseId),
      ),
    ])
          ..where(_db.workoutSets.workoutId.equals(workoutId))
          ..orderBy(<OrderingTerm>[
            OrderingTerm.asc(_db.workoutSets.exerciseOrder),
            OrderingTerm.asc(_db.workoutSets.setOrder),
            OrderingTerm.asc(_db.workoutSets.id),
          ]))
        .get();

    final groups = <PastWorkoutExerciseGroup>[];
    for (final row in joinedRows) {
      final setRow = row.readTable(_db.workoutSets);
      final exerciseRow = row.readTable(_db.exercises);

      if (groups.isEmpty ||
          groups.last.exerciseOrder != setRow.exerciseOrder ||
          groups.last.exercise.id != exerciseRow.id) {
        groups.add(
          PastWorkoutExerciseGroup(
            exercise: exerciseRow,
            exerciseOrder: setRow.exerciseOrder,
            supersetGroupId: setRow.supersetGroupId,
            sets: <WorkoutSet>[setRow],
          ),
        );
      } else {
        groups.last.sets.add(setRow);
      }
    }

    return PastWorkoutDetail(
      workout: workout,
      exercises: groups,
    );
  }

  /// Duplique une séance passée en une nouvelle routine locale persistée en transaction.
  ///
  /// Préserve l'ordre des exercices, les regroupements `supersetGroupId`,
  /// le nombre de séries cibles (séries effectives, ou total si uniquement échauffements)
  /// et la fourchette représentative de répétitions.
  Future<int> duplicateWorkoutAsRoutine(
    int workoutId, {
    String? customName,
  }) async {
    final detail = await loadWorkoutDetail(workoutId);
    if (detail == null) {
      throw StateError('Séance introuvable : $workoutId');
    }

    final resolvedName = _resolveRoutineName(
      workoutName: detail.workout.name,
      customName: customName,
    );

    final routineId = await _db.transaction<int>(() async {
      final existingCount = await _db.routines.count().getSingle();
      final newRoutineId = await _db.into(_db.routines).insert(
            RoutinesCompanion.insert(
              name: resolvedName,
              notes: Value(detail.workout.notes),
              sortOrder: Value(existingCount),
            ),
          );

      for (var i = 0; i < detail.exercises.length; i++) {
        final group = detail.exercises[i];
        final workingSets = group.sets
            .where((s) => s.setType != WorkoutSetType.warmup)
            .toList(growable: false);
        final referenceSets =
            workingSets.isNotEmpty ? workingSets : group.sets;

        final targetSets = math.max(1, referenceSets.length);
        final validReps = referenceSets
            .map((s) => s.reps)
            .whereType<int>()
            .where((r) => r > 0)
            .toList(growable: false);

        final int? targetRepsMin =
            validReps.isEmpty ? null : validReps.reduce(math.min);
        final int? targetRepsMax =
            validReps.isEmpty ? null : validReps.reduce(math.max);

        await _db.into(_db.routineExercises).insert(
              RoutineExercisesCompanion.insert(
                routineId: newRoutineId,
                exerciseId: group.exercise.id,
                sortOrder: i,
                supersetGroupId: Value(group.supersetGroupId),
                targetSets: Value(targetSets),
                targetRepsMin: Value(targetRepsMin),
                targetRepsMax: Value(targetRepsMax),
              ),
            );
      }

      return newRoutineId;
    });

    ref.invalidate(routinesHomeProvider);
    return routineId;
  }

  String _resolveRoutineName({
    required String workoutName,
    String? customName,
  }) {
    final trimmedCustom = customName?.trim();
    if (trimmedCustom != null && trimmedCustom.isNotEmpty) {
      return trimmedCustom;
    }
    final trimmedWorkout = workoutName.trim();
    if (trimmedWorkout.isEmpty) {
      return 'Routine copiée';
    }
    return '$trimmedWorkout (Copie)';
  }

  Future<MonthlyCalendarState> _loadMonth(DateTime month) async {
    final monthStart = DateTime(month.year, month.month, 1);
    final nextMonthStart = DateTime(month.year, month.month + 1, 1);

    final monthWorkouts = await (_db.select(_db.workouts)
          ..where(
            (t) =>
                t.completedAt.isNotNull() &
                t.completedAt.isBiggerOrEqualValue(monthStart) &
                t.completedAt.isSmallerThanValue(nextMonthStart),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.completedAt)]))
        .get();

    final byDay = <int, List<Workout>>{};
    for (final workout in monthWorkouts) {
      final completed = workout.completedAt;
      if (completed == null) continue;
      final day = completed.day;
      byDay.putIfAbsent(day, () => <Workout>[]).add(workout);
    }

    final totalExpr = _db.workouts.id.count();
    final totalRow = await (_db.selectOnly(_db.workouts)
          ..addColumns(<Expression<Object>>[totalExpr])
          ..where(_db.workouts.completedAt.isNotNull()))
        .getSingle();
    final totalCount = totalRow.read(totalExpr) ?? 0;

    return MonthlyCalendarState(
      displayedMonth: monthStart,
      workoutsByDay: byDay,
      totalCompletedWorkoutsCount: totalCount,
    );
  }
}

final monthlyCalendarProvider =
    AsyncNotifierProvider<MonthlyCalendarNotifier, MonthlyCalendarState>(
  MonthlyCalendarNotifier.new,
);
