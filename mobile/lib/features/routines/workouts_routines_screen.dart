import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/training_text.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/core/widgets/start_workout.dart';
import 'package:ironlog/domain/entities/routine_models.dart';
import 'package:ironlog/features/activities/activity_picker_screen.dart';
import 'package:ironlog/features/routines/split_builder_sheet.dart';

/// Everything to train with: start a workout, the split, and the routines in their folders.
class WorkoutsRoutinesScreen extends ConsumerWidget {
  const WorkoutsRoutinesScreen({super.key});

  Future<void> _createFolder(BuildContext context, WidgetRef ref) async {
    final name = await AppDialog.askText(
      context: context,
      title: 'New Folder',
      label: 'Folder Name',
      hint: 'Push / Pull / Legs',
      confirmLabel: 'Create',
    );
    if (name != null) await ref.read(routineRepositoryProvider).createFolder(name);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasActiveWorkout = ref.watch(activeWorkoutProvider.select((active) => active.value != null));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Workouts'),
        actions: [
          IconButton(
            tooltip: 'Exercise Library',
            icon: const Icon(Icons.menu_book_outlined),
            onPressed: () => context.push('/exercises'),
          ),
          IconButton(
            tooltip: 'New Folder',
            icon: const Icon(Icons.create_new_folder_outlined),
            onPressed: () => _createFolder(context, ref),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.xl),
          children: [
            AppButton(
              label: hasActiveWorkout ? 'Continue Workout' : 'Start Empty Workout',
              icon: Icons.play_arrow_rounded,
              onPressed: () => startWorkout(context, ref),
            ),
            const SizedBox(height: AppSpacing.xs),
            AppButton(
              label: 'Log Cardio or Sport',
              icon: Icons.directions_run_rounded,
              variant: AppButtonVariant.secondary,
              onPressed: () => context.push('/activities/log'),
            ),
            const RecentActivityChips(),
            const SizedBox(height: AppSpacing.lg),
            const _SplitRow(),
            const SizedBox(height: AppSpacing.lg),
            const _Routines(),
          ],
        ),
      ),
    );
  }
}

class _SplitRow extends ConsumerWidget {
  const _SplitRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final split = ref.watch(activeSplitProvider);
    return AppGroup(
      children: [
        AppRow(
          icon: Icons.calendar_view_week_rounded,
          title: split?.name ?? 'Choose a Workout Split',
          subtitle: split == null
              ? 'A plan for the training days of your week'
              : 'Your split · ${countOf(split.trainingDayCount, 'training day')}',
          onTap: () => context.push('/splits'),
        ),
      ],
    );
  }
}

class _Routines extends ConsumerWidget {
  const _Routines();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final folders = ref.watch(routineFoldersProvider).value ?? const <RoutineFolderEntity>[];
    final archived = ref.watch(archivedRoutinesProvider).value ?? const <RoutineEntity>[];
    return AsyncContent(
      value: ref.watch(routinesProvider),
      onRetry: () => ref.invalidate(routinesProvider),
      builder: (context, routines) {
        final known = {for (final folder in folders) folder.id};
        final unfiled = [
          for (final r in routines)
            if (!known.contains(r.folderId)) r,
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppSectionHeader(
              title: 'My Routines',
              actionLabel: 'New Routine',
              onAction: () => context.push('/routines/create'),
            ),
            const SizedBox(height: AppSpacing.xs),
            AppGroup(
              children: [
                for (final routine in unfiled) _RoutineRow(routine, folders: folders),
                if (routines.isEmpty)
                  AppRow(
                    icon: Icons.add_rounded,
                    title: 'Create Your First Routine',
                    subtitle: 'Save exercises, sets and rest times, and start them with one tap',
                    onTap: () => context.push('/routines/create'),
                  ),
                AppRow(
                  icon: Icons.date_range_outlined,
                  title: 'Routines for a Whole Week',
                  subtitle: 'Creates one for each of your training days',
                  onTap: () => showSplitBuilder(context),
                ),
              ],
            ),
            for (final folder in folders) ...[
              const SizedBox(height: AppSpacing.lg),
              _Folder(
                folder,
                routines: [
                  for (final r in routines)
                    if (r.folderId == folder.id) r,
                ],
                folders: folders,
              ),
            ],
            if (archived.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.lg),
              AppGroup(
                children: [
                  AppRow(
                    icon: Icons.inventory_2_outlined,
                    title: 'Archived Routines',
                    value: formatCount(archived.length),
                    onTap: () => AppBottomSheet.show<void>(
                      context: context,
                      title: 'Archived Routines',
                      builder: (_) => const _ArchivedRoutines(),
                    ),
                  ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

class _Folder extends ConsumerWidget {
  const _Folder(this.folder, {required this.routines, required this.folders});

  final RoutineFolderEntity folder;
  final List<RoutineEntity> routines;
  final List<RoutineFolderEntity> folders;

  Future<void> _rename(BuildContext context, WidgetRef ref) async {
    final name = await AppDialog.askText(
      context: context,
      title: 'Rename Folder',
      label: 'Folder Name',
      initial: folder.name,
    );
    if (name != null) await ref.read(routineRepositoryProvider).renameFolder(folder.id, name);
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final confirmed = await AppDialog.confirm(
      context: context,
      title: 'Delete Folder?',
      message: 'The routines in "${folder.name}" stay in your list.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (confirmed) await ref.read(routineRepositoryProvider).deleteFolder(folder.id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(Icons.folder_outlined, size: 20, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(width: AppSpacing.xs),
            Expanded(child: Text('${folder.name} (${routines.length})', style: theme.textTheme.titleMedium)),
            PopupMenuButton<VoidCallback>(
              tooltip: 'Folder menu',
              onSelected: (action) => action(),
              itemBuilder: (_) => [
                PopupMenuItem(value: () => unawaited(_rename(context, ref)), child: const Text('Rename')),
                PopupMenuItem(value: () => unawaited(_delete(context, ref)), child: const _DeleteText()),
              ],
            ),
          ],
        ),
        AppGroup(
          children: [
            for (final routine in routines) _RoutineRow(routine, folders: folders),
            if (routines.isEmpty) const AppRow(title: 'Empty', subtitle: 'Move routines here from their menu'),
          ],
        ),
      ],
    );
  }
}

class _RoutineRow extends ConsumerWidget {
  const _RoutineRow(this.routine, {required this.folders});

  final RoutineEntity routine;
  final List<RoutineFolderEntity> folders;

  Future<void> _move(BuildContext context, WidgetRef ref) => AppBottomSheet.show<void>(
    context: context,
    title: 'Move "${routine.name}"',
    builder: (sheet) => ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      children: [
        for (final (String? id, String name) in [(null, 'No Folder'), for (final f in folders) (f.id, f.name)])
          AppRow(
            icon: id == null ? Icons.folder_off_outlined : Icons.folder_outlined,
            title: name,
            showsChevron: false,
            trailing: routine.folderId == id ? const Icon(Icons.check_rounded) : null,
            onTap: () async {
              await ref.read(routineRepositoryProvider).moveRoutineToFolder(routine.id, id);
              if (sheet.mounted) Navigator.of(sheet).pop();
            },
          ),
      ],
    ),
  );

  Future<void> _archive(BuildContext context, WidgetRef ref) async {
    final repository = ref.read(routineRepositoryProvider);
    final messenger = ScaffoldMessenger.of(context);
    await repository.archiveRoutine(routine.id);
    messenger.showSnackBar(
      SnackBar(
        content: Text('"${routine.name}" is archived.'),
        action: SnackBarAction(label: 'Undo', onPressed: () => repository.unarchiveRoutine(routine.id)),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => AppRow(
    title: routine.name,
    subtitle: '${countOf(routine.exerciseCount, 'exercise')} · ${countOf(routine.setCount, 'set')}',
    onTap: () => context.push('/routines/${routine.id}'),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        FilledButton.tonal(
          onPressed: () => startWorkout(context, ref, routineId: routine.id),
          child: const Text('Start'),
        ),
        PopupMenuButton<VoidCallback>(
          tooltip: 'Routine menu',
          onSelected: (action) => action(),
          itemBuilder: (_) => [
            PopupMenuItem(
              value: () => unawaited(context.push('/routines/${routine.id}/edit')),
              child: const Text('Edit'),
            ),
            PopupMenuItem(
              value: () => unawaited(ref.read(routineRepositoryProvider).duplicateRoutine(routine.id)),
              child: const Text('Duplicate'),
            ),
            if (folders.isNotEmpty)
              PopupMenuItem(value: () => unawaited(_move(context, ref)), child: const Text('Move to Folder')),
            PopupMenuItem(value: () => unawaited(_archive(context, ref)), child: const Text('Archive')),
            PopupMenuItem(
              value: () => unawaited(_confirmAndDeleteRoutine(context, ref, routine)),
              child: const _DeleteText(),
            ),
          ],
        ),
      ],
    ),
  );
}

Future<void> _confirmAndDeleteRoutine(BuildContext context, WidgetRef ref, RoutineEntity routine) async {
  final confirmed = await AppDialog.confirm(
    context: context,
    title: 'Delete Routine?',
    message: '"${routine.name}" is removed. The workouts you did with it stay in your history.',
    confirmLabel: 'Delete',
    destructive: true,
  );
  if (confirmed) await ref.read(routineRepositoryProvider).deleteRoutine(routine.id);
}

class _ArchivedRoutines extends ConsumerWidget {
  const _ArchivedRoutines();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routines = ref.watch(archivedRoutinesProvider).value ?? const <RoutineEntity>[];
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      children: [
        if (routines.isEmpty) const AppRow(title: 'There are none any more.'),
        for (final routine in routines)
          AppRow(
            title: routine.name,
            subtitle: countOf(routine.exerciseCount, 'exercise'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextButton(
                  onPressed: () => ref.read(routineRepositoryProvider).unarchiveRoutine(routine.id),
                  child: const Text('Restore'),
                ),
                IconButton(
                  tooltip: 'Delete',
                  icon: const Icon(Icons.delete_outline_rounded, size: 20),
                  onPressed: () => _confirmAndDeleteRoutine(context, ref, routine),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _DeleteText extends StatelessWidget {
  const _DeleteText();

  @override
  Widget build(BuildContext context) => Text('Delete', style: TextStyle(color: Theme.of(context).colorScheme.error));
}
