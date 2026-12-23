import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fonte/core/database/app_database.dart';
import 'package:fonte/core/database/database_provider.dart';
import 'package:fonte/core/theme/fonte_theme.dart';
import 'package:fonte/features/routines/data/routine_editor_repository.dart';
import 'package:fonte/features/routines/domain/routine_editor_models.dart';
import 'package:fonte/features/routines/presentation/routine_editor_screen.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('RoutineDraftHelper (logique pure)', () {
    late AppDatabase db;
    late List<Exercise> sampleExercises;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      sampleExercises = await (db.select(db.exercises)..limit(4)).get();
    });

    tearDown(() async {
      await db.close();
    });

    test('linkInSuperset rend deux exercices contigus et buildBlocks les regroupe', () {
      final initial = <RoutineDraftExercise>[
        RoutineDraftExercise(tempId: 1, exercise: sampleExercises[0], targetSets: 4),
        RoutineDraftExercise(tempId: 2, exercise: sampleExercises[1], targetSets: 3),
        RoutineDraftExercise(tempId: 3, exercise: sampleExercises[2], targetSets: 3),
        RoutineDraftExercise(tempId: 4, exercise: sampleExercises[3], targetSets: 4),
      ];

      // Lie l'exercice 1 (index 1) et l'exercice 3 (index 3) non contigus
      final linked = RoutineDraftHelper.linkInSuperset(
        initial,
        firstIndex: 1,
        secondIndex: 3,
        groupId: 'ss-1',
      );

      expect(linked[1].exercise.id, sampleExercises[1].id);
      expect(linked[2].exercise.id, sampleExercises[3].id);
      expect(linked[1].supersetGroupId, 'ss-1');
      expect(linked[2].supersetGroupId, 'ss-1');

      final blocks = RoutineDraftHelper.buildBlocks(linked);
      expect(blocks.length, 3);
      expect(blocks[0].isSuperset, isFalse);
      expect(blocks[1].isSuperset, isTrue);
      expect(blocks[1].items.length, 2);
      expect(blocks[2].isSuperset, isFalse);

      // Dissocier un membre dissout le superset orphelin
      final unlinked = RoutineDraftHelper.unlinkFromSuperset(linked, index: 1);
      expect(unlinked[1].supersetGroupId, isNull);
      expect(unlinked[2].supersetGroupId, isNull);

      expect(RoutineDraftHelper.totalTargetSets(linked), 14);
      expect(RoutineDraftHelper.estimateDurationMinutes(linked), greaterThan(0));
    });

    test('moveItem réordonne les éléments proprement', () {
      final initial = <RoutineDraftExercise>[
        RoutineDraftExercise(tempId: 1, exercise: sampleExercises[0]),
        RoutineDraftExercise(tempId: 2, exercise: sampleExercises[1]),
        RoutineDraftExercise(tempId: 3, exercise: sampleExercises[2]),
      ];

      final moved = RoutineDraftHelper.moveItem(initial, oldIndex: 2, newIndex: 0);
      expect(moved[0].tempId, 3);
      expect(moved[1].tempId, 1);
      expect(moved[2].tempId, 2);
    });
  });

  group('RoutineEditorRepository (Drift) & RoutineEditorScreen (widget)', () {
    test('sauvegarde, recharge et supprime une routine avec superset', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final exs = await (db.select(db.exercises)..limit(3)).get();
      final repo = RoutineEditorRepository(db);

      final createdId = await repo.saveDraft(
        name: 'Pull B — Dos & Bras',
        notes: 'Focus tempo contrôlé',
        items: <RoutineDraftExercise>[
          RoutineDraftExercise(
            tempId: 1,
            exercise: exs[0],
            targetSets: 4,
            targetRepsMin: 6,
            targetRepsMax: 8,
            restSeconds: 150,
          ),
          RoutineDraftExercise(
            tempId: 2,
            exercise: exs[1],
            supersetGroupId: 'ss-alpha',
            targetSets: 3,
            targetRepsMin: 10,
            targetRepsMax: 12,
            restSeconds: 0,
          ),
          RoutineDraftExercise(
            tempId: 3,
            exercise: exs[2],
            supersetGroupId: 'ss-alpha',
            targetSets: 3,
            targetRepsMin: 12,
            targetRepsMax: 15,
            restSeconds: 90,
          ),
        ],
      );

      final loaded = await repo.loadDraft(createdId);
      expect(loaded, isNotNull);
      expect(loaded!.routine.name, 'Pull B — Dos & Bras');
      expect(loaded.items.length, 3);
      expect(loaded.items[1].supersetGroupId, 'ss-alpha');
      expect(loaded.items[2].supersetGroupId, 'ss-alpha');
      expect(loaded.items[0].restSeconds, 150);

      await repo.deleteRoutine(createdId);
      expect(await repo.loadDraft(createdId), isNull);
    });

    testWidgets('affiche l’éditeur avec accolade SUPERSET, ajoute un exercice et enregistre dans Drift', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final tractions = await (db.select(db.exercises)
            ..where((t) => t.slug.equals('tractions-lestees')))
          .getSingle();
      final curl = await (db.select(db.exercises)
            ..where((t) => t.slug.equals('curl-barre-ez')))
          .getSingle();
      final oiseau = await (db.select(db.exercises)
            ..where((t) => t.slug.equals('oiseau-halteres')))
          .getSingle();

      final routineId = await db.into(db.routines).insert(
            RoutinesCompanion.insert(
              name: 'Pull B — Dos & Bras',
              notes: const Value('Focus tempo contrôlé sur les tirages'),
            ),
          );
      await db.batch((batch) {
        batch.insertAll(db.routineExercises, <RoutineExercisesCompanion>[
          RoutineExercisesCompanion.insert(
            routineId: routineId,
            exerciseId: tractions.id,
            sortOrder: 0,
            targetSets: const Value(4),
            targetRepsMin: const Value(6),
            targetRepsMax: const Value(8),
            restSeconds: const Value(150),
          ),
          RoutineExercisesCompanion.insert(
            routineId: routineId,
            exerciseId: curl.id,
            sortOrder: 1,
            supersetGroupId: const Value('ss-1'),
            targetSets: const Value(3),
            targetRepsMin: const Value(10),
            targetRepsMax: const Value(12),
            restSeconds: const Value(0),
          ),
          RoutineExercisesCompanion.insert(
            routineId: routineId,
            exerciseId: oiseau.id,
            sortOrder: 2,
            supersetGroupId: const Value('ss-1'),
            targetSets: const Value(3),
            targetRepsMin: const Value(12),
            targetRepsMax: const Value(15),
            restSeconds: const Value(90),
          ),
        ]);
      });

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: FonteTheme.dark(),
            home: RoutineEditorScreen(routineId: routineId),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Éditer la routine'), findsOneWidget);
      expect(find.text('Tractions lestées'), findsOneWidget);
      expect(find.text('Curl barre EZ'), findsOneWidget);
      expect(find.text('Oiseau haltères'), findsOneWidget);
      expect(find.text('SUPERSET'), findsOneWidget);
      expect(find.text('4 séries'), findsOneWidget);
      expect(find.text('6-8 reps'), findsOneWidget);
      expect(find.text('Repos 02:30'), findsOneWidget);
      expect(find.text('Repos 00:00'), findsOneWidget);

      // Enregistrement depuis le bouton primaire du bas
      await tester.tap(find.text('Enregistrer la routine'));
      await tester.pumpAndSettle();

      final savedRoutine = await (db.select(db.routines)
            ..where((t) => t.id.equals(routineId)))
          .getSingle();
      expect(savedRoutine.name, 'Pull B — Dos & Bras');
    });
  });
}
