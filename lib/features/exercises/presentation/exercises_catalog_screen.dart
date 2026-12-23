import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/enums.dart';
import '../../../core/theme/fonte_colors.dart';
import '../../../core/theme/fonte_spacing.dart';
import '../../../core/theme/fonte_typography.dart';
import '../../../core/utils/french_format.dart';
import '../application/exercises_catalog_provider.dart';
import 'create_exercise_sheet.dart';

/// Écran catalogue d'exercices (recherche instantanée, filtres muscles/matériel,
/// état « Aucun résultat » et création d'exercices personnalisés) conforme à `DESIGN.md`.
class ExercisesCatalogScreen extends ConsumerStatefulWidget {
  const ExercisesCatalogScreen({super.key});

  @override
  ConsumerState<ExercisesCatalogScreen> createState() =>
      _ExercisesCatalogScreenState();
}

class _ExercisesCatalogScreenState
    extends ConsumerState<ExercisesCatalogScreen> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: ref.read(exerciseFilterProvider).query,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openCreateSheet({String initialName = ''}) async {
    final filter = ref.read(exerciseFilterProvider);
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);

    final created = await showModalBottomSheet<Exercise>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => CreateExerciseSheet(
        initialName: initialName,
        initialMuscleGroup: filter.muscleGroup,
        initialEquipment: filter.equipment,
      ),
    );

    if (created != null && mounted) {
      // Si l'exercice a été créé depuis une recherche sans résultat, on garde
      // le nom pour qu'il apparaisse immédiatement dans la liste.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: colors.surfaceContainerHigh,
          content: Text(
            'Exercice « ${created.name} » ajouté au catalogue local.',
            style: typography.bodyMd,
          ),
        ),
      );
    }
  }

  Future<void> _openExerciseDetail(ExerciseCatalogItem item) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _ExerciseDetailSheet(item: item),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);
    final filter = ref.watch(exerciseFilterProvider);
    final filterNotifier = ref.read(exerciseFilterProvider.notifier);
    final totalCount = ref.watch(exercisesCatalogProvider).value?.length ?? 0;
    final filteredAsync = ref.watch(filteredExercisesProvider);

    final searchPlaceholder = totalCount > 0
        ? 'Rechercher un exercice ($totalCount locaux)...'
        : 'Rechercher un exercice local...';

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          FonteSpacing.page,
          FonteSpacing.lg,
          FonteSpacing.page,
          FonteSpacing.section,
        ),
        children: <Widget>[
          // 1. Top Header
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Exercices',
                  style: typography.displayLgMobile,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: FonteSpacing.sm),
              FilledButton(
                onPressed: () => _openCreateSheet(),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(
                    horizontal: FonteSpacing.lg,
                    vertical: FonteSpacing.xs,
                  ),
                  shape: const RoundedRectangleBorder(
                    borderRadius: FonteRadius.borderFull,
                  ),
                  textStyle: typography.labelMd.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: const Text('+ Créer'),
              ),
            ],
          ),
          const SizedBox(height: FonteSpacing.lg),

          // 2. Instant Search Bar
          TextField(
            controller: _searchController,
            style: typography.bodyMd,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: searchPlaceholder,
              prefixIcon: Icon(
                Icons.search,
                size: 20,
                color: colors.onSurfaceVariant,
              ),
              suffixIcon: filter.query.isNotEmpty
                  ? IconButton(
                      tooltip: 'Effacer la recherche',
                      onPressed: () {
                        _searchController.clear();
                        filterNotifier.setQuery('');
                      },
                      icon: Icon(
                        Icons.close,
                        size: 18,
                        color: colors.onSurfaceVariant,
                      ),
                    )
                  : null,
            ),
            onChanged: filterNotifier.setQuery,
          ),
          const SizedBox(height: FonteSpacing.md),

          // 3. Two Horizontal Scrollable Filter Strips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                _MuscleFilterPill(
                  label: 'Tous',
                  selected: filter.muscleGroup == null,
                  onTap: () => filterNotifier.setMuscleGroup(null),
                ),
                for (final group in MuscleGroup.values) ...<Widget>[
                  const SizedBox(width: FonteSpacing.xs),
                  _MuscleFilterPill(
                    label: group.labelFr,
                    selected: filter.muscleGroup == group,
                    onTap: () => filterNotifier.setMuscleGroup(group),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: FonteSpacing.sm),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                _EquipmentFilterChip(
                  label: 'Tout matériel',
                  selected: filter.equipment == null,
                  onTap: () => filterNotifier.setEquipment(null),
                ),
                for (final equipment in EquipmentType.values) ...<Widget>[
                  const SizedBox(width: FonteSpacing.xs),
                  _EquipmentFilterChip(
                    label: equipment.labelFr,
                    selected: filter.equipment == equipment,
                    onTap: () => filterNotifier.setEquipment(equipment),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: FonteSpacing.lg),

          // 4. Filtered List / No-Results / Loading / Error
          filteredAsync.when(
            loading: () => const _CatalogLoadingSkeleton(),
            error: (_, _) => _CatalogErrorCard(
              onRetry: () =>
                  ref.read(exercisesCatalogProvider.notifier).refresh(),
            ),
            data: (items) {
              if (items.isEmpty) {
                return _NoResultsCard(
                  onCreateCustom: () => _openCreateSheet(
                    initialName: filter.query,
                  ),
                );
              }

              return Container(
                decoration: BoxDecoration(
                  color: colors.surfaceContainer,
                  borderRadius: FonteRadius.borderMd,
                  border: Border.all(color: colors.outlineVariant, width: 1),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: <Widget>[
                    for (var i = 0; i < items.length; i++) ...<Widget>[
                      _ExerciseListRow(
                        item: items[i],
                        onTap: () => _openExerciseDetail(items[i]),
                      ),
                      if (i < items.length - 1)
                        Divider(
                          height: 1,
                          thickness: 1,
                          color: colors.outlineVariant,
                        ),
                    ],
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _MuscleFilterPill extends StatelessWidget {
  const _MuscleFilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);

    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: FonteRadius.borderFull,
        child: Container(
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.symmetric(
            horizontal: FonteSpacing.md,
            vertical: FonteSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: selected ? colors.primary : colors.surfaceContainer,
            borderRadius: FonteRadius.borderFull,
            border: selected
                ? null
                : Border.all(color: colors.outlineVariant, width: 1),
          ),
          child: Center(
            child: Text(
              label,
              style: typography.labelMd.copyWith(
                color: selected ? colors.onPrimary : colors.onSurfaceVariant,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EquipmentFilterChip extends StatelessWidget {
  const _EquipmentFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);

    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: FonteRadius.borderBase,
        child: Container(
          constraints: const BoxConstraints(minHeight: 32),
          padding: const EdgeInsets.symmetric(
            horizontal: FonteSpacing.md,
            vertical: FonteSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: selected
                ? colors.surfaceContainerHigh
                : colors.surfaceContainer,
            borderRadius: FonteRadius.borderBase,
            border: Border.all(
              color: selected ? colors.outline : colors.outlineVariant,
              width: 1,
            ),
          ),
          child: Center(
            child: Text(
              label,
              style: typography.labelSm.copyWith(
                color: selected ? colors.onSurface : colors.onSurfaceVariant,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ExerciseListRow extends StatelessWidget {
  const _ExerciseListRow({
    required this.item,
    required this.onTap,
  });

  final ExerciseCatalogItem item;
  final VoidCallback onTap;

  IconData _iconForMuscle(MuscleGroup group) {
    return switch (group) {
      MuscleGroup.pectoraux => Icons.fitness_center,
      MuscleGroup.dos => Icons.swap_vert,
      MuscleGroup.jambes => Icons.directions_walk,
      MuscleGroup.epaules => Icons.height,
      MuscleGroup.bras => Icons.sports_martial_arts,
      MuscleGroup.abdos => Icons.grid_view,
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);
    final exercise = item.exercise;
    final oneRm = item.bestEstimatedOneRmKg;
    final oneRmLabel = oneRm != null && oneRm > 0
        ? '1RM : ${FrenchFormat.weightInput(oneRm.roundToDouble())}${FrenchFormat.nbsp}kg'
        : '1RM : —';

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(FonteSpacing.lg),
        child: Row(
          children: <Widget>[
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: colors.surfaceContainerHigh,
                borderRadius: FonteRadius.borderBase,
                border: Border.all(color: colors.outlineVariant, width: 1),
              ),
              child: Icon(
                _iconForMuscle(exercise.muscleGroup),
                size: 20,
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: FonteSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: FonteSpacing.xs,
                    runSpacing: FonteSpacing.xs,
                    children: <Widget>[
                      Text(
                        exercise.name,
                        style: typography.titleMd,
                      ),
                      if (exercise.isCustom)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: FonteSpacing.sm,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerHigh,
                            borderRadius: FonteRadius.borderFull,
                            border: Border.all(
                              color: colors.outline,
                              width: 1,
                            ),
                          ),
                          child: Text(
                            'Perso',
                            style: typography.labelSm.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: FonteSpacing.xs),
                  Text(
                    '${exercise.equipment.labelFr} · ${exercise.muscleGroup.labelFr}',
                    style: typography.bodySm.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: FonteSpacing.sm),
            Text(
              oneRmLabel,
              style: typography.monoSm.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoResultsCard extends StatelessWidget {
  const _NoResultsCard({required this.onCreateCustom});

  final VoidCallback onCreateCustom;

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);

    return Container(
      padding: const EdgeInsets.all(FonteSpacing.xl),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: FonteRadius.borderMd,
        border: Border.all(color: colors.outlineVariant, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: colors.surfaceContainerHigh,
              borderRadius: FonteRadius.borderBase,
              border: Border.all(color: colors.outlineVariant, width: 1),
            ),
            child: Icon(
              Icons.search_off,
              size: 24,
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: FonteSpacing.md),
          Text(
            'Aucun exercice trouvé pour cette recherche',
            style: typography.titleMd,
          ),
          const SizedBox(height: FonteSpacing.lg),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: onCreateCustom,
              child: const Text('Créer cet exercice personnalisé'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExerciseDetailSheet extends ConsumerWidget {
  const _ExerciseDetailSheet({required this.item});

  final ExerciseCatalogItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);
    final exercise = item.exercise;
    final oneRm = item.bestEstimatedOneRmKg;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          FonteSpacing.page,
          FonteSpacing.md,
          FonteSpacing.page,
          FonteSpacing.section,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.outline,
                  borderRadius: FonteRadius.borderFull,
                ),
              ),
            ),
            const SizedBox(height: FonteSpacing.lg),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(exercise.name, style: typography.headlineLg),
                ),
                const SizedBox(width: FonteSpacing.sm),
                IconButton(
                  tooltip: 'Fermer',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, size: 20),
                ),
              ],
            ),
            const SizedBox(height: FonteSpacing.sm),
            Wrap(
              spacing: FonteSpacing.xs,
              runSpacing: FonteSpacing.xs,
              children: <Widget>[
                _MetaBadge(label: exercise.muscleGroup.labelFr),
                _MetaBadge(label: exercise.equipment.labelFr),
                if (exercise.isCustom) const _MetaBadge(label: 'Perso'),
              ],
            ),
            const SizedBox(height: FonteSpacing.lg),
            Container(
              padding: const EdgeInsets.all(FonteSpacing.lg),
              decoration: BoxDecoration(
                color: colors.surfaceContainer,
                borderRadius: FonteRadius.borderMd,
                border: Border.all(color: colors.outlineVariant, width: 1),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    'Meilleur 1RM estimé (Epley)',
                    style: typography.bodyMd.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    oneRm != null && oneRm > 0
                        ? '${FrenchFormat.weightInput(oneRm.roundToDouble())}${FrenchFormat.nbsp}kg'
                        : '—',
                    style: typography.monoLg,
                  ),
                ],
              ),
            ),
            if (exercise.notes != null && exercise.notes!.isNotEmpty) ...<Widget>[
              const SizedBox(height: FonteSpacing.md),
              Text(
                exercise.notes!,
                style: typography.bodySm.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
            if (exercise.isCustom) ...<Widget>[
              const SizedBox(height: FonteSpacing.lg),
              OutlinedButton.icon(
                onPressed: () async {
                  final deleted = await ref
                      .read(exercisesCatalogProvider.notifier)
                      .deleteCustomExercise(exercise.id);
                  if (!context.mounted) return;
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: colors.surfaceContainerHigh,
                      content: Text(
                        deleted
                            ? 'Exercice personnalisé supprimé.'
                            : 'Impossible de supprimer un exercice déjà présent dans l’historique.',
                        style: typography.bodyMd,
                      ),
                    ),
                  );
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: colors.error,
                  side: BorderSide(color: colors.error, width: 1),
                ),
                icon: const Icon(Icons.delete_outline, size: 18),
                label: const Text('Supprimer cet exercice'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MetaBadge extends StatelessWidget {
  const _MetaBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: FonteSpacing.sm,
        vertical: FonteSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHigh,
        borderRadius: FonteRadius.borderBase,
        border: Border.all(color: colors.outlineVariant, width: 1),
      ),
      child: Text(
        label,
        style: typography.labelSm.copyWith(color: colors.onSurface),
      ),
    );
  }
}

class _CatalogLoadingSkeleton extends StatelessWidget {
  const _CatalogLoadingSkeleton();

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);

    return Column(
      children: <Widget>[
        for (var i = 0; i < 4; i++) ...<Widget>[
          Container(
            height: 72,
            decoration: BoxDecoration(
              color: colors.surfaceContainer,
              borderRadius: FonteRadius.borderMd,
              border: Border.all(color: colors.outlineVariant, width: 1),
            ),
          ),
          if (i < 3) const SizedBox(height: FonteSpacing.sm),
        ],
      ],
    );
  }
}

class _CatalogErrorCard extends StatelessWidget {
  const _CatalogErrorCard({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);

    return Container(
      padding: const EdgeInsets.all(FonteSpacing.lg),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: FonteRadius.borderMd,
        border: Border.all(color: colors.error, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Impossible de charger le catalogue local.',
            style: typography.titleMd,
          ),
          const SizedBox(height: FonteSpacing.md),
          OutlinedButton(
            onPressed: onRetry,
            child: const Text('Réessayer'),
          ),
        ],
      ),
    );
  }
}
