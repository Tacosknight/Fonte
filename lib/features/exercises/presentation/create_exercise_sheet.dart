import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/enums.dart';
import '../../../core/theme/fonte_colors.dart';
import '../../../core/theme/fonte_spacing.dart';
import '../../../core/theme/fonte_typography.dart';
import '../application/exercises_catalog_provider.dart';

/// Modale de création d'un exercice personnalisé (100 % local, illimité).
class CreateExerciseSheet extends ConsumerStatefulWidget {
  const CreateExerciseSheet({
    super.key,
    this.initialName = '',
    this.initialMuscleGroup,
    this.initialEquipment,
  });

  final String initialName;
  final MuscleGroup? initialMuscleGroup;
  final EquipmentType? initialEquipment;

  @override
  ConsumerState<CreateExerciseSheet> createState() =>
      _CreateExerciseSheetState();
}

class _CreateExerciseSheetState extends ConsumerState<CreateExerciseSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _notesController;
  late MuscleGroup _muscleGroup;
  late EquipmentType _equipment;
  String? _errorText;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName.trim());
    _notesController = TextEditingController();
    _muscleGroup = widget.initialMuscleGroup ?? MuscleGroup.pectoraux;
    _equipment = widget.initialEquipment ?? EquipmentType.barre;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _errorText = 'Veuillez saisir un nom d’exercice.');
      return;
    }

    setState(() {
      _errorText = null;
      _isSaving = true;
    });

    try {
      final created =
          await ref.read(exercisesCatalogProvider.notifier).createCustomExercise(
                name: name,
                muscleGroup: _muscleGroup,
                equipment: _equipment,
                notes: _notesController.text,
              );
      if (mounted) {
        Navigator.of(context).pop(created);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _errorText = 'Impossible de créer cet exercice localement.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);
    final viewInsets = MediaQuery.viewInsetsOf(context);

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          FonteSpacing.page,
          FonteSpacing.md,
          FonteSpacing.page,
          FonteSpacing.section + viewInsets.bottom,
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
                  child: Text(
                    'Nouvel exercice',
                    style: typography.headlineLg,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: FonteSpacing.sm),
                IconButton(
                  tooltip: 'Fermer',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, size: 20),
                ),
              ],
            ),
            const SizedBox(height: FonteSpacing.md),

            Text(
              'Nom de l’exercice',
              style: typography.labelMd.copyWith(color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: FonteSpacing.xs),
            TextField(
              controller: _nameController,
              autofocus: widget.initialName.trim().isEmpty,
              textCapitalization: TextCapitalization.sentences,
              style: typography.bodyMd,
              decoration: InputDecoration(
                hintText: 'Ex. Belt Squat poulie',
                errorText: _errorText,
              ),
              onChanged: (_) {
                if (_errorText != null) {
                  setState(() => _errorText = null);
                }
              },
            ),
            const SizedBox(height: FonteSpacing.lg),

            Text(
              'Groupe musculaire principal',
              style: typography.labelMd.copyWith(color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: FonteSpacing.sm),
            Wrap(
              spacing: FonteSpacing.xs,
              runSpacing: FonteSpacing.xs,
              children: MuscleGroup.values.map((group) {
                final selected = _muscleGroup == group;
                return _SelectableChip(
                  label: group.labelFr,
                  selected: selected,
                  borderRadius: FonteRadius.borderFull,
                  onTap: () => setState(() => _muscleGroup = group),
                );
              }).toList(growable: false),
            ),
            const SizedBox(height: FonteSpacing.lg),

            Text(
              'Matériel',
              style: typography.labelMd.copyWith(color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: FonteSpacing.sm),
            Wrap(
              spacing: FonteSpacing.xs,
              runSpacing: FonteSpacing.xs,
              children: EquipmentType.values.map((equipment) {
                final selected = _equipment == equipment;
                return _SelectableChip(
                  label: equipment.labelFr,
                  selected: selected,
                  borderRadius: FonteRadius.borderBase,
                  onTap: () => setState(() => _equipment = equipment),
                );
              }).toList(growable: false),
            ),
            const SizedBox(height: FonteSpacing.lg),

            Text(
              'Consigne technique (optionnelle)',
              style: typography.labelMd.copyWith(color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: FonteSpacing.xs),
            TextField(
              controller: _notesController,
              maxLines: 2,
              style: typography.bodySm.copyWith(color: colors.onSurface),
              decoration: const InputDecoration(
                hintText: 'Ex. Pause 1 s en bas du mouvement...',
              ),
            ),
            const SizedBox(height: FonteSpacing.xl),

            FilledButton(
              onPressed: _isSaving ? null : _submit,
              child: const Text('Créer l’exercice'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SelectableChip extends StatelessWidget {
  const _SelectableChip({
    required this.label,
    required this.selected,
    required this.borderRadius,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final BorderRadius borderRadius;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);

    return InkWell(
      onTap: onTap,
      borderRadius: borderRadius,
      child: Container(
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(
          horizontal: FonteSpacing.md,
          vertical: FonteSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: selected ? colors.primary : colors.surfaceContainer,
          borderRadius: borderRadius,
          border: selected
              ? null
              : Border.all(color: colors.outlineVariant, width: 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              label,
              style: typography.labelMd.copyWith(
                color: selected ? colors.onPrimary : colors.onSurfaceVariant,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
