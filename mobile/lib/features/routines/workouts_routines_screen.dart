import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/data/seed/routine_split_templates.dart';
import 'package:ironlog/domain/entities/routine_models.dart';
import 'package:ironlog/features/activities/activity_picker_screen.dart';

class WorkoutsRoutinesScreen extends ConsumerWidget {
  const WorkoutsRoutinesScreen({super.key});

  Future<void> _createFolderDialog(BuildContext context, WidgetRef ref) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Routine Folder'),
        content: AppTextField(
          controller: ctrl,
          label: 'Folder Name',
          hint: 'e.g. Push / Pull / Legs',
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      await ref.read(routineRepositoryProvider).createFolder(ctrl.text.trim());
    }
    ctrl.dispose();
  }

  Future<void> _renameFolderDialog(
    BuildContext context,
    WidgetRef ref,
    RoutineFolderEntity folder,
  ) async {
    final ctrl = TextEditingController(text: folder.name);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename Folder'),
        content: AppTextField(
          controller: ctrl,
          label: 'Folder Name',
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      await ref
          .read(routineRepositoryProvider)
          .renameFolder(folder.id, ctrl.text.trim());
    }
    ctrl.dispose();
  }

  Future<void> _moveToFolderSheet(
    BuildContext context,
    WidgetRef ref,
    RoutineEntity routine,
    List<RoutineFolderEntity> folders,
  ) async {
    await AppBottomSheet.show<void>(
      context: context,
      title: 'Move "${routine.name}"',
      builder: (ctx) => ListView(
        shrinkWrap: true,
        children: [
          ListTile(
            leading: const Icon(Icons.folder_off_outlined),
            title: const Text('No Folder (Top Level)'),
            trailing: routine.folderId == null ? const Icon(Icons.check) : null,
            onTap: () async {
              await ref
                  .read(routineRepositoryProvider)
                  .moveRoutineToFolder(routine.id, null);
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
          ),
          ...folders.map(
            (f) => ListTile(
              leading: const Icon(Icons.folder_outlined),
              title: Text(f.name),
              trailing: routine.folderId == f.id
                  ? const Icon(Icons.check)
                  : null,
              onTap: () async {
                await ref
                    .read(routineRepositoryProvider)
                    .moveRoutineToFolder(routine.id, f.id);
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showSplitCreatorSheet(BuildContext context) async {
    await AppBottomSheet.show<void>(
      context: context,
      title: 'Create Multi-Day Split',
      builder: (_) => const _SplitCreatorSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeWorkout = ref.watch(activeWorkoutProvider).asData?.value;
    final foldersAsync = ref.watch(routineFoldersProvider);
    final routinesAsync = ref.watch(routinesProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Workouts & Routines'),
        actions: [
          TextButton.icon(
            onPressed: () => context.push('/splits'),
            icon: const Icon(Icons.calendar_view_week_rounded, size: 18),
            label: const Text('Splits'),
          ),
          IconButton(
            tooltip: 'Quick Split Builder',
            icon: const Icon(Icons.bolt_outlined),
            onPressed: () => _showSplitCreatorSheet(context),
          ),
          IconButton(
            tooltip: 'New Folder',
            icon: const Icon(Icons.create_new_folder_outlined),
            onPressed: () => _createFolderDialog(context, ref),
          ),
          IconButton(
            tooltip: 'Exercise Library',
            icon: const Icon(Icons.menu_book_outlined),
            onPressed: () => context.push('/exercises'),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.lg),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    theme.colorScheme.primary.withValues(alpha: 0.16),
                    theme.colorScheme.surface,
                  ],
                ),
                border: Border.all(
                  color: theme.colorScheme.primary.withValues(alpha: 0.35),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.bolt_rounded,
                        color: theme.colorScheme.primary,
                        size: 20,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          'Training Hub',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: AppButton(
                          label: activeWorkout != null
                              ? 'Resume Workout'
                              : 'Empty Workout',
                          icon: activeWorkout != null
                              ? Icons.play_arrow
                              : Icons.flash_on,
                          onPressed: () async {
                            if (activeWorkout != null) {
                              unawaited(context.push('/workout/active'));
                              return;
                            }
                            await ref
                                .read(workoutRepositoryProvider)
                                .startEmptyWorkout();
                            if (!context.mounted) return;
                            unawaited(context.push('/workout/active'));
                          },
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: AppButton(
                          label: 'New Routine',
                          icon: Icons.add,
                          variant: AppButtonVariant.secondary,
                          onPressed: () => context.push('/routines/create'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  AppButton(
                    label: 'Log Cardio or Sport',
                    icon: Icons.directions_run_rounded,
                    variant: AppButtonVariant.secondary,
                    onPressed: () => context.push('/activities/log'),
                  ),
                  const RecentActivityChips(),
                  const SizedBox(height: AppSpacing.xs),
                  AppButton(
                    label: 'Enter Multi-Day Split (3–7 Days)',
                    icon: Icons.date_range_outlined,
                    variant: AppButtonVariant.tonal,
                    onPressed: () => _showSplitCreatorSheet(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            routinesAsync.when(
              loading: () => const AppLoadingIndicator(),
              error: (e, _) => AppErrorView(message: e.toString()),
              data: (routines) {
                final folders = foldersAsync.asData?.value ?? const [];
                if (routines.isEmpty && folders.isEmpty) {
                  return AppEmptyState(
                    icon: Icons.view_list_outlined,
                    title: 'No Routines Yet',
                    message: 'Create structured training templates with sets, rep ranges, rest timers, and supersets.',
                    actionLabel: 'Create First Routine',
                    onAction: () => context.push('/routines/create'),
                  );
                }

                final unfiled = routines
                    .where((r) => r.folderId == null)
                    .toList();

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ...folders.map((folder) {
                      final folderRoutines = routines
                          .where((r) => r.folderId == folder.id)
                          .toList();
                      return Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.md),
                        child: AppCard(
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.folder,
                                    color: theme.colorScheme.primary,
                                  ),
                                  const SizedBox(width: AppSpacing.xs),
                                  Expanded(
                                    child: Text(
                                      '${folder.name} (${folderRoutines.length})',
                                      style: theme.textTheme.titleMedium,
                                    ),
                                  ),
                                  PopupMenuButton<String>(
                                    onSelected: (action) async {
                                      if (action == 'rename') {
                                        await _renameFolderDialog(
                                          context,
                                          ref,
                                          folder,
                                        );
                                      } else if (action == 'delete') {
                                        final confirm = await AppDialog.confirm(
                                          context: context,
                                          title: 'Delete Folder?',
                                          message:
                                              'Routines inside "${folder.name}" will remain as unfiled routines.',
                                          confirmLabel: 'Delete',
                                          destructive: true,
                                        );
                                        if (confirm) {
                                          await ref
                                              .read(routineRepositoryProvider)
                                              .deleteFolder(folder.id);
                                        }
                                      }
                                    },
                                    itemBuilder: (ctx) => [
                                      const PopupMenuItem(
                                        value: 'rename',
                                        child: Text('Rename Folder'),
                                      ),
                                      PopupMenuItem(
                                        value: 'delete',
                                        child: Text(
                                          'Delete Folder',
                                          style: TextStyle(
                                            color: Theme.of(ctx).colorScheme.error,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              if (folderRoutines.isEmpty)
                                Padding(
                                  padding: const EdgeInsets.all(AppSpacing.xs),
                                  child: Text(
                                    'Empty folder — move routines here from their menu.',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                )
                              else
                                ...folderRoutines.map(
                                  (r) => _RoutineTile(
                                    routine: r,
                                    folders: folders,
                                    hasActiveWorkout: activeWorkout != null,
                                    onMoveFolder: () => _moveToFolderSheet(
                                      context,
                                      ref,
                                      r,
                                      folders,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    }),
                    if (unfiled.isNotEmpty) ...[
                      AppSectionHeader(
                        title: 'My Routines (${unfiled.length})',
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      ...unfiled.map(
                        (r) => _RoutineTile(
                          routine: r,
                          folders: folders,
                          hasActiveWorkout: activeWorkout != null,
                          onMoveFolder: () =>
                              _moveToFolderSheet(context, ref, r, folders),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _RoutineTile extends ConsumerWidget {
  const _RoutineTile({
    required this.routine,
    required this.folders,
    required this.hasActiveWorkout,
    required this.onMoveFolder,
  });

  final RoutineEntity routine;
  final List<RoutineFolderEntity> folders;
  final bool hasActiveWorkout;
  final VoidCallback onMoveFolder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: AppCard(
        onTap: () => context.push('/routines/${routine.id}'),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(routine.name, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 2),
                  Text(
                    '${routine.exerciseCount} exercises • ${routine.setCount} sets',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            FilledButton.tonal(
              onPressed: () async {
                if (hasActiveWorkout) {
                  unawaited(context.push('/workout/active'));
                  return;
                }
                await ref
                    .read(workoutRepositoryProvider)
                    .startRoutineWorkout(routine.id);
                if (!context.mounted) return;
                unawaited(context.push('/workout/active'));
              },
              child: const Text('Start'),
            ),
            PopupMenuButton<String>(
              onSelected: (value) async {
                final repo = ref.read(routineRepositoryProvider);
                switch (value) {
                  case 'edit':
                    await context.push('/routines/${routine.id}/edit');
                  case 'duplicate':
                    await repo.duplicateRoutine(routine.id);
                  case 'move':
                    onMoveFolder();
                  case 'archive':
                    await repo.archiveRoutine(routine.id);
                  case 'delete':
                    final ok = await AppDialog.confirm(
                      context: context,
                      title: 'Delete Routine?',
                      message:
                          'Completed historical workouts will remain intact.',
                      confirmLabel: 'Delete',
                      destructive: true,
                    );
                    if (ok) await repo.deleteRoutine(routine.id);
                }
              },
              itemBuilder: (ctx) => [
                const PopupMenuItem(value: 'edit', child: Text('Edit Routine')),
                const PopupMenuItem(value: 'duplicate', child: Text('Duplicate')),
                const PopupMenuItem(value: 'move', child: Text('Move to Folder')),
                const PopupMenuItem(value: 'archive', child: Text('Archive')),
                PopupMenuItem(
                  value: 'delete',
                  child: Text(
                    'Delete',
                    style: TextStyle(
                      color: Theme.of(ctx).colorScheme.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SplitCreatorSheet extends ConsumerStatefulWidget {
  const _SplitCreatorSheet();

  @override
  ConsumerState<_SplitCreatorSheet> createState() => _SplitCreatorSheetState();
}

class _SplitCreatorSheetState extends ConsumerState<_SplitCreatorSheet> {
  late SplitProgramTemplate _selectedTemplate;
  late TextEditingController _folderController;
  final List<TextEditingController> _dayControllers = [];
  int _dayCount = 5;
  bool _includeDefaultExercises = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedTemplate = RoutineSplitTemplates.forDaysCount(_dayCount);
    _folderController = TextEditingController(text: _selectedTemplate.title);
    _syncDayControllers();
  }

  void _syncDayControllers() {
    for (final ctrl in _dayControllers) {
      ctrl.dispose();
    }
    _dayControllers.clear();
    final trainingDays = _selectedTemplate.days
        .where((d) => !d.isRestDay)
        .toList();
    for (var i = 0; i < _dayCount; i++) {
      final presetName = i < trainingDays.length
          ? trainingDays[i].dayName
          : 'Day ${i + 1}';
      _dayControllers.add(TextEditingController(text: presetName));
    }
  }

  void _applyTemplate(SplitProgramTemplate template) {
    setState(() {
      _selectedTemplate = template;
      _dayCount = template.daysPerWeek;
      _folderController.text = template.title;
      _syncDayControllers();
    });
  }

  void _applyDayCount(int days) {
    final template = RoutineSplitTemplates.forDaysCount(days);
    setState(() {
      _dayCount = days;
      _selectedTemplate = template;
      _folderController.text = template.title;
      _syncDayControllers();
    });
  }

  @override
  void dispose() {
    _folderController.dispose();
    for (final ctrl in _dayControllers) {
      ctrl.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    final folderName = _folderController.text.trim().isEmpty
        ? '$_dayCount-Day Split'
        : _folderController.text.trim();
    setState(() => _saving = true);
    try {
      final trainingDays = _selectedTemplate.days
          .where((d) => !d.isRestDay)
          .toList();
      final daysToCreate = List<SplitDayTemplate>.generate(_dayCount, (index) {
        final base = index < trainingDays.length
            ? trainingDays[index]
            : SplitDayTemplate(
                dayName: 'Day ${index + 1}',
                notes: '',
                exercises: const [],
              );
        final enteredName = _dayControllers[index].text.trim();
        return SplitDayTemplate(
          dayName: enteredName.isEmpty ? base.dayName : enteredName,
          notes: base.notes,
          exercises: _includeDefaultExercises ? base.exercises : const [],
        );
      });

      final messenger = ScaffoldMessenger.maybeOf(context);
      await ref
          .read(routineRepositoryProvider)
          .createSplitProgram(folderName: folderName, days: daysToCreate);

      if (!mounted) return;
      Navigator.of(context).pop();
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            'Created "$folderName" with ${daysToCreate.length} day routines.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.sm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Quick Split Presets', style: theme.textTheme.labelLarge),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: RoutineSplitTemplates.presets.map((preset) {
                    return AppChip(
                      label: preset.title,
                      selected:
                          _selectedTemplate.id == preset.id &&
                          _dayCount == preset.daysPerWeek,
                      onTap: () => _applyTemplate(preset),
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Number of Training Days: $_dayCount days',
                  style: theme.textTheme.labelLarge,
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: List.generate(7, (i) {
                    final days = i + 1;
                    return AppChip(
                      label: '$days d',
                      selected: _dayCount == days,
                      onTap: () => _applyDayCount(days),
                    );
                  }),
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  controller: _folderController,
                  label: 'Program / Folder Name',
                  prefixIcon: Icons.folder_outlined,
                ),
                const SizedBox(height: AppSpacing.xs),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Pre-fill general gym exercises'),
                  subtitle: Text(
                    'Populate each day with matching gym movements, sets, and rest times.',
                    style: theme.textTheme.bodySmall,
                  ),
                  value: _includeDefaultExercises,
                  onChanged: (v) =>
                      setState(() => _includeDefaultExercises = v),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Day Routines to Create ($_dayCount)',
                  style: theme.textTheme.labelLarge,
                ),
                const SizedBox(height: AppSpacing.xs),
                ...List.generate(_dayControllers.length, (i) {
                  final exerciseCount =
                      i < _selectedTemplate.days.length &&
                          _includeDefaultExercises
                      ? _selectedTemplate.days[i].exercises.length
                      : 0;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: AppTextField(
                      controller: _dayControllers[i],
                      label:
                          'Day ${i + 1}'
                          '${exerciseCount > 0 ? ' ($exerciseCount exercises)' : ''}',
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.xs,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: AppButton(
            label: 'Create $_dayCount-Day Split',
            icon: Icons.check,
            isLoading: _saving,
            onPressed: _submit,
          ),
        ),
      ],
    );
  }
}
