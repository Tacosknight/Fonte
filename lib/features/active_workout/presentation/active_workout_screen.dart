import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/enums.dart';
import '../../../core/services/training_preferences_provider.dart';
import '../../../core/services/wakelock_service.dart';
import '../../../core/theme/fonte_colors.dart';
import '../../../core/theme/fonte_spacing.dart';
import '../../../core/theme/fonte_typography.dart';
import '../../../core/utils/french_format.dart';
import '../../routines/application/routines_home_provider.dart';
import '../application/active_workout_controller.dart';
import '../application/active_workout_queries.dart';
import '../application/active_workout_state.dart';
import 'plate_calculator_sheet.dart';

/// Écran 02 — Séance en cours (conforme à `DESIGN.md`).
class ActiveWorkoutScreen extends ConsumerStatefulWidget {
  const ActiveWorkoutScreen({super.key});

  @override
  ConsumerState<ActiveWorkoutScreen> createState() =>
      _ActiveWorkoutScreenState();
}

class _ActiveWorkoutScreenState extends ConsumerState<ActiveWorkoutScreen> {
  Timer? _ticker;
  DateTime _now = DateTime.now();
  late final WakelockService _wakelockService;

  @override
  void initState() {
    super.initState();
    _wakelockService = ref.read(wakelockServiceProvider);
    final keepScreenOn = ref.read(trainingPreferencesProvider).keepScreenOn;
    unawaited(_wakelockService.setEnabled(keepScreenOn));

    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _now = DateTime.now());
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    unawaited(_wakelockService.setEnabled(false));
    super.dispose();
  }

  Future<void> _finishWorkout() async {
    await ref.read(activeWorkoutControllerProvider.notifier).finishWorkout();
    await ref.read(routinesHomeProvider.notifier).refresh();
    if (mounted) {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(FonteRoutes.routines);
      }
    }
  }

  Future<void> _openExercisePicker() async {
    final selected = await showModalBottomSheet<Exercise>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _ExercisePickerSheet(),
    );

    if (selected != null && mounted) {
      await ref
          .read(activeWorkoutControllerProvider.notifier)
          .addExercise(selected.id, initialSets: 3);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(
      trainingPreferencesProvider.select((prefs) => prefs.keepScreenOn),
      (_, next) {
        unawaited(_wakelockService.setEnabled(next));
      },
    );

    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);
    final workoutAsync = ref.watch(activeWorkoutControllerProvider);

    return Scaffold(
      backgroundColor: colors.surface,
      body: workoutAsync.when(
        loading: () => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(FonteSpacing.page),
            child: Column(
              children: <Widget>[
                Container(
                  height: 64,
                  decoration: BoxDecoration(
                    color: colors.surfaceContainer,
                    borderRadius: FonteRadius.borderMd,
                    border: Border.all(color: colors.outlineVariant, width: 1),
                  ),
                ),
                const SizedBox(height: FonteSpacing.lg),
                Container(
                  height: 220,
                  decoration: BoxDecoration(
                    color: colors.surfaceContainer,
                    borderRadius: FonteRadius.borderMd,
                    border: Border.all(color: colors.outlineVariant, width: 1),
                  ),
                ),
              ],
            ),
          ),
        ),
        error: (_, _) => SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(FonteSpacing.page),
              child: Text(
                'Erreur lors du chargement de la séance active.',
                style: typography.titleMd,
              ),
            ),
          ),
        ),
        data: (activeState) {
          if (activeState == null) {
            return _NoActiveWorkoutView(
              onStartFree: () => ref
                  .read(activeWorkoutControllerProvider.notifier)
                  .startFreeWorkout(),
              onBack: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go(FonteRoutes.routines);
                }
              },
            );
          }

          final workout = activeState.workout;
          final elapsed = _now.difference(workout.startedAt);
          final restEndAt = workout.restTimerEndAt;
          final restRemaining =
              restEndAt != null ? restEndAt.difference(_now) : Duration.zero;
          final showRestBanner =
              restEndAt != null && restRemaining.inSeconds > 0;

          return Column(
            children: <Widget>[
              // 1. Sticky Dark Top Bar
              _ActiveWorkoutTopBar(
                workoutName: workout.name,
                elapsedText: FrenchFormat.elapsedHms(elapsed),
                onCollapse: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go(FonteRoutes.routines);
                  }
                },
                onFinish: _finishWorkout,
              ),

              // 2. Live Rest Timer Banner
              if (showRestBanner)
                _RestTimerBanner(
                  remaining: restRemaining,
                  totalSeconds: workout.restTimerDurationSeconds ?? 90,
                  onMinus15: () => ref
                      .read(activeWorkoutControllerProvider.notifier)
                      .adjustRestTimer(-15),
                  onPlus15: () => ref
                      .read(activeWorkoutControllerProvider.notifier)
                      .adjustRestTimer(15),
                  onSkip: () => ref
                      .read(activeWorkoutControllerProvider.notifier)
                      .skipRestTimer(),
                ),

              // 3. Main Workout Exercise Cards
              Expanded(
                child: activeState.exercises.isEmpty
                    ? ListView(
                        padding: const EdgeInsets.all(FonteSpacing.page),
                        children: <Widget>[
                          _EmptyExercisesInWorkoutCard(
                            onAddExercise: _openExercisePicker,
                          ),
                        ],
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(FonteSpacing.page),
                        itemCount: activeState.exercises.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: FonteSpacing.lg),
                        itemBuilder: (context, index) {
                          final group = activeState.exercises[index];
                          return _WorkoutExerciseCard(group: group);
                        },
                      ),
              ),

              // 4. Bottom Utility Bar
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surface,
                  border: Border(
                    top: BorderSide(color: colors.outlineVariant, width: 1),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: FonteSpacing.page,
                      vertical: FonteSpacing.md,
                    ),
                    child: SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: _openExercisePicker,
                        child: const Text('+ Ajouter un exercice'),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ActiveWorkoutTopBar extends StatelessWidget {
  const _ActiveWorkoutTopBar({
    required this.workoutName,
    required this.elapsedText,
    required this.onCollapse,
    required this.onFinish,
  });

  final String workoutName;
  final String elapsedText;
  final VoidCallback onCollapse;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(
          bottom: BorderSide(color: colors.outlineVariant, width: 1),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: FonteSpacing.page,
            vertical: FonteSpacing.md,
          ),
          child: Row(
            children: <Widget>[
              Semantics(
                button: true,
                label: 'Réduire la séance',
                child: InkWell(
                  onTap: onCollapse,
                  borderRadius: FonteRadius.borderBase,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: FonteSpacing.minTouchTarget,
                      minHeight: FonteSpacing.minTouchTarget,
                    ),
                    child: Center(
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: colors.surfaceContainer,
                          borderRadius: FonteRadius.borderBase,
                          border: Border.all(
                            color: colors.outlineVariant,
                            width: 1,
                          ),
                        ),
                        child: Icon(
                          Icons.expand_more,
                          size: 22,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: FonteSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      workoutName,
                      style: typography.headlineMd,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      elapsedText,
                      style: typography.monoSm.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: FonteSpacing.sm),
              FilledButton(
                onPressed: onFinish,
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
                child: const Text('Terminer'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RestTimerBanner extends StatelessWidget {
  const _RestTimerBanner({
    required this.remaining,
    required this.totalSeconds,
    required this.onMinus15,
    required this.onPlus15,
    required this.onSkip,
  });

  final Duration remaining;
  final int totalSeconds;
  final VoidCallback onMinus15;
  final VoidCallback onPlus15;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);
    final progress = totalSeconds > 0
        ? (remaining.inSeconds / totalSeconds).clamp(0.0, 1.0)
        : 0.0;

    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        border: Border(
          bottom: BorderSide(color: colors.outlineVariant, width: 1),
        ),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: FonteSpacing.page,
        vertical: FonteSpacing.sm,
      ),
      child: Column(
        children: <Widget>[
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: FonteSpacing.sm,
              runSpacing: FonteSpacing.xs,
              children: <Widget>[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(Icons.timer_outlined, size: 18, color: colors.primary),
                    const SizedBox(width: FonteSpacing.xs),
                    Text(
                      'Repos · ${FrenchFormat.countdownMs(remaining)}',
                      style: typography.monoMd,
                    ),
                  ],
                ),
                Wrap(
                  spacing: FonteSpacing.xs,
                  children: <Widget>[
                    _TimerPillButton(
                      label: '-15s',
                      isMono: true,
                      onTap: onMinus15,
                    ),
                    _TimerPillButton(
                      label: '+15s',
                      isMono: true,
                      onTap: onPlus15,
                    ),
                    _TimerPillButton(
                      label: 'Passer',
                      isMono: false,
                      onTap: onSkip,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: FonteSpacing.sm),
          ClipRRect(
            borderRadius: FonteRadius.borderFull,
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 4,
              backgroundColor: colors.surfaceContainerHigh,
              valueColor: AlwaysStoppedAnimation<Color>(colors.primary),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimerPillButton extends StatelessWidget {
  const _TimerPillButton({
    required this.label,
    required this.isMono,
    required this.onTap,
  });

  final String label;
  final bool isMono;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);

    return InkWell(
      onTap: onTap,
      borderRadius: FonteRadius.borderFull,
      child: Container(
        constraints: const BoxConstraints(minHeight: 32),
        padding: const EdgeInsets.symmetric(
          horizontal: FonteSpacing.sm,
          vertical: FonteSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: colors.surfaceContainerHigh,
          borderRadius: FonteRadius.borderFull,
          border: Border.all(color: colors.outlineVariant, width: 1),
        ),
        child: Text(
          label,
          style: isMono
              ? typography.monoSm.copyWith(color: colors.onSurface)
              : typography.labelSm.copyWith(color: colors.onSurfaceVariant),
        ),
      ),
    );
  }
}

class _WorkoutExerciseCard extends ConsumerWidget {
  const _WorkoutExerciseCard({required this.group});

  final ActiveWorkoutExerciseGroup group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);
    final previousSetsAsync =
        ref.watch(previousExerciseSetsProvider(group.exercise.id));
    final previousSets = previousSetsAsync.value ?? const <WorkoutSet>[];

    // Première série non validée = série active mise en surbrillance.
    final activeSetId = group.sets
        .where((s) => !s.set.isCompleted)
        .map((s) => s.set.id)
        .firstOrNull;

    var workingSetCounter = 0;

    return Container(
      padding: const EdgeInsets.all(FonteSpacing.lg),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: FonteRadius.borderMd,
        border: Border.all(color: colors.outlineVariant, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // Card Header
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(group.exercise.name, style: typography.headlineMd),
                    if (group.exercise.notes != null &&
                        group.exercise.notes!.isNotEmpty) ...<Widget>[
                      const SizedBox(height: FonteSpacing.xs),
                      Text(
                        'Note : ${group.exercise.notes!}',
                        style: typography.monoSm.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: FonteSpacing.sm),
              _CompactIconFrame(
                icon: Icons.fitness_center,
                tooltip: 'Calculateur de disques',
                onTap: () {
                  final initialWeight = group.sets
                          .map((s) => s.set.weightKg)
                          .whereType<double>()
                          .where((w) => w > 0)
                          .lastOrNull ??
                      60.0;
                  showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    builder: (_) => PlateCalculatorSheet(
                      initialWeightKg: initialWeight,
                    ),
                  );
                },
              ),
            ],
          ),

          const SizedBox(height: FonteSpacing.md),

          // Column Headers (flex 2 : 3 : 3 : 2 : 2)
          Container(
            padding: const EdgeInsets.only(bottom: FonteSpacing.xs),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: colors.outlineVariant, width: 1),
              ),
            ),
            child: Row(
              children: <Widget>[
                _GridHeaderCell(label: 'Série', flex: 2),
                _GridHeaderCell(label: 'Précédent', flex: 3),
                _GridHeaderCell(label: 'Kg', flex: 3),
                _GridHeaderCell(label: 'Reps', flex: 2),
                _GridHeaderCell(label: 'OK', flex: 2),
              ],
            ),
          ),

          const SizedBox(height: FonteSpacing.xs),

          // Set Rows
          for (var i = 0; i < group.sets.length; i++) ...<Widget>[
            Builder(
              builder: (context) {
                final item = group.sets[i];
                if (item.set.setType != WorkoutSetType.warmup) {
                  workingSetCounter++;
                }
                final prev = i < previousSets.length ? previousSets[i] : null;
                return _WorkoutSetRow(
                  key: ValueKey<int>(item.set.id),
                  item: item,
                  displayNumber: workingSetCounter,
                  isActiveRow: item.set.id == activeSetId,
                  previousText:
                      FrenchFormat.previousSet(prev?.weightKg, prev?.reps),
                );
              },
            ),
            const SizedBox(height: FonteSpacing.xs),
          ],

          const SizedBox(height: FonteSpacing.sm),

          // Footer: + Ajouter une série
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () => ref
                  .read(activeWorkoutControllerProvider.notifier)
                  .addSet(
                    exerciseId: group.exercise.id,
                    exerciseOrder: group.exerciseOrder,
                  ),
              style: OutlinedButton.styleFrom(
                backgroundColor: colors.surfaceContainerHigh,
                side: BorderSide(color: colors.outlineVariant, width: 1),
                shape: const RoundedRectangleBorder(
                  borderRadius: FonteRadius.borderBase,
                ),
                textStyle: typography.labelMd.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: const Text('+ Ajouter une série'),
            ),
          ),
        ],
      ),
    );
  }
}

class _WorkoutSetRow extends ConsumerStatefulWidget {
  const _WorkoutSetRow({
    super.key,
    required this.item,
    required this.displayNumber,
    required this.isActiveRow,
    required this.previousText,
  });

  final ActiveWorkoutSetState item;
  final int displayNumber;
  final bool isActiveRow;
  final String previousText;

  @override
  ConsumerState<_WorkoutSetRow> createState() => _WorkoutSetRowState();
}

class _WorkoutSetRowState extends ConsumerState<_WorkoutSetRow> {
  late final TextEditingController _weightCtrl;
  late final TextEditingController _repsCtrl;

  @override
  void initState() {
    super.initState();
    _weightCtrl = TextEditingController(
      text: FrenchFormat.weightInput(widget.item.set.weightKg),
    );
    _repsCtrl = TextEditingController(
      text: widget.item.set.reps?.toString() ?? '',
    );
  }

  @override
  void didUpdateWidget(covariant _WorkoutSetRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    final formattedWeight = FrenchFormat.weightInput(widget.item.set.weightKg);
    if (FrenchFormat.parseWeight(_weightCtrl.text) !=
        widget.item.set.weightKg) {
      _weightCtrl.text = formattedWeight;
    }
    final formattedReps = widget.item.set.reps?.toString() ?? '';
    if (int.tryParse(_repsCtrl.text.trim()) != widget.item.set.reps) {
      _repsCtrl.text = formattedReps;
    }
  }

  @override
  void dispose() {
    _weightCtrl.dispose();
    _repsCtrl.dispose();
    super.dispose();
  }

  WorkoutSetType _nextSetType(WorkoutSetType current) {
    return switch (current) {
      WorkoutSetType.normal => WorkoutSetType.warmup,
      WorkoutSetType.warmup => WorkoutSetType.dropset,
      WorkoutSetType.dropset => WorkoutSetType.normal,
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);
    final set = widget.item.set;
    final isCompleted = set.isCompleted;

    final Color rowBg;
    final Border? rowBorder;
    if (isCompleted) {
      rowBg = colors.successTint10;
      rowBorder = null;
    } else if (widget.isActiveRow) {
      rowBg = colors.surfaceContainerHigh;
      rowBorder = Border.all(color: colors.outline, width: 1);
    } else {
      rowBg = Colors.transparent;
      rowBorder = null;
    }

    final inputBg =
        isCompleted ? colors.surfaceContainer : colors.surface;
    final inputBorderColor =
        widget.isActiveRow ? colors.outline : colors.outlineVariant;
    final inputTextColor = isCompleted || widget.isActiveRow
        ? colors.onSurface
        : colors.onSurfaceVariant;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: FonteSpacing.xs,
        vertical: FonteSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: rowBg,
        borderRadius: FonteRadius.borderBase,
        border: rowBorder,
      ),
      child: Row(
        children: <Widget>[
          // Col 1: Série (flex 2) — tap pour cycler normal / E / D
          Expanded(
            flex: 2,
            child: InkWell(
              onTap: () => ref
                  .read(activeWorkoutControllerProvider.notifier)
                  .updateSetType(set.id, _nextSetType(set.setType)),
              borderRadius: FonteRadius.borderSm,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 40),
                child: Center(
                  child: set.setType == WorkoutSetType.normal
                      ? Text(
                          '${widget.displayNumber}',
                          style: typography.monoMd.copyWith(
                            color: widget.isActiveRow
                                ? colors.primary
                                : (isCompleted
                                    ? colors.onSurface
                                    : colors.onSurfaceVariant),
                            fontWeight: widget.isActiveRow
                                ? FontWeight.w700
                                : FontWeight.w600,
                          ),
                        )
                      : Container(
                          width: 28,
                          height: 28,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerHigh,
                            borderRadius: FonteRadius.borderSm,
                            border: Border.all(
                              color: colors.outlineVariant,
                              width: 1,
                            ),
                          ),
                          child: Text(
                            set.setType.badge,
                            style: typography.monoSm.copyWith(
                              color: colors.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                ),
              ),
            ),
          ),

          // Col 2: Précédent (flex 3)
          Expanded(
            flex: 3,
            child: Text(
              widget.previousText,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: typography.monoSm.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),

          // Col 3: Kg + PR badge (flex 3)
          Expanded(
            flex: 3,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: SizedBox(
                      height: 40,
                      child: TextField(
                        controller: _weightCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        textAlign: TextAlign.center,
                        style: typography.monoMd.copyWith(
                          color: inputTextColor,
                          fontWeight: widget.isActiveRow
                              ? FontWeight.w700
                              : FontWeight.w600,
                        ),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: inputBg,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: FonteSpacing.xs,
                            vertical: FonteSpacing.sm,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: FonteRadius.borderBase,
                            borderSide: BorderSide(
                              color: inputBorderColor,
                              width: 1,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: FonteRadius.borderBase,
                            borderSide: BorderSide(
                              color: colors.primary,
                              width: 1,
                            ),
                          ),
                        ),
                        onChanged: (value) {
                          ref
                              .read(activeWorkoutControllerProvider.notifier)
                              .updateSetWeight(
                                set.id,
                                FrenchFormat.parseWeight(value),
                              );
                        },
                      ),
                    ),
                  ),
                  if (widget.item.isAnyPr) ...<Widget>[
                    const SizedBox(width: 2),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: FonteSpacing.xs,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colors.goldPr,
                        borderRadius: FonteRadius.borderFull,
                      ),
                      child: Text(
                        'PR',
                        style: typography.monoSm.copyWith(
                          color: colors.onGoldPr,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // Col 4: Reps (flex 2)
          Expanded(
            flex: 2,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: SizedBox(
                height: 40,
                child: TextField(
                  controller: _repsCtrl,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: typography.monoMd.copyWith(
                    color: inputTextColor,
                    fontWeight: widget.isActiveRow
                        ? FontWeight.w700
                        : FontWeight.w600,
                  ),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: inputBg,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: FonteSpacing.xs,
                      vertical: FonteSpacing.sm,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: FonteRadius.borderBase,
                      borderSide: BorderSide(
                        color: inputBorderColor,
                        width: 1,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: FonteRadius.borderBase,
                      borderSide: BorderSide(
                        color: colors.primary,
                        width: 1,
                      ),
                    ),
                  ),
                  onChanged: (value) {
                    ref
                        .read(activeWorkoutControllerProvider.notifier)
                        .updateSetReps(set.id, int.tryParse(value.trim()));
                  },
                ),
              ),
            ),
          ),

          // Col 5: OK check button (flex 2, cible tactile >= 48×48 dp)
          Expanded(
            flex: 2,
            child: Semantics(
              button: true,
              toggled: isCompleted,
              label: isCompleted
                  ? 'Série ${widget.displayNumber} validée'
                  : 'Valider la série ${widget.displayNumber}',
              child: InkWell(
                onTap: () {
                  if (!isCompleted &&
                      ref
                          .read(trainingPreferencesProvider)
                          .hapticFeedbackEnabled) {
                    unawaited(HapticFeedback.lightImpact());
                  }
                  ref
                      .read(activeWorkoutControllerProvider.notifier)
                      .toggleSetCompletion(
                        set.id,
                        startRestSeconds: 90,
                      );
                },
                borderRadius: FonteRadius.borderBase,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: FonteSpacing.minTouchTarget,
                    minHeight: FonteSpacing.minTouchTarget,
                  ),
                  child: Center(
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: isCompleted ? colors.success : colors.surface,
                        borderRadius: FonteRadius.borderBase,
                        border: isCompleted
                            ? null
                            : Border.all(
                                color: widget.isActiveRow
                                    ? colors.outline
                                    : colors.outlineVariant,
                                width: 1,
                              ),
                      ),
                      child: Icon(
                        Icons.check,
                        size: 20,
                        color: isCompleted
                            ? colors.onSuccess
                            : (widget.isActiveRow
                                ? colors.onSurface
                                : colors.onSurfaceVariant),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GridHeaderCell extends StatelessWidget {
  const _GridHeaderCell({required this.label, required this.flex});

  final String label;
  final int flex;

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);

    return Expanded(
      flex: flex,
      child: Text(
        label,
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: typography.labelSm.copyWith(color: colors.onSurfaceVariant),
      ),
    );
  }
}

class _CompactIconFrame extends StatelessWidget {
  const _CompactIconFrame({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);

    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: FonteRadius.borderBase,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: FonteSpacing.minTouchTarget,
            minHeight: FonteSpacing.minTouchTarget,
          ),
          child: Center(
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: colors.surfaceContainerHigh,
                borderRadius: FonteRadius.borderBase,
                border: Border.all(color: colors.outlineVariant, width: 1),
              ),
              child: Icon(icon, size: 18, color: colors.onSurfaceVariant),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyExercisesInWorkoutCard extends StatelessWidget {
  const _EmptyExercisesInWorkoutCard({required this.onAddExercise});

  final VoidCallback onAddExercise;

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
              Icons.fitness_center,
              size: 24,
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: FonteSpacing.md),
          Text(
            'Aucun exercice dans cette séance — Ajoutez votre premier mouvement.',
            style: typography.titleMd,
          ),
          const SizedBox(height: FonteSpacing.lg),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: onAddExercise,
              child: const Text('Ajouter un exercice'),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoActiveWorkoutView extends StatelessWidget {
  const _NoActiveWorkoutView({
    required this.onStartFree,
    required this.onBack,
  });

  final VoidCallback onStartFree;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(FonteSpacing.page),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(FonteSpacing.xl),
              decoration: BoxDecoration(
                color: colors.surfaceContainer,
                borderRadius: FonteRadius.borderMd,
                border: Border.all(color: colors.outlineVariant, width: 1),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Aucune séance en cours',
                    style: typography.headlineMd,
                  ),
                  const SizedBox(height: FonteSpacing.sm),
                  Text(
                    'Démarrez une séance libre ou revenez à vos routines.',
                    style: typography.bodyMd.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: FonteSpacing.lg),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: onStartFree,
                      child: const Text('Démarrer une séance libre'),
                    ),
                  ),
                  const SizedBox(height: FonteSpacing.sm),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: onBack,
                      child: const Text('Retour aux routines'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bottom sheet local permettant de sélectionner un exercice dans le catalogue Drift.
class _ExercisePickerSheet extends ConsumerStatefulWidget {
  const _ExercisePickerSheet();

  @override
  ConsumerState<_ExercisePickerSheet> createState() =>
      _ExercisePickerSheetState();
}

class _ExercisePickerSheetState extends ConsumerState<_ExercisePickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);
    final exercisesAsync = ref.watch(allExercisesProvider);

    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            FonteSpacing.page,
            FonteSpacing.md,
            FonteSpacing.page,
            FonteSpacing.lg,
          ),
          child: Column(
            children: <Widget>[
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.outline,
                  borderRadius: FonteRadius.borderFull,
                ),
              ),
              const SizedBox(height: FonteSpacing.md),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text('Choisir un exercice', style: typography.headlineLg),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: FonteSpacing.sm),
              TextField(
                autofocus: false,
                style: typography.bodyMd,
                decoration: InputDecoration(
                  hintText: 'Rechercher un exercice local...',
                  prefixIcon: Icon(
                    Icons.search,
                    size: 20,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                onChanged: (value) => setState(() => _query = value.trim().toLowerCase()),
              ),
              const SizedBox(height: FonteSpacing.md),
              Expanded(
                child: exercisesAsync.when(
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (_, _) => Center(
                    child: Text(
                      'Impossible de charger le catalogue.',
                      style: typography.bodyMd,
                    ),
                  ),
                  data: (exercises) {
                    final filtered = _query.isEmpty
                        ? exercises
                        : exercises
                            .where(
                              (e) =>
                                  e.name.toLowerCase().contains(_query) ||
                                  e.muscleGroup.labelFr
                                      .toLowerCase()
                                      .contains(_query) ||
                                  e.equipment.labelFr
                                      .toLowerCase()
                                      .contains(_query),
                            )
                            .toList(growable: false);

                    if (filtered.isEmpty) {
                      return Center(
                        child: Text(
                          'Aucun exercice trouvé pour cette recherche',
                          style: typography.bodyMd.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      );
                    }

                    return ListView.separated(
                      controller: scrollController,
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const Divider(),
                      itemBuilder: (context, index) {
                        final exercise = filtered[index];
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: FonteSpacing.xs,
                          ),
                          title: Text(exercise.name, style: typography.titleMd),
                          subtitle: Text(
                            '${exercise.equipment.labelFr} · ${exercise.muscleGroup.labelFr}',
                            style: typography.bodySm.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          onTap: () => Navigator.of(context).pop(exercise),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
