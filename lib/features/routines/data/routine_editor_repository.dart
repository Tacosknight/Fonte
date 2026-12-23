import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../domain/routine_editor_models.dart';

/// Données chargées depuis Drift pour ouvrir l'éditeur de routine.
class LoadedRoutineDraft {
  const LoadedRoutineDraft({
    required this.routine,
    required this.items,
  });

  final Routine routine;
  final List<RoutineDraftExercise> items;
}

/// Dépôt Drift transactionnel pour créer, modifier et supprimer les routines
/// (avec ordre des exercices et regroupements superset).
class RoutineEditorRepository {
  const RoutineEditorRepository(this._db);

  final AppDatabase _db;

  /// Charge une routine existante et ses exercices ordonnés.
  Future<LoadedRoutineDraft?> loadDraft(int routineId) async {
    final routine = await (_db.select(_db.routines)
          ..where((t) => t.id.equals(routineId)))
        .getSingleOrNull();
    if (routine == null) return null;

    final rows = await (_db.select(_db.routineExercises).join(<Join>[
      innerJoin(
        _db.exercises,
        _db.exercises.id.equalsExp(_db.routineExercises.exerciseId),
      ),
    ])
          ..where(_db.routineExercises.routineId.equals(routineId))
          ..orderBy(<OrderingTerm>[
            OrderingTerm.asc(_db.routineExercises.sortOrder),
          ]))
        .get();

    final items = <RoutineDraftExercise>[];
    for (var i = 0; i < rows.length; i++) {
      final re = rows[i].readTable(_db.routineExercises);
      final ex = rows[i].readTable(_db.exercises);
      items.add(
        RoutineDraftExercise(
          tempId: i + 1,
          exercise: ex,
          supersetGroupId: re.supersetGroupId,
          targetSets: re.targetSets,
          targetRepsMin: re.targetRepsMin,
          targetRepsMax: re.targetRepsMax,
          restSeconds: re.restSeconds,
          notes: re.notes,
        ),
      );
    }

    return LoadedRoutineDraft(routine: routine, items: items);
  }

  /// Sauvegarde atomiquement la routine (création si `routineId == null`, mise à jour sinon)
  /// et remplace la liste ordonnée des `routine_exercises`.
  Future<int> saveDraft({
    int? routineId,
    required String name,
    String? notes,
    required List<RoutineDraftExercise> items,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError('Le nom de la routine ne peut pas être vide.');
    }

    final trimmedNotes = notes?.trim();
    final cleanedNotes =
        trimmedNotes == null || trimmedNotes.isEmpty ? null : trimmedNotes;
    final cleanedItems = RoutineDraftHelper.cleanupSingleMemberSupersets(items);
    final now = DateTime.now();

    return _db.transaction(() async {
      final int targetId;
      if (routineId == null) {
        final existingCount = await _db.routines.count().getSingle();
        targetId = await _db.into(_db.routines).insert(
              RoutinesCompanion.insert(
                name: trimmedName,
                notes: Value(cleanedNotes),
                sortOrder: Value(existingCount),
                createdAt: Value(now),
                updatedAt: Value(now),
              ),
            );
      } else {
        targetId = routineId;
        await (_db.update(_db.routines)..where((t) => t.id.equals(routineId)))
            .write(
          RoutinesCompanion(
            name: Value(trimmedName),
            notes: Value(cleanedNotes),
            updatedAt: Value(now),
          ),
        );
        await (_db.delete(_db.routineExercises)
              ..where((t) => t.routineId.equals(routineId)))
            .go();
      }

      if (cleanedItems.isNotEmpty) {
        await _db.batch((batch) {
          batch.insertAll(
            _db.routineExercises,
            <RoutineExercisesCompanion>[
              for (var i = 0; i < cleanedItems.length; i++)
                RoutineExercisesCompanion.insert(
                  routineId: targetId,
                  exerciseId: cleanedItems[i].exercise.id,
                  sortOrder: i,
                  supersetGroupId: Value(cleanedItems[i].supersetGroupId),
                  targetSets: Value(cleanedItems[i].targetSets),
                  targetRepsMin: Value(cleanedItems[i].targetRepsMin),
                  targetRepsMax: Value(cleanedItems[i].targetRepsMax),
                  restSeconds: Value(cleanedItems[i].restSeconds),
                  notes: Value(cleanedItems[i].notes),
                ),
            ],
          );
        });
      }

      return targetId;
    });
  }

  /// Supprime définitivement une routine et ses `routine_exercises` en cascade.
  Future<void> deleteRoutine(int routineId) async {
    await (_db.delete(_db.routines)..where((t) => t.id.equals(routineId))).go();
  }
}

final routineEditorRepositoryProvider =
    Provider<RoutineEditorRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return RoutineEditorRepository(db);
});
