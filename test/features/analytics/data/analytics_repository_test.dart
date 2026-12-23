import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fonte/core/database/app_database.dart';
import 'package:fonte/core/database/enums.dart';
import 'package:fonte/core/math/strength_math.dart';
import 'package:fonte/features/analytics/data/analytics_repository.dart';
import 'package:fonte/features/analytics/domain/analytics_models.dart';

void main() {
  late AppDatabase db;
  late AnalyticsRepository repo;
  late int benchId;
  late int rowId;
  final now = DateTime.utc(2026, 12, 22, 12, 0);

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    repo = AnalyticsRepository(db);

    benchId = (await (db.select(db.exercises)
              ..where((t) => t.slug.equals('developpe-couche-barre')))
            .getSingle())
        .id;
    rowId = (await (db.select(db.exercises)
              ..where((t) => t.slug.equals('rowing-poulie-basse')))
            .getSingle())
        .id;

    // 4 séances terminées dans les 4 fenêtres (120j, 60j, 15j, 2j) + 1 séance en cours (exclue).
    Future<void> addWorkout({
      required String name,
      required Duration ago,
      required double benchWeight,
      required int benchReps,
      double? rowWeight,
      int? rowReps,
      bool completed = true,
    }) async {
      final start = now.subtract(ago);
      final wId = await db.into(db.workouts).insert(
            WorkoutsCompanion.insert(
              name: name,
              startedAt: start,
              completedAt: Value(completed ? start : null),
            ),
          );

      // Warmup (ne doit jamais compter dans les séries effectives ni le tonnage ni le 1RM)
      await db.into(db.workoutSets).insert(
            WorkoutSetsCompanion.insert(
              workoutId: wId,
              exerciseId: benchId,
              setOrder: 0,
              setType: const Value(WorkoutSetType.warmup),
              weightKg: const Value(40.0),
              reps: const Value(12),
              isCompleted: const Value(true),
            ),
          );

      // Série effective bench
      await db.into(db.workoutSets).insert(
            WorkoutSetsCompanion.insert(
              workoutId: wId,
              exerciseId: benchId,
              setOrder: 1,
              setType: const Value(WorkoutSetType.normal),
              weightKg: Value(benchWeight),
              reps: Value(benchReps),
              isCompleted: const Value(true),
              isPr: Value(ago.inDays == 2),
              completedAt: Value(start),
            ),
          );

      if (rowWeight != null && rowReps != null) {
        await db.into(db.workoutSets).insert(
              WorkoutSetsCompanion.insert(
                workoutId: wId,
                exerciseId: rowId,
                exerciseOrder: const Value(1),
                setOrder: 0,
                setType: const Value(WorkoutSetType.normal),
                weightKg: Value(rowWeight),
                reps: Value(rowReps),
                isCompleted: const Value(true),
              ),
            );
      }
    }

    await addWorkout(
      name: 'W-120j',
      ago: const Duration(days: 120),
      benchWeight: 70,
      benchReps: 8,
    ); // vol = 560
    await addWorkout(
      name: 'W-60j',
      ago: const Duration(days: 60),
      benchWeight: 80,
      benchReps: 8,
    ); // vol = 640
    await addWorkout(
      name: 'W-15j',
      ago: const Duration(days: 15),
      benchWeight: 85,
      benchReps: 6,
      rowWeight: 60,
      rowReps: 10,
    ); // vol = 510 + 600 = 1110
    await addWorkout(
      name: 'W-2j',
      ago: const Duration(days: 2),
      benchWeight: 90,
      benchReps: 5,
      rowWeight: 65,
      rowReps: 10,
    ); // vol = 450 + 650 = 1100
    await addWorkout(
      name: 'En cours',
      ago: const Duration(hours: 1),
      benchWeight: 200,
      benchReps: 10,
      completed: false,
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('calcule l’évolution 1RM (Epley & Brzycki) sur 7j, 30j, 3M et Tout', () async {
    final p7 = await repo.getOneRmProgression(
      exerciseId: benchId,
      range: AnalyticsTimeRange.days7,
      formula: OneRmFormula.epley,
      now: now,
    );
    final p30 = await repo.getOneRmProgression(
      exerciseId: benchId,
      range: AnalyticsTimeRange.days30,
      formula: OneRmFormula.epley,
      now: now,
    );
    final p3m = await repo.getOneRmProgression(
      exerciseId: benchId,
      range: AnalyticsTimeRange.months3,
      formula: OneRmFormula.epley,
      now: now,
    );
    final pAll = await repo.getOneRmProgression(
      exerciseId: benchId,
      range: AnalyticsTimeRange.all,
      formula: OneRmFormula.brzycki,
      now: now,
    );

    expect(p7.length, 1);
    expect(p7.first.estimatedOneRmKg, closeTo(90 * (1 + 5 / 30), 1e-4));

    expect(p30.length, 2);
    expect(p3m.length, 3);
    expect(pAll.length, 4);

    // Vérification Brzycki sur le dernier point (90 × 5 -> 90 * 36 / 32 = 101,25)
    expect(pAll.last.estimatedOneRmKg, closeTo(101.25, 1e-4));
  });

  test('calcule le tonnage total et les séries effectives par groupe musculaire sur les 4 fenêtres', () async {
    expect(
      await repo.getTotalVolumeKg(range: AnalyticsTimeRange.days7, now: now),
      1100.0,
    );
    expect(
      await repo.getTotalVolumeKg(range: AnalyticsTimeRange.days30, now: now),
      2210.0,
    );
    expect(
      await repo.getTotalVolumeKg(range: AnalyticsTimeRange.months3, now: now),
      2850.0,
    );
    expect(
      await repo.getTotalVolumeKg(range: AnalyticsTimeRange.all, now: now),
      3410.0,
    );

    final summary30 = await repo.getSummary(
      range: AnalyticsTimeRange.days30,
      now: now,
    );
    expect(summary30.completedWorkoutsCount, 2);
    expect(summary30.totalEffectiveSets, 4); // 2 pecs + 2 dos (warmups exclus)
    expect(summary30.totalVolumeKg, 2210.0);

    final byMuscleAll = await repo.getEffectiveSetsByMuscle(
      range: AnalyticsTimeRange.all,
      now: now,
    );
    final pecs = byMuscleAll.firstWhere((m) => m.muscleGroup == MuscleGroup.pectoraux);
    final dos = byMuscleAll.firstWhere((m) => m.muscleGroup == MuscleGroup.dos);
    expect(pecs.effectiveSets, 4);
    expect(dos.effectiveSets, 2);

    final prs = await repo.getRecentPersonalRecords();
    expect(prs.length, 1);
    expect(prs.first.weightKg, 90.0);
    expect(prs.first.reps, 5);
  });
}
