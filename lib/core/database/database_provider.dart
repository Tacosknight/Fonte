import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_database.dart';

/// Instance unique de la base SQLite locale gérée par Riverpod.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});
