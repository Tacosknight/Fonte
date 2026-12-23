import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'enums.dart';
import 'seed/default_exercises_seed.dart';
import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: <Type>[
    Exercises,
    Routines,
    RoutineExercises,
    Workouts,
    WorkoutSets,
    BodyMetrics,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? _openDefaultConnection());

  @override
  int get schemaVersion => 1;

  static QueryExecutor _openDefaultConnection() {
    return driftDatabase(name: 'fonte_local');
  }

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
          await seedDefaultExercises(this);
        },
        onUpgrade: (Migrator m, int from, int to) async {
          // Prêt pour les futures migrations incrémentales (from < 2, etc.).
        },
        beforeOpen: (OpeningDetails details) async {
          await customStatement('PRAGMA foreign_keys = ON');
          // Sécurité supplémentaire : garantit la présence du catalogue si la base
          // a été créée vide hors flux standard.
          if (!details.wasCreated) {
            final count = await exercises.count().getSingle();
            if (count == 0) {
              await seedDefaultExercises(this);
            }
          }
        },
      );
}
