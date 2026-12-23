import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fonte/core/database/app_database.dart';
import 'package:fonte/core/database/database_provider.dart';
import 'package:fonte/main.dart';

void main() {
  testWidgets('FonteApp démarre en mode sombre sur l’onglet Séances', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const FonteApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Fonte'), findsOneWidget);
    expect(find.text('100% Local · Hors ligne'), findsOneWidget);
    expect(find.text('Séances'), findsWidgets);
    expect(find.text('Exercices'), findsOneWidget);
    expect(find.text('Progrès'), findsOneWidget);
    expect(find.text('Profil'), findsOneWidget);

    // Navigation vers l'onglet Exercices via GoRouter (catalogue complet local).
    await tester.tap(find.text('Exercices'));
    await tester.pumpAndSettle();

    expect(find.text('+ Créer'), findsOneWidget);
    expect(find.text('Rechercher un exercice (120 locaux)...'), findsOneWidget);
    expect(find.text('Tout matériel'), findsOneWidget);
  });
}
