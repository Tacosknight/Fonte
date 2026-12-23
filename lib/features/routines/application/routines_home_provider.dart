import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../analytics/data/analytics_repository.dart';
import '../../analytics/domain/analytics_models.dart';

/// Résumé d'une routine affiché sur la carte interactive de l'écran Accueil.
class RoutineCardSummary {
  const RoutineCardSummary({
    required this.routine,
    required this.exerciseNames,
    required this.lastPerformedAt,
  });

  final Routine routine;
  final List<String> exerciseNames;
  final DateTime? lastPerformedAt;

  int get exerciseCount => exerciseNames.length;

  /// Aperçu formaté : `Développé couché, Militaire, Dips · 5 exos`.
  String get previewLine {
    if (exerciseNames.isEmpty) return 'Aucun exercice · 0 exo';
    final preview = exerciseNames.take(3).join(', ');
    final suffix = exerciseCount > 1 ? '$exerciseCount exos' : '1 exo';
    return '$preview · $suffix';
  }
}

/// État agrégé de l'écran Accueil & Routines.
class RoutinesHomeData {
  const RoutinesHomeData({
    required this.weeklyWorkoutsCount,
    required this.weeklyTargetWorkouts,
    required this.weeklyVolumeKg,
    required this.streakWeeks,
    required this.routines,
  });

  final int weeklyWorkoutsCount;
  final int weeklyTargetWorkouts;
  final double weeklyVolumeKg;
  final int streakWeeks;
  final List<RoutineCardSummary> routines;
}

/// Charge les KPI hebdomadaires (7 jours) et la liste des routines depuis Drift.
class RoutinesHomeNotifier extends AsyncNotifier<RoutinesHomeData> {
  static const int defaultWeeklyTarget = 4;

  AppDatabase get _db => ref.read(appDatabaseProvider);
  AnalyticsRepository get _analytics => ref.read(analyticsRepositoryProvider);

  @override
  Future<RoutinesHomeData> build() async {
    return _load();
  }

  Future<void> refresh() async {
    state = const AsyncLoading<RoutinesHomeData>();
    state = await AsyncValue.guard(_load);
  }

  /// Crée une nouvelle routine vide ou avec exercices initiaux puis recharge la liste.
  Future<int> createRoutine({
    required String name,
    String? notes,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Le nom de la routine ne peut pas être vide.');
    }

    final existingCount = await _db.routines.count().getSingle();
    final id = await _db.into(_db.routines).insert(
          RoutinesCompanion.insert(
            name: trimmed,
            notes: Value(notes?.trim().isEmpty == true ? null : notes?.trim()),
            sortOrder: Value(existingCount),
          ),
        );

    state = AsyncData<RoutinesHomeData>(await _load());
    return id;
  }

  Future<RoutinesHomeData> _load() async {
    final now = DateTime.now();
    final weeklySummary = await _analytics.getSummary(
      range: AnalyticsTimeRange.days7,
      now: now,
    );
    final streakWeeks = await _computeWeeklyStreak(now);

    final routines = await (_db.select(_db.routines)
          ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
        .get();

    final summaries = <RoutineCardSummary>[];
    for (final routine in routines) {
      final joinedExercises = await (_db.select(_db.routineExercises).join(<Join>[
        innerJoin(
          _db.exercises,
          _db.exercises.id.equalsExp(_db.routineExercises.exerciseId),
        ),
      ])
            ..where(_db.routineExercises.routineId.equals(routine.id))
            ..orderBy(<OrderingTerm>[
              OrderingTerm.asc(_db.routineExercises.sortOrder),
            ]))
          .get();

      final exerciseNames = joinedExercises
          .map((row) => row.readTable(_db.exercises).name)
          .toList(growable: false);

      final lastWorkout = await (_db.select(_db.workouts)
            ..where(
              (t) =>
                  t.routineId.equals(routine.id) & t.completedAt.isNotNull(),
            )
            ..orderBy([(t) => OrderingTerm.desc(t.completedAt)])
            ..limit(1))
          .getSingleOrNull();

      summaries.add(
        RoutineCardSummary(
          routine: routine,
          exerciseNames: exerciseNames,
          lastPerformedAt: lastWorkout?.completedAt,
        ),
      );
    }

    return RoutinesHomeData(
      weeklyWorkoutsCount: weeklySummary.completedWorkoutsCount,
      weeklyTargetWorkouts: defaultWeeklyTarget,
      weeklyVolumeKg: weeklySummary.totalVolumeKg,
      streakWeeks: streakWeeks,
      routines: summaries,
    );
  }

  /// Calcule le nombre de semaines consécutives contenant au moins 1 séance terminée.
  Future<int> _computeWeeklyStreak(DateTime now) async {
    final completed = await (_db.select(_db.workouts)
          ..where((t) => t.completedAt.isNotNull())
          ..orderBy([(t) => OrderingTerm.desc(t.completedAt)]))
        .get();

    if (completed.isEmpty) return 0;

    DateTime mondayOf(DateTime dt) {
      final d = DateTime.utc(dt.year, dt.month, dt.day);
      return d.subtract(Duration(days: d.weekday - DateTime.monday));
    }

    final weeksWithWorkout = completed
        .map((w) => mondayOf(w.completedAt!.toUtc()))
        .toSet();

    var cursor = mondayOf(now.toUtc());
    if (!weeksWithWorkout.contains(cursor)) {
      cursor = cursor.subtract(const Duration(days: 7));
    }

    var streak = 0;
    while (weeksWithWorkout.contains(cursor)) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 7));
    }
    return streak;
  }
}

final routinesHomeProvider =
    AsyncNotifierProvider<RoutinesHomeNotifier, RoutinesHomeData>(
  RoutinesHomeNotifier.new,
);
