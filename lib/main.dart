import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/router.dart';
import 'core/theme/fonte_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: FonteApp()));
}

class FonteApp extends ConsumerWidget {
  const FonteApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(goRouterProvider);

    return MaterialApp.router(
      title: 'Fonte',
      debugShowCheckedModeBanner: false,
      theme: FonteTheme.dark(),
      darkTheme: FonteTheme.dark(),
      themeMode: ThemeMode.dark,
      routerConfig: router,
    );
  }
}
