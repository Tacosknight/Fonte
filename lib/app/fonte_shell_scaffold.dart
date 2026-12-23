import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/fonte_colors.dart';
import '../core/theme/fonte_spacing.dart';
import '../core/theme/fonte_typography.dart';

/// Coquille principale avec barre de navigation basse 4 onglets fidèle à `DESIGN.md`.
class FonteShellScaffold extends StatelessWidget {
  const FonteShellScaffold({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  void _onSelectTab(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);
    final currentIndex = navigationShell.currentIndex;

    const items = <({String label, IconData icon})>[
      (label: 'Séances', icon: Icons.fitness_center),
      (label: 'Exercices', icon: Icons.format_list_bulleted),
      (label: 'Progrès', icon: Icons.show_chart),
      (label: 'Profil', icon: Icons.person),
    ];

    return Scaffold(
      backgroundColor: colors.surface,
      body: navigationShell,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainer,
          border: Border(
            top: BorderSide(color: colors.outlineVariant, width: 1),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: FonteSpacing.xs),
            child: Row(
              children: <Widget>[
                for (var i = 0; i < items.length; i++)
                  Expanded(
                    child: InkWell(
                      onTap: () => _onSelectTab(i),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: FonteSpacing.minTouchTarget,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Icon(
                              items[i].icon,
                              size: 22,
                              color: i == currentIndex
                                  ? colors.primary
                                  : colors.onSurfaceVariant,
                            ),
                            const SizedBox(height: FonteSpacing.xs),
                            Text(
                              items[i].label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: typography.labelSm.copyWith(
                                color: i == currentIndex
                                    ? colors.primary
                                    : colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
