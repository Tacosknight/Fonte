import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/database/enums.dart';
import '../../../core/math/strength_math.dart';
import '../../active_workout/application/active_workout_queries.dart';
import '../../backup_migration/domain/csv_parser.dart';

/// Élément du catalogue d'exercices enrichi du meilleur 1RM estimé local.
class ExerciseCatalogItem {
  const ExerciseCatalogItem({
    required this.exercise,
    this.bestEstimatedOneRmKg,
  });

  final Exercise exercise;
  final double? bestEstimatedOneRmKg;
}

/// État courant des filtres et de la recherche instantanée de l'onglet Exercices.
class ExerciseFilterState {
  const ExerciseFilterState({
    this.query = '',
    this.muscleGroup,
    this.equipment,
  });

  final String query;
  final MuscleGroup? muscleGroup;
  final EquipmentType? equipment;

  bool get hasActiveFilters =>
      query.trim().isNotEmpty || muscleGroup != null || equipment != null;

  ExerciseFilterState copyWith({
    String? query,
    MuscleGroup? muscleGroup,
    bool clearMuscleGroup = false,
    EquipmentType? equipment,
    bool clearEquipment = false,
  }) {
    return ExerciseFilterState(
      query: query ?? this.query,
      muscleGroup: clearMuscleGroup ? null : (muscleGroup ?? this.muscleGroup),
      equipment: clearEquipment ? null : (equipment ?? this.equipment),
    );
  }
}

/// Contrôleur des filtres locaux (recherche, groupe musculaire, matériel).
class ExerciseFilterNotifier extends Notifier<ExerciseFilterState> {
  @override
  ExerciseFilterState build() => const ExerciseFilterState();

  void setQuery(String value) {
    state = state.copyWith(query: value);
  }

  void setMuscleGroup(MuscleGroup? group) {
    if (group == null) {
      state = state.copyWith(clearMuscleGroup: true);
    } else {
      state = state.copyWith(muscleGroup: group);
    }
  }

  void setEquipment(EquipmentType? equipment) {
    if (equipment == null) {
      state = state.copyWith(clearEquipment: true);
    } else {
      state = state.copyWith(equipment: equipment);
    }
  }

  void reset() {
    state = const ExerciseFilterState();
  }
}

final exerciseFilterProvider =
    NotifierProvider<ExerciseFilterNotifier, ExerciseFilterState>(
  ExerciseFilterNotifier.new,
);

/// Charge le catalogue complet (120+ exercices) et calcule le meilleur 1RM estimé
/// (Epley) pour chaque exercice ayant au moins une série effective validée.
class ExercisesCatalogNotifier extends AsyncNotifier<List<ExerciseCatalogItem>> {
  AppDatabase get _db => ref.read(appDatabaseProvider);

  @override
  Future<List<ExerciseCatalogItem>> build() async {
    return _load();
  }

  Future<void> refresh() async {
    state = const AsyncLoading<List<ExerciseCatalogItem>>();
    state = await AsyncValue.guard(_load);
  }

  /// Crée un exercice personnalisé en base locale Drift avec slug unique.
  Future<Exercise> createCustomExercise({
    required String name,
    required MuscleGroup muscleGroup,
    required EquipmentType equipment,
    MuscleGroup? secondaryMuscleGroup,
    String? notes,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Le nom de l’exercice ne peut pas être vide.');
    }

    final existingSlugs = (await _db.select(_db.exercises).get())
        .map((e) => e.slug)
        .toSet();

    final baseSlug = ExerciseNameMapper.toSlug(trimmed);
    var uniqueSlug = baseSlug;
    var suffix = 2;
    while (existingSlugs.contains(uniqueSlug)) {
      uniqueSlug = '$baseSlug-$suffix';
      suffix++;
    }

    final trimmedNotes = notes?.trim();
    final inserted = await _db.into(_db.exercises).insertReturning(
          ExercisesCompanion.insert(
            slug: uniqueSlug,
            name: trimmed,
            muscleGroup: muscleGroup,
            secondaryMuscleGroup: Value(secondaryMuscleGroup),
            equipment: equipment,
            isCustom: const Value(true),
            notes: Value(
              trimmedNotes == null || trimmedNotes.isEmpty ? null : trimmedNotes,
            ),
          ),
        );

    ref.invalidate(allExercisesProvider);
    state = AsyncData<List<ExerciseCatalogItem>>(await _load());
    return inserted;
  }

  /// Supprime un exercice personnalisé s'il n'est référencé par aucune série enregistrée.
  Future<bool> deleteCustomExercise(int exerciseId) async {
    final target = await (_db.select(_db.exercises)
          ..where((t) => t.id.equals(exerciseId)))
        .getSingleOrNull();
    if (target == null || !target.isCustom) return false;

    final usedSetsCount = await (_db.select(_db.workoutSets)
          ..where((t) => t.exerciseId.equals(exerciseId)))
        .get();
    if (usedSetsCount.isNotEmpty) return false;

    await (_db.delete(_db.exercises)..where((t) => t.id.equals(exerciseId)))
        .go();

    ref.invalidate(allExercisesProvider);
    state = AsyncData<List<ExerciseCatalogItem>>(await _load());
    return true;
  }

  Future<List<ExerciseCatalogItem>> _load() async {
    final exercises = await (_db.select(_db.exercises)
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .get();

    final setRows = await _db.customSelect(
      '''
      SELECT
        ws.exercise_id AS exercise_id,
        ws.weight_kg AS weight_kg,
        ws.reps AS reps
      FROM workout_sets ws
      INNER JOIN workouts w ON w.id = ws.workout_id
      WHERE ws.is_completed = 1
        AND ws.set_type != ?
        AND ws.weight_kg > 0
        AND ws.reps > 0
        AND w.completed_at IS NOT NULL
      ''',
      variables: <Variable<Object>>[
        Variable.withString(WorkoutSetType.warmup.name),
      ],
      readsFrom: <TableInfo<Table, Object?>>{_db.workoutSets, _db.workouts},
    ).get();

    final bestOneRmByExercise = <int, double>{};
    for (final row in setRows) {
      final exId = row.read<int>('exercise_id');
      final weight = row.read<double>('weight_kg');
      final reps = row.read<int>('reps');
      final est = StrengthMath.estimateOneRm(
        weightKg: weight,
        reps: reps,
        formula: OneRmFormula.epley,
      );
      final currentBest = bestOneRmByExercise[exId];
      if (currentBest == null || est > currentBest) {
        bestOneRmByExercise[exId] = est;
      }
    }

    return exercises
        .map(
          (exercise) => ExerciseCatalogItem(
            exercise: exercise,
            bestEstimatedOneRmKg: bestOneRmByExercise[exercise.id],
          ),
        )
        .toList(growable: false);
  }
}

final exercisesCatalogProvider =
    AsyncNotifierProvider<ExercisesCatalogNotifier, List<ExerciseCatalogItem>>(
  ExercisesCatalogNotifier.new,
);

/// Liste filtrée dérivée instantanément des filtres actifs (recherche sans accent).
final filteredExercisesProvider =
    Provider<AsyncValue<List<ExerciseCatalogItem>>>((ref) {
  final catalogAsync = ref.watch(exercisesCatalogProvider);
  final filter = ref.watch(exerciseFilterProvider);
  final normalizedQuery = ExerciseNameMapper.normalize(filter.query);

  return catalogAsync.whenData((items) {
    return items.where((item) {
      final ex = item.exercise;
      if (filter.muscleGroup != null && ex.muscleGroup != filter.muscleGroup) {
        return false;
      }
      if (filter.equipment != null && ex.equipment != filter.equipment) {
        return false;
      }
      if (normalizedQuery.isNotEmpty) {
        final searchable = ExerciseNameMapper.normalize(
          '${ex.name} ${ex.muscleGroup.labelFr} ${ex.equipment.labelFr}',
        );
        final tokens = normalizedQuery.split(' ');
        for (final token in tokens) {
          if (!searchable.contains(token)) return false;
        }
      }
      return true;
    }).toList(growable: false);
  });
});
