import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fonte/core/database/app_database.dart';
import 'package:fonte/core/database/database_provider.dart';
import 'package:fonte/core/database/enums.dart';
import 'package:fonte/core/theme/fonte_theme.dart';
import 'package:fonte/features/backup_migration/application/monthly_calendar_provider.dart';
import 'package:fonte/features/backup_migration/presentation/profile_calendar_screen.dart';
import 'package:material_ui/material_ui.dart';

Future<({int benchId, int rowId, int squatId})> _getSampleExercises(
  AppDatabase db,
) async {
  final all = await db.select(db.exercises).get();
  return (
    benchId: all[0].id,
    rowId: all[1].id,
    squatId: all[2].id,
  );
}

void main() {
  group('MonthlyCalendarNotifier — calendrier mensuel et duplication en routine',
      () {
    test(
      'mappe les séances terminées par jour, ignore les séances en cours et navigue entre les mois',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        // Séance terminée le 3 décembre 2026
        await db.into(db.workouts).insert(
              WorkoutsCompanion.insert(
                name: 'Push A',
                startedAt: DateTime(2026, 12, 3, 18, 0),
                completedAt: Value(DateTime(2026, 12, 3, 19, 5)),
                durationSeconds: const Value(3900),
              ),
            );
        // Deuxième séance le même jour (3 décembre 2026)
        await db.into(db.workouts).insert(
              WorkoutsCompanion.insert(
                name: 'Rappel abdos',
                startedAt: DateTime(2026, 12, 3, 20, 0),
                completedAt: Value(DateTime(2026, 12, 3, 20, 20)),
                durationSeconds: const Value(1200),
              ),
            );
        // Séance terminée en novembre 2026
        await db.into(db.workouts).insert(
              WorkoutsCompanion.insert(
                name: 'Pull B',
                startedAt: DateTime(2026, 11, 28, 17, 0),
                completedAt: Value(DateTime(2026, 11, 28, 18, 0)),
                durationSeconds: const Value(3600),
              ),
            );
        // Séance active non terminée (doit être ignorée)
        await db.into(db.workouts).insert(
              WorkoutsCompanion.insert(
                name: 'En cours',
                startedAt: DateTime(2026, 12, 10, 10, 0),
              ),
            );

        final container = ProviderContainer(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
        );
        addTearDown(container.dispose);

        await container.read(monthlyCalendarProvider.future);
        final notifier = container.read(monthlyCalendarProvider.notifier);

        await notifier.goToMonth(DateTime(2026, 12, 15));
        final decState = container.read(monthlyCalendarProvider).requireValue;

        expect(decState.displayedMonth, DateTime(2026, 12, 1));
        expect(decState.workoutsByDay.keys, <int>[3]);
        expect(decState.workoutsByDay[3]!.length, 2);
        expect(decState.monthWorkoutsCount, 2);
        expect(decState.totalCompletedWorkoutsCount, 3);

        await notifier.previousMonth();
        final novState = container.read(monthlyCalendarProvider).requireValue;
        expect(novState.displayedMonth, DateTime(2026, 11, 1));
        expect(novState.workoutsByDay.keys, <int>[28]);
        expect(novState.monthWorkoutsCount, 1);
        expect(novState.totalCompletedWorkoutsCount, 3);

        await notifier.nextMonth();
        final backToDec = container.read(monthlyCalendarProvider).requireValue;
        expect(backToDec.displayedMonth, DateTime(2026, 12, 1));
        expect(backToDec.monthWorkoutsCount, 2);
      },
    );

    test(
      'charge le détail d’une séance et la duplique en routine en préservant ordre, superset et cibles',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final ex = await _getSampleExercises(db);
        final workoutId = await db.into(db.workouts).insert(
              WorkoutsCompanion.insert(
                name: 'Upper Superset',
                notes: const Value('Séance intense'),
                startedAt: DateTime(2026, 12, 12, 18, 0),
                completedAt: Value(DateTime(2026, 12, 12, 19, 0)),
                durationSeconds: const Value(3600),
              ),
            );

        // Exercice 0 (lié en superset "ss-1") : 1 échauffement + 3 séries effectives (8, 8, 10 reps)
        await db.into(db.workoutSets).insert(
              WorkoutSetsCompanion.insert(
                workoutId: workoutId,
                exerciseId: ex.benchId,
                exerciseOrder: const Value(0),
                supersetGroupId: const Value('ss-1'),
                setOrder: 0,
                setType: const Value(WorkoutSetType.warmup),
                weightKg: const Value(40),
                reps: const Value(12),
                isCompleted: const Value(true),
              ),
            );
        await db.into(db.workoutSets).insert(
              WorkoutSetsCompanion.insert(
                workoutId: workoutId,
                exerciseId: ex.benchId,
                exerciseOrder: const Value(0),
                supersetGroupId: const Value('ss-1'),
                setOrder: 1,
                weightKg: const Value(80),
                reps: const Value(8),
                isCompleted: const Value(true),
              ),
            );
        await db.into(db.workoutSets).insert(
              WorkoutSetsCompanion.insert(
                workoutId: workoutId,
                exerciseId: ex.benchId,
                exerciseOrder: const Value(0),
                supersetGroupId: const Value('ss-1'),
                setOrder: 2,
                weightKg: const Value(80),
                reps: const Value(8),
                isCompleted: const Value(true),
              ),
            );
        await db.into(db.workoutSets).insert(
              WorkoutSetsCompanion.insert(
                workoutId: workoutId,
                exerciseId: ex.benchId,
                exerciseOrder: const Value(0),
                supersetGroupId: const Value('ss-1'),
                setOrder: 3,
                weightKg: const Value(75),
                reps: const Value(10),
                isCompleted: const Value(true),
              ),
            );

        // Exercice 1 (lié en superset "ss-1") : 3 séries effectives de 10 reps
        for (var i = 0; i < 3; i++) {
          await db.into(db.workoutSets).insert(
                WorkoutSetsCompanion.insert(
                  workoutId: workoutId,
                  exerciseId: ex.rowId,
                  exerciseOrder: const Value(1),
                  supersetGroupId: const Value('ss-1'),
                  setOrder: i,
                  weightKg: const Value(70),
                  reps: const Value(10),
                  isCompleted: const Value(true),
                ),
              );
        }

        // Exercice 2 (isolé) : 2 séries effectives de 5 reps
        for (var i = 0; i < 2; i++) {
          await db.into(db.workoutSets).insert(
                WorkoutSetsCompanion.insert(
                  workoutId: workoutId,
                  exerciseId: ex.squatId,
                  exerciseOrder: const Value(2),
                  setOrder: i,
                  weightKg: const Value(100),
                  reps: const Value(5),
                  isCompleted: const Value(true),
                ),
              );
        }

        final container = ProviderContainer(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
        );
        addTearDown(container.dispose);

        await container.read(monthlyCalendarProvider.future);
        final notifier = container.read(monthlyCalendarProvider.notifier);

        final detail = await notifier.loadWorkoutDetail(workoutId);
        expect(detail, isNotNull);
        expect(detail!.exercises.length, 3);
        expect(detail.exercises[0].exercise.id, ex.benchId);
        expect(detail.exercises[0].supersetGroupId, 'ss-1');
        expect(detail.exercises[0].sets.length, 4);
        expect(detail.exercises[1].exercise.id, ex.rowId);
        expect(detail.exercises[1].supersetGroupId, 'ss-1');
        expect(detail.exercises[2].exercise.id, ex.squatId);
        expect(detail.exercises[2].supersetGroupId, isNull);

        final newRoutineId =
            await notifier.duplicateWorkoutAsRoutine(workoutId);

        final routine = await (db.select(db.routines)
              ..where((t) => t.id.equals(newRoutineId)))
            .getSingle();
        expect(routine.name, 'Upper Superset (Copie)');
        expect(routine.notes, 'Séance intense');

        final routineExercises = await (db.select(db.routineExercises)
              ..where((t) => t.routineId.equals(newRoutineId))
              ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
            .get();

        expect(routineExercises.length, 3);

        // Exercice 0 : 3 séries effectives (échauffement exclu), reps 8..10, superset ss-1
        expect(routineExercises[0].exerciseId, ex.benchId);
        expect(routineExercises[0].sortOrder, 0);
        expect(routineExercises[0].supersetGroupId, 'ss-1');
        expect(routineExercises[0].targetSets, 3);
        expect(routineExercises[0].targetRepsMin, 8);
        expect(routineExercises[0].targetRepsMax, 10);

        // Exercice 1 : 3 séries effectives, reps 10..10, superset ss-1
        expect(routineExercises[1].exerciseId, ex.rowId);
        expect(routineExercises[1].sortOrder, 1);
        expect(routineExercises[1].supersetGroupId, 'ss-1');
        expect(routineExercises[1].targetSets, 3);
        expect(routineExercises[1].targetRepsMin, 10);
        expect(routineExercises[1].targetRepsMax, 10);

        // Exercice 2 : 2 séries effectives, reps 5..5, sans superset
        expect(routineExercises[2].exerciseId, ex.squatId);
        expect(routineExercises[2].sortOrder, 2);
        expect(routineExercises[2].supersetGroupId, isNull);
        expect(routineExercises[2].targetSets, 2);
        expect(routineExercises[2].targetRepsMin, 5);
        expect(routineExercises[2].targetRepsMax, 5);
      },
    );
  });

  group('ProfileCalendarScreen (widget)', () {
    testWidgets(
      'affiche le calendrier, ouvre le détail d’un jour actif et duplique la séance en routine',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final ex = await _getSampleExercises(db);
        final now = DateTime.now();
        final workoutDate = DateTime(now.year, now.month, 5, 18, 30);

        final workoutId = await db.into(db.workouts).insert(
              WorkoutsCompanion.insert(
                name: 'Push Force',
                startedAt: workoutDate,
                completedAt: Value(workoutDate.add(const Duration(minutes: 50))),
                durationSeconds: const Value(3000),
              ),
            );
        await db.into(db.workoutSets).insert(
              WorkoutSetsCompanion.insert(
                workoutId: workoutId,
                exerciseId: ex.benchId,
                exerciseOrder: const Value(0),
                supersetGroupId: const Value('ss-A'),
                setOrder: 0,
                weightKg: const Value(82.5),
                reps: const Value(8),
                isCompleted: const Value(true),
                isPr: const Value(true),
              ),
            );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: MaterialApp(
              theme: FonteTheme.dark(),
              home: const Scaffold(
                body: ProfileCalendarScreen(
                  preferencesSection: Text('Slot préférences test'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Profil & Données'), findsOneWidget);
        expect(find.text('1 séance ce mois-ci'), findsOneWidget);
        expect(find.text('100 % sur votre appareil'), findsOneWidget);
        expect(
          find.text('1 séance enregistrée · 0 octet transmis'),
          findsOneWidget,
        );
        expect(find.text('Slot préférences test'), findsOneWidget);

        // Tap sur le jour actif 5 -> ouverture de la modale de détail
        await tester.tap(find.byKey(const Key('calendar_active_day_5')));
        await tester.pumpAndSettle();

        expect(find.text('Push Force'), findsOneWidget);
        expect(find.text('SUPERSET'), findsOneWidget);
        expect(find.text('PR'), findsOneWidget);
        expect(find.text('Dupliquer en routine'), findsOneWidget);

        // Tap sur le CTA « Dupliquer en routine »
        await tester.tap(
          find.byKey(const Key('duplicate_workout_as_routine_button')),
        );
        await tester.pumpAndSettle();

        // Vérification du SnackBar de confirmation et de la persistance Drift
        expect(
          find.text('Routine « Push Force (Copie) » créée localement.'),
          findsOneWidget,
        );

        final routines = await db.select(db.routines).get();
        expect(routines.length, 1);
        expect(routines.first.name, 'Push Force (Copie)');

        final routineEx = await db.select(db.routineExercises).get();
        expect(routineEx.length, 1);
        expect(routineEx.first.supersetGroupId, 'ss-A');
      },
    );
  });
}
