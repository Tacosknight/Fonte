import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fonte/core/database/app_database.dart';
import 'package:fonte/core/database/database_provider.dart';
import 'package:fonte/core/theme/fonte_theme.dart';
import 'package:fonte/features/routines/application/routines_home_provider.dart';
import 'package:fonte/features/routines/presentation/routines_home_screen.dart';
import 'package:fonte/main.dart';
import 'package:material_ui/material_ui.dart';

class _AlwaysLoadingRoutinesNotifier extends RoutinesHomeNotifier {
  @override
  Future<RoutinesHomeData> build() => Completer<RoutinesHomeData>().future;
}

void main() {
  group('RoutinesHomeScreen (Écran 01 — Accueil & Routines)', () {
    testWidgets('affiche l’état vide fidèle à Stitch lorsque aucune routine n’existe', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: const FonteApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Fonte'), findsOneWidget);
      expect(find.text('100% Local · Hors ligne'), findsOneWidget);
      expect(find.text('0 / 4'), findsOneWidget);
      expect(find.text('0,0\u00A0t'), findsOneWidget);
      expect(find.text('0\u00A0sem.'), findsOneWidget);
      expect(find.text('Démarrer une séance libre'), findsOneWidget);
      expect(find.text('Mes routines (Illimité)'), findsOneWidget);
      expect(
        find.text(
          'Aucune routine créée — Créez vos programmes sans aucune limite',
        ),
        findsOneWidget,
      );
      expect(find.text('Créer une routine'), findsOneWidget);
      expect(find.text('Importer depuis Strong / Hevy'), findsOneWidget);
    });

    testWidgets('affiche l’état de chargement sans erreur', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            routinesHomeProvider.overrideWith(_AlwaysLoadingRoutinesNotifier.new),
          ],
          child: MaterialApp(
            theme: FonteTheme.dark(),
            home: const Scaffold(body: RoutinesHomeScreen()),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Fonte'), findsOneWidget);
      expect(find.text('Mes routines (Illimité)'), findsOneWidget);
    });

    testWidgets('affiche les routines locales et lance une séance libre', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final bench = await (db.select(db.exercises)
            ..where((t) => t.slug.equals('developpe-couche-barre')))
          .getSingle();
      final routineId = await db.into(db.routines).insert(
            RoutinesCompanion.insert(name: 'Push A — Force'),
          );
      await db.into(db.routineExercises).insert(
            RoutineExercisesCompanion.insert(
              routineId: routineId,
              exerciseId: bench.id,
              sortOrder: 0,
            ),
          );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: const FonteApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Push A — Force'), findsOneWidget);
      expect(find.text('Développé couché barre · 1 exo'), findsOneWidget);

      // Lancement d'une séance libre -> navigation vers ActiveWorkoutScreen
      await tester.tap(find.text('Démarrer une séance libre'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Séance libre'), findsOneWidget);
      expect(find.text('Terminer'), findsOneWidget);
    });
  });
}
