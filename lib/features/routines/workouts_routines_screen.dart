import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/routine_models.dart';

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
                                    itemBuilder: (_) => const [
                                      PopupMenuItem(
                                        value: 'rename',
                                        child: Text('Rename Folder'),
                                      ),
                                      PopupMenuItem(
                                        value: 'delete',
                                        child: Text('Delete Folder'),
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
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('Edit Routine')),
                PopupMenuItem(value: 'duplicate', child: Text('Duplicate')),
                PopupMenuItem(value: 'move', child: Text('Move to Folder')),
                PopupMenuItem(value: 'archive', child: Text('Archive')),
                PopupMenuItem(value: 'delete', child: Text('Delete')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
