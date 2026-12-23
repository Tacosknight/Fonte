import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/fonte_colors.dart';
import '../../../core/theme/fonte_spacing.dart';
import '../../../core/theme/fonte_typography.dart';
import '../../../core/utils/french_format.dart';
import '../application/body_metrics_provider.dart';
import '../data/analytics_repository.dart';
import '../domain/analytics_models.dart';

/// Segments disponibles dans l'écran Progrès.
enum ProgressTab {
  force('Force'),
  muscles('Muscles'),
  corps('Corps');

  const ProgressTab(this.labelFr);

  final String labelFr;
}

class _ForceTabOverview {
  const _ForceTabOverview({
    required this.summary30d,
    required this.recentPrs,
  });

  final AnalyticsSummary summary30d;
  final List<RecentPersonalRecord> recentPrs;
}

final _forceTabOverviewProvider = FutureProvider<_ForceTabOverview>((ref) async {
  final repo = ref.watch(analyticsRepositoryProvider);
  final summary = await repo.getSummary(range: AnalyticsTimeRange.days30);
  final prs = await repo.getRecentPersonalRecords(limit: 5);
  return _ForceTabOverview(summary30d: summary, recentPrs: prs);
});

final _trackedExercisesProvider =
    FutureProvider<List<TrackedExerciseOption>>((ref) async {
  final repo = ref.watch(analyticsRepositoryProvider);
  return repo.getTrackedExercises();
});

typedef _OneRmQuery = ({int exerciseId, AnalyticsTimeRange range});

final _oneRmProgressionProvider =
    FutureProvider.family<List<OneRmDataPoint>, _OneRmQuery>((ref, query) async {
  final repo = ref.watch(analyticsRepositoryProvider);
  return repo.getOneRmProgression(
    exerciseId: query.exerciseId,
    range: query.range,
  );
});

final _musclesTabOverviewProvider =
    FutureProvider<List<MuscleEffectiveSets>>((ref) async {
  final repo = ref.watch(analyticsRepositoryProvider);
  return repo.getEffectiveSetsByMuscle(range: AnalyticsTimeRange.days7);
});

/// Écran Progrès — Segments `Force | Muscles | Corps` avec suivi corporel local complet.
class BodyTrackingScreen extends ConsumerStatefulWidget {
  const BodyTrackingScreen({
    super.key,
    this.initialTab = ProgressTab.force,
  });

  final ProgressTab initialTab;

  @override
  ConsumerState<BodyTrackingScreen> createState() => _BodyTrackingScreenState();
}

class _BodyTrackingScreenState extends ConsumerState<BodyTrackingScreen> {
  late ProgressTab _selectedTab;

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTab;
  }

  @override
  Widget build(BuildContext context) {
    final typography = FonteTypography.of(context);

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
          // 1. En-tête + Contrôle segmenté Force | Muscles | Corps
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: FonteSpacing.sm,
            runSpacing: FonteSpacing.sm,
            children: <Widget>[
              Text(
                'Progrès',
                style: typography.displayLgMobile,
              ),
              _ProgressSegmentedControl(
                selected: _selectedTab,
                onChanged: (tab) => setState(() => _selectedTab = tab),
              ),
            ],
          ),

          const SizedBox(height: FonteSpacing.lg),

          // 2. Contenu du segment actif
          switch (_selectedTab) {
            ProgressTab.force => const _ForceOverviewSection(),
            ProgressTab.muscles => const _MusclesOverviewSection(),
            ProgressTab.corps => const _BodyTrackingTabContent(),
          },
        ],
      ),
    );
  }
}

class _ProgressSegmentedControl extends StatelessWidget {
  const _ProgressSegmentedControl({
    required this.selected,
    required this.onChanged,
  });

  final ProgressTab selected;
  final ValueChanged<ProgressTab> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);

    return Container(
      padding: const EdgeInsets.all(FonteSpacing.xs),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: FonteRadius.borderMd,
        border: Border.all(color: colors.outlineVariant, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final tab in ProgressTab.values)
            Padding(
              padding: EdgeInsets.only(
                right: tab == ProgressTab.values.last ? 0 : FonteSpacing.xs,
              ),
              child: InkWell(
                key: Key('progress_tab_${tab.name}'),
                onTap: () => onChanged(tab),
                borderRadius: FonteRadius.borderBase,
                child: AnimatedContainer(
                  duration: FonteMotion.pressDuration,
                  curve: FonteMotion.pressCurve,
                  constraints: const BoxConstraints(minHeight: 36),
                  padding: const EdgeInsets.symmetric(
                    horizontal: FonteSpacing.sm,
                    vertical: FonteSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: selected == tab
                        ? colors.surfaceContainerHigh
                        : colors.surfaceContainer,
                    borderRadius: FonteRadius.borderBase,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    tab.labelFr,
                    style: typography.labelSm.copyWith(
                      color: selected == tab
                          ? colors.primary
                          : colors.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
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

/// Contenu complet de l'onglet « Corps » (courbe locale, saisie rapide et historique).
class _BodyTrackingTabContent extends ConsumerStatefulWidget {
  const _BodyTrackingTabContent();

  @override
  ConsumerState<_BodyTrackingTabContent> createState() =>
      _BodyTrackingTabContentState();
}

class _BodyTrackingTabContentState
    extends ConsumerState<_BodyTrackingTabContent> {
  final TextEditingController _weightController = TextEditingController();
  final TextEditingController _bodyFatController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  String? _validationError;
  bool _isSaving = false;

  @override
  void dispose() {
    _weightController.dispose();
    _bodyFatController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _submitMetric() async {
    if (_isSaving) return;

    final rawWeight = _weightController.text.trim();
    final rawFat = _bodyFatController.text.trim();
    final rawNotes = _notesController.text.trim();

    final parsedWeight =
        rawWeight.isEmpty ? null : FrenchFormat.parseWeight(rawWeight);
    final parsedFat =
        rawFat.isEmpty ? null : FrenchFormat.parseWeight(rawFat);

    if (rawWeight.isNotEmpty && (parsedWeight == null || parsedWeight <= 0)) {
      setState(() => _validationError = 'Indiquez un poids valide en kg.');
      return;
    }

    if (rawFat.isNotEmpty &&
        (parsedFat == null || parsedFat <= 0 || parsedFat >= 100)) {
      setState(
        () => _validationError =
            'Indiquez un pourcentage de masse grasse entre 0 et 100.',
      );
      return;
    }

    if (parsedWeight == null && parsedFat == null && rawNotes.isEmpty) {
      setState(
        () => _validationError =
            'Renseignez au moins le poids, la masse grasse ou une mensuration.',
      );
      return;
    }

    setState(() {
      _validationError = null;
      _isSaving = true;
    });

    try {
      await ref.read(bodyMetricsProvider.notifier).addMetric(
            bodyWeightKg: parsedWeight,
            bodyFatPercent: parsedFat,
            notes: rawNotes.isEmpty ? null : rawNotes,
          );
      _weightController.clear();
      _bodyFatController.clear();
      _notesController.clear();

      if (mounted) {
        final colors = FonteColors.of(context);
        final typography = FonteTypography.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: colors.surfaceContainerHigh,
            content: Text(
              'Mesure enregistrée localement.',
              style: typography.bodyMd,
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final metricsAsync = ref.watch(bodyMetricsProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // 1. Carte courbe de tendance locale
        metricsAsync.when(
          loading: () => const _CardSkeleton(height: 220),
          error: (_, _) => _ErrorReloadCard(
            message: 'Impossible de charger les mesures corporelles.',
            onRetry: () => ref.read(bodyMetricsProvider.notifier).refresh(),
          ),
          data: (metrics) => _BodyWeightTrendCard(metrics: metrics),
        ),

        const SizedBox(height: FonteSpacing.lg),

        // 2. Carte saisie rapide
        _QuickBodyMetricEntryCard(
          weightController: _weightController,
          bodyFatController: _bodyFatController,
          notesController: _notesController,
          validationError: _validationError,
          isSaving: _isSaving,
          onSubmit: _submitMetric,
        ),

        const SizedBox(height: FonteSpacing.lg),

        // 3. Historique chronologique (plus récent en haut)
        metricsAsync.when(
          loading: () => const _CardSkeleton(height: 140),
          error: (_, _) => const SizedBox.shrink(),
          data: (metrics) => _BodyMetricsHistoryCard(
            metrics: metrics,
            onDelete: (id) =>
                ref.read(bodyMetricsProvider.notifier).deleteMetric(id),
          ),
        ),
      ],
    );
  }
}

class _BodyWeightTrendCard extends StatelessWidget {
  const _BodyWeightTrendCard({required this.metrics});

  final List<BodyMetric> metrics;

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);

    final weightPoints = metrics
        .where((m) => m.bodyWeightKg != null)
        .toList(growable: false);

    final latestWeight =
        weightPoints.isNotEmpty ? weightPoints.last.bodyWeightKg! : null;
    final firstWeight =
        weightPoints.length >= 2 ? weightPoints.first.bodyWeightKg! : null;
    final deltaKg = (latestWeight != null && firstWeight != null)
        ? latestWeight - firstWeight
        : null;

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
          // En-tête : titre + dernière mesure + badge delta
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: FonteSpacing.sm,
            runSpacing: FonteSpacing.xs,
            children: <Widget>[
              Text(
                'Poids corporel',
                style: typography.labelMd.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              if (latestWeight != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      '${FrenchFormat.weightInput(latestWeight)}${FrenchFormat.nbsp}kg',
                      key: const Key('body_latest_weight_value'),
                      style: typography.monoHeadlineLg,
                    ),
                    if (deltaKg != null) ...<Widget>[
                      const SizedBox(width: FonteSpacing.sm),
                      _DeltaBadge(deltaKg: deltaKg),
                    ],
                  ],
                ),
            ],
          ),

          const SizedBox(height: FonteSpacing.md),

          if (weightPoints.length < 2)
            _TrendEmptyState(
              hasSinglePoint: weightPoints.length == 1,
            )
          else
            SizedBox(
              height: 168,
              width: double.infinity,
              child: CustomPaint(
                key: const Key('body_weight_trend_chart'),
                painter: BodyWeightChartPainter(
                  points: weightPoints
                      .map((m) => m.bodyWeightKg!)
                      .toList(growable: false),
                  colors: colors,
                  labelStyle: typography.monoSm.copyWith(
                    fontSize: 10,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DeltaBadge extends StatelessWidget {
  const _DeltaBadge({required this.deltaKg});

  final double deltaKg;

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);

    final isZero = deltaKg.abs() < 0.05;
    final sign = deltaKg > 0 ? '+' : (deltaKg < 0 ? '-' : '');
    final formatted = FrenchFormat.weightInput(deltaKg.abs());

    final bgColor = isZero ? colors.surfaceContainerHigh : colors.successTint15;
    final fgColor = isZero ? colors.onSurfaceVariant : colors.success;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: FonteSpacing.sm,
        vertical: FonteSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: FonteRadius.borderFull,
      ),
      child: Text(
        '$sign$formatted${FrenchFormat.nbsp}kg',
        style: typography.monoSm.copyWith(
          color: fgColor,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _TrendEmptyState extends StatelessWidget {
  const _TrendEmptyState({required this.hasSinglePoint});

  final bool hasSinglePoint;

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);

    return Row(
      children: <Widget>[
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: colors.surfaceContainerHigh,
            borderRadius: FonteRadius.borderBase,
            border: Border.all(color: colors.outlineVariant, width: 1),
          ),
          alignment: Alignment.center,
          child: Icon(
            Icons.monitor_weight_outlined,
            size: 24,
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: FonteSpacing.md),
        Expanded(
          child: Text(
            hasSinglePoint
                ? 'Ajoutez une deuxième pesée pour tracer votre courbe de tendance locale.'
                : 'Enregistrez au moins 2 pesées pour afficher votre courbe de tendance locale.',
            style: typography.bodySm.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

/// Peintre natif de la courbe de poids corporel conforme à `DESIGN.md` (§ 7.3).
class BodyWeightChartPainter extends CustomPainter {
  const BodyWeightChartPainter({
    required this.points,
    required this.colors,
    required this.labelStyle,
  });

  final List<double> points;
  final FonteColors colors;
  final TextStyle labelStyle;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2 || size.width <= 0 || size.height <= 0) return;

    const double leftAxisWidth = 42;
    const double topPad = 14;
    const double bottomPad = 14;
    const double rightPad = 12;

    final plotLeft = leftAxisWidth;
    final plotRight = math.max(plotLeft + 1, size.width - rightPad);
    final plotTop = topPad;
    final plotBottom = math.max(plotTop + 1, size.height - bottomPad);
    final plotWidth = plotRight - plotLeft;
    final plotHeight = plotBottom - plotTop;

    final rawMin = points.reduce(math.min);
    final rawMax = points.reduce(math.max);
    final span = rawMax - rawMin;
    final padding = span < 0.5 ? 1.0 : span * 0.15;
    final minVal = rawMin - padding;
    final maxVal = rawMax + padding;
    final range = math.max(0.1, maxVal - minVal);

    // 1. Grille horizontale (4 niveaux) + labels Y en JetBrains Mono tabulaire
    final gridPaint = Paint()
      ..color = colors.outlineVariant
      ..strokeWidth = 1;

    const gridSteps = 3;
    for (var i = 0; i <= gridSteps; i++) {
      final fraction = i / gridSteps;
      final y = plotTop + fraction * plotHeight;
      canvas.drawLine(Offset(plotLeft, y), Offset(plotRight, y), gridPaint);

      final value = maxVal - fraction * range;
      final textPainter = TextPainter(
        text: TextSpan(
          text: FrenchFormat.weightInput(double.parse(value.toStringAsFixed(1))),
          style: labelStyle,
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: leftAxisWidth - 6);

      textPainter.paint(
        canvas,
        Offset(0, y - textPainter.height / 2),
      );
    }

    // 2. Calcul des coordonnées des points
    final offsets = <Offset>[];
    for (var i = 0; i < points.length; i++) {
      final x = plotLeft + (i / (points.length - 1)) * plotWidth;
      final normalized = (points[i] - minVal) / range;
      final y = plotBottom - normalized * plotHeight;
      offsets.add(Offset(x, y));
    }

    // 3. Ligne de tendance orange signal (2.5 dp)
    final path = Path()..moveTo(offsets.first.dx, offsets.first.dy);
    for (var i = 1; i < offsets.length; i++) {
      path.lineTo(offsets[i].dx, offsets[i].dy);
    }

    final linePaint = Paint()
      ..color = colors.primary
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, linePaint);

    // 4. Points de données (dernier point mis en valeur)
    final fillPaint = Paint()
      ..color = colors.primary
      ..style = PaintingStyle.fill;

    for (var i = 0; i < offsets.length; i++) {
      final isLast = i == offsets.length - 1;
      final radius = isLast ? 5.0 : 4.0;
      final strokePaint = Paint()
        ..color = isLast ? colors.onSurface : colors.surface
        ..strokeWidth = 2.0
        ..style = PaintingStyle.stroke;

      canvas.drawCircle(offsets[i], radius, fillPaint);
      canvas.drawCircle(offsets[i], radius, strokePaint);
    }
  }

  @override
  bool shouldRepaint(covariant BodyWeightChartPainter oldDelegate) {
    if (oldDelegate.points.length != points.length ||
        oldDelegate.colors != colors) {
      return true;
    }
    for (var i = 0; i < points.length; i++) {
      if (oldDelegate.points[i] != points[i]) return true;
    }
    return false;
  }
}

class _QuickBodyMetricEntryCard extends StatelessWidget {
  const _QuickBodyMetricEntryCard({
    required this.weightController,
    required this.bodyFatController,
    required this.notesController,
    required this.validationError,
    required this.isSaving,
    required this.onSubmit,
  });

  final TextEditingController weightController;
  final TextEditingController bodyFatController;
  final TextEditingController notesController;
  final String? validationError;
  final bool isSaving;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);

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
          Text('Nouvelle mesure', style: typography.headlineMd),
          const SizedBox(height: FonteSpacing.md),

          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Poids (kg)',
                      style: typography.labelMd.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: FonteSpacing.xs),
                    TextField(
                      key: const Key('body_weight_input'),
                      controller: weightController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      style: typography.monoMd,
                      decoration: const InputDecoration(
                        hintText: '78,5',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: FonteSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Masse grasse (%)',
                      style: typography.labelMd.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: FonteSpacing.xs),
                    TextField(
                      key: const Key('body_fat_input'),
                      controller: bodyFatController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      style: typography.monoMd,
                      decoration: const InputDecoration(
                        hintText: '14,2',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: FonteSpacing.md),

          Text(
            'Mensurations & notes',
            style: typography.labelMd.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: FonteSpacing.xs),
          TextField(
            key: const Key('body_notes_input'),
            controller: notesController,
            style: typography.bodyMd,
            maxLines: 2,
            minLines: 1,
            decoration: const InputDecoration(
              hintText: 'Tour de taille : 80 cm, Bras : 38 cm',
            ),
          ),

          if (validationError != null) ...<Widget>[
            const SizedBox(height: FonteSpacing.sm),
            Text(
              validationError!,
              style: typography.bodySm.copyWith(color: colors.error),
            ),
          ],

          const SizedBox(height: FonteSpacing.md),

          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const Key('save_body_metric_button'),
              onPressed: isSaving ? null : onSubmit,
              style: FilledButton.styleFrom(
                minimumSize: const Size(
                  double.infinity,
                  FonteSpacing.minTouchTarget,
                ),
                shape: const RoundedRectangleBorder(
                  borderRadius: FonteRadius.borderMd,
                ),
              ),
              child: const Text('Enregistrer la mesure'),
            ),
          ),
        ],
      ),
    );
  }
}

class _BodyMetricsHistoryCard extends StatelessWidget {
  const _BodyMetricsHistoryCard({
    required this.metrics,
    required this.onDelete,
  });

  final List<BodyMetric> metrics;
  final ValueChanged<int> onDelete;

  String _formatShortDate(DateTime dt) {
    final dd = dt.day.toString().padLeft(2, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    return '$dd/$mm/${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);
    final reversed = metrics.reversed.toList(growable: false);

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
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Historique des mesures',
                  style: typography.headlineMd,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: FonteSpacing.sm),
              Text(
                reversed.length <= 1
                    ? '${reversed.length} entrée'
                    : '${reversed.length} entrées',
                style: typography.monoSm.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: FonteSpacing.md),
          if (reversed.isEmpty)
            Text(
              'Aucune mesure enregistrée pour le moment.',
              style: typography.bodySm.copyWith(
                color: colors.onSurfaceVariant,
              ),
            )
          else
            for (var i = 0; i < reversed.length; i++) ...<Widget>[
              _BodyMetricHistoryRow(
                metric: reversed[i],
                formattedDate: _formatShortDate(reversed[i].recordedAt),
                onDelete: () => onDelete(reversed[i].id),
              ),
              if (i < reversed.length - 1)
                Divider(
                  height: FonteSpacing.md,
                  thickness: 1,
                  color: colors.outlineVariant,
                ),
            ],
        ],
      ),
    );
  }
}

class _BodyMetricHistoryRow extends StatelessWidget {
  const _BodyMetricHistoryRow({
    required this.metric,
    required this.formattedDate,
    required this.onDelete,
  });

  final BodyMetric metric;
  final String formattedDate;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);

    final parts = <String>[];
    if (metric.bodyWeightKg != null) {
      parts.add(
        '${FrenchFormat.weightInput(metric.bodyWeightKg)}${FrenchFormat.nbsp}kg',
      );
    }
    if (metric.bodyFatPercent != null) {
      parts.add(
        '${FrenchFormat.weightInput(metric.bodyFatPercent)}${FrenchFormat.nbsp}% MG',
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                formattedDate,
                style: typography.monoSm.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              if (parts.isNotEmpty) ...<Widget>[
                const SizedBox(height: 2),
                Text(
                  parts.join(' · '),
                  style: typography.monoMd,
                ),
              ],
              if (metric.notes != null && metric.notes!.isNotEmpty) ...<Widget>[
                const SizedBox(height: 2),
                Text(
                  metric.notes!,
                  style: typography.bodySm.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
        IconButton(
          key: Key('delete_body_metric_${metric.id}'),
          onPressed: onDelete,
          tooltip: 'Supprimer la mesure',
          constraints: const BoxConstraints(
            minWidth: FonteSpacing.minTouchTarget,
            minHeight: FonteSpacing.minTouchTarget,
          ),
          icon: Icon(
            Icons.delete_outline,
            size: 20,
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// Vue synthèse de l'onglet « Force » adossée à `analyticsRepositoryProvider`.
class _ForceOverviewSection extends ConsumerWidget {
  const _ForceOverviewSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);
    final overviewAsync = ref.watch(_forceTabOverviewProvider);

    return overviewAsync.when(
      loading: () => const _CardSkeleton(height: 180),
      error: (_, _) => _ErrorReloadCard(
        message: 'Impossible de charger les statistiques de force.',
        onRetry: () => ref.invalidate(_forceTabOverviewProvider),
      ),
      data: (overview) {
        final summary = overview.summary30d;
        if (summary.completedWorkoutsCount == 0 && overview.recentPrs.isEmpty) {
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
                    Icons.show_chart,
                    size: 24,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: FonteSpacing.md),
                Text(
                  'Complétez 2 séances sur un exercice pour voir apparaître votre courbe de progression locale.',
                  style: typography.titleMd,
                ),
              ],
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // Synthèse 30 jours
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(
                    child: _SummaryMetricTile(
                      label: 'Séances (30j)',
                      value: '${summary.completedWorkoutsCount}',
                    ),
                  ),
                  const SizedBox(width: FonteSpacing.sm),
                  Expanded(
                    child: _SummaryMetricTile(
                      label: 'Volume (30j)',
                      value: FrenchFormat.tonnageInTonnes(summary.totalVolumeKg),
                    ),
                  ),
                  const SizedBox(width: FonteSpacing.sm),
                  Expanded(
                    child: _SummaryMetricTile(
                      label: 'Séries',
                      value: '${summary.totalEffectiveSets}',
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: FonteSpacing.lg),

            // Courbe de progression 1RM estimé par exercice
            const _OneRmProgressionCard(),

            const SizedBox(height: FonteSpacing.lg),

            // Records récents
            Container(
              padding: const EdgeInsets.all(FonteSpacing.lg),
              decoration: BoxDecoration(
                color: colors.surfaceContainer,
                borderRadius: FonteRadius.borderMd,
                border: Border.all(color: colors.outlineVariant, width: 1),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('Records récents', style: typography.headlineMd),
                  const SizedBox(height: FonteSpacing.md),
                  if (overview.recentPrs.isEmpty)
                    Text(
                      'Aucun record personnel détecté pour le moment.',
                      style: typography.bodySm.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    )
                  else
                    for (var i = 0; i < overview.recentPrs.length; i++) ...<Widget>[
                      Row(
                        children: <Widget>[
                          Icon(
                            Icons.emoji_events,
                            size: 20,
                            color: colors.goldPr,
                          ),
                          const SizedBox(width: FonteSpacing.sm),
                          Expanded(
                            child: Text(
                              '${overview.recentPrs[i].exerciseName} · '
                              '${FrenchFormat.weightInput(overview.recentPrs[i].weightKg)}${FrenchFormat.nbsp}kg × ${overview.recentPrs[i].reps}',
                              style: typography.monoSm.copyWith(
                                color: colors.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (i < overview.recentPrs.length - 1)
                        Divider(
                          height: FonteSpacing.md,
                          thickness: 1,
                          color: colors.outlineVariant,
                        ),
                    ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _OneRmProgressionCard extends ConsumerStatefulWidget {
  const _OneRmProgressionCard();

  @override
  ConsumerState<_OneRmProgressionCard> createState() =>
      _OneRmProgressionCardState();
}

class _OneRmProgressionCardState extends ConsumerState<_OneRmProgressionCard> {
  int? _selectedExerciseId;
  AnalyticsTimeRange _selectedRange = AnalyticsTimeRange.months3;

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);
    final exercisesAsync = ref.watch(_trackedExercisesProvider);

    return exercisesAsync.when(
      loading: () => const _CardSkeleton(height: 240),
      error: (_, _) => _ErrorReloadCard(
        message: 'Impossible de charger les exercices suivis.',
        onRetry: () => ref.invalidate(_trackedExercisesProvider),
      ),
      data: (exercises) {
        if (exercises.isEmpty) {
          return Container(
            key: const Key('one_rm_progression_card'),
            padding: const EdgeInsets.all(FonteSpacing.lg),
            decoration: BoxDecoration(
              color: colors.surfaceContainer,
              borderRadius: FonteRadius.borderMd,
              border: Border.all(color: colors.outlineVariant, width: 1),
            ),
            child: Text(
              'Enregistrez des séries effectives pour afficher votre courbe de 1RM estimé.',
              style: typography.bodySm.copyWith(color: colors.onSurfaceVariant),
            ),
          );
        }

        final selectedId = exercises.any((e) => e.id == _selectedExerciseId)
            ? _selectedExerciseId!
            : exercises.first.id;
        final query = (exerciseId: selectedId, range: _selectedRange);
        final pointsAsync = ref.watch(_oneRmProgressionProvider(query));

        return Container(
          key: const Key('one_rm_progression_card'),
          padding: const EdgeInsets.all(FonteSpacing.lg),
          decoration: BoxDecoration(
            color: colors.surfaceContainer,
            borderRadius: FonteRadius.borderMd,
            border: Border.all(color: colors.outlineVariant, width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text('Courbe 1RM estimé', style: typography.headlineMd),
              const SizedBox(height: FonteSpacing.sm),

              // Sélecteur d'exercice (cible >= 48 dp)
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHigh,
                  borderRadius: FonteRadius.borderBase,
                  border: Border.all(color: colors.outlineVariant, width: 1),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: FonteSpacing.md),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      key: const Key('one_rm_exercise_selector'),
                      value: selectedId,
                      isExpanded: true,
                      itemHeight: FonteSpacing.minTouchTarget,
                      dropdownColor: colors.surfaceContainerHigh,
                      iconEnabledColor: colors.onSurfaceVariant,
                      style: typography.bodyMd.copyWith(color: colors.onSurface),
                      items: <DropdownMenuItem<int>>[
                        for (final ex in exercises)
                          DropdownMenuItem<int>(
                            value: ex.id,
                            child: Text(
                              ex.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _selectedExerciseId = value);
                        }
                      },
                    ),
                  ),
                ),
              ),

              const SizedBox(height: FonteSpacing.sm),

              // Filtres temporels 7J | 30J | 3M | Tout
              Wrap(
                spacing: FonteSpacing.xs,
                runSpacing: FonteSpacing.xs,
                children: <Widget>[
                  for (final range in AnalyticsTimeRange.values)
                    ChoiceChip(
                      key: Key('one_rm_range_${range.name}'),
                      label: Text(range.labelFr),
                      selected: _selectedRange == range,
                      showCheckmark: false,
                      visualDensity: VisualDensity.standard,
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      backgroundColor: colors.surfaceContainerHigh,
                      selectedColor: colors.primary,
                      side: BorderSide(
                        color: _selectedRange == range
                            ? colors.primary
                            : colors.outlineVariant,
                        width: 1,
                      ),
                      labelStyle: typography.monoSm.copyWith(
                        color: _selectedRange == range
                            ? colors.onPrimary
                            : colors.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                      onSelected: (_) {
                        setState(() => _selectedRange = range);
                      },
                    ),
                ],
              ),

              const SizedBox(height: FonteSpacing.md),

              pointsAsync.when(
                loading: () => const SizedBox(
                  height: 168,
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (_, _) => _ErrorReloadCard(
                  message: 'Impossible de charger la courbe 1RM.',
                  onRetry: () => ref.invalidate(_oneRmProgressionProvider(query)),
                ),
                data: (points) {
                  if (points.length < 2) {
                    final hasSingle = points.length == 1;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        if (hasSingle) ...<Widget>[
                          Text(
                            '${FrenchFormat.weightInput(points.first.estimatedOneRmKg)}${FrenchFormat.nbsp}kg',
                            style: typography.monoLg,
                          ),
                          const SizedBox(height: FonteSpacing.xs),
                          Text(
                            'Meilleure série : ${FrenchFormat.weightInput(points.first.bestSetWeightKg)}${FrenchFormat.nbsp}kg × ${points.first.bestSetReps}',
                            style: typography.monoSm.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: FonteSpacing.sm),
                        ],
                        Text(
                          hasSingle
                              ? 'Complétez une deuxième séance sur cet exercice pour tracer la courbe.'
                              : 'Aucune donnée sur cette période pour cet exercice.',
                          style: typography.bodySm.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    );
                  }

                  final latest = points.last;
                  final deltaKg =
                      latest.estimatedOneRmKg - points.first.estimatedOneRmKg;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: FonteSpacing.sm,
                        runSpacing: FonteSpacing.xs,
                        children: <Widget>[
                          Text(
                            '${FrenchFormat.weightInput(latest.estimatedOneRmKg)}${FrenchFormat.nbsp}kg',
                            style: typography.monoLg,
                          ),
                          _DeltaBadge(deltaKg: deltaKg),
                        ],
                      ),
                      const SizedBox(height: FonteSpacing.xs),
                      Text(
                        'Meilleure série : ${FrenchFormat.weightInput(latest.bestSetWeightKg)}${FrenchFormat.nbsp}kg × ${latest.bestSetReps} (Epley)',
                        style: typography.monoSm.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: FonteSpacing.md),
                      SizedBox(
                        height: 168,
                        width: double.infinity,
                        child: CustomPaint(
                          key: const Key('one_rm_trend_chart'),
                          painter: BodyWeightChartPainter(
                            points: points
                                .map((p) => p.estimatedOneRmKg)
                                .toList(growable: false),
                            colors: colors,
                            labelStyle: typography.monoSm.copyWith(
                              fontSize: 10,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Vue synthèse de l'onglet « Muscles » (séries effectives sur 7 jours).
class _MusclesOverviewSection extends ConsumerWidget {
  const _MusclesOverviewSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);
    final musclesAsync = ref.watch(_musclesTabOverviewProvider);

    return musclesAsync.when(
      loading: () => const _CardSkeleton(height: 200),
      error: (_, _) => _ErrorReloadCard(
        message: 'Impossible de charger le volume musculaire.',
        onRetry: () => ref.invalidate(_musclesTabOverviewProvider),
      ),
      data: (items) {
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
              Text(
                'Séries effectives (7 derniers jours)',
                style: typography.headlineMd,
              ),
              const SizedBox(height: FonteSpacing.md),
              if (items.isEmpty)
                Text(
                  'Aucune série effective enregistrée au cours des 7 derniers jours.',
                  style: typography.bodySm.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                )
              else
                for (var i = 0; i < items.length; i++) ...<Widget>[
                  _MuscleVolumeBar(item: items[i]),
                  if (i < items.length - 1)
                    const SizedBox(height: FonteSpacing.md),
                ],
            ],
          ),
        );
      },
    );
  }
}

class _MuscleVolumeBar extends StatelessWidget {
  const _MuscleVolumeBar({required this.item});

  final MuscleEffectiveSets item;

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);

    final Color barColor;
    if (item.effectiveSets >= 12) {
      barColor = colors.success;
    } else if (item.effectiveSets >= 8) {
      barColor = colors.primary;
    } else {
      barColor = colors.onSurfaceVariant;
    }

    final progress = (item.effectiveSets / 16.0).clamp(0.08, 1.0);
    final setsLabel = item.effectiveSets <= 1
        ? '${item.effectiveSets} série'
        : '${item.effectiveSets} séries';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text(
              item.muscleGroup.labelFr,
              style: typography.bodySm.copyWith(color: colors.onSurface),
            ),
            Text(
              setsLabel,
              style: typography.monoSm.copyWith(color: barColor),
            ),
          ],
        ),
        const SizedBox(height: FonteSpacing.xs),
        ClipRRect(
          borderRadius: FonteRadius.borderFull,
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 8,
            backgroundColor: colors.surfaceContainerHigh,
            valueColor: AlwaysStoppedAnimation<Color>(barColor),
          ),
        ),
      ],
    );
  }
}

class _SummaryMetricTile extends StatelessWidget {
  const _SummaryMetricTile({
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

class _CardSkeleton extends StatelessWidget {
  const _CardSkeleton({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: FonteRadius.borderMd,
        border: Border.all(color: colors.outlineVariant, width: 1),
      ),
    );
  }
}

class _ErrorReloadCard extends StatelessWidget {
  const _ErrorReloadCard({
    required this.message,
    required this.onRetry,
  });

  final String message;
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
          Text(message, style: typography.titleMd),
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
