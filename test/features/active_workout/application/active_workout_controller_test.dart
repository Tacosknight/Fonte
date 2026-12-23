import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fonte/core/database/app_database.dart';
import 'package:fonte/core/database/database_provider.dart';
import 'package:fonte/core/database/enums.dart';
import 'package:fonte/features/active_workout/application/active_workout_controller.dart';

ProviderContainer _createContainer(AppDatabase db) {
  return ProviderContainer(
    overrides: [
      appDatabaseProvider.overrideWithValue(db),
    ],
  );
}

void main() {
  late AppDatabase db;
  late int benchId;
  late int squatId;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    benchId = (await (db.select(db.exercises)
              ..where((t) => t.slug.equals('developpe-couche-barre')))
            .getSingle())
        .id;
    squatId = (await (db.select(db.exercises)
              ..where((t) => t.slug.equals('squat-arriere-barre')))
            .getSingle())
        .id;
  });

  tearDown(() async {
    await db.close();
  });

  group('ActiveWorkoutController — Persistance immédiate & Reprise après arrêt OS', () {
    test('persiste immédiatement chaque changement (charge, reps, type, validation, repos) et recharge après redémarrage', () async {
      // Historique antérieur pour vérifier la détection de PR en direct : 80 kg × 8
      final pastStart = DateTime.utc(2026, 12, 15, 18, 0);
      final pastId = await db.into(db.workouts).insert(
            WorkoutsCompanion.insert(
              name: 'Séance passée',
              startedAt: pastStart,
              completedAt: Value(pastStart.add(const Duration(minutes: 45))),
            ),
          );
      await db.into(db.workoutSets).insert(
            WorkoutSetsCompanion.insert(
              workoutId: pastId,
              exerciseId: benchId,
              setOrder: 0,
              weightKg: const Value(80.0),
              reps: const Value(8),
              isCompleted: const Value(true),
            ),
          );

      // 1. Premier lancement : aucune séance active.
      final container1 = _createContainer(db);
      final initial = await container1.read(activeWorkoutControllerProvider.future);
      expect(initial, isNull);

      final ctrl1 = container1.read(activeWorkoutControllerProvider.notifier);
      final startedAt = DateTime.utc(2026, 12, 22, 10, 0);
      await ctrl1.startFreeWorkout(name: 'Push A — Force', startedAt: startedAt);
      await ctrl1.addExercise(benchId, initialSets: 2);

      var state1 = container1.read(activeWorkoutControllerProvider).value!;
      expect(state1.exercises.length, 1);
      final set1Id = state1.exercises.first.sets[0].set.id;
      final set2Id = state1.exercises.first.sets[1].set.id;

      // Modification immédiate charge, reps et type sur série 1 (échauffement 60 × 10)
      await ctrl1.updateSetType(set1Id, WorkoutSetType.warmup);
      await ctrl1.updateSetWeight(set1Id, 60.0);
      await ctrl1.updateSetReps(set1Id, 10);
      final warmupPr = await ctrl1.toggleSetCompletion(set1Id, completedAt: startedAt);
      expect(warmupPr!.isAnyPr, isFalse);

      // Modification immédiate sur série 2 (82,5 × 8 -> triple PR + minuteur repos 90s)
      await ctrl1.updateSetWeight(set2Id, 82.5);
      await ctrl1.updateSetReps(set2Id, 8);
      final set2Pr = await ctrl1.toggleSetCompletion(
        set2Id,
        completedAt: startedAt.add(const Duration(minutes: 5)),
        startRestSeconds: 90,
      );
      expect(set2Pr!.isWeightPr, isTrue);
      expect(set2Pr.isVolumePr, isTrue);
      expect(set2Pr.isOneRmPr, isTrue);

      // Vérifie la persistance directe dans Drift avant même tout redémarrage.
      final persistedSet2 = await (db.select(db.workoutSets)
            ..where((t) => t.id.equals(set2Id)))
          .getSingle();
      expect(persistedSet2.weightKg, 82.5);
      expect(persistedSet2.reps, 8);
      expect(persistedSet2.isCompleted, isTrue);
      expect(persistedSet2.isPr, isTrue);

      // Ajuste le minuteur (+15s) -> persisté immédiatement dans workouts.
      await ctrl1.adjustRestTimer(15);

      // 2. Simulation d'un arrêt brutal par l'OS : on détruit container1 et on recrée container2.
      container1.dispose();

      final container2 = _createContainer(db);
      final recovered =
          await container2.read(activeWorkoutControllerProvider.future);

      expect(recovered, isNotNull);
      expect(recovered!.workout.name, 'Push A — Force');
      expect(recovered.workout.completedAt, isNull);
      expect(
        recovered.workout.restTimerEndAt?.toUtc(),
        startedAt.add(const Duration(minutes: 5, seconds: 105)),
      );
      expect(recovered.exercises.length, 1);
      expect(recovered.exercises.first.sets.length, 2);
      expect(recovered.exercises.first.sets[0].set.setType, WorkoutSetType.warmup);
      expect(recovered.exercises.first.sets[0].set.isCompleted, isTrue);
      expect(recovered.exercises.first.sets[1].set.weightKg, 82.5);
      expect(recovered.exercises.first.sets[1].set.reps, 8);
      expect(recovered.exercises.first.sets[1].set.isPr, isTrue);
      expect(recovered.completedSetsCount, 2);
      // Tonnage hors échauffement = 82,5 × 8 = 660 kg
      expect(recovered.totalVolumeKg, 660.0);

      // Si on bascule la série 2 en warmup après coup, isPr est immédiatement ré-évalué à false.
      final ctrl2 = container2.read(activeWorkoutControllerProvider.notifier);
      await ctrl2.updateSetType(set2Id, WorkoutSetType.warmup);
      final updatedSet2 = await (db.select(db.workoutSets)
            ..where((t) => t.id.equals(set2Id)))
          .getSingle();
      expect(updatedSet2.isPr, isFalse);

      // Clôture de la séance : persiste completedAt & durationSeconds, puis redémarrage => null.
      await ctrl2.finishWorkout(
        completedAt: startedAt.add(const Duration(minutes: 42)),
      );
      expect(container2.read(activeWorkoutControllerProvider).value, isNull);
      container2.dispose();

      final container3 = _createContainer(db);
      final afterFinish =
          await container3.read(activeWorkoutControllerProvider.future);
      expect(afterFinish, isNull);

      final finishedRow = await (db.select(db.workouts)
            ..where((t) => t.id.equals(recovered.workout.id)))
          .getSingle();
      expect(finishedRow.completedAt, isNotNull);
      expect(finishedRow.durationSeconds, 42 * 60);
      expect(finishedRow.restTimerEndAt, isNull);
      container3.dispose();
    });

    test('startFromRoutine copie les exercices, supersetGroupId et séries cibles dans Drift', () async {
      final routineId = await db.into(db.routines).insert(
            RoutinesCompanion.insert(name: 'Full Body'),
          );
      await db.batch((batch) {
        batch.insertAll(db.routineExercises, <RoutineExercisesCompanion>[
          RoutineExercisesCompanion.insert(
            routineId: routineId,
            exerciseId: benchId,
            sortOrder: 0,
            supersetGroupId: const Value('ss-1'),
            targetSets: const Value(3),
            targetRepsMin: const Value(8),
          ),
          RoutineExercisesCompanion.insert(
            routineId: routineId,
            exerciseId: squatId,
            sortOrder: 1,
            supersetGroupId: const Value('ss-1'),
            targetSets: const Value(2),
            targetRepsMin: const Value(5),
          ),
        ]);
      });

      final container = _createContainer(db);
      await container.read(activeWorkoutControllerProvider.future);
      final ctrl = container.read(activeWorkoutControllerProvider.notifier);

      final active = await ctrl.startFromRoutine(routineId);
      expect(active.workout.routineId, routineId);
      expect(active.exercises.length, 2);
      expect(active.exercises[0].supersetGroupId, 'ss-1');
      expect(active.exercises[0].sets.length, 3);
      expect(active.exercises[0].sets.first.set.reps, 8);
      expect(active.exercises[1].supersetGroupId, 'ss-1');
      expect(active.exercises[1].sets.length, 2);

      // Ajout d'une série supplémentaire + suppression + discardWorkout.
      final newSetId = await ctrl.addSet(
        exerciseId: squatId,
        exerciseOrder: 1,
        setType: WorkoutSetType.dropset,
        weightKg: 90.0,
        reps: 10,
      );
      expect(newSetId, isNotNull);
      await ctrl.deleteSet(newSetId!);
      await ctrl.skipRestTimer();
      await ctrl.discardWorkout();

      expect(container.read(activeWorkoutControllerProvider).value, isNull);
      final remainingWorkouts = await db.select(db.workouts).get();
      expect(remainingWorkouts, isEmpty);
      container.dispose();
    });
  });
}
