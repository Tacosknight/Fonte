import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fonte/core/database/app_database.dart';
import 'package:fonte/core/database/database_provider.dart';
import 'package:fonte/core/database/enums.dart';
import 'package:fonte/core/theme/fonte_theme.dart';
import 'package:fonte/features/analytics/application/body_metrics_provider.dart';
import 'package:fonte/features/analytics/presentation/body_tracking_screen.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('BodyMetricsNotifier — CRUD local & ordre chronologique', () {
    test(
      'ajoute, trie chronologiquement (recordedAt ASC) et supprime des mesures dans Drift',
      () async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final container = ProviderContainer(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
        );
        addTearDown(container.dispose);

        final initial = await container.read(bodyMetricsProvider.future);
        expect(initial, isEmpty);

        final notifier = container.read(bodyMetricsProvider.notifier);

        // Insertion hors ordre chronologique
        final idLatest = await notifier.addMetric(
          bodyWeightKg: 78.4,
          bodyFatPercent: 14.0,
          notes: 'Tour de taille : 79 cm',
          recordedAt: DateTime(2026, 12, 15, 8, 0),
        );
        final idEarliest = await notifier.addMetric(
          bodyWeightKg: 79.6,
          bodyFatPercent: 15.1,
          notes: 'Tour de taille : 81 cm',
          recordedAt: DateTime(2026, 12, 1, 8, 0),
        );

        final list = container.read(bodyMetricsProvider).requireValue;
        expect(list.length, 2);
        expect(list[0].id, idEarliest);
        expect(list[0].bodyWeightKg, 79.6);
        expect(list[1].id, idLatest);
        expect(list[1].bodyWeightKg, 78.4);

        // Validation des entrées invalides
        await expectLater(
          () => notifier.addMetric(bodyWeightKg: null, notes: '   '),
          throwsArgumentError,
        );
        await expectLater(
          () => notifier.addMetric(bodyWeightKg: -5),
          throwsArgumentError,
        );
        await expectLater(
          () => notifier.addMetric(bodyWeightKg: 75, bodyFatPercent: 120),
          throwsArgumentError,
        );

        // Suppression
        await notifier.deleteMetric(idEarliest);
        final afterDelete = container.read(bodyMetricsProvider).requireValue;
        expect(afterDelete.length, 1);
        expect(afterDelete.first.id, idLatest);
      },
    );
  });

  group('BodyTrackingScreen (Progrès — Force | Muscles | Corps)', () {
    testWidgets(
      'saisit poids et mensurations dans Corps, persiste dans Drift, trace la courbe et bascule entre les onglets',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: MaterialApp(
              theme: FonteTheme.dark(),
              home: const Scaffold(
                body: BodyTrackingScreen(initialTab: ProgressTab.corps),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Progrès'), findsOneWidget);
        expect(find.text('Force'), findsOneWidget);
        expect(find.text('Muscles'), findsOneWidget);
        expect(find.text('Corps'), findsOneWidget);

        // État vide de la courbe (< 2 pesées)
        expect(find.byKey(const Key('body_weight_trend_chart')), findsNothing);
        expect(
          find.text(
            'Enregistrez au moins 2 pesées pour afficher votre courbe de tendance locale.',
          ),
          findsOneWidget,
        );

        // 1re mesure : 78,5 kg + 14,5 % + mensurations
        await tester.enterText(
          find.byKey(const Key('body_weight_input')),
          '78,5',
        );
        await tester.enterText(
          find.byKey(const Key('body_fat_input')),
          '14,5',
        );
        await tester.enterText(
          find.byKey(const Key('body_notes_input')),
          'Tour de taille : 79 cm, Bras : 39 cm',
        );
        await tester.ensureVisible(
          find.byKey(const Key('save_body_metric_button')),
        );
        await tester.tap(find.byKey(const Key('save_body_metric_button')));
        await tester.pumpAndSettle();

        // Vérification en base et dans l'historique
        var rows = await db.select(db.bodyMetrics).get();
        expect(rows.length, 1);
        expect(rows.first.bodyWeightKg, 78.5);
        expect(rows.first.bodyFatPercent, 14.5);
        expect(rows.first.notes, 'Tour de taille : 79 cm, Bras : 39 cm');
        expect(
          find.text('Tour de taille : 79 cm, Bras : 39 cm'),
          findsOneWidget,
        );
        // Toujours < 2 pesées -> pas encore de courbe
        expect(find.byKey(const Key('body_weight_trend_chart')), findsNothing);

        // 2e mesure : 79,2 kg -> active la courbe de tendance
        await tester.enterText(
          find.byKey(const Key('body_weight_input')),
          '79,2',
        );
        await tester.ensureVisible(
          find.byKey(const Key('save_body_metric_button')),
        );
        await tester.tap(find.byKey(const Key('save_body_metric_button')));
        await tester.pumpAndSettle();

        rows = await db.select(db.bodyMetrics).get();
        expect(rows.length, 2);
        expect(
          find.byKey(const Key('body_weight_trend_chart')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('body_latest_weight_value')),
          findsOneWidget,
        );
        expect(find.text('+0,7\u00A0kg'), findsOneWidget);

        // Bascule vers Force puis Muscles sans erreur
        await tester.ensureVisible(
          find.byKey(const Key('progress_tab_force')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('progress_tab_force')));
        await tester.pumpAndSettle();
        expect(
          find.text(
            'Complétez 2 séances sur un exercice pour voir apparaître votre courbe de progression locale.',
          ),
          findsOneWidget,
        );

        await tester.ensureVisible(
          find.byKey(const Key('progress_tab_muscles')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('progress_tab_muscles')));
        await tester.pumpAndSettle();
        expect(
          find.text('Séries effectives (7 derniers jours)'),
          findsOneWidget,
        );

        // Retour sur Corps et suppression d'une entrée
        await tester.ensureVisible(
          find.byKey(const Key('progress_tab_corps')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('progress_tab_corps')));
        await tester.pumpAndSettle();

        final deleteKey = Key('delete_body_metric_${rows.first.id}');
        await tester.ensureVisible(find.byKey(deleteKey));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(deleteKey));
        await tester.pumpAndSettle();

        final remaining = await db.select(db.bodyMetrics).get();
        expect(remaining.length, 1);
      },
    );

    testWidgets(
      'affiche la courbe 1RM par exercice dans Force (onglet par défaut) et permet de changer d’exercice et de période',
      (tester) async {
        final db = AppDatabase(NativeDatabase.memory());
        addTearDown(db.close);

        final exercises = await db.select(db.exercises).get();
        final bench = exercises.first;
        final squat = exercises[1];

        final now = DateTime.now();
        final w1 = await db.into(db.workouts).insert(
              WorkoutsCompanion.insert(
                name: 'Push 1',
                startedAt: now.subtract(const Duration(days: 14)),
                completedAt: Value(now.subtract(const Duration(days: 14))),
              ),
            );
        final w2 = await db.into(db.workouts).insert(
              WorkoutsCompanion.insert(
                name: 'Push 2',
                startedAt: now.subtract(const Duration(days: 3)),
                completedAt: Value(now.subtract(const Duration(days: 3))),
              ),
            );

        // Exercice 1 : 2 séances -> courbe tracée
        await db.into(db.workoutSets).insert(
              WorkoutSetsCompanion.insert(
                workoutId: w1,
                exerciseId: bench.id,
                setOrder: 1,
                weightKg: const Value(80),
                reps: const Value(5),
                isCompleted: const Value(true),
                setType: const Value(WorkoutSetType.normal),
              ),
            );
        await db.into(db.workoutSets).insert(
              WorkoutSetsCompanion.insert(
                workoutId: w2,
                exerciseId: bench.id,
                setOrder: 1,
                weightKg: const Value(90),
                reps: const Value(5),
                isCompleted: const Value(true),
                setType: const Value(WorkoutSetType.normal),
                isPr: const Value(true),
              ),
            );

        // Exercice 2 : 1 seule séance -> état point unique
        await db.into(db.workoutSets).insert(
              WorkoutSetsCompanion.insert(
                workoutId: w2,
                exerciseId: squat.id,
                setOrder: 1,
                weightKg: const Value(100),
                reps: const Value(5),
                isCompleted: const Value(true),
                setType: const Value(WorkoutSetType.normal),
              ),
            );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [appDatabaseProvider.overrideWithValue(db)],
            child: MaterialApp(
              theme: FonteTheme.dark(),
              home: const Scaffold(
                body: BodyTrackingScreen(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Onglet Force ouvert par défaut avec carte + courbe 1RM
        expect(find.byKey(const Key('one_rm_progression_card')), findsOneWidget);
        expect(find.byKey(const Key('one_rm_trend_chart')), findsOneWidget);

        // Filtre 7J : plus qu'une seule séance dans la fenêtre
        await tester.tap(find.byKey(const Key('one_rm_range_days7')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('one_rm_trend_chart')), findsNothing);
        expect(
          find.text(
            'Complétez une deuxième séance sur cet exercice pour tracer la courbe.',
          ),
          findsOneWidget,
        );

        // Retour sur 3M : la courbe réapparaît
        await tester.tap(find.byKey(const Key('one_rm_range_months3')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('one_rm_trend_chart')), findsOneWidget);

        // Changement d'exercice vers celui à 1 seule séance
        await tester.tap(find.byKey(const Key('one_rm_exercise_selector')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(squat.name).last);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('one_rm_trend_chart')), findsNothing);
        expect(
          find.text(
            'Complétez une deuxième séance sur cet exercice pour tracer la courbe.',
          ),
          findsOneWidget,
        );
      },
    );
  });
}
