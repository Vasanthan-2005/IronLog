import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/routine_models.dart';
import 'package:ironlog/core/widgets/dispose_with_dialog.dart';

const String _newSplitFolderSentinel = '__new_split_folder__';

/// Asks for a name and a folder, and saves a finished workout as a routine.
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

  if (!context.mounted) {
    nameCtrl.dispose();
    newFolderCtrl.dispose();
    return null;
  }

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => DisposeWithDialog(
      notifiers: [nameCtrl, newFolderCtrl],
      child: StatefulBuilder(
        builder: (ctx, setState) {
          final isCreatingFolder = selectedFolder == _newSplitFolderSentinel;
          return AlertDialog(
            title: const Text('Save as Routine'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppTextField(
                    controller: nameCtrl,
                    label: 'Name',
                    hint: 'Push Day',
                    autofocus: true,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  DropdownButtonFormField<String?>(
                    initialValue: selectedFolder,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Folder',
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('No folder'),
                      ),
                      ...folders.map(
                        (f) => DropdownMenuItem<String?>(
                          value: f.id,
                          child: Text(f.name),
                        ),
                      ),
                      const DropdownMenuItem<String?>(
                        value: _newSplitFolderSentinel,
                        child: Text('New folder…'),
                      ),
                    ],
                    onChanged: (val) => setState(() => selectedFolder = val),
                  ),
                  if (isCreatingFolder) ...[
                    const SizedBox(height: AppSpacing.sm),
                    AppTextField(
                      controller: newFolderCtrl,
                      label: 'Folder name',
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
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    ),
  );

  final routineName = nameCtrl.text.trim();
  final newFolderName = newFolderCtrl.text.trim();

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
        notes: workoutNotes,
      );

  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('"${created.name}" is in your routines'),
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
