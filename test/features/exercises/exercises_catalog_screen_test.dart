import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fonte/core/database/app_database.dart';
import 'package:fonte/core/database/database_provider.dart';
import 'package:fonte/core/database/enums.dart';
import 'package:fonte/core/theme/fonte_theme.dart';
import 'package:fonte/features/exercises/presentation/exercises_catalog_screen.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('ExercisesCatalogScreen (Exercices & Aucun résultat)', () {
    testWidgets('affiche le catalogue, le 1RM estimé et filtre par muscle/matériel/recherche', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final bench = await (db.select(db.exercises)
            ..where((t) => t.slug.equals('developpe-couche-barre')))
          .getSingle();

      // Ajoute une séance terminée pour vérifier le calcul du 1RM affiché (80 × 10 => 107 kg Epley).
      final workoutId = await db.into(db.workouts).insert(
            WorkoutsCompanion.insert(
              name: 'Push A',
              startedAt: DateTime.utc(2026, 12, 20),
              completedAt: Value(DateTime.utc(2026, 12, 20, 1)),
            ),
          );
      await db.into(db.workoutSets).insert(
            WorkoutSetsCompanion.insert(
              workoutId: workoutId,
              exerciseId: bench.id,
              setOrder: 0,
              setType: const Value(WorkoutSetType.normal),
              weightKg: const Value(80.0),
              reps: const Value(10),
              isCompleted: const Value(true),
            ),
          );

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: FonteTheme.dark(),
            home: const Scaffold(body: ExercisesCatalogScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Exercices'), findsOneWidget);
      expect(find.text('+ Créer'), findsOneWidget);
      expect(find.text('Rechercher un exercice (120 locaux)...'), findsOneWidget);
      expect(find.text('Développé couché barre'), findsOneWidget);
      expect(find.text('1RM : 107\u00A0kg'), findsOneWidget);

      // Filtrage par muscle (Pectoraux) puis matériel (Barre)
      await tester.tap(find.text('Pectoraux'));
      await tester.pumpAndSettle();
      expect(find.text('Développé couché barre'), findsOneWidget);
      expect(find.text('Squat arrière barre'), findsNothing);

      await tester.tap(find.text('Barre'));
      await tester.pumpAndSettle();
      expect(find.text('Développé couché barre'), findsOneWidget);
      expect(find.text('Pompes classiques'), findsNothing);

      // Recherche insensible aux accents
      await tester.enterText(find.byType(TextField), 'incline');
      await tester.pumpAndSettle();
      expect(find.text('Développé incliné barre'), findsOneWidget);
      expect(find.text('Développé couché barre'), findsNothing);
    });

    testWidgets('affiche l’état Aucun résultat et crée un exercice personnalisé persistant dans Drift', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: FonteTheme.dark(),
            home: const Scaffold(body: ExercisesCatalogScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Requête sans résultat
      await tester.enterText(find.byType(TextField), 'Zercher Jefferson');
      await tester.pumpAndSettle();

      expect(
        find.text('Aucun exercice trouvé pour cette recherche'),
        findsOneWidget,
      );
      expect(find.text('Créer cet exercice personnalisé'), findsOneWidget);

      // Ouvre la modale pré-remplie et valide la création
      await tester.tap(find.text('Créer cet exercice personnalisé'));
      await tester.pumpAndSettle();

      expect(find.text('Nouvel exercice'), findsOneWidget);
      expect(find.text('Zercher Jefferson'), findsWidgets);

      await tester.tap(find.text('Créer l’exercice'));
      await tester.pumpAndSettle();

      // L'exercice nouvellement créé apparaît immédiatement avec son badge « Perso »
      expect(find.text('Zercher Jefferson'), findsWidgets);
      expect(find.text('Perso'), findsOneWidget);

      // Vérifie la persistance effective en base SQLite Drift
      final allExercises = await db.select(db.exercises).get();
      expect(allExercises.length, 121);
      final custom = allExercises.firstWhere((e) => e.isCustom);
      expect(custom.name, 'Zercher Jefferson');
      expect(custom.slug, 'zercher-jefferson');
    });
  });
}
