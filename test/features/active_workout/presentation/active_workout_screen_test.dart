import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fonte/core/database/app_database.dart';
import 'package:fonte/core/database/database_provider.dart';
import 'package:fonte/core/theme/fonte_theme.dart';
import 'package:fonte/features/active_workout/presentation/active_workout_screen.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('ActiveWorkoutScreen (Écran 02 — Séance en cours)', () {
    testWidgets('affiche l’état vide lorsqu’aucune séance n’est active', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: FonteTheme.dark(),
            home: const ActiveWorkoutScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Aucune séance en cours'), findsOneWidget);
      expect(find.text('Démarrer une séance libre'), findsOneWidget);
    });

    testWidgets('affiche la séance active, le minuteur de repos, valide une série (PR) et ajoute une série', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final bench = await (db.select(db.exercises)
            ..where((t) => t.slug.equals('developpe-couche-barre')))
          .getSingle();

      // Historique précédent (80 × 8) pour la colonne Précédent et la détection PR
      final pastStart = DateTime.now().subtract(const Duration(days: 3));
      final pastWorkoutId = await db.into(db.workouts).insert(
            WorkoutsCompanion.insert(
              name: 'Push A',
              startedAt: pastStart,
              completedAt: Value(pastStart.add(const Duration(minutes: 45))),
            ),
          );
      await db.into(db.workoutSets).insert(
            WorkoutSetsCompanion.insert(
              workoutId: pastWorkoutId,
              exerciseId: bench.id,
              setOrder: 0,
              weightKg: const Value(80.0),
              reps: const Value(8),
              isCompleted: const Value(true),
            ),
          );

      // Séance active en cours avec minuteur de repos actif et 1 série prête à valider (82,5 × 8)
      final now = DateTime.now();
      final activeWorkoutId = await db.into(db.workouts).insert(
            WorkoutsCompanion.insert(
              name: 'Push A — Force',
              startedAt: now.subtract(const Duration(minutes: 12)),
              restTimerEndAt: Value(now.add(const Duration(seconds: 75))),
              restTimerDurationSeconds: const Value(90),
            ),
          );
      await db.into(db.workoutSets).insert(
            WorkoutSetsCompanion.insert(
              workoutId: activeWorkoutId,
              exerciseId: bench.id,
              setOrder: 0,
              weightKg: const Value(82.5),
              reps: const Value(8),
              isCompleted: const Value(false),
            ),
          );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: FonteTheme.dark(),
            home: const ActiveWorkoutScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Push A — Force'), findsOneWidget);
      expect(find.text('Terminer'), findsOneWidget);
      expect(find.textContaining('Repos ·'), findsOneWidget);
      expect(find.text('-15s'), findsOneWidget);
      expect(find.text('+15s'), findsOneWidget);
      expect(find.text('Passer'), findsOneWidget);
      expect(find.text('Développé couché barre'), findsOneWidget);
      expect(find.text('80 × 8'), findsOneWidget);
      expect(find.text('+ Ajouter une série'), findsOneWidget);
      expect(find.text('+ Ajouter un exercice'), findsOneWidget);

      // Validation de la série 1 (82,5 × 8 > 80 × 8) -> badge PR immédiat + persistance Drift
      await tester.tap(find.byIcon(Icons.check).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('PR'), findsOneWidget);

      // Ajout d'une nouvelle série via le bouton dédié
      await tester.tap(find.text('+ Ajouter une série'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      final setsInDb = await (db.select(db.workoutSets)
            ..where((t) => t.workoutId.equals(activeWorkoutId)))
          .get();
      expect(setsInDb.length, 2);
      expect(setsInDb.first.isCompleted, isTrue);
      expect(setsInDb.first.isPr, isTrue);

      // Passer le minuteur de repos -> le bandeau disparaît immédiatement
      await tester.tap(find.text('Passer'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('Repos ·'), findsNothing);
    });
  });
}
