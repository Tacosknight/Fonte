import 'package:drift/drift.dart';

import 'enums.dart';

/// Catalogue local des exercices (120 exercices standards + exercices perso illimités).
@TableIndex(name: 'idx_exercises_muscle_equipment', columns: {#muscleGroup, #equipment})
class Exercises extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// Identifiant stable unique (utilisé pour le seed idempotent et l'import/export).
  TextColumn get slug => text().unique()();

  /// Nom affiché en français (ex. « Développé couché barre »).
  TextColumn get name => text()();

  /// Groupe musculaire principal.
  TextColumn get muscleGroup => textEnum<MuscleGroup>()();

  /// Groupe musculaire secondaire optionnel.
  TextColumn get secondaryMuscleGroup => textEnum<MuscleGroup>().nullable()();

  /// Catégorie d'équipement.
  TextColumn get equipment => textEnum<EquipmentType>()();

  /// `false` pour les exercices pré-chargés, `true` pour les exercices créés par l'utilisateur.
  BoolColumn get isCustom => boolean().withDefault(const Constant(false))();

  /// Consignes techniques ou notes personnelles.
  TextColumn get notes => text().nullable()();

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Programmes / routines d'entraînement (illimités).
@TableIndex(name: 'idx_routines_sort_order', columns: {#sortOrder})
class Routines extends Table {
  IntColumn get id => integer().autoIncrement()();

  TextColumn get name => text()();

  TextColumn get notes => text().nullable()();

  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}

/// Exercices composant une routine, avec ordre, cibles et support natif des supersets.
@TableIndex(name: 'idx_routine_exercises_routine_order', columns: {#routineId, #sortOrder})
class RoutineExercises extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get routineId =>
      integer().references(Routines, #id, onDelete: KeyAction.cascade)();

  IntColumn get exerciseId =>
      integer().references(Exercises, #id, onDelete: KeyAction.cascade)();

  IntColumn get sortOrder => integer()();

  /// Identifiant partagé par les exercices liés en superset (`null` si exercice isolé).
  TextColumn get supersetGroupId => text().nullable()();

  IntColumn get targetSets => integer().withDefault(const Constant(3))();

  IntColumn get targetRepsMin => integer().nullable()();

  IntColumn get targetRepsMax => integer().nullable()();

  IntColumn get restSeconds => integer().withDefault(const Constant(120))();

  TextColumn get notes => text().nullable()();
}

/// Séances enregistrées ou en cours (`completedAt == null` => séance active reprise après kill OS).
@TableIndex(name: 'idx_workouts_completed_at', columns: {#completedAt})
class Workouts extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get routineId =>
      integer().nullable().references(Routines, #id, onDelete: KeyAction.setNull)();

  TextColumn get name => text()();

  TextColumn get notes => text().nullable()();

  DateTimeColumn get startedAt => dateTime()();

  /// `null` tant que la séance est en cours.
  DateTimeColumn get completedAt => dateTime().nullable()();

  IntColumn get durationSeconds => integer().withDefault(const Constant(0))();

  /// Horodatage de fin du minuteur de repos actif (persistant si l'OS tue l'app).
  DateTimeColumn get restTimerEndAt => dateTime().nullable()();

  /// Durée initiale (en secondes) du minuteur de repos en cours.
  IntColumn get restTimerDurationSeconds => integer().nullable()();
}

/// Séries d'une séance (persistées immédiatement à chaque saisie ou validation).
@TableIndex(
  name: 'idx_workout_sets_workout_order',
  columns: {#workoutId, #exerciseOrder, #setOrder},
)
@TableIndex(
  name: 'idx_workout_sets_exercise_completed',
  columns: {#exerciseId, #isCompleted},
)
class WorkoutSets extends Table {
  IntColumn get id => integer().autoIncrement()();

  IntColumn get workoutId =>
      integer().references(Workouts, #id, onDelete: KeyAction.cascade)();

  IntColumn get exerciseId =>
      integer().references(Exercises, #id, onDelete: KeyAction.restrict)();

  IntColumn get exerciseOrder => integer().withDefault(const Constant(0))();

  /// Conserve le regroupement superset au sein d'une séance enregistrée.
  TextColumn get supersetGroupId => text().nullable()();

  IntColumn get setOrder => integer()();

  /// Type de série : `warmup`, `normal` ou `dropset`.
  TextColumn get setType =>
      textEnum<WorkoutSetType>().withDefault(Constant(WorkoutSetType.normal.name))();

  /// Charge stockée canoniquement en kilogrammes.
  RealColumn get weightKg => real().nullable()();

  IntColumn get reps => integer().nullable()();

  RealColumn get rpe => real().nullable()();

  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();

  BoolColumn get isPr => boolean().withDefault(const Constant(false))();

  DateTimeColumn get completedAt => dateTime().nullable()();
}

/// Mesures corporelles locales (onglet Progrès > Corps).
@TableIndex(name: 'idx_body_metrics_recorded_at', columns: {#recordedAt})
class BodyMetrics extends Table {
  IntColumn get id => integer().autoIncrement()();

  DateTimeColumn get recordedAt => dateTime()();

  RealColumn get bodyWeightKg => real().nullable()();

  RealColumn get bodyFatPercent => real().nullable()();

  TextColumn get notes => text().nullable()();
}
