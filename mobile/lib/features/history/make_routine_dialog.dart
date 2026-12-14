import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/routine_models.dart';

const String _newSplitFolderSentinel = '__new_split_folder__';

/// Prompts the user to convert a completed workout in History into a saved
/// Routine (optionally assigned to an existing or newly created Split folder).
Future<RoutineEntity?> showMakeRoutineFromWorkoutDialog(
  BuildContext context,
  WidgetRef ref, {
  required String workoutId,
  required String defaultName,
  String workoutNotes = '',
}) async {
  final folders = await ref.read(routineRepositoryProvider).watchFolders().first;
  final activeFolderId =
      ref.read(userSettingsProvider).asData?.value.activeSplitFolderId;

  String? selectedFolder =
      activeFolderId != null && folders.any((f) => f.id == activeFolderId)
      ? activeFolderId
      : null;

  final nameCtrl = TextEditingController(
    text: defaultName.trim().isNotEmpty ? defaultName.trim() : 'Saved Routine',
  );
  final newFolderCtrl = TextEditingController();
  var notesText = workoutNotes;

  if (!context.mounted) {
    nameCtrl.dispose();
    newFolderCtrl.dispose();
    return null;
  }

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final isCreatingFolder = selectedFolder == _newSplitFolderSentinel;
        return AlertDialog(
          title: const Text('Save Workout as Routine'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Adds this workout\'s exercises and set targets directly into your Routines.',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  controller: nameCtrl,
                  label: 'Routine / Day Name',
                  hint: 'e.g. Push Day',
                  autofocus: true,
                ),
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<String?>(
                  initialValue: selectedFolder,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Assign to Split / Folder',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Standalone Routine (No Split Folder)'),
                    ),
                    ...folders.map(
                      (f) => DropdownMenuItem<String?>(
                        value: f.id,
                        child: Text(f.name),
                      ),
                    ),
                    const DropdownMenuItem<String?>(
                      value: _newSplitFolderSentinel,
                      child: Text('+ Create New Split Folder'),
                    ),
                  ],
                  onChanged: (val) => setState(() => selectedFolder = val),
                ),
                if (isCreatingFolder) ...[
                  const SizedBox(height: AppSpacing.sm),
                  AppTextField(
                    controller: newFolderCtrl,
                    label: 'New Split Folder Name',
                    hint: 'e.g. My Custom Split',
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.of(ctx).pop(true),
              icon: const Icon(Icons.playlist_add_check_rounded, size: 18),
              label: const Text('Add to Routines'),
            ),
          ],
        );
      },
    ),
  );

  final routineName = nameCtrl.text.trim();
  final newFolderName = newFolderCtrl.text.trim();
  nameCtrl.dispose();
  newFolderCtrl.dispose();

  if (confirmed != true) return null;

  String? finalFolderId;
  if (selectedFolder == _newSplitFolderSentinel) {
    final folderTitle = newFolderName.isNotEmpty
        ? newFolderName
        : (routineName.isNotEmpty ? '$routineName Split' : 'Custom Split');
    final createdFolder =
        await ref.read(routineRepositoryProvider).createFolder(folderTitle);
    finalFolderId = createdFolder.id;
  } else {
    finalFolderId = selectedFolder;
  }

  final created = await ref
      .read(workoutRepositoryProvider)
      .createRoutineFromWorkout(
        workoutId: workoutId,
        name: routineName.isEmpty ? defaultName : routineName,
        folderId: finalFolderId,
        notes: notesText,
      );

  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Added "${created.name}" to Routines.'),
        action: SnackBarAction(
          label: 'View',
          onPressed: () {
            final router = GoRouter.maybeOf(context);
            if (router != null) {
              unawaited(router.push('/routines/${created.id}'));
            }
          },
        ),
      ),
    );
  }
  return created;
}
