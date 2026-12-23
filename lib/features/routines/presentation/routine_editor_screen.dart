import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router.dart';
import '../../../core/database/app_database.dart';
import '../../../core/theme/fonte_colors.dart';
import '../../../core/theme/fonte_spacing.dart';
import '../../../core/theme/fonte_typography.dart';
import '../../../core/utils/french_format.dart';
import '../../active_workout/application/active_workout_queries.dart';
import '../../backup_migration/domain/csv_parser.dart';
import '../application/routines_home_provider.dart';
import '../data/routine_editor_repository.dart';
import '../domain/routine_editor_models.dart';

/// Écran « Éditer la routine » conforme à `DESIGN.md` :
/// métadonnées, réordonnancement des exercices, réglage séries/reps/repos
/// et regroupement visuel en supersets avec accolade verticale signal-orange.
class RoutineEditorScreen extends ConsumerStatefulWidget {
  const RoutineEditorScreen({
    super.key,
    this.routineId,
  });

  /// `null` pour la création d'une nouvelle routine.
  final int? routineId;

  @override
  ConsumerState<RoutineEditorScreen> createState() =>
      _RoutineEditorScreenState();
}

class _RoutineEditorScreenState extends ConsumerState<RoutineEditorScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  List<RoutineDraftExercise> _items = <RoutineDraftExercise>[];
  int _nextTempId = 1000;
  int _nextSupersetSeq = 1;
  bool _isLoading = true;
  bool _isSaving = false;
  bool _notFound = false;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadInitial() async {
    final routineId = widget.routineId;
    if (routineId == null) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
      return;
    }

    final repo = ref.read(routineEditorRepositoryProvider);
    final loaded = await repo.loadDraft(routineId);
    if (!mounted) return;

    if (loaded == null) {
      setState(() {
        _isLoading = false;
        _notFound = true;
      });
      return;
    }

    _nameController.text = loaded.routine.name;
    _notesController.text = loaded.routine.notes ?? '';
    _nextTempId = loaded.items.length + 100;

    setState(() {
      _items = loaded.items;
      _isLoading = false;
    });
  }

  void _navigateBack() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(FonteRoutes.routines);
    }
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = 'Veuillez nommer cette routine.');
      return;
    }

    setState(() {
      _nameError = null;
      _isSaving = true;
    });

    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);

    try {
      await ref.read(routineEditorRepositoryProvider).saveDraft(
            routineId: widget.routineId,
            name: name,
            notes: _notesController.text,
            items: _items,
          );
      await ref.read(routinesHomeProvider.notifier).refresh();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: colors.surfaceContainerHigh,
          content: Text(
            'Routine « $name » enregistrée localement.',
            style: typography.bodyMd,
          ),
        ),
      );
      _navigateBack();
    } catch (_) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: colors.surfaceContainerHigh,
            content: Text(
              'Impossible d’enregistrer la routine.',
              style: typography.bodyMd,
            ),
          ),
        );
      }
    }
  }

  Future<void> _confirmDelete() async {
    final routineId = widget.routineId;
    if (routineId == null) return;

    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: colors.surfaceContainer,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: FonteRadius.borderMd,
            side: BorderSide(color: colors.outlineVariant, width: 1),
          ),
          title: Text('Supprimer la routine ?', style: typography.headlineMd),
          content: Text(
            'L’historique de vos séances passées sera conservé intact.',
            style: typography.bodyMd.copyWith(color: colors.onSurfaceVariant),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(
                'Annuler',
                style: typography.labelLg.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: colors.error,
                foregroundColor: colors.onError,
              ),
              child: const Text('Supprimer'),
            ),
          ],
        );
      },
    );

    if (confirmed == true && mounted) {
      await ref.read(routineEditorRepositoryProvider).deleteRoutine(routineId);
      await ref.read(routinesHomeProvider.notifier).refresh();
      if (mounted) _navigateBack();
    }
  }

  Future<void> _addExercise() async {
    final selected = await showModalBottomSheet<Exercise>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _RoutineExercisePickerSheet(),
    );

    if (selected != null && mounted) {
      setState(() {
        _items = <RoutineDraftExercise>[
          ..._items,
          RoutineDraftExercise(
            tempId: _nextTempId++,
            exercise: selected,
          ),
        ];
      });
    }
  }

  Future<void> _configureItem(int index) async {
    final current = _items[index];
    final updated = await showModalBottomSheet<RoutineDraftExercise>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _ExerciseConfigSheet(item: current),
    );

    if (updated != null && mounted) {
      setState(() {
        final next = List<RoutineDraftExercise>.of(_items);
        next[index] = updated;
        _items = next;
      });
    }
  }

  void _moveItem(int oldIndex, int newIndex) {
    setState(() {
      _items = RoutineDraftHelper.moveItem(
        _items,
        oldIndex: oldIndex,
        newIndex: newIndex,
      );
    });
  }

  void _removeItem(int index) {
    setState(() {
      final next = List<RoutineDraftExercise>.of(_items)..removeAt(index);
      _items = RoutineDraftHelper.cleanupSingleMemberSupersets(next);
    });
  }

  void _unlinkSuperset(int index) {
    setState(() {
      _items = RoutineDraftHelper.unlinkFromSuperset(_items, index: index);
    });
  }

  Future<void> _linkSupersetDialog({int? preselectedFirstIndex}) async {
    if (_items.length < 2) {
      final colors = FonteColors.of(context);
      final typography = FonteTypography.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: colors.surfaceContainerHigh,
          content: Text(
            'Ajoutez au moins 2 exercices pour créer un superset.',
            style: typography.bodyMd,
          ),
        ),
      );
      return;
    }

    final pair = await showModalBottomSheet<(int, int)>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _SupersetLinkSheet(
        items: _items,
        initialFirstIndex: preselectedFirstIndex,
      ),
    );

    if (pair != null && mounted) {
      final groupId = 'ss-${DateTime.now().microsecondsSinceEpoch}-${_nextSupersetSeq++}';
      setState(() {
        _items = RoutineDraftHelper.linkInSuperset(
          _items,
          firstIndex: pair.$1,
          secondIndex: pair.$2,
          groupId: groupId,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);

    final totalSets = RoutineDraftHelper.totalTargetSets(_items);
    final estMinutes = RoutineDraftHelper.estimateDurationMinutes(_items);
    final exerciseCountLabel =
        _items.length <= 1 ? '${_items.length} exercice' : '${_items.length} exercices';
    final setsLabel =
        totalSets <= 1 ? '$totalSets série cible' : '$totalSets séries cibles';
    final summaryLine =
        '$exerciseCountLabel · $setsLabel · ~$estMinutes min estimées';

    final blocks = RoutineDraftHelper.buildBlocks(_items);

    return Scaffold(
      backgroundColor: colors.surface,
      body: Column(
        children: <Widget>[
          // 1. Sticky Top Bar
          DecoratedBox(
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
                  vertical: FonteSpacing.sm,
                ),
                child: Row(
                  children: <Widget>[
                    Semantics(
                      button: true,
                      label: 'Retour',
                      child: InkWell(
                        onTap: _navigateBack,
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
                                Icons.chevron_left,
                                size: 20,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: FonteSpacing.sm),
                    Expanded(
                      child: Text(
                        widget.routineId == null
                            ? 'Nouvelle routine'
                            : 'Éditer la routine',
                        style: typography.headlineMd,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (widget.routineId != null)
                      IconButton(
                        tooltip: 'Supprimer la routine',
                        onPressed: _confirmDelete,
                        icon: Icon(
                          Icons.delete_outline,
                          size: 20,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    TextButton(
                      onPressed: _isSaving || _isLoading || _notFound ? null : _save,
                      child: const Text('Enregistrer'),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // 2. Body
          Expanded(
            child: _isLoading
                ? Center(
                    child: CircularProgressIndicator(color: colors.primary),
                  )
                : _notFound
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(FonteSpacing.page),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                'Routine introuvable.',
                                style: typography.headlineMd,
                              ),
                              const SizedBox(height: FonteSpacing.md),
                              OutlinedButton(
                                onPressed: _navigateBack,
                                child: const Text('Retour aux routines'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(
                          FonteSpacing.page,
                          FonteSpacing.lg,
                          FonteSpacing.page,
                          FonteSpacing.section,
                        ),
                        children: <Widget>[
                          // Routine Metadata Card
                          Container(
                            padding: const EdgeInsets.all(FonteSpacing.lg),
                            decoration: BoxDecoration(
                              color: colors.surfaceContainer,
                              borderRadius: FonteRadius.borderMd,
                              border: Border.all(
                                color: colors.outlineVariant,
                                width: 1,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                TextField(
                                  controller: _nameController,
                                  style: typography.headlineMd,
                                  decoration: InputDecoration(
                                    fillColor: colors.surface,
                                    hintText: 'Nom de la routine (ex. Pull B — Dos & Bras)',
                                    errorText: _nameError,
                                  ),
                                  onChanged: (_) {
                                    if (_nameError != null) {
                                      setState(() => _nameError = null);
                                    }
                                  },
                                ),
                                const SizedBox(height: FonteSpacing.sm),
                                TextField(
                                  controller: _notesController,
                                  style: typography.bodySm.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                  decoration: InputDecoration(
                                    fillColor: colors.surface,
                                    hintText: 'Ajouter une note optionnelle...',
                                  ),
                                ),
                                const SizedBox(height: FonteSpacing.md),
                                Divider(
                                  height: 1,
                                  thickness: 1,
                                  color: colors.outlineVariant,
                                ),
                                const SizedBox(height: FonteSpacing.sm),
                                Text(
                                  summaryLine,
                                  style: typography.monoSm.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: FonteSpacing.section),

                          // Exercises list with visual Superset brackets
                          if (blocks.isEmpty)
                            Container(
                              padding: const EdgeInsets.all(FonteSpacing.xl),
                              decoration: BoxDecoration(
                                color: colors.surfaceContainer,
                                borderRadius: FonteRadius.borderMd,
                                border: Border.all(
                                  color: colors.outlineVariant,
                                  width: 1,
                                ),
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
                                      border: Border.all(
                                        color: colors.outlineVariant,
                                        width: 1,
                                      ),
                                    ),
                                    child: Icon(
                                      Icons.playlist_add,
                                      size: 24,
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: FonteSpacing.md),
                                  Text(
                                    'Aucun exercice dans cette routine — Ajoutez votre premier mouvement.',
                                    style: typography.titleMd,
                                  ),
                                ],
                              ),
                            )
                          else
                            Column(
                              children: <Widget>[
                                for (var b = 0; b < blocks.length; b++) ...<Widget>[
                                  if (blocks[b].isSuperset)
                                    _SupersetGroupBlock(
                                      block: blocks[b],
                                      totalItems: _items.length,
                                      onConfigure: _configureItem,
                                      onMoveUp: (idx) => _moveItem(idx, idx - 1),
                                      onMoveDown: (idx) => _moveItem(idx, idx + 1),
                                      onLinkSuperset: (idx) =>
                                          _linkSupersetDialog(preselectedFirstIndex: idx),
                                      onUnlinkSuperset: _unlinkSuperset,
                                      onRemove: _removeItem,
                                    )
                                  else
                                    _RoutineExerciseCard(
                                      item: blocks[b].items.first,
                                      index: blocks[b].startIndex,
                                      totalItems: _items.length,
                                      onConfigure: () =>
                                          _configureItem(blocks[b].startIndex),
                                      onMoveUp: () => _moveItem(
                                        blocks[b].startIndex,
                                        blocks[b].startIndex - 1,
                                      ),
                                      onMoveDown: () => _moveItem(
                                        blocks[b].startIndex,
                                        blocks[b].startIndex + 1,
                                      ),
                                      onLinkSuperset: () => _linkSupersetDialog(
                                        preselectedFirstIndex: blocks[b].startIndex,
                                      ),
                                      onUnlinkSuperset: () =>
                                          _unlinkSuperset(blocks[b].startIndex),
                                      onRemove: () => _removeItem(blocks[b].startIndex),
                                    ),
                                  if (b < blocks.length - 1)
                                    const SizedBox(height: FonteSpacing.md),
                                ],
                              ],
                            ),

                          const SizedBox(height: FonteSpacing.section),

                          // Add Exercise & Superset Actions
                          OutlinedButton(
                            onPressed: _addExercise,
                            child: const Text('+ Ajouter un exercice à la routine'),
                          ),
                          const SizedBox(height: FonteSpacing.sm),
                          OutlinedButton.icon(
                            onPressed: () => _linkSupersetDialog(),
                            style: OutlinedButton.styleFrom(
                              backgroundColor: colors.surfaceContainerHigh,
                              foregroundColor: colors.onSurfaceVariant,
                              side: BorderSide(
                                color: colors.outlineVariant,
                                width: 1,
                              ),
                              minimumSize: const Size(double.infinity, 44),
                              textStyle: typography.labelMd.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            icon: const Icon(Icons.link, size: 18),
                            label: const Text('Lier en Superset'),
                          ),
                        ],
                      ),
          ),

          // 3. Sticky Bottom Primary CTA
          if (!_isLoading && !_notFound)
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
                    child: FilledButton(
                      onPressed: _isSaving ? null : _save,
                      child: const Text('Enregistrer la routine'),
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

class _SupersetGroupBlock extends StatelessWidget {
  const _SupersetGroupBlock({
    required this.block,
    required this.totalItems,
    required this.onConfigure,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onLinkSuperset,
    required this.onUnlinkSuperset,
    required this.onRemove,
  });

  final RoutineDraftBlock block;
  final int totalItems;
  final ValueChanged<int> onConfigure;
  final ValueChanged<int> onMoveUp;
  final ValueChanged<int> onMoveDown;
  final ValueChanged<int> onLinkSuperset;
  final ValueChanged<int> onUnlinkSuperset;
  final ValueChanged<int> onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Vertical signal-orange SUPERSET bracket
          Semantics(
            label: 'Groupe Superset',
            child: SizedBox(
              width: 24,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: FonteSpacing.md),
                child: Column(
                  children: <Widget>[
                    Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        width: 10,
                        height: 2,
                        color: colors.primary,
                      ),
                    ),
                    Expanded(
                      child: Container(width: 2, color: colors.primary),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: FonteSpacing.sm,
                      ),
                      child: RotatedBox(
                        quarterTurns: 3,
                        child: Text(
                          'SUPERSET',
                          style: typography.monoSm.copyWith(
                            color: colors.primary,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Container(width: 2, color: colors.primary),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        width: 10,
                        height: 2,
                        color: colors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: FonteSpacing.xs),
          Expanded(
            child: Column(
              children: <Widget>[
                for (var i = 0; i < block.items.length; i++) ...<Widget>[
                  _RoutineExerciseCard(
                    item: block.items[i],
                    index: block.startIndex + i,
                    totalItems: totalItems,
                    onConfigure: () => onConfigure(block.startIndex + i),
                    onMoveUp: () => onMoveUp(block.startIndex + i),
                    onMoveDown: () => onMoveDown(block.startIndex + i),
                    onLinkSuperset: () => onLinkSuperset(block.startIndex + i),
                    onUnlinkSuperset: () =>
                        onUnlinkSuperset(block.startIndex + i),
                    onRemove: () => onRemove(block.startIndex + i),
                  ),
                  if (i < block.items.length - 1)
                    const SizedBox(height: FonteSpacing.sm),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RoutineExerciseCard extends StatelessWidget {
  const _RoutineExerciseCard({
    required this.item,
    required this.index,
    required this.totalItems,
    required this.onConfigure,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onLinkSuperset,
    required this.onUnlinkSuperset,
    required this.onRemove,
  });

  final RoutineDraftExercise item;
  final int index;
  final int totalItems;
  final VoidCallback onConfigure;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;
  final VoidCallback onLinkSuperset;
  final VoidCallback onUnlinkSuperset;
  final VoidCallback onRemove;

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
        onTap: onConfigure,
        child: Padding(
          padding: const EdgeInsets.all(FonteSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(top: FonteSpacing.xs),
                child: Icon(
                  Icons.drag_indicator,
                  size: 20,
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: FonteSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(item.exercise.name, style: typography.titleMd),
                    const SizedBox(height: FonteSpacing.sm),
                    Wrap(
                      spacing: FonteSpacing.xs,
                      runSpacing: FonteSpacing.xs,
                      children: <Widget>[
                        _ConfigBadge(
                          text: item.targetSets <= 1
                              ? '${item.targetSets} série'
                              : '${item.targetSets} séries',
                          isMuted: false,
                        ),
                        _ConfigBadge(text: item.repsLabel, isMuted: false),
                        _ConfigBadge(text: item.restLabel, isMuted: true),
                      ],
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Options pour ${item.exercise.name}',
                color: colors.surfaceContainerHigh,
                elevation: 0,
                icon: Icon(
                  Icons.more_vert,
                  size: 20,
                  color: colors.onSurfaceVariant,
                ),
                onSelected: (action) {
                  switch (action) {
                    case 'config':
                      onConfigure();
                    case 'up':
                      onMoveUp();
                    case 'down':
                      onMoveDown();
                    case 'link':
                      onLinkSuperset();
                    case 'unlink':
                      onUnlinkSuperset();
                    case 'remove':
                      onRemove();
                  }
                },
                itemBuilder: (context) => <PopupMenuEntry<String>>[
                  const PopupMenuItem<String>(
                    value: 'config',
                    child: Text('Configurer séries / reps / repos'),
                  ),
                  if (index > 0)
                    const PopupMenuItem<String>(
                      value: 'up',
                      child: Text('Monter'),
                    ),
                  if (index < totalItems - 1)
                    const PopupMenuItem<String>(
                      value: 'down',
                      child: Text('Descendre'),
                    ),
                  if (item.supersetGroupId == null)
                    const PopupMenuItem<String>(
                      value: 'link',
                      child: Text('Lier en Superset'),
                    )
                  else
                    const PopupMenuItem<String>(
                      value: 'unlink',
                      child: Text('Dissocier du Superset'),
                    ),
                  const PopupMenuDivider(),
                  PopupMenuItem<String>(
                    value: 'remove',
                    child: Text(
                      'Retirer de la routine',
                      style: TextStyle(color: colors.error),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConfigBadge extends StatelessWidget {
  const _ConfigBadge({
    required this.text,
    required this.isMuted,
  });

  final String text;
  final bool isMuted;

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
        text,
        style: typography.monoSm.copyWith(
          color: isMuted ? colors.onSurfaceVariant : colors.onSurface,
        ),
      ),
    );
  }
}

class _ExerciseConfigSheet extends StatefulWidget {
  const _ExerciseConfigSheet({required this.item});

  final RoutineDraftExercise item;

  @override
  State<_ExerciseConfigSheet> createState() => _ExerciseConfigSheetState();
}

class _ExerciseConfigSheetState extends State<_ExerciseConfigSheet> {
  late int _sets;
  late int _repsMin;
  late int _repsMax;
  late int _restSeconds;

  @override
  void initState() {
    super.initState();
    _sets = widget.item.targetSets;
    _repsMin = widget.item.targetRepsMin ?? 8;
    _repsMax = widget.item.targetRepsMax ?? _repsMin;
    _restSeconds = widget.item.restSeconds;
  }

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);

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
            Text(widget.item.exercise.name, style: typography.headlineLg),
            const SizedBox(height: FonteSpacing.lg),
            _StepperConfigRow(
              label: 'Séries cibles',
              valueText: '$_sets',
              onDecrement: _sets > 1 ? () => setState(() => _sets--) : null,
              onIncrement: _sets < 20 ? () => setState(() => _sets++) : null,
            ),
            const SizedBox(height: FonteSpacing.sm),
            _StepperConfigRow(
              label: 'Répétitions min.',
              valueText: '$_repsMin',
              onDecrement: _repsMin > 1
                  ? () => setState(() {
                        _repsMin--;
                        if (_repsMax < _repsMin) _repsMax = _repsMin;
                      })
                  : null,
              onIncrement: _repsMin < 50
                  ? () => setState(() {
                        _repsMin++;
                        if (_repsMax < _repsMin) _repsMax = _repsMin;
                      })
                  : null,
            ),
            const SizedBox(height: FonteSpacing.sm),
            _StepperConfigRow(
              label: 'Répétitions max.',
              valueText: '$_repsMax',
              onDecrement: _repsMax > _repsMin
                  ? () => setState(() => _repsMax--)
                  : null,
              onIncrement: _repsMax < 50 ? () => setState(() => _repsMax++) : null,
            ),
            const SizedBox(height: FonteSpacing.sm),
            _StepperConfigRow(
              label: 'Temps de repos',
              valueText: FrenchFormat.countdownMs(
                Duration(seconds: _restSeconds),
              ),
              onDecrement: _restSeconds >= 15
                  ? () => setState(() => _restSeconds -= 15)
                  : null,
              onIncrement: _restSeconds <= 585
                  ? () => setState(() => _restSeconds += 15)
                  : null,
            ),
            const SizedBox(height: FonteSpacing.xl),
            FilledButton(
              onPressed: () {
                Navigator.of(context).pop(
                  widget.item.copyWith(
                    targetSets: _sets,
                    targetRepsMin: _repsMin,
                    targetRepsMax: _repsMax,
                    restSeconds: _restSeconds,
                  ),
                );
              },
              child: const Text('Valider les réglages'),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepperConfigRow extends StatelessWidget {
  const _StepperConfigRow({
    required this.label,
    required this.valueText,
    required this.onDecrement,
    required this.onIncrement,
  });

  final String label;
  final String valueText;
  final VoidCallback? onDecrement;
  final VoidCallback? onIncrement;

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: FonteSpacing.md,
        vertical: FonteSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: FonteRadius.borderMd,
        border: Border.all(color: colors.outlineVariant, width: 1),
      ),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(label, style: typography.bodyMd)),
          _SquareStepperBtn(icon: Icons.remove, onTap: onDecrement),
          SizedBox(
            width: 72,
            child: Text(
              valueText,
              textAlign: TextAlign.center,
              style: typography.monoLg,
            ),
          ),
          _SquareStepperBtn(icon: Icons.add, onTap: onIncrement),
        ],
      ),
    );
  }
}

class _SquareStepperBtn extends StatelessWidget {
  const _SquareStepperBtn({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);

    return InkWell(
      onTap: onTap,
      borderRadius: FonteRadius.borderBase,
      child: Container(
        width: FonteSpacing.minTouchTarget,
        height: FonteSpacing.minTouchTarget,
        decoration: BoxDecoration(
          color: colors.surfaceContainerHigh,
          borderRadius: FonteRadius.borderBase,
          border: Border.all(color: colors.outlineVariant, width: 1),
        ),
        child: Icon(
          icon,
          size: 20,
          color: onTap == null ? colors.outline : colors.onSurface,
        ),
      ),
    );
  }
}

class _SupersetLinkSheet extends StatefulWidget {
  const _SupersetLinkSheet({
    required this.items,
    this.initialFirstIndex,
  });

  final List<RoutineDraftExercise> items;
  final int? initialFirstIndex;

  @override
  State<_SupersetLinkSheet> createState() => _SupersetLinkSheetState();
}

class _SupersetLinkSheetState extends State<_SupersetLinkSheet> {
  final Set<int> _selected = <int>{};

  @override
  void initState() {
    super.initState();
    if (widget.initialFirstIndex != null &&
        widget.initialFirstIndex! >= 0 &&
        widget.initialFirstIndex! < widget.items.length) {
      _selected.add(widget.initialFirstIndex!);
    }
  }

  void _toggle(int index) {
    setState(() {
      if (_selected.contains(index)) {
        _selected.remove(index);
      } else if (_selected.length < 2) {
        _selected.add(index);
      } else {
        _selected
          ..remove(_selected.first)
          ..add(index);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);
    final canConfirm = _selected.length == 2;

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
            Text('Lier en Superset', style: typography.headlineLg),
            const SizedBox(height: FonteSpacing.xs),
            Text(
              'Sélectionnez 2 exercices à enchaîner sans pause.',
              style: typography.bodySm.copyWith(color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: FonteSpacing.md),
            for (var i = 0; i < widget.items.length; i++) ...<Widget>[
              InkWell(
                onTap: () => _toggle(i),
                borderRadius: FonteRadius.borderMd,
                child: Container(
                  padding: const EdgeInsets.all(FonteSpacing.md),
                  decoration: BoxDecoration(
                    color: _selected.contains(i)
                        ? colors.primaryTint15
                        : colors.surfaceContainer,
                    borderRadius: FonteRadius.borderMd,
                    border: Border.all(
                      color: _selected.contains(i)
                          ? colors.primary
                          : colors.outlineVariant,
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        _selected.contains(i)
                            ? Icons.check_circle
                            : Icons.radio_button_unchecked,
                        size: 20,
                        color: _selected.contains(i)
                            ? colors.primary
                            : colors.onSurfaceVariant,
                      ),
                      const SizedBox(width: FonteSpacing.sm),
                      Expanded(
                        child: Text(
                          widget.items[i].exercise.name,
                          style: typography.titleMd,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: FonteSpacing.xs),
            ],
            const SizedBox(height: FonteSpacing.md),
            FilledButton(
              onPressed: canConfirm
                  ? () {
                      final sorted = _selected.toList()..sort();
                      Navigator.of(context).pop((sorted[0], sorted[1]));
                    }
                  : null,
              child: const Text('Créer le superset'),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoutineExercisePickerSheet extends ConsumerStatefulWidget {
  const _RoutineExercisePickerSheet();

  @override
  ConsumerState<_RoutineExercisePickerSheet> createState() =>
      _RoutineExercisePickerSheetState();
}

class _RoutineExercisePickerSheetState
    extends ConsumerState<_RoutineExercisePickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final colors = FonteColors.of(context);
    final typography = FonteTypography.of(context);
    final exercisesAsync = ref.watch(allExercisesProvider);
    final normQuery = ExerciseNameMapper.normalize(_query);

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
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Ajouter un exercice',
                      style: typography.headlineLg,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Fermer',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: FonteSpacing.sm),
              TextField(
                style: typography.bodyMd,
                decoration: InputDecoration(
                  hintText: 'Rechercher un exercice local...',
                  prefixIcon: Icon(
                    Icons.search,
                    size: 20,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                onChanged: (value) => setState(() => _query = value),
              ),
              const SizedBox(height: FonteSpacing.md),
              Expanded(
                child: exercisesAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, _) => Center(
                    child: Text(
                      'Impossible de charger le catalogue.',
                      style: typography.bodyMd,
                    ),
                  ),
                  data: (exercises) {
                    final filtered = normQuery.isEmpty
                        ? exercises
                        : exercises.where((e) {
                            final hay = ExerciseNameMapper.normalize(
                              '${e.name} ${e.muscleGroup.labelFr} ${e.equipment.labelFr}',
                            );
                            return hay.contains(normQuery);
                          }).toList(growable: false);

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
