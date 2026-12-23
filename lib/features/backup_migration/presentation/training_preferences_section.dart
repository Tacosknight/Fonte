import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/training_preferences_provider.dart';
import '../../../core/theme/fonte_colors.dart';
import '../../../core/theme/fonte_spacing.dart';
import '../../../core/theme/fonte_typography.dart';

/// Section « Préférences d'entraînement » de l'écran Profil (fidèle à Stitch),
/// connectée directement au contrôleur `trainingPreferencesProvider`.
class TrainingPreferencesSection extends ConsumerWidget {
  const TrainingPreferencesSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);
    final prefs = ref.watch(trainingPreferencesProvider);
    final notifier = ref.read(trainingPreferencesProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: FonteSpacing.xs),
          child: Text(
            'Préférences d’entraînement',
            style: typography.labelMd.copyWith(color: colors.onSurfaceVariant),
          ),
        ),
        const SizedBox(height: FonteSpacing.sm),
        Container(
          decoration: BoxDecoration(
            color: colors.surfaceContainer,
            borderRadius: FonteRadius.borderMd,
            border: Border.all(color: colors.outlineVariant, width: 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: <Widget>[
              _PreferenceSwitchRow(
                label: 'Garder l’écran allumé en séance',
                value: prefs.keepScreenOn,
                onChanged: notifier.setKeepScreenOn,
              ),
              Divider(height: 1, thickness: 1, color: colors.outlineVariant),
              _PreferenceSwitchRow(
                label: 'Vibration & son en fin de repos',
                value: prefs.restAlertEnabled,
                onChanged: notifier.setRestAlertEnabled,
              ),
              Divider(height: 1, thickness: 1, color: colors.outlineVariant),
              _PreferenceSwitchRow(
                label: 'Retour haptique sur validation de série',
                value: prefs.hapticFeedbackEnabled,
                onChanged: notifier.setHapticFeedbackEnabled,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PreferenceSwitchRow extends StatelessWidget {
  const _PreferenceSwitchRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final typography = FonteTypography.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: FonteSpacing.lg,
        vertical: FonteSpacing.sm,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: FonteSpacing.minTouchTarget,
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(label, style: typography.bodyMd),
            ),
            const SizedBox(width: FonteSpacing.md),
            Switch(
              value: value,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}
