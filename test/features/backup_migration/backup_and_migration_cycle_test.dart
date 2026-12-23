import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fonte/core/database/app_database.dart';
import 'package:fonte/core/math/strength_math.dart';
import 'package:fonte/features/analytics/data/analytics_repository.dart';
import 'package:fonte/features/analytics/domain/analytics_models.dart';
import 'package:fonte/features/backup_migration/data/csv_migration_service.dart';
import 'package:fonte/features/backup_migration/data/local_backup_service.dart';

void main() {
  group('Cycle complet : Import Strong & Hevy → Analytics → Export JSON → Restauration', () {
    late AppDatabase sourceDb;
    late AppDatabase restoredDb;

    setUp(() {
      sourceDb = AppDatabase(NativeDatabase.memory());
      restoredDb = AppDatabase(NativeDatabase.memory());
    });

    tearDown(() async {
      await sourceDb.close();
      await restoredDb.close();
    });

    test('exécute le cycle complet sans aucune perte ni divergence analytique', () async {
      final csvService = CsvMigrationService(sourceDb);
      final analyticsBefore = AnalyticsRepository(sourceDb);
      final backupService = LocalBackupService(sourceDb);

      final strongCsv = await File('test/fixtures/strong_export.csv').readAsString();
      final hevyCsv = await File('test/fixtures/hevy_export.csv').readAsString();

      // 1. IMPORT STRONG
      final strongResult = await csvService.importCsv(strongCsv);
      expect(strongResult.sourceFormat, CsvSourceFormat.strong);
      expect(strongResult.workoutsImported, 4);
      expect(strongResult.setsImported, 13);
      expect(strongResult.skippedRows, 0);
      expect(
        strongResult.createdCustomExercises,
        contains('Zercher Jefferson Curl'),
      );

      // 2. IMPORT HEVY (avec superset_id et nouvel exercice personnalisé)
      final hevyResult = await csvService.importCsv(hevyCsv);
      expect(hevyResult.sourceFormat, CsvSourceFormat.hevy);
      expect(hevyResult.workoutsImported, 2);
      expect(hevyResult.setsImported, 8);
      expect(hevyResult.skippedRows, 0);
      expect(
        hevyResult.createdCustomExercises,
        contains('Pendulum Squat Machine'),
      );

      // Vérifie que les exercices standards ont bien été mappés (pas dupliqués)
      // et que seuls les 2 exercices inconnus ont été créés (120 + 2 = 122).
      final allExercisesBefore = await sourceDb.select(sourceDb.exercises).get();
      expect(allExercisesBefore.length, 122);
      expect(allExercisesBefore.where((e) => e.isCustom).length, 2);

      // Vérifie que le superset_id Hevy a bien été préservé sur Curl + Oiseau.
      final supersetSets = await (sourceDb.select(sourceDb.workoutSets)
            ..where((t) => t.supersetGroupId.equals('1')))
          .get();
      expect(supersetSets.length, 2);

      // Ajoute également une routine avec superset et une mesure corporelle pour
      // valider la sauvegarde intégrale des 6 tables.
      final bench = await (sourceDb.select(sourceDb.exercises)
            ..where((t) => t.slug.equals('developpe-couche-barre')))
          .getSingle();
      final routineId = await sourceDb.into(sourceDb.routines).insert(
            RoutinesCompanion.insert(name: 'Push A — Force'),
          );
      await sourceDb.into(sourceDb.routineExercises).insert(
            RoutineExercisesCompanion.insert(
              routineId: routineId,
              exerciseId: bench.id,
              sortOrder: 0,
              supersetGroupId: const Value('ss-routine'),
              targetSets: const Value(4),
              targetRepsMin: const Value(6),
              targetRepsMax: const Value(8),
            ),
          );
      await sourceDb.into(sourceDb.bodyMetrics).insert(
            BodyMetricsCompanion.insert(
              recordedAt: DateTime.utc(2026, 12, 20),
              bodyWeightKg: const Value(78.5),
              bodyFatPercent: const Value(14.0),
            ),
          );

      // 3. VÉRIFICATION ANALYTIQUE AVANT EXPORT (sur date de référence 2026-12-22)
      final refNow = DateTime.utc(2026, 12, 22, 12, 0);

      final bench1RmEpleyAll = await analyticsBefore.getOneRmProgression(
        exerciseId: bench.id,
        range: AnalyticsTimeRange.all,
        formula: OneRmFormula.epley,
        now: refNow,
      );
      final bench1RmBrzyckiAll = await analyticsBefore.getOneRmProgression(
        exerciseId: bench.id,
        range: AnalyticsTimeRange.all,
        formula: OneRmFormula.brzycki,
        now: refNow,
      );

      // 5 séances contenant du développé couché : 75×8 (août), 80×8 (oct), 82.5×8 (5 déc), 85×8 (19 déc), 87.5×8 (20 déc)
      expect(bench1RmEpleyAll.length, 5);
      expect(bench1RmBrzyckiAll.length, 5);
      expect(bench1RmEpleyAll.first.bestSetWeightKg, 75.0);
      expect(bench1RmEpleyAll.last.bestSetWeightKg, 87.5);
      expect(
        bench1RmEpleyAll.last.estimatedOneRmKg,
        closeTo(87.5 * (1 + 8 / 30), 1e-4),
      );

      final summary7Before = await analyticsBefore.getSummary(
        range: AnalyticsTimeRange.days7,
        now: refNow,
      );
      final summary30Before = await analyticsBefore.getSummary(
        range: AnalyticsTimeRange.days30,
        now: refNow,
      );
      final summary3mBefore = await analyticsBefore.getSummary(
        range: AnalyticsTimeRange.months3,
        now: refNow,
      );
      final summaryAllBefore = await analyticsBefore.getSummary(
        range: AnalyticsTimeRange.all,
        now: refNow,
      );

      // Sur 7 jours (18, 19, 20 déc) : 3 séances
      expect(summary7Before.completedWorkoutsCount, 3);
      // Sur 30 jours (+ 5 déc) : 4 séances
      expect(summary30Before.completedWorkoutsCount, 4);
      // Sur 3 mois (+ 25 oct) : 5 séances
      expect(summary3mBefore.completedWorkoutsCount, 5);
      // Toute l'histoire (+ 10 août) : 6 séances
      expect(summaryAllBefore.completedWorkoutsCount, 6);
      // 21 séries importées - 3 séries warmup = 18 séries effectives au total
      expect(summaryAllBefore.totalEffectiveSets, 18);

      // 4. EXPORT JSON HORODATÉ
      final exportedAt = DateTime.utc(2026, 12, 22, 1, 45, 0);
      final fileName = LocalBackupService.suggestedBackupFileName(now: exportedAt);
      expect(fileName, 'fonte_backup_2026-12-22_014500.json');

      final jsonBackup = await backupService.exportToJson(exportedAt: exportedAt);
      final parsedJson = jsonDecode(jsonBackup) as Map<String, dynamic>;
      expect(parsedJson['app'], 'Fonte');
      expect(parsedJson['formatVersion'], 1);
      expect(parsedJson['exportedAt'], exportedAt.toIso8601String());

      // 5. RESTAURATION DANS UNE BASE VIERGE
      final restoreService = LocalBackupService(restoredDb);
      final restoreResult = await restoreService.restoreFromJson(jsonBackup);

      expect(restoreResult.exportedAt, exportedAt);
      expect(restoreResult.exercisesRestored, 122);
      expect(restoreResult.routinesRestored, 1);
      expect(restoreResult.routineExercisesRestored, 1);
      expect(restoreResult.workoutsRestored, 6);
      expect(restoreResult.workoutSetsRestored, 21);
      expect(restoreResult.bodyMetricsRestored, 1);

      // 6. RE-VÉRIFICATION ANALYTIQUE PARFAITE APRÈS RESTAURATION
      final analyticsAfter = AnalyticsRepository(restoredDb);
      final summaryAllAfter = await analyticsAfter.getSummary(
        range: AnalyticsTimeRange.all,
        now: refNow,
      );
      final bench1RmAfter = await analyticsAfter.getOneRmProgression(
        exerciseId: bench.id,
        range: AnalyticsTimeRange.all,
        formula: OneRmFormula.epley,
        now: refNow,
      );

      expect(summaryAllAfter.completedWorkoutsCount, summaryAllBefore.completedWorkoutsCount);
      expect(summaryAllAfter.totalEffectiveSets, summaryAllBefore.totalEffectiveSets);
      expect(summaryAllAfter.totalVolumeKg, closeTo(summaryAllBefore.totalVolumeKg, 1e-6));
      expect(bench1RmAfter.length, bench1RmEpleyAll.length);
      for (var i = 0; i < bench1RmAfter.length; i++) {
        expect(
          bench1RmAfter[i].estimatedOneRmKg,
          closeTo(bench1RmEpleyAll[i].estimatedOneRmKg, 1e-6),
        );
      }

      // Vérifie que la routine + superset + mesure corporelle sont intacts.
      final restoredMetrics = await restoredDb.select(restoredDb.bodyMetrics).get();
      expect(restoredMetrics.single.bodyWeightKg, 78.5);
      final restoredRoutineEx =
          await restoredDb.select(restoredDb.routineExercises).get();
      expect(restoredRoutineEx.single.supersetGroupId, 'ss-routine');
    });

    test('rejette proprement les CSV et JSON invalides', () async {
      final csvService = CsvMigrationService(sourceDb);
      final backupService = LocalBackupService(sourceDb);

      await expectLater(
        () => csvService.importCsv('col1,col2\nfoo,bar\n'),
        throwsA(isA<CsvMigrationException>()),
      );
      await expectLater(
        () => backupService.restoreFromJson('{"app": "Autre"}'),
        throwsA(isA<LocalBackupException>()),
      );
    });
  });
}
