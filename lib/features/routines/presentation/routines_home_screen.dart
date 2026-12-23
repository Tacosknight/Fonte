import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/theme/fonte_colors.dart';
import '../../../core/theme/fonte_spacing.dart';
import '../../../core/theme/fonte_typography.dart';
import '../../../core/utils/french_format.dart';
import '../../active_workout/application/active_workout_controller.dart';
import '../application/routines_home_provider.dart';

/// Écran 01 — Accueil & Routines (avec état vide fidèle à Stitch & `DESIGN.md`).
class RoutinesHomeScreen extends ConsumerWidget {
  const RoutinesHomeScreen({super.key});

  Future<void> _startFreeWorkout(BuildContext context, WidgetRef ref) async {
    await ref.read(activeWorkoutControllerProvider.notifier).startFreeWorkout();
    if (context.mounted) {
      context.push(FonteRoutes.activeWorkout);
    }
  }

  Future<void> _startRoutineWorkout(
    BuildContext context,
    WidgetRef ref,
    int routineId,
  ) async {
    await ref
        .read(activeWorkoutControllerProvider.notifier)
        .startFromRoutine(routineId);
    if (context.mounted) {
      context.push(FonteRoutes.activeWorkout);
    }
  }

  Future<void> _showCreateRoutineDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    context.push(FonteRoutes.routineNew);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);
    final homeAsync = ref.watch(routinesHomeProvider);
    final activeWorkoutAsync = ref.watch(activeWorkoutControllerProvider);
    final activeWorkout = activeWorkoutAsync.value;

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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Flexible(
                child: Text(
                  'Fonte',
                  style: typography.displayLgMobile,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: FonteSpacing.sm),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: FonteSpacing.md,
                  vertical: FonteSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: colors.surfaceContainer,
                  borderRadius: FonteRadius.borderFull,
                  border: Border.all(color: colors.outlineVariant, width: 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.shield_outlined,
                      size: 14,
                      color: colors.success,
                    ),
                    const SizedBox(width: FonteSpacing.xs),
                    Text(
                      '100% Local · Hors ligne',
                      style: typography.labelSm.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: FonteSpacing.section),

          // 2. Weekly Momentum Strip (3 equal columns)
          homeAsync.when(
            loading: () => const _WeeklyStripSkeleton(),
            error: (_, _) => const _WeeklyMomentumStrip(
              sessionsText: '0 / 4',
              volumeText: '0,0\u00A0t',
              streakText: '0\u00A0sem.',
            ),
            data: (data) => _WeeklyMomentumStrip(
              sessionsText:
                  '${data.weeklyWorkoutsCount} / ${data.weeklyTargetWorkouts}',
              volumeText: FrenchFormat.tonnageInTonnes(data.weeklyVolumeKg),
              streakText: '${data.streakWeeks}${FrenchFormat.nbsp}sem.',
            ),
          ),

          const SizedBox(height: FonteSpacing.section),

          // 3. Primary CTA (ou reprise de la séance active si en cours)
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () {
                if (activeWorkout != null) {
                  context.push(FonteRoutes.activeWorkout);
                } else {
                  _startFreeWorkout(context, ref);
                }
              },
              style: FilledButton.styleFrom(
                minimumSize: const Size(
                  double.infinity,
                  FonteSpacing.heroButtonHeight,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: FonteSpacing.xl,
                  vertical: FonteSpacing.md,
                ),
                shape: const RoundedRectangleBorder(
                  borderRadius: FonteRadius.borderMd,
                ),
                textStyle: typography.titleMd,
              ),
              icon: const Icon(Icons.play_arrow, size: 22),
              label: Text(
                activeWorkout != null
                    ? 'Reprendre : ${activeWorkout.workout.name}'
                    : 'Démarrer une séance libre',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),

          const SizedBox(height: FonteSpacing.section),

          // 4. Routines Section Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                child: Text(
                  'Mes routines (Illimité)',
                  style: typography.headlineMd,
                ),
              ),
              const SizedBox(width: FonteSpacing.sm),
              OutlinedButton(
                onPressed: () => _showCreateRoutineDialog(context, ref),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(
                    horizontal: FonteSpacing.md,
                    vertical: FonteSpacing.xs,
                  ),
                  shape: const RoundedRectangleBorder(
                    borderRadius: FonteRadius.borderBase,
                  ),
                  textStyle: typography.labelMd.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: const Text('+ Nouvelle'),
              ),
            ],
          ),

          const SizedBox(height: FonteSpacing.md),

          // 5. Routines List / Loading / Empty State
          homeAsync.when(
            loading: () => const _RoutinesListSkeleton(),
            error: (error, _) => _RoutinesErrorCard(
              onRetry: () => ref.read(routinesHomeProvider.notifier).refresh(),
            ),
            data: (data) {
              if (data.routines.isEmpty) {
                return _EmptyRoutinesCard(
                  onCreateRoutine: () => _showCreateRoutineDialog(context, ref),
                  onImportCsv: () => context.go(FonteRoutes.profile),
                );
              }
              return Column(
                children: <Widget>[
                  for (var i = 0; i < data.routines.length; i++) ...<Widget>[
                    _RoutineInteractiveCard(
                      summary: data.routines[i],
                      onStart: () => _startRoutineWorkout(
                        context,
                        ref,
                        data.routines[i].routine.id,
                      ),
                      onEdit: () => context.push(
                        FonteRoutes.routineEdit(data.routines[i].routine.id),
                      ),
                    ),
                    if (i < data.routines.length - 1)
                      const SizedBox(height: FonteSpacing.md),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _WeeklyMomentumStrip extends StatelessWidget {
  const _WeeklyMomentumStrip({
    required this.sessionsText,
    required this.volumeText,
    required this.streakText,
  });

  final String sessionsText;
  final String volumeText;
  final String streakText;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: _KpiMetricCard(label: 'Séances', value: sessionsText),
          ),
          const SizedBox(width: FonteSpacing.sm),
          Expanded(
            child: _KpiMetricCard(label: 'Volume', value: volumeText),
          ),
          const SizedBox(width: FonteSpacing.sm),
          Expanded(
            child: _KpiMetricCard(label: 'Série', value: streakText),
          ),
        ],
      ),
    );
  }
}

class _KpiMetricCard extends StatelessWidget {
  const _KpiMetricCard({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);

    return Container(
      padding: const EdgeInsets.all(FonteSpacing.md),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: FonteRadius.borderMd,
        border: Border.all(color: colors.outlineVariant, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(
            label,
            style: typography.labelSm.copyWith(color: colors.onSurfaceVariant),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: FonteSpacing.xs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: typography.monoLg),
          ),
        ],
      ),
    );
  }
}

class _RoutineInteractiveCard extends StatelessWidget {
  const _RoutineInteractiveCard({
    required this.summary,
    required this.onStart,
    required this.onEdit,
  });

  final RoutineCardSummary summary;
  final VoidCallback onStart;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);

    return Material(
      color: colors.surfaceContainer,
      shape: RoundedRectangleBorder(
        borderRadius: FonteRadius.borderMd,
        side: BorderSide(color: colors.outlineVariant, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onStart,
        child: Padding(
          padding: const EdgeInsets.all(FonteSpacing.lg),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(summary.routine.name, style: typography.titleMd),
                    const SizedBox(height: FonteSpacing.xs),
                    Text(
                      summary.previewLine,
                      style: typography.bodySm.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: FonteSpacing.sm),
                    Text(
                      FrenchFormat.lastPerformed(summary.lastPerformedAt),
                      style: typography.monoSm.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: FonteSpacing.xs),
              IconButton(
                tooltip: 'Éditer ${summary.routine.name}',
                onPressed: onEdit,
                icon: Icon(
                  Icons.edit_outlined,
                  size: 20,
                  color: colors.onSurfaceVariant,
                ),
              ),
              Semantics(
                button: true,
                label: 'Démarrer ${summary.routine.name}',
                child: InkWell(
                  onTap: onStart,
                  borderRadius: FonteRadius.borderBase,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: FonteSpacing.minTouchTarget,
                      minHeight: FonteSpacing.minTouchTarget,
                    ),
                    child: Center(
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerHigh,
                          borderRadius: FonteRadius.borderBase,
                          border: Border.all(
                            color: colors.outlineVariant,
                            width: 1,
                          ),
                        ),
                        child: Icon(
                          Icons.play_arrow,
                          size: 22,
                          color: colors.primary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyRoutinesCard extends StatelessWidget {
  const _EmptyRoutinesCard({
    required this.onCreateRoutine,
    required this.onImportCsv,
  });

  final VoidCallback onCreateRoutine;
  final VoidCallback onImportCsv;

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
              Icons.playlist_add,
              size: 24,
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: FonteSpacing.md),
          Text(
            'Aucune routine créée — Créez vos programmes sans aucune limite',
            style: typography.titleMd,
          ),
          const SizedBox(height: FonteSpacing.lg),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: onCreateRoutine,
              child: const Text('Créer une routine'),
            ),
          ),
          const SizedBox(height: FonteSpacing.sm),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: onImportCsv,
              style: OutlinedButton.styleFrom(
                backgroundColor: colors.surfaceContainerHigh,
                side: BorderSide(color: colors.outline, width: 1),
              ),
              icon: Icon(
                Icons.upload_file,
                size: 18,
                color: colors.onSurfaceVariant,
              ),
              label: const Text('Importer depuis Strong / Hevy'),
            ),
          ),
        ],
      ),
    );
  }
}

class _WeeklyStripSkeleton extends StatelessWidget {
  const _WeeklyStripSkeleton();

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    return Row(
      children: <Widget>[
        for (var i = 0; i < 3; i++) ...<Widget>[
          Expanded(
            child: Container(
              height: 68,
              decoration: BoxDecoration(
                color: colors.surfaceContainer,
                borderRadius: FonteRadius.borderMd,
                border: Border.all(color: colors.outlineVariant, width: 1),
              ),
            ),
          ),
          if (i < 2) const SizedBox(width: FonteSpacing.sm),
        ],
      ],
    );
  }
}

class _RoutinesListSkeleton extends StatelessWidget {
  const _RoutinesListSkeleton();

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    return Column(
      children: <Widget>[
        for (var i = 0; i < 2; i++) ...<Widget>[
          Container(
            height: 96,
            decoration: BoxDecoration(
              color: colors.surfaceContainer,
              borderRadius: FonteRadius.borderMd,
              border: Border.all(color: colors.outlineVariant, width: 1),
            ),
          ),
          if (i == 0) const SizedBox(height: FonteSpacing.md),
        ],
      ],
    );
  }
}

class _RoutinesErrorCard extends StatelessWidget {
  const _RoutinesErrorCard({required this.onRetry});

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
            'Impossible de charger les routines locales.',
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
