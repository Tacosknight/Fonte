import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/database/enums.dart';

/// Exception levée lorsqu'une sauvegarde JSON locale est invalide ou corrompue.
class LocalBackupException implements Exception {
  const LocalBackupException(this.message);

  final String message;

  @override
  String toString() => 'LocalBackupException: $message';
}

/// Résultat d'une restauration complète depuis un fichier JSON horodaté.
class LocalBackupRestoreResult {
  const LocalBackupRestoreResult({
    required this.exportedAt,
    required this.exercisesRestored,
    required this.routinesRestored,
    required this.routineExercisesRestored,
    required this.workoutsRestored,
    required this.workoutSetsRestored,
    required this.bodyMetricsRestored,
  });

  final DateTime exportedAt;
  final int exercisesRestored;
  final int routinesRestored;
  final int routineExercisesRestored;
  final int workoutsRestored;
  final int workoutSetsRestored;
  final int bodyMetricsRestored;
}

/// Service d'export et de restauration intégrale de la base SQLite en JSON horodaté
/// (100 % local, zéro cloud).
class LocalBackupService {
  const LocalBackupService(this._db);

  static const int currentFormatVersion = 1;

  final AppDatabase _db;

  /// Génère un nom de fichier horodaté local (ex. `fonte_backup_2026-12-22_014500.json`).
  static String suggestedBackupFileName({DateTime? now}) {
    final dt = (now ?? DateTime.now()).toUtc();
    String two(int n) => n.toString().padLeft(2, '0');
    return 'fonte_backup_'
        '${dt.year}-${two(dt.month)}-${two(dt.day)}_'
        '${two(dt.hour)}${two(dt.minute)}${two(dt.second)}.json';
  }

  /// Exporte l'intégralité des 6 tables Drift dans un JSON horodaté auto-descriptif.
  Future<String> exportToJson({DateTime? exportedAt}) async {
    final timestamp = (exportedAt ?? DateTime.now()).toUtc();

    final exercises = await _db.select(_db.exercises).get();
    final routines = await _db.select(_db.routines).get();
    final routineExercises = await _db.select(_db.routineExercises).get();
    final workouts = await _db.select(_db.workouts).get();
    final workoutSets = await _db.select(_db.workoutSets).get();
    final bodyMetrics = await _db.select(_db.bodyMetrics).get();

    final payload = <String, Object?>{
      'app': 'Fonte',
      'formatVersion': currentFormatVersion,
      'schemaVersion': _db.schemaVersion,
      'exportedAt': timestamp.toIso8601String(),
      'data': <String, Object?>{
        'exercises': exercises
            .map(
              (e) => <String, Object?>{
                'id': e.id,
                'slug': e.slug,
                'name': e.name,
                'muscleGroup': e.muscleGroup.name,
                'secondaryMuscleGroup': e.secondaryMuscleGroup?.name,
                'equipment': e.equipment.name,
                'isCustom': e.isCustom,
                'notes': e.notes,
                'createdAt': e.createdAt.toUtc().toIso8601String(),
              },
            )
            .toList(growable: false),
        'routines': routines
            .map(
              (r) => <String, Object?>{
                'id': r.id,
                'name': r.name,
                'notes': r.notes,
                'sortOrder': r.sortOrder,
                'createdAt': r.createdAt.toUtc().toIso8601String(),
                'updatedAt': r.updatedAt.toUtc().toIso8601String(),
              },
            )
            .toList(growable: false),
        'routine_exercises': routineExercises
            .map(
              (re) => <String, Object?>{
                'id': re.id,
                'routineId': re.routineId,
                'exerciseId': re.exerciseId,
                'sortOrder': re.sortOrder,
                'supersetGroupId': re.supersetGroupId,
                'targetSets': re.targetSets,
                'targetRepsMin': re.targetRepsMin,
                'targetRepsMax': re.targetRepsMax,
                'restSeconds': re.restSeconds,
                'notes': re.notes,
              },
            )
            .toList(growable: false),
        'workouts': workouts
            .map(
              (w) => <String, Object?>{
                'id': w.id,
                'routineId': w.routineId,
                'name': w.name,
                'notes': w.notes,
                'startedAt': w.startedAt.toUtc().toIso8601String(),
                'completedAt': w.completedAt?.toUtc().toIso8601String(),
                'durationSeconds': w.durationSeconds,
                'restTimerEndAt': w.restTimerEndAt?.toUtc().toIso8601String(),
                'restTimerDurationSeconds': w.restTimerDurationSeconds,
              },
            )
            .toList(growable: false),
        'workout_sets': workoutSets
            .map(
              (s) => <String, Object?>{
                'id': s.id,
                'workoutId': s.workoutId,
                'exerciseId': s.exerciseId,
                'exerciseOrder': s.exerciseOrder,
                'supersetGroupId': s.supersetGroupId,
                'setOrder': s.setOrder,
                'setType': s.setType.name,
                'weightKg': s.weightKg,
                'reps': s.reps,
                'rpe': s.rpe,
                'isCompleted': s.isCompleted,
                'isPr': s.isPr,
                'completedAt': s.completedAt?.toUtc().toIso8601String(),
              },
            )
            .toList(growable: false),
        'body_metrics': bodyMetrics
            .map(
              (b) => <String, Object?>{
                'id': b.id,
                'recordedAt': b.recordedAt.toUtc().toIso8601String(),
                'bodyWeightKg': b.bodyWeightKg,
                'bodyFatPercent': b.bodyFatPercent,
                'notes': b.notes,
              },
            )
            .toList(growable: false),
      },
    };

    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Restaure intégralement la base SQLite depuis un JSON produit par [exportToJson]
  /// dans une transaction atomique préservant tous les identifiants et clés étrangères.
  Future<LocalBackupRestoreResult> restoreFromJson(String jsonContent) async {
    final Object? decoded;
    try {
      decoded = jsonDecode(jsonContent);
    } on FormatException catch (e) {
      throw LocalBackupException('JSON invalide : ${e.message}');
    }

    if (decoded is! Map<String, dynamic>) {
      throw const LocalBackupException('Structure racine JSON invalide.');
    }
    if (decoded['app'] != 'Fonte') {
      throw const LocalBackupException(
        'Ce fichier ne correspond pas à une sauvegarde Fonte.',
      );
    }

    final exportedAtRaw = decoded['exportedAt'];
    final exportedAt = exportedAtRaw is String
        ? DateTime.tryParse(exportedAtRaw)
        : null;
    if (exportedAt == null) {
      throw const LocalBackupException('Horodatage exportedAt manquant ou invalide.');
    }

    final data = decoded['data'];
    if (data is! Map<String, dynamic>) {
      throw const LocalBackupException('Section "data" manquante.');
    }

    final exercisesJson = _requireList(data, 'exercises');
    final routinesJson = _requireList(data, 'routines');
    final routineExercisesJson = _requireList(data, 'routine_exercises');
    final workoutsJson = _requireList(data, 'workouts');
    final workoutSetsJson = _requireList(data, 'workout_sets');
    final bodyMetricsJson = _requireList(data, 'body_metrics');

    return _db.transaction(() async {
      // Purge en ordre inverse des clés étrangères.
      await _db.delete(_db.workoutSets).go();
      await _db.delete(_db.workouts).go();
      await _db.delete(_db.routineExercises).go();
      await _db.delete(_db.routines).go();
      await _db.delete(_db.bodyMetrics).go();
      await _db.delete(_db.exercises).go();

      // Ré-insertion atomique en préservant les IDs exacts.
      await _db.batch((batch) {
        if (exercisesJson.isNotEmpty) {
          batch.insertAll(
            _db.exercises,
            exercisesJson.map(_exerciseFromJson).toList(growable: false),
          );
        }
        if (routinesJson.isNotEmpty) {
          batch.insertAll(
            _db.routines,
            routinesJson.map(_routineFromJson).toList(growable: false),
          );
        }
        if (routineExercisesJson.isNotEmpty) {
          batch.insertAll(
            _db.routineExercises,
            routineExercisesJson
                .map(_routineExerciseFromJson)
                .toList(growable: false),
          );
        }
        if (workoutsJson.isNotEmpty) {
          batch.insertAll(
            _db.workouts,
            workoutsJson.map(_workoutFromJson).toList(growable: false),
          );
        }
        if (workoutSetsJson.isNotEmpty) {
          batch.insertAll(
            _db.workoutSets,
            workoutSetsJson.map(_workoutSetFromJson).toList(growable: false),
          );
        }
        if (bodyMetricsJson.isNotEmpty) {
          batch.insertAll(
            _db.bodyMetrics,
            bodyMetricsJson.map(_bodyMetricFromJson).toList(growable: false),
          );
        }
      });

      return LocalBackupRestoreResult(
        exportedAt: exportedAt,
        exercisesRestored: exercisesJson.length,
        routinesRestored: routinesJson.length,
        routineExercisesRestored: routineExercisesJson.length,
        workoutsRestored: workoutsJson.length,
        workoutSetsRestored: workoutSetsJson.length,
        bodyMetricsRestored: bodyMetricsJson.length,
      );
    });
  }

  static List<Map<String, dynamic>> _requireList(
    Map<String, dynamic> data,
    String key,
  ) {
    final value = data[key];
    if (value is! List) {
      throw LocalBackupException('Table "$key" manquante dans la sauvegarde.');
    }
    return value.cast<Map<String, dynamic>>();
  }

  static ExercisesCompanion _exerciseFromJson(Map<String, dynamic> m) {
    return ExercisesCompanion(
      id: Value(m['id'] as int),
      slug: Value(m['slug'] as String),
      name: Value(m['name'] as String),
      muscleGroup: Value(MuscleGroup.values.byName(m['muscleGroup'] as String)),
      secondaryMuscleGroup: Value(
        m['secondaryMuscleGroup'] == null
            ? null
            : MuscleGroup.values.byName(m['secondaryMuscleGroup'] as String),
      ),
      equipment: Value(EquipmentType.values.byName(m['equipment'] as String)),
      isCustom: Value(m['isCustom'] as bool),
      notes: Value(m['notes'] as String?),
      createdAt: Value(DateTime.parse(m['createdAt'] as String)),
    );
  }

  static RoutinesCompanion _routineFromJson(Map<String, dynamic> m) {
    return RoutinesCompanion(
      id: Value(m['id'] as int),
      name: Value(m['name'] as String),
      notes: Value(m['notes'] as String?),
      sortOrder: Value(m['sortOrder'] as int),
      createdAt: Value(DateTime.parse(m['createdAt'] as String)),
      updatedAt: Value(DateTime.parse(m['updatedAt'] as String)),
    );
  }

  static RoutineExercisesCompanion _routineExerciseFromJson(
    Map<String, dynamic> m,
  ) {
    return RoutineExercisesCompanion(
      id: Value(m['id'] as int),
      routineId: Value(m['routineId'] as int),
      exerciseId: Value(m['exerciseId'] as int),
      sortOrder: Value(m['sortOrder'] as int),
      supersetGroupId: Value(m['supersetGroupId'] as String?),
      targetSets: Value(m['targetSets'] as int),
      targetRepsMin: Value(m['targetRepsMin'] as int?),
      targetRepsMax: Value(m['targetRepsMax'] as int?),
      restSeconds: Value(m['restSeconds'] as int),
      notes: Value(m['notes'] as String?),
    );
  }

  static WorkoutsCompanion _workoutFromJson(Map<String, dynamic> m) {
    return WorkoutsCompanion(
      id: Value(m['id'] as int),
      routineId: Value(m['routineId'] as int?),
      name: Value(m['name'] as String),
      notes: Value(m['notes'] as String?),
      startedAt: Value(DateTime.parse(m['startedAt'] as String)),
      completedAt: Value(
        m['completedAt'] == null
            ? null
            : DateTime.parse(m['completedAt'] as String),
      ),
      durationSeconds: Value(m['durationSeconds'] as int),
      restTimerEndAt: Value(
        m['restTimerEndAt'] == null
            ? null
            : DateTime.parse(m['restTimerEndAt'] as String),
      ),
      restTimerDurationSeconds: Value(m['restTimerDurationSeconds'] as int?),
    );
  }

  static WorkoutSetsCompanion _workoutSetFromJson(Map<String, dynamic> m) {
    return WorkoutSetsCompanion(
      id: Value(m['id'] as int),
      workoutId: Value(m['workoutId'] as int),
      exerciseId: Value(m['exerciseId'] as int),
      exerciseOrder: Value(m['exerciseOrder'] as int),
      supersetGroupId: Value(m['supersetGroupId'] as String?),
      setOrder: Value(m['setOrder'] as int),
      setType: Value(WorkoutSetType.values.byName(m['setType'] as String)),
      weightKg: Value((m['weightKg'] as num?)?.toDouble()),
      reps: Value(m['reps'] as int?),
      rpe: Value((m['rpe'] as num?)?.toDouble()),
      isCompleted: Value(m['isCompleted'] as bool),
      isPr: Value(m['isPr'] as bool),
      completedAt: Value(
        m['completedAt'] == null
            ? null
            : DateTime.parse(m['completedAt'] as String),
      ),
    );
  }

  static BodyMetricsCompanion _bodyMetricFromJson(Map<String, dynamic> m) {
    return BodyMetricsCompanion(
      id: Value(m['id'] as int),
      recordedAt: Value(DateTime.parse(m['recordedAt'] as String)),
      bodyWeightKg: Value((m['bodyWeightKg'] as num?)?.toDouble()),
      bodyFatPercent: Value((m['bodyFatPercent'] as num?)?.toDouble()),
      notes: Value(m['notes'] as String?),
    );
  }
}

final localBackupServiceProvider = Provider<LocalBackupService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return LocalBackupService(db);
});
