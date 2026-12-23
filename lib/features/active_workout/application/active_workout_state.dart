import '../../../core/database/app_database.dart';
import '../../../core/database/enums.dart';
import '../../../core/math/strength_math.dart';
import '../domain/pr_models.dart';

/// État d'une série dans la séance active, enrichi des types de PR détectés.
class ActiveWorkoutSetState {
  const ActiveWorkoutSetState({
    required this.set,
    this.detectedPrs = const <PrType>{},
  });

  final WorkoutSet set;
  final Set<PrType> detectedPrs;

  bool get isAnyPr => set.isPr || detectedPrs.isNotEmpty;

  ActiveWorkoutSetState copyWith({
    WorkoutSet? set,
    Set<PrType>? detectedPrs,
  }) {
    return ActiveWorkoutSetState(
      set: set ?? this.set,
      detectedPrs: detectedPrs ?? this.detectedPrs,
    );
  }
}

/// Groupe d'un exercice et de ses séries ordonnées au sein de la séance active.
class ActiveWorkoutExerciseGroup {
  const ActiveWorkoutExerciseGroup({
    required this.exercise,
    required this.exerciseOrder,
    required this.sets,
    this.supersetGroupId,
  });

  final Exercise exercise;
  final int exerciseOrder;
  final String? supersetGroupId;
  final List<ActiveWorkoutSetState> sets;
}

/// État complet de la séance en cours (chargé depuis Drift et persisté à chaque action).
class ActiveWorkoutState {
  const ActiveWorkoutState({
    required this.workout,
    required this.exercises,
  });

  final Workout workout;
  final List<ActiveWorkoutExerciseGroup> exercises;

  bool get isActive => workout.completedAt == null;

  int get completedSetsCount => exercises.fold<int>(
        0,
        (total, group) =>
            total + group.sets.where((s) => s.set.isCompleted).length,
      );

  /// Tonnage cumulé (en kg) de toutes les séries effectives validées (hors échauffement).
  double get totalVolumeKg {
    var total = 0.0;
    for (final group in exercises) {
      for (final item in group.sets) {
        final s = item.set;
        if (!s.isCompleted || s.setType == WorkoutSetType.warmup) continue;
        final w = s.weightKg;
        final r = s.reps;
        if (w != null && r != null) {
          total += StrengthMath.setVolume(weightKg: w, reps: r);
        }
      }
    }
    return total;
  }

  /// Retrouve une série par son identifiant.
  ActiveWorkoutSetState? findSetById(int setId) {
    for (final group in exercises) {
      for (final item in group.sets) {
        if (item.set.id == setId) return item;
      }
    }
    return null;
  }
}
