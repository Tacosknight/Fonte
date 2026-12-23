import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/database/enums.dart';
import '../../../core/services/rest_timer_notification_service.dart';
import '../../../core/services/training_preferences_provider.dart';
import '../data/pr_detector_service.dart';
import '../domain/pr_models.dart';
import 'active_workout_state.dart';

/// Contrôleur Riverpod de la séance active.
///
/// - Recharge automatiquement toute séance non terminée (`completedAt == null`)
///   au démarrage de l'application (`build()`).
/// - Persiste immédiatement dans SQLite (Drift) chaque modification de charge,
///   de répétitions, de type de série, de validation ou de minuteur de repos.
class ActiveWorkoutController extends AsyncNotifier<ActiveWorkoutState?> {
  /// Cache mémoire des types exacts de PR (charge / volume / 1RM) détectés
  /// pour chaque série validée de la séance courante.
  final Map<int, Set<PrType>> _prTypesBySetId = <int, Set<PrType>>{};

  AppDatabase get _db => ref.read(appDatabaseProvider);
  PrDetectorService get _prDetector => ref.read(prDetectorServiceProvider);
  RestTimerNotificationService get _restNotifications =>
      ref.read(restTimerNotificationServiceProvider);
  bool get _restAlertEnabled =>
      ref.read(trainingPreferencesProvider).restAlertEnabled;

  @override
  Future<ActiveWorkoutState?> build() async {
    final loaded = await _loadLatestUnfinishedWorkout();
    if (loaded != null) {
      final restEndAt = loaded.workout.restTimerEndAt;
      if (restEndAt != null &&
          restEndAt.isAfter(DateTime.now()) &&
          _restAlertEnabled) {
        await _restNotifications.scheduleRestEnd(
          targetEndAt: restEndAt,
          workoutName: loaded.workout.name,
        );
      }
    }
    return loaded;
  }

  /// Démarre une séance libre (ou retourne la séance déjà active s'il y en a une).
  Future<ActiveWorkoutState> startFreeWorkout({
    String name = 'Séance libre',
    DateTime? startedAt,
  }) async {
    final existing = await _loadLatestUnfinishedWorkout();
    if (existing != null) {
      state = AsyncData<ActiveWorkoutState?>(existing);
      return existing;
    }

    final workoutId = await _db.into(_db.workouts).insert(
          WorkoutsCompanion.insert(
            name: name,
            startedAt: startedAt ?? DateTime.now(),
          ),
        );

    _prTypesBySetId.clear();
    final loaded = (await _loadWorkoutById(workoutId))!;
    state = AsyncData<ActiveWorkoutState?>(loaded);
    return loaded;
  }

  /// Démarre une séance à partir d'une routine existante en copiant ses exercices,
  /// ses groupes superset et ses séries cibles immédiatement dans Drift.
  Future<ActiveWorkoutState> startFromRoutine(
    int routineId, {
    DateTime? startedAt,
  }) async {
    final existing = await _loadLatestUnfinishedWorkout();
    if (existing != null) {
      state = AsyncData<ActiveWorkoutState?>(existing);
      return existing;
    }

    final routine = await (_db.select(_db.routines)
          ..where((t) => t.id.equals(routineId)))
        .getSingle();

    final routineItems = await (_db.select(_db.routineExercises)
          ..where((t) => t.routineId.equals(routineId))
          ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
        .get();

    final workoutId = await _db.transaction(() async {
      final id = await _db.into(_db.workouts).insert(
            WorkoutsCompanion.insert(
              routineId: Value(routine.id),
              name: routine.name,
              notes: Value(routine.notes),
              startedAt: startedAt ?? DateTime.now(),
            ),
          );

      final companions = <WorkoutSetsCompanion>[];
      for (var i = 0; i < routineItems.length; i++) {
        final item = routineItems[i];
        final setCount = item.targetSets > 0 ? item.targetSets : 1;
        for (var s = 0; s < setCount; s++) {
          companions.add(
            WorkoutSetsCompanion.insert(
              workoutId: id,
              exerciseId: item.exerciseId,
              exerciseOrder: Value(i),
              supersetGroupId: Value(item.supersetGroupId),
              setOrder: s,
              setType: const Value(WorkoutSetType.normal),
              reps: Value(item.targetRepsMin),
            ),
          );
        }
      }

      if (companions.isNotEmpty) {
        await _db.batch((batch) {
          batch.insertAll(_db.workoutSets, companions);
        });
      }

      return id;
    });

    _prTypesBySetId.clear();
    final loaded = (await _loadWorkoutById(workoutId))!;
    state = AsyncData<ActiveWorkoutState?>(loaded);
    return loaded;
  }

  /// Ajoute un exercice (avec [initialSets] séries en attente) à la séance active.
  Future<void> addExercise(
    int exerciseId, {
    String? supersetGroupId,
    int initialSets = 1,
  }) async {
    final current = state.value;
    if (current == null) return;

    final nextExerciseOrder = current.exercises.isEmpty
        ? 0
        : current.exercises
                .map((g) => g.exerciseOrder)
                .reduce((a, b) => a > b ? a : b) +
            1;

    final count = initialSets > 0 ? initialSets : 1;
    await _db.batch((batch) {
      batch.insertAll(
        _db.workoutSets,
        List<WorkoutSetsCompanion>.generate(
          count,
          (index) => WorkoutSetsCompanion.insert(
            workoutId: current.workout.id,
            exerciseId: exerciseId,
            exerciseOrder: Value(nextExerciseOrder),
            supersetGroupId: Value(supersetGroupId),
            setOrder: index,
            setType: const Value(WorkoutSetType.normal),
          ),
        ),
      );
    });

    await _reloadCurrent(current.workout.id);
  }

  /// Ajoute une série à un exercice déjà présent dans la séance active
  /// (hérite par défaut de la charge/reps de la dernière série de cet exercice).
  Future<int?> addSet({
    required int exerciseId,
    required int exerciseOrder,
    WorkoutSetType setType = WorkoutSetType.normal,
    double? weightKg,
    int? reps,
  }) async {
    final current = state.value;
    if (current == null) return null;

    final group = current.exercises
        .where((g) => g.exercise.id == exerciseId && g.exerciseOrder == exerciseOrder)
        .firstOrNull;

    final lastSet = group != null && group.sets.isNotEmpty ? group.sets.last.set : null;
    final nextSetOrder = lastSet == null ? 0 : lastSet.setOrder + 1;

    final insertedId = await _db.into(_db.workoutSets).insert(
          WorkoutSetsCompanion.insert(
            workoutId: current.workout.id,
            exerciseId: exerciseId,
            exerciseOrder: Value(exerciseOrder),
            supersetGroupId: Value(group?.supersetGroupId),
            setOrder: nextSetOrder,
            setType: Value(setType),
            weightKg: Value(weightKg ?? lastSet?.weightKg),
            reps: Value(reps ?? lastSet?.reps),
          ),
        );

    await _reloadCurrent(current.workout.id);
    return insertedId;
  }

  /// Persiste immédiatement la nouvelle charge (en kg) d'une série dans Drift.
  /// Si la série est déjà validée, ré-évalue les PR en temps réel.
  Future<PrDetectionResult?> updateSetWeight(
    int setId,
    double? weightKg,
  ) async {
    final current = state.value;
    if (current == null) return null;

    final existing = current.findSetById(setId)?.set;
    if (existing == null) return null;

    PrDetectionResult? prResult;
    var isPr = existing.isPr;

    if (existing.isCompleted) {
      prResult = await _prDetector.detectForSet(
        exerciseId: existing.exerciseId,
        weightKg: weightKg,
        reps: existing.reps,
        setType: existing.setType,
        excludeSetId: setId,
      );
      isPr = prResult.isAnyPr;
      _prTypesBySetId[setId] = prResult.achievedPrs;
    }

    await (_db.update(_db.workoutSets)..where((t) => t.id.equals(setId))).write(
      WorkoutSetsCompanion(
        weightKg: Value(weightKg),
        isPr: Value(isPr),
      ),
    );

    await _reloadCurrent(current.workout.id);
    return prResult;
  }

  /// Persiste immédiatement le nouveau nombre de répétitions dans Drift.
  /// Si la série est déjà validée, ré-évalue les PR en temps réel.
  Future<PrDetectionResult?> updateSetReps(
    int setId,
    int? reps,
  ) async {
    final current = state.value;
    if (current == null) return null;

    final existing = current.findSetById(setId)?.set;
    if (existing == null) return null;

    PrDetectionResult? prResult;
    var isPr = existing.isPr;

    if (existing.isCompleted) {
      prResult = await _prDetector.detectForSet(
        exerciseId: existing.exerciseId,
        weightKg: existing.weightKg,
        reps: reps,
        setType: existing.setType,
        excludeSetId: setId,
      );
      isPr = prResult.isAnyPr;
      _prTypesBySetId[setId] = prResult.achievedPrs;
    }

    await (_db.update(_db.workoutSets)..where((t) => t.id.equals(setId))).write(
      WorkoutSetsCompanion(
        reps: Value(reps),
        isPr: Value(isPr),
      ),
    );

    await _reloadCurrent(current.workout.id);
    return prResult;
  }

  /// Persiste immédiatement le type de série (`warmup` / `normal` / `dropset`).
  Future<PrDetectionResult?> updateSetType(
    int setId,
    WorkoutSetType setType,
  ) async {
    final current = state.value;
    if (current == null) return null;

    final existing = current.findSetById(setId)?.set;
    if (existing == null) return null;

    PrDetectionResult? prResult;
    var isPr = existing.isPr;

    if (existing.isCompleted) {
      prResult = await _prDetector.detectForSet(
        exerciseId: existing.exerciseId,
        weightKg: existing.weightKg,
        reps: existing.reps,
        setType: setType,
        excludeSetId: setId,
      );
      isPr = prResult.isAnyPr;
      _prTypesBySetId[setId] = prResult.achievedPrs;
    }

    await (_db.update(_db.workoutSets)..where((t) => t.id.equals(setId))).write(
      WorkoutSetsCompanion(
        setType: Value(setType),
        isPr: Value(isPr),
      ),
    );

    await _reloadCurrent(current.workout.id);
    return prResult;
  }

  /// Valide ou dévalide une série, détecte immédiatement les PR sur l'historique
  /// SQLite, et démarre optionnellement le minuteur de repos persistant.
  Future<PrDetectionResult?> toggleSetCompletion(
    int setId, {
    DateTime? completedAt,
    int? startRestSeconds,
  }) async {
    final current = state.value;
    if (current == null) return null;

    final existing = current.findSetById(setId)?.set;
    if (existing == null) return null;

    final now = completedAt ?? DateTime.now();
    final nextCompleted = !existing.isCompleted;

    PrDetectionResult? prResult;
    var isPr = false;

    if (nextCompleted) {
      prResult = await _prDetector.detectForSet(
        exerciseId: existing.exerciseId,
        weightKg: existing.weightKg,
        reps: existing.reps,
        setType: existing.setType,
        excludeSetId: setId,
      );
      isPr = prResult.isAnyPr;
      _prTypesBySetId[setId] = prResult.achievedPrs;
    } else {
      _prTypesBySetId.remove(setId);
    }

    final DateTime? scheduledRestEndAt =
        nextCompleted && startRestSeconds != null && startRestSeconds > 0
            ? now.add(Duration(seconds: startRestSeconds))
            : null;

    await _db.transaction(() async {
      await (_db.update(_db.workoutSets)..where((t) => t.id.equals(setId)))
          .write(
        WorkoutSetsCompanion(
          isCompleted: Value(nextCompleted),
          isPr: Value(isPr),
          completedAt: Value(nextCompleted ? now : null),
        ),
      );

      if (scheduledRestEndAt != null) {
        await (_db.update(_db.workouts)
              ..where((t) => t.id.equals(current.workout.id)))
            .write(
          WorkoutsCompanion(
            restTimerEndAt: Value(scheduledRestEndAt),
            restTimerDurationSeconds: Value(startRestSeconds),
          ),
        );
      }
    });

    if (scheduledRestEndAt != null) {
      await _syncRestNotification(
        scheduledRestEndAt,
        current.workout.name,
        now: now,
      );
    }

    await _reloadCurrent(current.workout.id);
    return prResult;
  }

  /// Supprime une série immédiatement de Drift.
  Future<void> deleteSet(int setId) async {
    final current = state.value;
    if (current == null) return;

    _prTypesBySetId.remove(setId);
    await (_db.delete(_db.workoutSets)..where((t) => t.id.equals(setId))).go();
    await _reloadCurrent(current.workout.id);
  }

  /// Démarre le minuteur de repos et le persiste dans `workouts` pour résister au kill OS.
  Future<void> startRestTimer(int durationSeconds, {DateTime? now}) async {
    final current = state.value;
    if (current == null || durationSeconds <= 0) return;

    final base = now ?? DateTime.now();
    final targetEndAt = base.add(Duration(seconds: durationSeconds));
    await (_db.update(_db.workouts)
          ..where((t) => t.id.equals(current.workout.id)))
        .write(
      WorkoutsCompanion(
        restTimerEndAt: Value(targetEndAt),
        restTimerDurationSeconds: Value(durationSeconds),
      ),
    );
    await _syncRestNotification(targetEndAt, current.workout.name, now: base);
    await _reloadCurrent(current.workout.id);
  }

  /// Ajuste le minuteur de repos en cours (ex. `-15s` / `+15s`).
  Future<void> adjustRestTimer(int deltaSeconds, {DateTime? now}) async {
    final current = state.value;
    final currentEnd = current?.workout.restTimerEndAt;
    if (current == null || currentEnd == null) return;

    final nextEnd = currentEnd.add(Duration(seconds: deltaSeconds));
    await (_db.update(_db.workouts)
          ..where((t) => t.id.equals(current.workout.id)))
        .write(
      WorkoutsCompanion(
        restTimerEndAt: Value(nextEnd),
      ),
    );
    await _syncRestNotification(nextEnd, current.workout.name, now: now);
    await _reloadCurrent(current.workout.id);
  }

  /// Annule / passe le minuteur de repos actif.
  Future<void> skipRestTimer() async {
    final current = state.value;
    if (current == null) return;

    await (_db.update(_db.workouts)
          ..where((t) => t.id.equals(current.workout.id)))
        .write(
      const WorkoutsCompanion(
        restTimerEndAt: Value(null),
        restTimerDurationSeconds: Value(null),
      ),
    );
    await _restNotifications.cancelRestEnd();
    await _reloadCurrent(current.workout.id);
  }

  /// Clôture la séance active, enregistre sa durée finale et remet l'état à `null`.
  Future<void> finishWorkout({DateTime? completedAt}) async {
    final current = state.value;
    if (current == null) return;

    final finishedAt = completedAt ?? DateTime.now();
    final elapsedSeconds = finishedAt
        .difference(current.workout.startedAt)
        .inSeconds
        .clamp(0, 86400 * 7);

    await (_db.update(_db.workouts)
          ..where((t) => t.id.equals(current.workout.id)))
        .write(
      WorkoutsCompanion(
        completedAt: Value(finishedAt),
        durationSeconds: Value(elapsedSeconds),
        restTimerEndAt: const Value(null),
        restTimerDurationSeconds: const Value(null),
      ),
    );
    await _restNotifications.cancelRestEnd();

    _prTypesBySetId.clear();
    state = const AsyncData<ActiveWorkoutState?>(null);
  }

  /// Supprime définitivement la séance active (et ses séries en cascade).
  Future<void> discardWorkout() async {
    final current = state.value;
    if (current == null) return;

    await (_db.delete(_db.workouts)
          ..where((t) => t.id.equals(current.workout.id)))
        .go();
    await _restNotifications.cancelRestEnd();

    _prTypesBySetId.clear();
    state = const AsyncData<ActiveWorkoutState?>(null);
  }

  Future<void> _syncRestNotification(
    DateTime? targetEndAt,
    String workoutName, {
    DateTime? now,
  }) async {
    final reference = now ?? DateTime.now();
    if (!_restAlertEnabled) {
      return;
    }
    if (targetEndAt == null || !targetEndAt.isAfter(reference)) {
      await _restNotifications.cancelRestEnd();
      return;
    }
    await _restNotifications.scheduleRestEnd(
      targetEndAt: targetEndAt,
      workoutName: workoutName,
    );
  }

  Future<void> _reloadCurrent(int workoutId) async {
    final refreshed = await _loadWorkoutById(workoutId);
    state = AsyncData<ActiveWorkoutState?>(refreshed);
  }

  Future<ActiveWorkoutState?> _loadLatestUnfinishedWorkout() async {
    final workout = await (_db.select(_db.workouts)
          ..where((t) => t.completedAt.isNull())
          ..orderBy([(t) => OrderingTerm.desc(t.startedAt)])
          ..limit(1))
        .getSingleOrNull();

    if (workout == null) return null;
    return _loadWorkoutById(workout.id);
  }

  Future<ActiveWorkoutState?> _loadWorkoutById(int workoutId) async {
    final workout = await (_db.select(_db.workouts)
          ..where((t) => t.id.equals(workoutId)))
        .getSingleOrNull();
    if (workout == null) return null;

    final joinedQuery = _db.select(_db.workoutSets).join(<Join>[
      innerJoin(
        _db.exercises,
        _db.exercises.id.equalsExp(_db.workoutSets.exerciseId),
      ),
    ])
      ..where(_db.workoutSets.workoutId.equals(workoutId))
      ..orderBy(<OrderingTerm>[
        OrderingTerm.asc(_db.workoutSets.exerciseOrder),
        OrderingTerm.asc(_db.workoutSets.setOrder),
      ]);

    final rows = await joinedQuery.get();

    final grouped = <int, _ExerciseGroupBuilder>{};
    for (final row in rows) {
      final set = row.readTable(_db.workoutSets);
      final exercise = row.readTable(_db.exercises);

      final builder = grouped.putIfAbsent(
        set.exerciseOrder,
        () => _ExerciseGroupBuilder(
          exercise: exercise,
          exerciseOrder: set.exerciseOrder,
          supersetGroupId: set.supersetGroupId,
        ),
      );
      builder.sets.add(
        ActiveWorkoutSetState(
          set: set,
          detectedPrs: _prTypesBySetId[set.id] ?? const <PrType>{},
        ),
      );
    }

    final sortedOrders = grouped.keys.toList()..sort();
    final groups = sortedOrders
        .map((order) => grouped[order]!.build())
        .toList(growable: false);

    return ActiveWorkoutState(
      workout: workout,
      exercises: groups,
    );
  }
}

class _ExerciseGroupBuilder {
  _ExerciseGroupBuilder({
    required this.exercise,
    required this.exerciseOrder,
    required this.supersetGroupId,
  });

  final Exercise exercise;
  final int exerciseOrder;
  final String? supersetGroupId;
  final List<ActiveWorkoutSetState> sets = <ActiveWorkoutSetState>[];

  ActiveWorkoutExerciseGroup build() {
    return ActiveWorkoutExerciseGroup(
      exercise: exercise,
      exerciseOrder: exerciseOrder,
      supersetGroupId: supersetGroupId,
      sets: List<ActiveWorkoutSetState>.unmodifiable(sets),
    );
  }
}

final activeWorkoutControllerProvider =
    AsyncNotifierProvider<ActiveWorkoutController, ActiveWorkoutState?>(
  ActiveWorkoutController.new,
);
