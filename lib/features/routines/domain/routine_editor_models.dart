import '../../../core/database/app_database.dart';
import '../../../core/utils/french_format.dart';

/// Modèle de brouillon immuable d'un exercice au sein de l'éditeur de routine.
class RoutineDraftExercise {
  const RoutineDraftExercise({
    required this.tempId,
    required this.exercise,
    this.supersetGroupId,
    this.targetSets = 3,
    this.targetRepsMin = 8,
    this.targetRepsMax = 10,
    this.restSeconds = 120,
    this.notes,
  });

  final int tempId;
  final Exercise exercise;
  final String? supersetGroupId;
  final int targetSets;
  final int? targetRepsMin;
  final int? targetRepsMax;
  final int restSeconds;
  final String? notes;

  /// Libellé de la plage de répétitions (ex. `6-8 reps`, `10 reps`).
  String get repsLabel {
    final min = targetRepsMin;
    final max = targetRepsMax;
    if (min == null && max == null) return '— reps';
    if (min != null && max != null && min != max) return '$min-$max reps';
    return '${min ?? max} reps';
  }

  /// Libellé du temps de repos formaté (ex. `Repos 02:30`).
  String get restLabel =>
      'Repos ${FrenchFormat.countdownMs(Duration(seconds: restSeconds))}';

  RoutineDraftExercise copyWith({
    String? supersetGroupId,
    bool clearSuperset = false,
    int? targetSets,
    int? targetRepsMin,
    bool clearRepsMin = false,
    int? targetRepsMax,
    bool clearRepsMax = false,
    int? restSeconds,
    String? notes,
    bool clearNotes = false,
  }) {
    return RoutineDraftExercise(
      tempId: tempId,
      exercise: exercise,
      supersetGroupId:
          clearSuperset ? null : (supersetGroupId ?? this.supersetGroupId),
      targetSets: targetSets ?? this.targetSets,
      targetRepsMin:
          clearRepsMin ? null : (targetRepsMin ?? this.targetRepsMin),
      targetRepsMax:
          clearRepsMax ? null : (targetRepsMax ?? this.targetRepsMax),
      restSeconds: restSeconds ?? this.restSeconds,
      notes: clearNotes ? null : (notes ?? this.notes),
    );
  }
}

/// Bloc contigu affiché dans l'éditeur : soit un exercice isolé, soit un groupe Superset.
class RoutineDraftBlock {
  const RoutineDraftBlock({
    required this.startIndex,
    required this.items,
    this.supersetGroupId,
  });

  final int startIndex;
  final List<RoutineDraftExercise> items;
  final String? supersetGroupId;

  bool get isSuperset => supersetGroupId != null && items.length >= 2;
}

/// Helpers purs (zéro dépendance Flutter / SQLite) pour manipuler un brouillon de routine.
abstract final class RoutineDraftHelper {
  /// Regroupe les exercices contigus partageant le même `supersetGroupId`.
  static List<RoutineDraftBlock> buildBlocks(List<RoutineDraftExercise> items) {
    final blocks = <RoutineDraftBlock>[];
    var i = 0;

    while (i < items.length) {
      final currentGroup = items[i].supersetGroupId;
      if (currentGroup != null) {
        var end = i + 1;
        while (end < items.length && items[end].supersetGroupId == currentGroup) {
          end++;
        }
        if (end - i >= 2) {
          blocks.add(
            RoutineDraftBlock(
              startIndex: i,
              items: items.sublist(i, end),
              supersetGroupId: currentGroup,
            ),
          );
          i = end;
          continue;
        }
      }

      blocks.add(
        RoutineDraftBlock(
          startIndex: i,
          items: <RoutineDraftExercise>[items[i]],
        ),
      );
      i++;
    }

    return blocks;
  }

  /// Nombre total de séries cibles.
  static int totalTargetSets(List<RoutineDraftExercise> items) {
    return items.fold<int>(0, (sum, e) => sum + e.targetSets);
  }

  /// Estime la durée totale en minutes (exécution + repos, arrondie à 5 min).
  static int estimateDurationMinutes(List<RoutineDraftExercise> items) {
    if (items.isEmpty) return 0;
    var totalSeconds = 0;
    for (final item in items) {
      // ~45 s par série d'exécution + temps de repos configuré entre les séries.
      totalSeconds += item.targetSets * (45 + item.restSeconds);
    }
    // Ajoute 3 min d'installation / transition entre exercices.
    totalSeconds += items.length * 120;
    final rawMinutes = (totalSeconds / 60).ceil();
    return ((rawMinutes + 2) ~/ 5) * 5;
  }

  /// Lie deux exercices aux indices [firstIndex] et [secondIndex] dans un même
  /// groupe superset et les place de façon contiguë.
  static List<RoutineDraftExercise> linkInSuperset(
    List<RoutineDraftExercise> items, {
    required int firstIndex,
    required int secondIndex,
    required String groupId,
  }) {
    if (firstIndex == secondIndex ||
        firstIndex < 0 ||
        secondIndex < 0 ||
        firstIndex >= items.length ||
        secondIndex >= items.length) {
      return items;
    }

    final a = firstIndex < secondIndex ? firstIndex : secondIndex;
    final b = firstIndex < secondIndex ? secondIndex : firstIndex;

    final updated = List<RoutineDraftExercise>.of(items);
    final effectiveGroupId = updated[a].supersetGroupId ??
        updated[b].supersetGroupId ??
        groupId;

    final itemA = updated[a].copyWith(supersetGroupId: effectiveGroupId);
    final itemB = updated[b].copyWith(supersetGroupId: effectiveGroupId);
    updated[a] = itemA;
    updated[b] = itemB;

    // Place itemB immédiatement après itemA s'ils n'étaient pas déjà contigus.
    if (b != a + 1) {
      final moved = updated.removeAt(b);
      updated.insert(a + 1, moved);
    }

    return cleanupSingleMemberSupersets(updated);
  }

  /// Retire l'exercice à [index] de son groupe superset (et dissout le groupe
  /// s'il ne reste qu'un seul membre).
  static List<RoutineDraftExercise> unlinkFromSuperset(
    List<RoutineDraftExercise> items, {
    required int index,
  }) {
    if (index < 0 || index >= items.length) return items;
    final updated = List<RoutineDraftExercise>.of(items);
    updated[index] = updated[index].copyWith(clearSuperset: true);
    return cleanupSingleMemberSupersets(updated);
  }

  /// Déplace un élément de [oldIndex] vers [newIndex] (convention `List.insert`).
  static List<RoutineDraftExercise> moveItem(
    List<RoutineDraftExercise> items, {
    required int oldIndex,
    required int newIndex,
  }) {
    if (oldIndex < 0 || oldIndex >= items.length) return items;
    final target = newIndex.clamp(0, items.length - 1);
    if (oldIndex == target) return items;
    final updated = List<RoutineDraftExercise>.of(items);
    final moved = updated.removeAt(oldIndex);
    updated.insert(target, moved);
    return updated;
  }

  /// Dissout automatiquement tout `supersetGroupId` devenu orphelin (1 seul exercice).
  static List<RoutineDraftExercise> cleanupSingleMemberSupersets(
    List<RoutineDraftExercise> items,
  ) {
    final counts = <String, int>{};
    for (final item in items) {
      final g = item.supersetGroupId;
      if (g != null) {
        counts[g] = (counts[g] ?? 0) + 1;
      }
    }

    return items.map((item) {
      final g = item.supersetGroupId;
      if (g != null && (counts[g] ?? 0) < 2) {
        return item.copyWith(clearSuperset: true);
      }
      return item;
    }).toList(growable: false);
  }
}
