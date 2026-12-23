import 'package:material_ui/material_ui.dart';

import '../../../core/theme/fonte_colors.dart';
import '../../../core/theme/fonte_spacing.dart';
import '../../../core/theme/fonte_typography.dart';
import '../../../core/utils/french_format.dart';
import '../domain/plate_calculator_engine.dart';

/// Modale « Calculateur de disques » conforme à `DESIGN.md`
/// et alimentée en temps réel par le moteur pur [PlateCalculatorEngine].
class PlateCalculatorSheet extends StatefulWidget {
  const PlateCalculatorSheet({
    super.key,
    required this.initialWeightKg,
  });

  final double initialWeightKg;

  @override
  State<PlateCalculatorSheet> createState() => _PlateCalculatorSheetState();
}

class _PlateCalculatorSheetState extends State<PlateCalculatorSheet> {
  static const PlateCalculatorEngine _engine = PlateCalculatorEngine();

  late double _targetWeightKg;
  double _barWeightKg = 20.0;

  @override
  void initState() {
    super.initState();
    _targetWeightKg = widget.initialWeightKg > 0 ? widget.initialWeightKg : 60.0;
  }

  void _stepWeight(double delta) {
    setState(() {
      final next = _targetWeightKg + delta;
      _targetWeightKg = next < _barWeightKg ? _barWeightKg : next;
    });
  }

  String _formatPlatesLine(PlateCalculationResult result) {
    if (result.platesPerSide.isEmpty) {
      return 'Par côté : barre à vide';
    }
    final parts = result.platesPerSide
        .map(
          (e) =>
              '${e.countPerSide}×${FrenchFormat.weightInput(e.plateWeight)}${FrenchFormat.nbsp}kg',
        )
        .join(' · ');
    return 'Par côté : $parts';
  }

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);
    final inventory = PlateInventory.standardKg();

    final calculation = _engine.calculate(
      targetWeight: _targetWeightKg,
      barWeight: _barWeightKg,
      inventory: inventory,
    );
    final warmupRamp = _engine.generateWarmupRamp(
      workingWeight: _targetWeightKg,
      barWeight: _barWeightKg,
      inventory: inventory,
    );

    final lbText = calculation.convertedAchievableWeight
        .toStringAsFixed(1)
        .replaceAll('.', ',');

    const barPresets = <({String label, double weight})>[
      (label: 'Olympique 20 kg', weight: 20.0),
      (label: 'Femme 15 kg', weight: 15.0),
      (label: 'Barre EZ 10 kg', weight: 10.0),
    ];

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          FonteSpacing.page,
          FonteSpacing.md,
          FonteSpacing.page,
          FonteSpacing.section,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            // Drag Handle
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

            // Header
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Calculateur de disques',
                    style: typography.headlineLg,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: FonteSpacing.sm),
                IconButton(
                  tooltip: 'Fermer le calculateur',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, size: 20),
                ),
              ],
            ),
            const SizedBox(height: FonteSpacing.md),

            // Target Weight Stepper
            Container(
              padding: const EdgeInsets.all(FonteSpacing.md),
              decoration: BoxDecoration(
                color: colors.surfaceContainer,
                borderRadius: FonteRadius.borderMd,
                border: Border.all(color: colors.outlineVariant, width: 1),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  _StepperButton(
                    icon: Icons.remove,
                    tooltip: 'Diminuer la charge de 2,5 kg',
                    onTap: () => _stepWeight(-2.5),
                  ),
                  Expanded(
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${FrenchFormat.weightInput(_targetWeightKg)}${FrenchFormat.nbsp}kg',
                          style: typography.monoDisplayLgMobile,
                        ),
                      ),
                    ),
                  ),
                  _StepperButton(
                    icon: Icons.add,
                    tooltip: 'Augmenter la charge de 2,5 kg',
                    onTap: () => _stepWeight(2.5),
                  ),
                ],
              ),
            ),
            const SizedBox(height: FonteSpacing.lg),

            // Plate Breakdown Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(FonteSpacing.lg),
              decoration: BoxDecoration(
                color: colors.surfaceContainer,
                borderRadius: FonteRadius.borderMd,
                border: Border.all(color: colors.outlineVariant, width: 1),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    _formatPlatesLine(calculation),
                    style: typography.monoSm.copyWith(color: colors.onSurface),
                  ),
                  const SizedBox(height: FonteSpacing.xs),
                  Text(
                    'Barre : ${FrenchFormat.weightInput(_barWeightKg)}${FrenchFormat.nbsp}kg',
                    style: typography.monoSm.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: FonteSpacing.md),

            // Barbell Quick-Selector Chips
            Wrap(
              spacing: FonteSpacing.sm,
              runSpacing: FonteSpacing.sm,
              children: barPresets.map((preset) {
                final selected = (_barWeightKg - preset.weight).abs() < 1e-6;
                return InkWell(
                  onTap: () => setState(() => _barWeightKg = preset.weight),
                  borderRadius: FonteRadius.borderFull,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 40),
                    padding: const EdgeInsets.symmetric(
                      horizontal: FonteSpacing.md,
                      vertical: FonteSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color:
                          selected ? colors.primary : colors.surfaceContainer,
                      borderRadius: FonteRadius.borderFull,
                      border: selected
                          ? null
                          : Border.all(
                              color: colors.outlineVariant,
                              width: 1,
                            ),
                    ),
                    child: Center(
                      widthFactor: 1,
                      child: Text(
                        preset.label,
                        style: typography.labelMd.copyWith(
                          color: selected
                              ? colors.onPrimary
                              : colors.onSurfaceVariant,
                          fontWeight:
                              selected ? FontWeight.w600 : FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(growable: false),
            ),
            const SizedBox(height: FonteSpacing.lg),

            // Warmup Generator Section
            Text('Série d’échauffement suggérée', style: typography.headlineMd),
            const SizedBox(height: FonteSpacing.md),
            Container(
              decoration: BoxDecoration(
                color: colors.surfaceContainer,
                borderRadius: FonteRadius.borderMd,
                border: Border.all(color: colors.outlineVariant, width: 1),
              ),
              child: Column(
                children: <Widget>[
                  for (var i = 0; i < warmupRamp.length; i++) ...<Widget>[
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: FonteSpacing.lg,
                        vertical: FonteSpacing.md,
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              '${warmupRamp[i].percentage}${FrenchFormat.nbsp}% · '
                              '${FrenchFormat.weightInput(warmupRamp[i].recommendedWeight)}${FrenchFormat.nbsp}kg × '
                              '${warmupRamp[i].reps} reps',
                              style: typography.monoMd,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: FonteSpacing.sm),
                          Icon(
                            Icons.arrow_forward,
                            size: 18,
                            color: colors.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                    if (i < warmupRamp.length - 1)
                      Divider(
                        height: 1,
                        thickness: 1,
                        color: colors.outlineVariant,
                      ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: FonteSpacing.lg),

            // Quick Unit Converter Strip
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: FonteSpacing.md,
                vertical: FonteSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: colors.surfaceContainer,
                borderRadius: FonteRadius.borderBase,
                border: Border.all(color: colors.outlineVariant, width: 1),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Flexible(
                    child: Text(
                      'Conversion rapide',
                      style: typography.labelSm.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: FonteSpacing.sm),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        '${FrenchFormat.weightInput(calculation.achievableWeight)}${FrenchFormat.nbsp}kg = '
                        '$lbText${FrenchFormat.nbsp}lb',
                        style: typography.monoMd,
                      ),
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

class _StepperButton extends StatelessWidget {
  const _StepperButton({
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
        child: Container(
          width: FonteSpacing.minTouchTarget,
          height: FonteSpacing.minTouchTarget,
          decoration: BoxDecoration(
            color: colors.surfaceContainerHigh,
            borderRadius: FonteRadius.borderBase,
            border: Border.all(color: colors.outline, width: 1),
          ),
          child: Icon(icon, size: 22, color: colors.onSurface),
        ),
      ),
    );
  }
}
