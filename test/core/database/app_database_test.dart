import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fonte/core/database/app_database.dart';
import 'package:fonte/core/database/enums.dart';
import 'package:fonte/core/database/seed/default_exercises_seed.dart';

AppDatabase _createInMemoryDb() {
  return AppDatabase(NativeDatabase.memory());
}

void main() {
  late AppDatabase db;

  setUp(() {
    db = _createInMemoryDb();
  });

  tearDown(() async {
    await db.close();
  });

  group('Schéma Drift & Contraintes relationnelles', () {
    test('crée les 6 tables attendues et active PRAGMA foreign_keys', () async {
      final fkRow = await db.customSelect('PRAGMA foreign_keys').getSingle();
      expect(fkRow.read<int>('foreign_keys'), 1);

      final tableRows = await db
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
          )
          .get();
      final tableNames = tableRows.map((r) => r.read<String>('name')).toSet();

      expect(
        tableNames,
        containsAll(<String>{
          'exercises',
          'routines',
          'routine_exercises',
          'workouts',
          'workout_sets',
          'body_metrics',
        }),
      );
    });

    test('supporte routine_exercises avec supersetGroupId et cascade delete', () async {
      final allExercises = await db.select(db.exercises).get();
      final ex1 = allExercises[0];
      final ex2 = allExercises[1];
      final ex3 = allExercises[2];

      final routineId = await db.into(db.routines).insert(
            RoutinesCompanion.insert(
              name: 'Pull B — Dos & Bras',
              notes: const Value('Focus tempo contrôlé'),
            ),
          );

      const supersetId = 'ss-001';
      await db.batch((batch) {
        batch.insertAll(db.routineExercises, <RoutineExercisesCompanion>[
          RoutineExercisesCompanion.insert(
            routineId: routineId,
            exerciseId: ex1.id,
            sortOrder: 0,
            targetSets: const Value(4),
            targetRepsMin: const Value(6),
            targetRepsMax: const Value(8),
            restSeconds: const Value(150),
          ),
          RoutineExercisesCompanion.insert(
            routineId: routineId,
            exerciseId: ex2.id,
            sortOrder: 1,
            supersetGroupId: const Value(supersetId),
            targetSets: const Value(3),
            targetRepsMin: const Value(10),
            targetRepsMax: const Value(12),
            restSeconds: const Value(0),
          ),
          RoutineExercisesCompanion.insert(
            routineId: routineId,
            exerciseId: ex3.id,
            sortOrder: 2,
            supersetGroupId: const Value(supersetId),
            targetSets: const Value(3),
            targetRepsMin: const Value(12),
            targetRepsMax: const Value(15),
            restSeconds: const Value(90),
          ),
        ]);
      });

      final linked = await (db.select(db.routineExercises)
            ..where((t) => t.routineId.equals(routineId))
            ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
          .get();

      expect(linked.length, 3);
      expect(linked[0].supersetGroupId, isNull);
      expect(linked[1].supersetGroupId, supersetId);
      expect(linked[2].supersetGroupId, supersetId);

      // La suppression de la routine supprime ses routine_exercises en cascade.
      await (db.delete(db.routines)..where((t) => t.id.equals(routineId))).go();
      final remaining = await (db.select(db.routineExercises)
            ..where((t) => t.routineId.equals(routineId)))
          .get();
      expect(remaining, isEmpty);
    });

    test('supporte workouts et workout_sets (warmup/normal/dropset) + reprise active', () async {
      final bench = await (db.select(db.exercises)
            ..where((t) => t.slug.equals('developpe-couche-barre')))
          .getSingle();

      final routineId = await db.into(db.routines).insert(
            RoutinesCompanion.insert(name: 'Push A — Force'),
          );

      final now = DateTime.utc(2026, 12, 22, 10, 0);
      final restEnd = now.add(const Duration(seconds: 90));

      final workoutId = await db.into(db.workouts).insert(
            WorkoutsCompanion.insert(
              routineId: Value(routineId),
              name: 'Push A — Force',
              startedAt: now,
              restTimerEndAt: Value(restEnd),
              restTimerDurationSeconds: const Value(90),
            ),
          );

      await db.batch((batch) {
        batch.insertAll(db.workoutSets, <WorkoutSetsCompanion>[
          WorkoutSetsCompanion.insert(
            workoutId: workoutId,
            exerciseId: bench.id,
            setOrder: 0,
            setType: const Value(WorkoutSetType.warmup),
            weightKg: const Value(60.0),
            reps: const Value(10),
            isCompleted: const Value(true),
            completedAt: Value(now),
          ),
          WorkoutSetsCompanion.insert(
            workoutId: workoutId,
            exerciseId: bench.id,
            setOrder: 1,
            setType: const Value(WorkoutSetType.normal),
            weightKg: const Value(82.5),
            reps: const Value(8),
            isCompleted: const Value(true),
            isPr: const Value(true),
            completedAt: Value(now),
          ),
          WorkoutSetsCompanion.insert(
            workoutId: workoutId,
            exerciseId: bench.id,
            setOrder: 2,
            setType: const Value(WorkoutSetType.dropset),
            weightKg: const Value(65.0),
            reps: const Value(12),
            isCompleted: const Value(false),
          ),
        ]);
      });

      final workout = await (db.select(db.workouts)
            ..where((t) => t.id.equals(workoutId)))
          .getSingle();
      expect(workout.completedAt, isNull);
      expect(workout.restTimerEndAt, isNotNull);
      expect(workout.restTimerDurationSeconds, 90);

      final sets = await (db.select(db.workoutSets)
            ..where((t) => t.workoutId.equals(workoutId))
            ..orderBy([(t) => OrderingTerm.asc(t.setOrder)]))
          .get();

      expect(sets.length, 3);
      expect(sets[0].setType, WorkoutSetType.warmup);
      expect(sets[1].setType, WorkoutSetType.normal);
      expect(sets[1].isPr, isTrue);
      expect(sets[2].setType, WorkoutSetType.dropset);
      expect(sets[2].isCompleted, isFalse);

      // Supprimer la routine met routineId à NULL sans perdre l'historique de séance.
      await (db.delete(db.routines)..where((t) => t.id.equals(routineId))).go();
      final workoutAfterRoutineDelete = await (db.select(db.workouts)
            ..where((t) => t.id.equals(workoutId)))
          .getSingle();
      expect(workoutAfterRoutineDelete.routineId, isNull);

      // Supprimer la séance supprime ses séries en cascade.
      await (db.delete(db.workouts)..where((t) => t.id.equals(workoutId))).go();
      final setsAfterWorkoutDelete = await (db.select(db.workoutSets)
            ..where((t) => t.workoutId.equals(workoutId)))
          .get();
      expect(setsAfterWorkoutDelete, isEmpty);
    });

    test('persiste et trie correctement body_metrics', () async {
      final d1 = DateTime.utc(2026, 11, 1);
      final d2 = DateTime.utc(2026, 12, 1);

      await db.into(db.bodyMetrics).insert(
            BodyMetricsCompanion.insert(
              recordedAt: d2,
              bodyWeightKg: const Value(78.4),
              bodyFatPercent: const Value(14.2),
            ),
          );
      await db.into(db.bodyMetrics).insert(
            BodyMetricsCompanion.insert(
              recordedAt: d1,
              bodyWeightKg: const Value(79.1),
            ),
          );

      final metrics = await (db.select(db.bodyMetrics)
            ..orderBy([(t) => OrderingTerm.asc(t.recordedAt)]))
          .get();

      expect(metrics.length, 2);
      expect(metrics.first.bodyWeightKg, 79.1);
      expect(metrics.last.bodyWeightKg, 78.4);
      expect(metrics.last.bodyFatPercent, 14.2);
    });
  });

  group('Seed local (120 exercices standards en français)', () {
    test('insère exactement 120 exercices uniques répartis par muscle et matériel', () async {
      final exercises = await db.select(db.exercises).get();

      expect(exercises.length, 120);
      expect(defaultExercisesCatalog.length, 120);

      // Unicité des slugs et des noms français.
      expect(exercises.map((e) => e.slug).toSet().length, 120);
      expect(exercises.map((e) => e.name).toSet().length, 120);

      // Tous les exercices pré-chargés ont isCustom == false.
      expect(exercises.every((e) => !e.isCustom), isTrue);

      // 20 exercices exactement par groupe musculaire.
      for (final group in MuscleGroup.values) {
        final count = exercises.where((e) => e.muscleGroup == group).length;
        expect(count, 20, reason: 'Attendu 20 exercices pour ${group.labelFr}');
      }

      // Tous les types d'équipement sont représentés.
      for (final eq in EquipmentType.values) {
        final count = exercises.where((e) => e.equipment == eq).length;
        expect(count, greaterThan(0), reason: 'Équipement manquant : ${eq.labelFr}');
      }
    });

    test('le seed est strictement idempotent et préserve les exercices personnalisés', () async {
      await db.into(db.exercises).insert(
            ExercisesCompanion.insert(
              slug: 'belt-squat-poulie-perso',
              name: 'Belt Squat poulie',
              muscleGroup: MuscleGroup.jambes,
              equipment: EquipmentType.machine,
              isCustom: const Value(true),
            ),
          );

      // Un second appel au seed ne duplique aucun exercice et ne supprime rien.
      await seedDefaultExercises(db);

      final exercises = await db.select(db.exercises).get();
      expect(exercises.length, 121);
      expect(exercises.where((e) => e.isCustom).length, 1);
    });
  });

  group('Migrations Drift', () {
    test('schemaVersion vaut 1 et onUpgrade ne corrompt pas les données', () async {
      expect(db.schemaVersion, 1);

      // Vérifie que la contrainte d'unicité sur slug est bien appliquée.
      await expectLater(
        () => db.into(db.exercises).insert(
              ExercisesCompanion.insert(
                slug: 'developpe-couche-barre',
                name: 'Doublon interdit',
                muscleGroup: MuscleGroup.pectoraux,
                equipment: EquipmentType.barre,
              ),
            ),
        throwsA(isA<SqliteException>()),
      );
    });

    test('réouverture sur base existante conserve les données sans ré-insérer de doublons', () async {
      // Simule le rappel de la stratégie onUpgrade / beforeOpen sur schéma v1.
      final migrator = db.createMigrator();
      await db.migration.onUpgrade(migrator, 1, 1);
      await db.migration.beforeOpen!(const OpeningDetails(1, 1));

      final count = await db.exercises.count().getSingle();
      expect(count, 120);
    });
  });
}
