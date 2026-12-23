import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/enums.dart';
import '../../../core/theme/fonte_colors.dart';
import '../../../core/theme/fonte_spacing.dart';
import '../../../core/theme/fonte_typography.dart';
import '../../../core/utils/french_format.dart';
import '../application/monthly_calendar_provider.dart';

const List<String> _frenchMonthsCapitalized = <String>[
  'Janvier',
  'Février',
  'Mars',
  'Avril',
  'Mai',
  'Juin',
  'Juillet',
  'Août',
  'Septembre',
  'Octobre',
  'Novembre',
  'Décembre',
];

const List<String> _frenchMonthsLowercase = <String>[
  'janvier',
  'février',
  'mars',
  'avril',
  'mai',
  'juin',
  'juillet',
  'août',
  'septembre',
  'octobre',
  'novembre',
  'décembre',
];

const List<String> _weekdayHeaders = <String>[
  'L',
  'M',
  'M',
  'J',
  'V',
  'S',
  'D',
];

String _formatMonthYear(DateTime month) {
  return '${_frenchMonthsCapitalized[month.month - 1]} ${month.year}';
}

String _formatFullFrenchDate(DateTime date) {
  return '${date.day} ${_frenchMonthsLowercase[date.month - 1]} ${date.year}';
}

/// Écran Profil & Données — Calendrier mensuel interactif et confidentialité locale.
class ProfileCalendarScreen extends ConsumerWidget {
  const ProfileCalendarScreen({
    super.key,
    this.preferencesSection,
  });

  /// Emplacement optionnel permettant d'injecter la section des préférences
  /// d'entraînement (wakelock, son/vibration, etc.) lors de l'intégration.
  final Widget? preferencesSection;

  Future<void> _openDayWorkoutsSheet(
    BuildContext context,
    WidgetRef ref,
    DateTime date,
    List<Workout> workouts,
  ) async {
    final colors = FonteColors.of(context);
    final duplicatedName = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.surfaceContainer,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(FonteRadius.lg),
        ),
        side: BorderSide(color: colors.outlineVariant, width: 1),
      ),
      builder: (sheetContext) {
        return _PastWorkoutDetailSheet(
          date: date,
          workouts: workouts,
        );
      },
    );

    if (duplicatedName != null && context.mounted) {
      final typography = FonteTypography.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: colors.surfaceContainerHigh,
          content: Text(
            'Routine « $duplicatedName » créée localement.',
            style: typography.bodyMd,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final typography = FonteTypography.of(context);
    final calendarAsync = ref.watch(monthlyCalendarProvider);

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
          // 1. En-tête
          Text(
            'Profil & Données',
            style: typography.displayLgMobile,
          ),

          const SizedBox(height: FonteSpacing.section),

          // 2. Calendrier mensuel interactif
          calendarAsync.when(
            loading: () => const _CalendarCardSkeleton(),
            error: (_, _) => _CalendarErrorCard(
              onRetry: () =>
                  ref.read(monthlyCalendarProvider.notifier).refresh(),
            ),
            data: (state) => _MonthlyCalendarCard(
              state: state,
              onPreviousMonth: () =>
                  ref.read(monthlyCalendarProvider.notifier).previousMonth(),
              onNextMonth: () =>
                  ref.read(monthlyCalendarProvider.notifier).nextMonth(),
              onDayTap: (day, workouts) {
                final date = DateTime(
                  state.displayedMonth.year,
                  state.displayedMonth.month,
                  day,
                );
                _openDayWorkoutsSheet(context, ref, date, workouts);
              },
            ),
          ),

          const SizedBox(height: FonteSpacing.section),

          // 3. Carte Confidentialité Héro
          _PrivacyHeroCard(
            totalCompletedWorkouts:
                calendarAsync.value?.totalCompletedWorkoutsCount ?? 0,
          ),

          // 4. Emplacement optionnel des préférences d'entraînement
          if (preferencesSection != null) ...<Widget>[
            const SizedBox(height: FonteSpacing.section),
            preferencesSection!,
          ],
        ],
      ),
    );
  }
}

class _MonthlyCalendarCard extends StatelessWidget {
  const _MonthlyCalendarCard({
    required this.state,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onDayTap,
  });

  final MonthlyCalendarState state;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final void Function(int day, List<Workout> workouts) onDayTap;

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);

    final month = state.displayedMonth;
    final firstDay = DateTime(month.year, month.month, 1);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final leadingBlanks = firstDay.weekday - DateTime.monday;
    final totalCells = leadingBlanks + daysInMonth;
    final rowCount = (totalCells / 7).ceil();

    final monthCount = state.monthWorkoutsCount;
    final monthCountLabel = monthCount <= 1
        ? '$monthCount séance ce mois-ci'
        : '$monthCount séances ce mois-ci';

    return Container(
      padding: const EdgeInsets.all(FonteSpacing.lg),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: FonteRadius.borderMd,
        border: Border.all(color: colors.outlineVariant, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // En-tête du mois avec boutons précédent / suivant (>= 48x48 dp)
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      _formatMonthYear(month),
                      style: typography.headlineMd,
                    ),
                    const SizedBox(height: FonteSpacing.xs),
                    Text(
                      monthCountLabel,
                      style: typography.monoSm.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: const Key('calendar_prev_month'),
                onPressed: onPreviousMonth,
                tooltip: 'Mois précédent',
                constraints: const BoxConstraints(
                  minWidth: FonteSpacing.minTouchTarget,
                  minHeight: FonteSpacing.minTouchTarget,
                ),
                icon: Icon(
                  Icons.chevron_left,
                  color: colors.onSurfaceVariant,
                ),
              ),
              IconButton(
                key: const Key('calendar_next_month'),
                onPressed: onNextMonth,
                tooltip: 'Mois suivant',
                constraints: const BoxConstraints(
                  minWidth: FonteSpacing.minTouchTarget,
                  minHeight: FonteSpacing.minTouchTarget,
                ),
                icon: Icon(
                  Icons.chevron_right,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),

          const SizedBox(height: FonteSpacing.md),

          // En-têtes des jours de la semaine (L M M J V S D)
          Row(
            children: <Widget>[
              for (final dayLabel in _weekdayHeaders)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: FonteSpacing.xs,
                    ),
                    child: Center(
                      child: Text(
                        dayLabel,
                        style: typography.monoSm.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),

          const SizedBox(height: FonteSpacing.xs),

          // Grille des jours
          for (var row = 0; row < rowCount; row++)
            Row(
              children: <Widget>[
                for (var col = 0; col < 7; col++)
                  Expanded(
                    child: _buildDayCell(
                      context: context,
                      cellIndex: row * 7 + col,
                      leadingBlanks: leadingBlanks,
                      daysInMonth: daysInMonth,
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildDayCell({
    required BuildContext context,
    required int cellIndex,
    required int leadingBlanks,
    required int daysInMonth,
  }) {
    final day = cellIndex - leadingBlanks + 1;
    if (day < 1 || day > daysInMonth) {
      return const SizedBox(height: FonteSpacing.minTouchTarget);
    }

    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);
    final workouts = state.workoutsByDay[day];
    final hasWorkout = workouts != null && workouts.isNotEmpty;

    if (!hasWorkout) {
      return SizedBox(
        height: FonteSpacing.minTouchTarget,
        child: Center(
          child: Text(
            '$day',
            style: typography.monoSm.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    return Semantics(
      button: true,
      label: 'Jour $day, ${workouts.length} séance enregistrée',
      child: InkWell(
        key: Key('calendar_active_day_$day'),
        onTap: () => onDayTap(day, workouts),
        borderRadius: FonteRadius.borderFull,
        child: SizedBox(
          height: FonteSpacing.minTouchTarget,
          child: Center(
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: colors.primary,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text(
                '$day',
                style: typography.monoSm.copyWith(
                  color: colors.onPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PrivacyHeroCard extends StatelessWidget {
  const _PrivacyHeroCard({
    required this.totalCompletedWorkouts,
  });

  final int totalCompletedWorkouts;

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);

    final sessionsText = totalCompletedWorkouts <= 1
        ? '$totalCompletedWorkouts séance enregistrée'
        : '$totalCompletedWorkouts séances enregistrées';

    return Container(
      padding: const EdgeInsets.all(FonteSpacing.lg),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: FonteRadius.borderMd,
        border: Border.all(color: colors.success, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: colors.successTint15,
                  borderRadius: FonteRadius.borderBase,
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.shield_outlined,
                  size: 20,
                  color: colors.success,
                ),
              ),
              const SizedBox(width: FonteSpacing.sm),
              Expanded(
                child: Text(
                  '100 % sur votre appareil',
                  style: typography.headlineMd,
                ),
              ),
            ],
          ),
          const SizedBox(height: FonteSpacing.sm),
          Text(
            '$sessionsText · 0 octet transmis',
            style: typography.monoSm.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _PastWorkoutDetailSheet extends ConsumerStatefulWidget {
  const _PastWorkoutDetailSheet({
    required this.date,
    required this.workouts,
  });

  final DateTime date;
  final List<Workout> workouts;

  @override
  ConsumerState<_PastWorkoutDetailSheet> createState() =>
      _PastWorkoutDetailSheetState();
}

class _PastWorkoutDetailSheetState
    extends ConsumerState<_PastWorkoutDetailSheet> {
  int _selectedIndex = 0;
  Future<PastWorkoutDetail?>? _detailFuture;
  bool _isDuplicating = false;

  @override
  void initState() {
    super.initState();
    _loadSelectedWorkout();
  }

  void _loadSelectedWorkout() {
    final workout = widget.workouts[_selectedIndex];
    _detailFuture = ref
        .read(monthlyCalendarProvider.notifier)
        .loadWorkoutDetail(workout.id);
  }

  Future<void> _handleDuplicate(Workout workout) async {
    if (_isDuplicating) return;
    setState(() => _isDuplicating = true);

    try {
      await ref
          .read(monthlyCalendarProvider.notifier)
          .duplicateWorkoutAsRoutine(workout.id);
      if (mounted) {
        final name = workout.name.trim().isEmpty
            ? 'Routine copiée'
            : '${workout.name.trim()} (Copie)';
        Navigator.of(context).pop(name);
      }
    } finally {
      if (mounted) {
        setState(() => _isDuplicating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);
    final selectedWorkout = widget.workouts[_selectedIndex];

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            FonteSpacing.lg,
            FonteSpacing.md,
            FonteSpacing.lg,
            FonteSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // Poignée (drag handle)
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
              const SizedBox(height: FonteSpacing.md),

              // Sélecteur si plusieurs séances le même jour
              if (widget.workouts.length > 1) ...<Widget>[
                Wrap(
                  spacing: FonteSpacing.sm,
                  runSpacing: FonteSpacing.xs,
                  children: <Widget>[
                    for (var i = 0; i < widget.workouts.length; i++)
                      ChoiceChip(
                        label: Text(widget.workouts[i].name),
                        selected: i == _selectedIndex,
                        onSelected: (selected) {
                          if (!selected || i == _selectedIndex) return;
                          setState(() {
                            _selectedIndex = i;
                            _loadSelectedWorkout();
                          });
                        },
                      ),
                  ],
                ),
                const SizedBox(height: FonteSpacing.md),
              ],

              // Titre & métadonnées de la séance
              Text(
                selectedWorkout.name,
                style: typography.headlineMd,
              ),
              const SizedBox(height: FonteSpacing.xs),
              Text(
                '${_formatFullFrenchDate(widget.date)} · '
                '${FrenchFormat.elapsedHms(Duration(seconds: selectedWorkout.durationSeconds))}',
                style: typography.monoSm.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),

              const SizedBox(height: FonteSpacing.lg),

              // Exercices et séries
              Flexible(
                child: FutureBuilder<PastWorkoutDetail?>(
                  future: _detailFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(
                          vertical: FonteSpacing.xl,
                        ),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }

                    final detail = snapshot.data;
                    if (detail == null || detail.exercises.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: FonteSpacing.lg,
                        ),
                        child: Text(
                          'Aucune série enregistrée pour cette séance.',
                          style: typography.bodyMd.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      );
                    }

                    return ListView.separated(
                      shrinkWrap: true,
                      itemCount: detail.exercises.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: FonteSpacing.sm),
                      itemBuilder: (context, index) {
                        final group = detail.exercises[index];
                        return _PastExerciseDetailCard(group: group);
                      },
                    );
                  },
                ),
              ),

              const SizedBox(height: FonteSpacing.lg),

              // CTA principal : Dupliquer en routine
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const Key('duplicate_workout_as_routine_button'),
                  onPressed: _isDuplicating
                      ? null
                      : () => _handleDuplicate(selectedWorkout),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(
                      double.infinity,
                      FonteSpacing.minTouchTarget,
                    ),
                    shape: const RoundedRectangleBorder(
                      borderRadius: FonteRadius.borderMd,
                    ),
                  ),
                  icon: const Icon(Icons.copy_all, size: 20),
                  label: const Text('Dupliquer en routine'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PastExerciseDetailCard extends StatelessWidget {
  const _PastExerciseDetailCard({required this.group});

  final PastWorkoutExerciseGroup group;

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);

    return Container(
      padding: const EdgeInsets.all(FonteSpacing.md),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHigh,
        borderRadius: FonteRadius.borderBase,
        border: Border.all(color: colors.outlineVariant, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  group.exercise.name,
                  style: typography.titleMd,
                ),
              ),
              if (group.supersetGroupId != null) ...<Widget>[
                const SizedBox(width: FonteSpacing.sm),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: FonteSpacing.sm,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: colors.primaryTint15,
                    borderRadius: FonteRadius.borderFull,
                  ),
                  child: Text(
                    'SUPERSET',
                    style: typography.monoSm.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: FonteSpacing.sm),
          for (var i = 0; i < group.sets.length; i++) ...<Widget>[
            _PastSetRow(
              setIndex: i + 1,
              workoutSet: group.sets[i],
            ),
            if (i < group.sets.length - 1)
              const SizedBox(height: FonteSpacing.xs),
          ],
        ],
      ),
    );
  }
}

class _PastSetRow extends StatelessWidget {
  const _PastSetRow({
    required this.setIndex,
    required this.workoutSet,
  });

  final int setIndex;
  final WorkoutSet workoutSet;

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);

    final badgeText = workoutSet.setType == WorkoutSetType.normal
        ? '$setIndex'
        : workoutSet.setType.badge;
    final weightStr = workoutSet.weightKg != null
        ? '${FrenchFormat.weightInput(workoutSet.weightKg)}${FrenchFormat.nbsp}kg'
        : '—';
    final repsStr = workoutSet.reps != null ? '${workoutSet.reps} reps' : '—';

    return Row(
      children: <Widget>[
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: FonteRadius.borderSm,
            border: Border.all(color: colors.outlineVariant, width: 1),
          ),
          child: Text(
            badgeText,
            style: typography.monoSm.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(width: FonteSpacing.sm),
        Expanded(
          child: Text(
            '$weightStr × $repsStr',
            style: typography.monoMd.copyWith(
              color: colors.onSurface,
            ),
          ),
        ),
        if (workoutSet.isPr)
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: FonteSpacing.sm,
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
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      ],
    );
  }
}

class _CalendarCardSkeleton extends StatelessWidget {
  const _CalendarCardSkeleton();

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    return Container(
      height: 280,
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: FonteRadius.borderMd,
        border: Border.all(color: colors.outlineVariant, width: 1),
      ),
    );
  }
}

class _CalendarErrorCard extends StatelessWidget {
  const _CalendarErrorCard({required this.onRetry});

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
            'Impossible de charger le calendrier local.',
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
