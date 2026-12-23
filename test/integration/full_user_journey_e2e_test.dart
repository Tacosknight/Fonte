import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fonte/core/database/app_database.dart';
import 'package:fonte/core/database/database_provider.dart';
import 'package:fonte/core/math/strength_math.dart';
import 'package:fonte/core/services/rest_timer_notification_service.dart';
import 'package:fonte/core/services/wakelock_service.dart';
import 'package:fonte/features/analytics/data/analytics_repository.dart';
import 'package:fonte/features/analytics/domain/analytics_models.dart';
import 'package:fonte/features/backup_migration/data/csv_migration_service.dart';
import 'package:fonte/features/backup_migration/data/local_backup_service.dart';
import 'package:fonte/main.dart';
import 'package:material_ui/material_ui.dart';

class _NoOpNotificationService implements RestTimerNotificationService {
  @override
  Future<void> initialize() async {}

  @override
  Future<void> scheduleRestEnd({
    required DateTime targetEndAt,
    required String workoutName,
  }) async {}

  @override
  Future<void> cancelRestEnd() async {}
}

class _NoOpWakelockService implements WakelockService {
  @override
  Future<void> setEnabled(bool enabled) async {}
}

void main() {
  testWidgets(
    'Parcours utilisateur complet : Import Strong CSV → Routine Push → 3 séries + PR → Calculateur disques → Clôture → Graphique 1RM → Export JSON',
    (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      // 1. IMPORT D'UN HISTORIQUE STRONG CSV (4 séances, Bench max = 85 kg × 8)
      final strongCsv =
          File('test/fixtures/strong_export.csv').readAsStringSync();
      final csvService = CsvMigrationService(db);
      final importResult = await csvService.importCsv(strongCsv);
      expect(importResult.sourceFormat, CsvSourceFormat.strong);
      expect(importResult.workoutsImported, 4);

      final bench = await (db.select(db.exercises)
            ..where((t) => t.slug.equals('developpe-couche-barre')))
          .getSingle();

      // Prépare la routine « Push A — Force » (3 séries cibles de Développé couché)
      final routineId = await db.into(db.routines).insert(
            RoutinesCompanion.insert(name: 'Push A — Force'),
          );
      await db.into(db.routineExercises).insert(
            RoutineExercisesCompanion.insert(
              routineId: routineId,
              exerciseId: bench.id,
              sortOrder: 0,
              targetSets: const Value(3),
              targetRepsMin: const Value(8),
              targetRepsMax: const Value(8),
            ),
          );

      // Lance l'application complète dans un viewport mobile standard
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            restTimerNotificationServiceProvider
                .overrideWithValue(_NoOpNotificationService()),
            wakelockServiceProvider.overrideWithValue(_NoOpWakelockService()),
          ],
          child: const FonteApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // 2. DÉMARRAGE DE LA ROUTINE PUSH DEPUIS L'ACCUEIL
      expect(find.text('Push A — Force'), findsOneWidget);
      await tester.tap(find.text('Push A — Force'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Terminer'), findsOneWidget);
      expect(find.text('Développé couché barre'), findsOneWidget);

      // 3. SAISIE & VALIDATION DE 3 SÉRIES (80×8, 85×8, puis 90×8 => NOUVEAU PR !)
      final textFields = find.byType(TextField);
      // 3 lignes × 2 champs (Kg, Reps) = 6 TextFields
      expect(textFields, findsNWidgets(6));

      // Série 1 : 80 kg × 8
      await tester.enterText(textFields.at(0), '80');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.check).at(0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));

      // Série 2 : 85 kg × 8 (égalité avec l'historique Strong, pas encore PR)
      await tester.enterText(textFields.at(2), '85');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.check).at(1));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));

      // Série 3 : 90 kg × 8 (> 85 × 8 => PR de charge, volume et 1RM !)
      await tester.enterText(textFields.at(4), '90');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.check).at(2));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('PR'), findsOneWidget);

      // 4. OUVERTURE DU CALCULATEUR DE DISQUES DEPUIS LA SÉANCE ACTIVE
      await tester.tap(find.byTooltip('Calculateur de disques'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Calculateur de disques'), findsOneWidget);
      expect(find.text('90\u00A0kg'), findsOneWidget);
      expect(find.textContaining('Par côté :'), findsOneWidget);
      expect(find.text('Série d’échauffement suggérée'), findsOneWidget);
      expect(find.textContaining('50\u00A0%'), findsOneWidget);
      expect(find.textContaining('70\u00A0%'), findsOneWidget);
      expect(find.textContaining('85\u00A0%'), findsOneWidget);
      expect(find.textContaining('lb'), findsOneWidget);

      // Fermeture du calculateur de disques
      await tester.tap(find.byTooltip('Fermer le calculateur'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // 5. CLÔTURE DE LA SÉANCE
      await tester.tap(find.text('Terminer'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Fonte'), findsOneWidget);

      // 6. VÉRIFICATION DE LA MISE À JOUR DU GRAPHIQUE 1RM (ANALYTICS + ONGLET PROGRÈS)
      final analytics = AnalyticsRepository(db);
      final progression = await analytics.getOneRmProgression(
        exerciseId: bench.id,
        range: AnalyticsTimeRange.all,
        formula: OneRmFormula.epley,
      );
      // 4 séances Strong + 1 séance Push A clôturée = 5 points 1RM
      expect(progression.length, 5);
      expect(progression.last.bestSetWeightKg, 90.0);
      expect(progression.last.bestSetReps, 8);
      // 1RM Epley : 90 * (1 + 8/30) = 114,0 kg
      expect(progression.last.estimatedOneRmKg, closeTo(114.0, 1e-4));

      // Vérifie également l'onglet Progrès > Force dans l'UI
      await tester.tap(find.text('Progrès'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Force'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Progrès'), findsWidgets);

      // 7. EXPORT JSON HORODATÉ COMPLET & VÉRIFICATION D'INTÉGRITÉ
      final backupService = LocalBackupService(db);
      final jsonBackup = await backupService.exportToJson(
        exportedAt: DateTime.utc(2026, 12, 22, 12, 0),
      );
      final parsed = jsonDecode(jsonBackup) as Map<String, dynamic>;
      expect(parsed['app'], 'Fonte');

      final data = parsed['data'] as Map<String, dynamic>;
      final exportedWorkouts = data['workouts'] as List<dynamic>;
      final exportedSets = data['workout_sets'] as List<dynamic>;
      expect(exportedWorkouts.length, 5);
      expect(
        exportedSets.any(
          (s) =>
              (s as Map<String, dynamic>)['weightKg'] == 90.0 &&
              s['reps'] == 8 &&
              s['isPr'] == true,
        ),
        isTrue,
      );
    },
  );
}
