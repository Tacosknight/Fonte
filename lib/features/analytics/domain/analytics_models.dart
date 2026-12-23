import '../../../core/database/enums.dart';

/// Fenêtres temporelles supportées par l'onglet Progrès.
enum AnalyticsTimeRange {
  days7('7J'),
  days30('30J'),
  months3('3M'),
  all('Tout');

  const AnalyticsTimeRange(this.labelFr);

  final String labelFr;

  /// Calcule la borne inférieure inclusive à partir de [now] (`null` pour `all`).
  DateTime? cutoffFrom(DateTime now) {
    switch (this) {
      case AnalyticsTimeRange.days7:
        return now.subtract(const Duration(days: 7));
      case AnalyticsTimeRange.days30:
        return now.subtract(const Duration(days: 30));
      case AnalyticsTimeRange.months3:
        return now.subtract(const Duration(days: 90));
      case AnalyticsTimeRange.all:
        return null;
    }
  }
}

/// Point d'évolution du 1RM estimé pour une séance donnée.
class OneRmDataPoint {
  const OneRmDataPoint({
    required this.workoutId,
    required this.date,
    required this.estimatedOneRmKg,
    required this.bestSetWeightKg,
    required this.bestSetReps,
  });

  final int workoutId;
  final DateTime date;
  final double estimatedOneRmKg;
  final double bestSetWeightKg;
  final int bestSetReps;
}

/// Volume et nombre de séries effectives agrégés pour un groupe musculaire.
class MuscleEffectiveSets {
  const MuscleEffectiveSets({
    required this.muscleGroup,
    required this.effectiveSets,
    required this.totalVolumeKg,
  });

  final MuscleGroup muscleGroup;
  final int effectiveSets;
  final double totalVolumeKg;
}

/// Synthèse analytique globale sur une période donnée.
class AnalyticsSummary {
  const AnalyticsSummary({
    required this.range,
    required this.completedWorkoutsCount,
    required this.totalVolumeKg,
    required this.totalEffectiveSets,
    required this.muscleBreakdown,
  });

  final AnalyticsTimeRange range;
  final int completedWorkoutsCount;
  final double totalVolumeKg;
  final int totalEffectiveSets;
  final List<MuscleEffectiveSets> muscleBreakdown;
}

/// Record personnel récent destiné à la carte « Records récents ».
class RecentPersonalRecord {
  const RecentPersonalRecord({
    required this.exerciseId,
    required this.exerciseName,
    required this.weightKg,
    required this.reps,
    required this.estimatedOneRmKg,
    required this.achievedAt,
  });

  final int exerciseId;
  final String exerciseName;
  final double weightKg;
  final int reps;
  final double estimatedOneRmKg;
  final DateTime achievedAt;
}

/// Exercice disposant d'au moins une série effective validée pour l'historique 1RM.
class TrackedExerciseOption {
  const TrackedExerciseOption({
    required this.id,
    required this.name,
    required this.muscleGroup,
    required this.workoutsCount,
  });

  final int id;
  final String name;
  final MuscleGroup muscleGroup;
  final int workoutsCount;
}
