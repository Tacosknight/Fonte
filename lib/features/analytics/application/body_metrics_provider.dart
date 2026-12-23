import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';

/// Contrôleur des mesures corporelles locales (`body_metrics`), ordonnées
/// chronologiquement (`recordedAt ASC`) pour le tracé de la courbe de tendance.
class BodyMetricsNotifier extends AsyncNotifier<List<BodyMetric>> {
  AppDatabase get _db => ref.read(appDatabaseProvider);

  @override
  Future<List<BodyMetric>> build() async {
    return _loadAll();
  }

  /// Ajoute une mesure corporelle en base locale et recharge la liste chronologique.
  Future<int> addMetric({
    required double? bodyWeightKg,
    double? bodyFatPercent,
    String? notes,
    DateTime? recordedAt,
  }) async {
    final trimmedNotes = notes?.trim();
    final normalizedNotes =
        (trimmedNotes == null || trimmedNotes.isEmpty) ? null : trimmedNotes;

    if (bodyWeightKg == null &&
        bodyFatPercent == null &&
        normalizedNotes == null) {
      throw ArgumentError(
        'Renseignez au moins le poids, la masse grasse ou une mensuration.',
      );
    }

    if (bodyWeightKg != null && bodyWeightKg <= 0) {
      throw ArgumentError('Le poids corporel doit être strictement positif.');
    }

    if (bodyFatPercent != null &&
        (bodyFatPercent <= 0 || bodyFatPercent >= 100)) {
      throw ArgumentError(
        'Le pourcentage de masse grasse doit être compris entre 0 et 100.',
      );
    }

    final id = await _db.into(_db.bodyMetrics).insert(
          BodyMetricsCompanion.insert(
            recordedAt: recordedAt ?? DateTime.now(),
            bodyWeightKg: Value(bodyWeightKg),
            bodyFatPercent: Value(bodyFatPercent),
            notes: Value(normalizedNotes),
          ),
        );

    state = AsyncData<List<BodyMetric>>(await _loadAll());
    return id;
  }

  /// Supprime une mesure corporelle par identifiant et recharge la liste.
  Future<void> deleteMetric(int id) async {
    await (_db.delete(_db.bodyMetrics)..where((t) => t.id.equals(id))).go();
    state = AsyncData<List<BodyMetric>>(await _loadAll());
  }

  /// Recharge les mesures depuis SQLite.
  Future<void> refresh() async {
    state = await AsyncValue.guard(_loadAll);
  }

  Future<List<BodyMetric>> _loadAll() async {
    return (_db.select(_db.bodyMetrics)
          ..orderBy([
            (t) => OrderingTerm.asc(t.recordedAt),
            (t) => OrderingTerm.asc(t.id),
          ]))
        .get();
  }
}

final bodyMetricsProvider =
    AsyncNotifierProvider<BodyMetricsNotifier, List<BodyMetric>>(
  BodyMetricsNotifier.new,
);
