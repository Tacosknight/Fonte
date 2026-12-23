import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/database/enums.dart';
import '../../../core/math/strength_math.dart';
import '../domain/csv_parser.dart';

/// Format CSV source détecté automatiquement.
enum CsvSourceFormat {
  strong('Strong'),
  hevy('Hevy');

  const CsvSourceFormat(this.label);

  final String label;
}

/// Exception levée lorsqu'un fichier CSV ne correspond à aucun format supporté.
class CsvMigrationException implements Exception {
  const CsvMigrationException(this.message);

  final String message;

  @override
  String toString() => 'CsvMigrationException: $message';
}

/// Résultat détaillé d'une importation CSV Strong ou Hevy.
class CsvImportResult {
  const CsvImportResult({
    required this.sourceFormat,
    required this.workoutsImported,
    required this.setsImported,
    required this.mappedExercisesCount,
    required this.createdCustomExercises,
    required this.skippedRows,
  });

  final CsvSourceFormat sourceFormat;
  final int workoutsImported;
  final int setsImported;
  final int mappedExercisesCount;
  final List<String> createdCustomExercises;
  final int skippedRows;
}

/// Service d'importation locale de fichiers CSV exportés par **Strong** ou **Hevy**.
///
/// - Détecte automatiquement le format (Strong vs Hevy) et le séparateur (`,` / `;`).
/// - Mappe automatiquement les noms d'exercices (anglais & français) vers le
///   catalogue local Fonte et crée automatiquement les exercices manquants en
///   tant qu'exercices personnalisés (`isCustom = true`).
/// - Persiste l'intégralité des séances et séries dans une transaction atomique Drift.
class CsvMigrationService {
  const CsvMigrationService(this._db);

  final AppDatabase _db;

  /// Détecte le format à partir de la ligne d'en-tête CSV.
  CsvSourceFormat detectFormat(List<String> headers) {
    final normalized = headers.map((h) => h.trim().toLowerCase()).toSet();

    if (normalized.contains('exercise_title') &&
        normalized.contains('start_time')) {
      return CsvSourceFormat.hevy;
    }
    if (normalized.contains('exercise name') &&
        normalized.contains('workout name')) {
      return CsvSourceFormat.strong;
    }

    throw const CsvMigrationException(
      'Format CSV non reconnu. En-têtes Strong ou Hevy attendus.',
    );
  }

  /// Importe le contenu texte d'un fichier CSV Strong ou Hevy dans Drift.
  Future<CsvImportResult> importCsv(String csvContent) async {
    final rows = Rfc4180CsvParser.parse(csvContent);
    if (rows.length < 2) {
      throw const CsvMigrationException(
        'Le fichier CSV est vide ou ne contient aucune donnée.',
      );
    }

    final headers = rows.first;
    final format = detectFormat(headers);
    final colIndex = <String, int>{
      for (var i = 0; i < headers.length; i++)
        headers[i].trim().toLowerCase(): i,
    };

    final parsedWorkouts = format == CsvSourceFormat.strong
        ? _parseStrongRows(rows.sublist(1), colIndex)
        : _parseHevyRows(rows.sublist(1), colIndex);

    return _persistWorkouts(
      format: format,
      workouts: parsedWorkouts.workouts,
      skippedRows: parsedWorkouts.skippedRows,
    );
  }

  Future<CsvImportResult> _persistWorkouts({
    required CsvSourceFormat format,
    required List<_ParsedWorkout> workouts,
    required int skippedRows,
  }) async {
    return _db.transaction(() async {
      final existingExercises = await _db.select(_db.exercises).get();
      final bySlug = <String, Exercise>{
        for (final e in existingExercises) e.slug: e,
      };
      final byNormalizedName = <String, Exercise>{
        for (final e in existingExercises)
          ExerciseNameMapper.normalize(e.name): e,
      };

      final mappedExerciseNames = <String>{};
      final createdCustomExercises = <String>[];
      var totalSets = 0;

      Future<int> resolveExerciseId(String rawName) async {
        final trimmed = rawName.trim();
        final normalized = ExerciseNameMapper.normalize(trimmed);

        // 1. Correspondance directe par nom normalisé en base.
        final direct = byNormalizedName[normalized];
        if (direct != null) {
          mappedExerciseNames.add(trimmed);
          return direct.id;
        }

        // 2. Correspondance via alias Strong/Hevy -> slug Fonte.
        final aliasSlug = ExerciseNameMapper.aliasToSlug[normalized];
        if (aliasSlug != null && bySlug.containsKey(aliasSlug)) {
          final match = bySlug[aliasSlug]!;
          byNormalizedName[normalized] = match;
          mappedExerciseNames.add(trimmed);
          return match.id;
        }

        // 3. Correspondance directe par slug dérivé.
        final derivedSlug = ExerciseNameMapper.toSlug(trimmed);
        if (bySlug.containsKey(derivedSlug)) {
          final match = bySlug[derivedSlug]!;
          byNormalizedName[normalized] = match;
          mappedExerciseNames.add(trimmed);
          return match.id;
        }

        // 4. Création automatique de l'exercice manquant (isCustom = true).
        var uniqueSlug = derivedSlug;
        var suffix = 2;
        while (bySlug.containsKey(uniqueSlug)) {
          uniqueSlug = '$derivedSlug-$suffix';
          suffix++;
        }

        final muscle = ExerciseNameMapper.inferMuscleGroup(trimmed);
        final equipment = ExerciseNameMapper.inferEquipment(trimmed);

        final inserted = await _db.into(_db.exercises).insertReturning(
              ExercisesCompanion.insert(
                slug: uniqueSlug,
                name: trimmed,
                muscleGroup: muscle,
                equipment: equipment,
                isCustom: const Value(true),
              ),
            );

        bySlug[inserted.slug] = inserted;
        byNormalizedName[normalized] = inserted;
        createdCustomExercises.add(trimmed);
        return inserted.id;
      }

      for (final workout in workouts) {
        final workoutId = await _db.into(_db.workouts).insert(
              WorkoutsCompanion.insert(
                name: workout.name,
                notes: Value(workout.notes),
                startedAt: workout.startedAt,
                completedAt: Value(workout.completedAt),
                durationSeconds: Value(workout.durationSeconds),
              ),
            );

        final exerciseOrderByKey = <String, int>{};
        var nextExerciseOrder = 0;
        final setCompanions = <WorkoutSetsCompanion>[];

        for (final set in workout.sets) {
          final exerciseId = await resolveExerciseId(set.exerciseName);
          final orderKey = '${set.exerciseName}::${set.supersetGroupId ?? ''}';
          final exerciseOrder = exerciseOrderByKey.putIfAbsent(
            orderKey,
            () => nextExerciseOrder++,
          );

          setCompanions.add(
            WorkoutSetsCompanion.insert(
              workoutId: workoutId,
              exerciseId: exerciseId,
              exerciseOrder: Value(exerciseOrder),
              supersetGroupId: Value(set.supersetGroupId),
              setOrder: set.setOrder,
              setType: Value(set.setType),
              weightKg: Value(set.weightKg),
              reps: Value(set.reps),
              rpe: Value(set.rpe),
              isCompleted: const Value(true),
              completedAt: Value(workout.completedAt),
            ),
          );
        }

        if (setCompanions.isNotEmpty) {
          await _db.batch((batch) {
            batch.insertAll(_db.workoutSets, setCompanions);
          });
          totalSets += setCompanions.length;
        }
      }

      return CsvImportResult(
        sourceFormat: format,
        workoutsImported: workouts.length,
        setsImported: totalSets,
        mappedExercisesCount: mappedExerciseNames.length,
        createdCustomExercises: List<String>.unmodifiable(createdCustomExercises),
        skippedRows: skippedRows,
      );
    });
  }

  _ParsedBatch _parseStrongRows(
    List<List<String>> rows,
    Map<String, int> col,
  ) {
    final grouped = <String, _ParsedWorkout>{};
    final orderedKeys = <String>[];
    var skipped = 0;

    final weightColKey = col.containsKey('weight')
        ? 'weight'
        : (col.containsKey('weight (kg)')
            ? 'weight (kg)'
            : (col.containsKey('weight (lbs)') ? 'weight (lbs)' : 'weight'));
    final isLbs = weightColKey.contains('lb');

    for (final row in rows) {
      final dateRaw = _cell(row, col['date']);
      final workoutName = _cell(row, col['workout name']);
      final exerciseName = _cell(row, col['exercise name']);

      if (dateRaw.isEmpty || exerciseName.isEmpty) {
        skipped++;
        continue;
      }

      final startedAt = _parseDate(dateRaw);
      if (startedAt == null) {
        skipped++;
        continue;
      }

      final durationSec = _parseStrongDuration(_cell(row, col['duration']));
      final completedAt = startedAt.add(Duration(seconds: durationSec));
      final workoutNotes = _nullIfEmpty(_cell(row, col['workout notes']));

      final key = '$dateRaw||$workoutName';
      final workout = grouped.putIfAbsent(key, () {
        orderedKeys.add(key);
        return _ParsedWorkout(
          name: workoutName.isEmpty ? 'Séance Strong' : workoutName,
          notes: workoutNotes,
          startedAt: startedAt,
          completedAt: completedAt,
          durationSeconds: durationSec,
        );
      });

      final setOrderRaw = _cell(row, col['set order']);
      final setType = _parseStrongSetType(setOrderRaw);
      final rawWeight = _parseDouble(_cell(row, col[weightColKey]));
      final weightKg = rawWeight == null
          ? null
          : (isLbs ? StrengthMath.lbToKg(rawWeight) : rawWeight);
      final reps = _parseInt(_cell(row, col['reps']));
      final rpe = _parseDouble(_cell(row, col['rpe']));

      workout.sets.add(
        _ParsedSet(
          exerciseName: exerciseName,
          setOrder: workout.sets.length,
          setType: setType,
          weightKg: weightKg,
          reps: reps,
          rpe: rpe,
        ),
      );
    }

    return _ParsedBatch(
      workouts: orderedKeys.map((k) => grouped[k]!).toList(growable: false),
      skippedRows: skipped,
    );
  }

  _ParsedBatch _parseHevyRows(
    List<List<String>> rows,
    Map<String, int> col,
  ) {
    final grouped = <String, _ParsedWorkout>{};
    final orderedKeys = <String>[];
    var skipped = 0;

    final useLbs = !col.containsKey('weight_kg') && col.containsKey('weight_lbs');
    final weightIdx = useLbs ? col['weight_lbs'] : col['weight_kg'];

    for (final row in rows) {
      final title = _cell(row, col['title']);
      final startRaw = _cell(row, col['start_time']);
      final endRaw = _cell(row, col['end_time']);
      final exerciseTitle = _cell(row, col['exercise_title']);

      if (startRaw.isEmpty || exerciseTitle.isEmpty) {
        skipped++;
        continue;
      }

      final startedAt = _parseDate(startRaw);
      if (startedAt == null) {
        skipped++;
        continue;
      }

      final completedAt = _parseDate(endRaw) ?? startedAt.add(const Duration(minutes: 45));
      final durationSec = completedAt.difference(startedAt).inSeconds.clamp(0, 86400);
      final description = _nullIfEmpty(_cell(row, col['description']));

      final key = '$startRaw||$title';
      final workout = grouped.putIfAbsent(key, () {
        orderedKeys.add(key);
        return _ParsedWorkout(
          name: title.isEmpty ? 'Séance Hevy' : title,
          notes: description,
          startedAt: startedAt,
          completedAt: completedAt,
          durationSeconds: durationSec,
        );
      });

      final setTypeRaw = _cell(row, col['set_type']).toLowerCase();
      final setType = switch (setTypeRaw) {
        'warmup' => WorkoutSetType.warmup,
        'dropset' => WorkoutSetType.dropset,
        _ => WorkoutSetType.normal,
      };

      final supersetRaw = _nullIfEmpty(_cell(row, col['superset_id']));
      final rawWeight = _parseDouble(_cell(row, weightIdx));
      final weightKg = rawWeight == null
          ? null
          : (useLbs ? StrengthMath.lbToKg(rawWeight) : rawWeight);
      final reps = _parseInt(_cell(row, col['reps']));
      final rpe = _parseDouble(_cell(row, col['rpe']));
      final setIndex = _parseInt(_cell(row, col['set_index'])) ?? workout.sets.length;

      workout.sets.add(
        _ParsedSet(
          exerciseName: exerciseTitle,
          supersetGroupId: supersetRaw,
          setOrder: setIndex,
          setType: setType,
          weightKg: weightKg,
          reps: reps,
          rpe: rpe,
        ),
      );
    }

    return _ParsedBatch(
      workouts: orderedKeys.map((k) => grouped[k]!).toList(growable: false),
      skippedRows: skipped,
    );
  }

  static String _cell(List<String> row, int? index) {
    if (index == null || index < 0 || index >= row.length) return '';
    return row[index].trim();
  }

  static String? _nullIfEmpty(String value) => value.isEmpty ? null : value;

  static double? _parseDouble(String raw) {
    if (raw.isEmpty) return null;
    return double.tryParse(raw.replaceAll(',', '.'));
  }

  static int? _parseInt(String raw) {
    if (raw.isEmpty) return null;
    final asInt = int.tryParse(raw);
    if (asInt != null) return asInt;
    final asDouble = double.tryParse(raw.replaceAll(',', '.'));
    return asDouble?.round();
  }

  static WorkoutSetType _parseStrongSetType(String setOrderRaw) {
    final upper = setOrderRaw.trim().toUpperCase();
    if (upper == 'W' || upper == 'WARMUP') return WorkoutSetType.warmup;
    if (upper == 'D' || upper == 'DROPSET') return WorkoutSetType.dropset;
    return WorkoutSetType.normal;
  }

  static int _parseStrongDuration(String raw) {
    if (raw.isEmpty) return 0;
    var totalSeconds = 0;
    final hours = RegExp(r'(\d+)\s*h', caseSensitive: false).firstMatch(raw);
    final mins = RegExp(r'(\d+)\s*m(?:in)?', caseSensitive: false).firstMatch(raw);
    final secs = RegExp(r'(\d+)\s*s', caseSensitive: false).firstMatch(raw);

    if (hours != null) totalSeconds += int.parse(hours.group(1)!) * 3600;
    if (mins != null) totalSeconds += int.parse(mins.group(1)!) * 60;
    if (secs != null) totalSeconds += int.parse(secs.group(1)!);

    if (totalSeconds == 0) {
      final plain = int.tryParse(raw);
      if (plain != null) return plain;
    }
    return totalSeconds;
  }

  /// Parse les dates ISO (`2026-12-18 18:05:00`) et Hevy (`15 Dec 2026, 18:30`).
  static DateTime? _parseDate(String raw) {
    if (raw.isEmpty) return null;
    final isoAttempt = DateTime.tryParse(raw.replaceFirst(' ', 'T'));
    if (isoAttempt != null) return isoAttempt.toUtc();

    // Format Hevy : "15 Dec 2026, 18:30" ou "5 Jan 2026, 09:15"
    final hevyMatch = RegExp(
      r'^(\d{1,2})\s+([A-Za-zÀ-ÿ\.]+)\s+(\d{4}),?\s+(\d{1,2}):(\d{2})(?::(\d{2}))?$',
    ).firstMatch(raw.trim());

    if (hevyMatch != null) {
      final day = int.parse(hevyMatch.group(1)!);
      final monthToken = hevyMatch.group(2)!.toLowerCase().replaceAll('.', '');
      final year = int.parse(hevyMatch.group(3)!);
      final hour = int.parse(hevyMatch.group(4)!);
      final minute = int.parse(hevyMatch.group(5)!);
      final second = hevyMatch.group(6) != null ? int.parse(hevyMatch.group(6)!) : 0;

      const months = <String, int>{
        'jan': 1,
        'janv': 1,
        'feb': 2,
        'fev': 2,
        'févr': 2,
        'mar': 3,
        'mars': 3,
        'apr': 4,
        'avr': 4,
        'may': 5,
        'mai': 5,
        'jun': 6,
        'juin': 6,
        'jul': 7,
        'juil': 7,
        'aug': 8,
        'aou': 8,
        'août': 8,
        'sep': 9,
        'sept': 9,
        'oct': 10,
        'nov': 11,
        'dec': 12,
        'déc': 12,
      };

      final month = months[monthToken];
      if (month != null) {
        return DateTime.utc(year, month, day, hour, minute, second);
      }
    }

    return null;
  }
}

class _ParsedBatch {
  const _ParsedBatch({
    required this.workouts,
    required this.skippedRows,
  });

  final List<_ParsedWorkout> workouts;
  final int skippedRows;
}

class _ParsedWorkout {
  _ParsedWorkout({
    required this.name,
    required this.startedAt,
    required this.completedAt,
    required this.durationSeconds,
    this.notes,
  });

  final String name;
  final String? notes;
  final DateTime startedAt;
  final DateTime completedAt;
  final int durationSeconds;
  final List<_ParsedSet> sets = <_ParsedSet>[];
}

class _ParsedSet {
  const _ParsedSet({
    required this.exerciseName,
    required this.setOrder,
    required this.setType,
    this.supersetGroupId,
    this.weightKg,
    this.reps,
    this.rpe,
  });

  final String exerciseName;
  final String? supersetGroupId;
  final int setOrder;
  final WorkoutSetType setType;
  final double? weightKg;
  final int? reps;
  final double? rpe;
}

final csvMigrationServiceProvider = Provider<CsvMigrationService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return CsvMigrationService(db);
});
