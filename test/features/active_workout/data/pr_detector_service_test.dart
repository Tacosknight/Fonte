import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fonte/core/database/app_database.dart';
import 'package:fonte/core/database/enums.dart';
import 'package:fonte/core/math/strength_math.dart';
import 'package:fonte/features/active_workout/data/pr_detector_service.dart';
import 'package:fonte/features/active_workout/domain/pr_models.dart';

void main() {
  group('PrEvaluator (logique pure)', () {
    test('ignore toujours les séries d’échauffement et les valeurs nulles/négatives', () {
      const history = ExerciseHistoricalBests(
        maxWeightKg: 50,
        maxVolumeKg: 400,
        maxEstimatedOneRmKg: 60,
      );

      final warmupRes = PrEvaluator.evaluate(
        weightKg: 100,
        reps: 10,
        setType: WorkoutSetType.warmup,
        previousBests: history,
      );
      expect(warmupRes.isAnyPr, isFalse);

      final zeroRes = PrEvaluator.evaluate(
        weightKg: 0,
        reps: 10,
        setType: WorkoutSetType.normal,
        previousBests: history,
      );
      expect(zeroRes.isAnyPr, isFalse);
    });

    test('ne signale pas de PR sans historique sauf si treatFirstSetAsPr est true', () {
      final baseline = PrEvaluator.evaluate(
        weightKg: 80,
        reps: 8,
        setType: WorkoutSetType.normal,
        previousBests: const ExerciseHistoricalBests.empty(),
      );
      expect(baseline.isAnyPr, isFalse);

      final forcedFirst = PrEvaluator.evaluate(
        weightKg: 80,
        reps: 8,
        setType: WorkoutSetType.normal,
        previousBests: const ExerciseHistoricalBests.empty(),
        treatFirstSetAsPr: true,
      );
      expect(forcedFirst.isWeightPr, isTrue);
      expect(forcedFirst.isVolumePr, isTrue);
      expect(forcedFirst.isOneRmPr, isTrue);
    });
  });

  group('PrDetectorService (intégration SQLite Drift)', () {
    late AppDatabase db;
    late PrDetectorService service;
    late int benchId;
    late int pastWorkoutId;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      service = PrDetectorService(db);

      final bench = await (db.select(db.exercises)
            ..where((t) => t.slug.equals('developpe-couche-barre')))
          .getSingle();
      benchId = bench.id;

      final pastDate = DateTime.utc(2026, 12, 10, 18, 0);
      pastWorkoutId = await db.into(db.workouts).insert(
            WorkoutsCompanion.insert(
              name: 'Push A',
              startedAt: pastDate,
              completedAt: Value(pastDate.add(const Duration(minutes: 50))),
            ),
          );

      // Historique de référence : 80 kg × 8 reps
      // -> maxWeight = 80 kg, maxVolume = 640 kg, 1RM Epley = 80 * (1 + 8/30) = 101,333 kg
      await db.into(db.workoutSets).insert(
            WorkoutSetsCompanion.insert(
              workoutId: pastWorkoutId,
              exerciseId: benchId,
              setOrder: 0,
              setType: const Value(WorkoutSetType.normal),
              weightKg: const Value(80.0),
              reps: const Value(8),
              isCompleted: const Value(true),
              completedAt: Value(pastDate),
            ),
          );

      // Une série d'échauffement lourde et une série non validée ne doivent JAMAIS polluer les records.
      await db.into(db.workoutSets).insert(
            WorkoutSetsCompanion.insert(
              workoutId: pastWorkoutId,
              exerciseId: benchId,
              setOrder: 1,
              setType: const Value(WorkoutSetType.warmup),
              weightKg: const Value(200.0),
              reps: const Value(10),
              isCompleted: const Value(true),
            ),
          );
      await db.into(db.workoutSets).insert(
            WorkoutSetsCompanion.insert(
              workoutId: pastWorkoutId,
              exerciseId: benchId,
              setOrder: 2,
              setType: const Value(WorkoutSetType.normal),
              weightKg: const Value(200.0),
              reps: const Value(10),
              isCompleted: const Value(false),
            ),
          );
    });

    tearDown(() async {
      await db.close();
    });

    test('détecte un triple PR (charge + volume + 1RM) sur 82,5 kg × 8', () async {
      final result = await service.detectForSet(
        exerciseId: benchId,
        weightKg: 82.5,
        reps: 8,
        setType: WorkoutSetType.normal,
      );

      expect(result.isAnyPr, isTrue);
      expect(result.isWeightPr, isTrue);
      expect(result.isVolumePr, isTrue);
      expect(result.isOneRmPr, isTrue);
      expect(result.volumeKg, 660.0);
      expect(result.estimatedOneRmKg, closeTo(104.5, 0.01));
    });

    test('détecte uniquement un PR de charge sur 90 kg × 1 (volume et 1RM inférieurs)', () async {
      // 90 × 1 : charge 90 > 80 (PR), volume 90 < 640, 1RM 90 < 101,33
      final result = await service.detectForSet(
        exerciseId: benchId,
        weightKg: 90.0,
        reps: 1,
        setType: WorkoutSetType.normal,
      );

      expect(result.isWeightPr, isTrue);
      expect(result.isVolumePr, isFalse);
      expect(result.isOneRmPr, isFalse);
    });

    test('détecte uniquement un PR de volume sur 60 kg × 12', () async {
      // 60 × 12 : charge 60 < 80, volume 720 > 640 (PR), 1RM Epley 84 < 101,33
      final result = await service.detectForSet(
        exerciseId: benchId,
        weightKg: 60.0,
        reps: 12,
        setType: WorkoutSetType.dropset,
      );

      expect(result.isWeightPr, isFalse);
      expect(result.isVolumePr, isTrue);
      expect(result.isOneRmPr, isFalse);
    });

    test('détecte un PR de 1RM et de charge sans PR de volume (85 kg × 6)', () async {
      // 85 × 6 : charge 85 > 80 (PR), volume 510 < 640, 1RM Epley = 102 > 101,33 (PR)
      final result = await service.detectForSet(
        exerciseId: benchId,
        weightKg: 85.0,
        reps: 6,
        setType: WorkoutSetType.normal,
        formula: OneRmFormula.epley,
      );

      expect(result.isWeightPr, isTrue);
      expect(result.isVolumePr, isFalse);
      expect(result.isOneRmPr, isTrue);
    });

    test('ne signale aucun PR en cas d’égalité stricte (80 kg × 8)', () async {
      final result = await service.detectForSet(
        exerciseId: benchId,
        weightKg: 80.0,
        reps: 8,
        setType: WorkoutSetType.normal,
      );

      expect(result.isAnyPr, isFalse);
    });

    test('exclut excludeSetId pour éviter l’auto-comparaison lors d’une édition', () async {
      final newSetId = await db.into(db.workoutSets).insert(
            WorkoutSetsCompanion.insert(
              workoutId: pastWorkoutId,
              exerciseId: benchId,
              setOrder: 3,
              setType: const Value(WorkoutSetType.normal),
              weightKg: const Value(85.0),
              reps: const Value(8),
              isCompleted: const Value(true),
            ),
          );

      final result = await service.detectForSet(
        exerciseId: benchId,
        weightKg: 85.0,
        reps: 8,
        setType: WorkoutSetType.normal,
        excludeSetId: newSetId,
      );

      expect(result.isWeightPr, isTrue);
      expect(result.isVolumePr, isTrue);
      expect(result.isOneRmPr, isTrue);
    });
  });
}
