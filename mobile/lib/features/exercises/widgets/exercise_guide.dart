import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ironlog/core/anatomy/anatomy_catalog.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/training_text.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/exercise_progress.dart';
import 'package:ironlog/domain/services/training_calculators.dart';
import 'package:ironlog/features/exercises/widgets/exercise_history_list.dart';

/// How the exercise is done, what it trains and how it is logged.
class ExerciseGuide extends ConsumerWidget {
  const ExerciseGuide({
    super.key,
    required this.detail,
    required this.units,
    required this.onShowHistory,
  });

  final ExerciseDetailEntity detail;
  final TrainingUnits units;
  final VoidCallback onShowHistory;

  static const _gap = SizedBox(height: AppSpacing.md);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ex = detail.exercise;
    final calculation = ex.calculationProfile;
    final secondarySlugs = [for (final m in detail.secondaryMuscles) m.slug];
    final target = TrainingCalculators.recommendExercisePrescription(ex);
    final isDemonstrated = ExerciseAnimation.isDemonstrated(exerciseId: ex.id, assetPath: detail.mediaAssetPath);
    return SliverList.list(
      children: [
        Text(ex.name, style: theme.textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.xs),
        if (isDemonstrated)
          ExerciseMuscleLegend(exercise: ex, secondaryMuscleSlugs: secondarySlugs)
        else
          Text(
            [
              ?ex.primaryMuscleName,
              if (detail.secondaryMuscles.isNotEmpty) 'also ${detail.secondaryMuscles.map((m) => m.name).join(', ')}',
            ].join(' · '),
            style: theme.textTheme.bodySmall,
          ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            AppChip(label: ex.equipment.label),
            AppChip(label: ex.exerciseType.label),
            if (calculation.isUnilateral) const AppChip(label: 'One side at a time'),
          ],
        ),
        if (detail.history.isNotEmpty) ...[_gap, _LastTime(detail: detail, units: units, onTap: onShowHistory)],
        _gap,
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Recommended Target', style: theme.textTheme.titleMedium),
              Text(target.focusTag, style: theme.textTheme.bodySmall),
              const SizedBox(height: AppSpacing.sm),
              IntrinsicHeight(
                child: Row(
                  children: [
                    for (final (i, label) in [target.setsLabel, target.repsLabel, target.restLabel].indexed) ...[
                      if (i > 0) const VerticalDivider(width: AppSpacing.lg),
                      Expanded(child: Text(label, style: theme.textTheme.titleSmall)),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        _gap,
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Form & Execution', style: theme.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.xs),
              if (ex.instructions.isNotEmpty)
                Text(ex.instructions, style: theme.textTheme.bodyLarge!.copyWith(height: 1.45)),
              if (ex.instructions.isNotEmpty && ex.description.isNotEmpty) const SizedBox(height: AppSpacing.sm),
              if (ex.description.isNotEmpty)
                Text(ex.description, style: theme.textTheme.bodyMedium!.copyWith(height: 1.45)),
              if (ex.instructions.isEmpty && ex.description.isEmpty)
                Text(
                  ex.isCustom
                      ? 'You have not written any instructions yet. Edit the exercise to add them.'
                      : 'Follow the demonstration above, slowly and under control.',
                  style: theme.textTheme.bodyMedium,
                ),
            ],
          ),
        ),
        _gap,
        _LoggingCard(exercise: ex),
        if (AnatomyCatalog.subMusclesForParent(ex.primaryMuscleSlug ?? '').isNotEmpty) ...[
          _gap,
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Muscles', style: theme.textTheme.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                AnatomicalBodyMap(
                  bodyModel:
                      ref.watch(userProfileProvider.select((p) => p.value?.gender.dbValue)) ??
                      ref.watch(userSettingsProvider.select((s) => s.value?.bodyModel.dbValue)) ??
                      'male',
                  profile: AnatomyCatalog.buildWorkoutProfile([
                    AnatomyExerciseInput(
                      exerciseId: ex.id,
                      exerciseName: ex.name,
                      equipment: ex.equipment,
                      primaryMuscleSlug: ex.primaryMuscleSlug!,
                      secondaryMuscleSlugs: secondarySlugs,
                      completedSets: 1,
                    ),
                  ]),
                  primaryMuscleSlug: ex.primaryMuscleSlug,
                  secondaryMuscleSlugs: secondarySlugs,
                  height: 300,
                  compact: true,
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        _Notes(exerciseId: ex.id, notes: detail.notes),
        if (ex.isCustom) ...[
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            label: ex.isArchived ? 'Restore Exercise' : 'Archive Exercise',
            variant: AppButtonVariant.secondary,
            onPressed: () async {
              final exercises = ref.read(exerciseRepositoryProvider);
              await (ex.isArchived ? exercises.unarchiveExercise(ex.id) : exercises.archiveExercise(ex.id));
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
        ],
      ],
    );
  }
}

/// What was done the last time, the way to all other times.
class _LastTime extends StatelessWidget {
  const _LastTime({required this.detail, required this.units, required this.onTap});

  final ExerciseDetailEntity detail;
  final TrainingUnits units;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final last = detail.history.reduce((a, b) => b.performedAtMs > a.performedAtMs ? b : a);
    final date = DateTime.fromMillisecondsSinceEpoch(last.performedAtMs, isUtc: true).toLocal();
    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Last time, ${formatDay(date)}', style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(
                  workingSetsOf(last).map((s) => setText(s, units)).where((t) => t.isNotEmpty).join(', '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: theme.colorScheme.onSurfaceVariant),
        ],
      ),
    );
  }
}

class _LoggingCard extends StatelessWidget {
  const _LoggingCard({required this.exercise});

  final ExerciseEntity exercise;

  static String _advice(ExerciseEntity ex) => switch (ex.exerciseType) {
    ExerciseType.duration => 'Log how long you held or worked in each set.',
    ExerciseType.distance || ExerciseType.cardio => 'Log the distance and the time.',
    ExerciseType.bodyweightReps => 'Log the repetitions you completed. Add weight only for a belt or a vest.',
    ExerciseType.assistedBodyweight => 'Log the repetitions, and the assistance the machine or band gives you.',
    ExerciseType.weightedReps => switch (ex.equipment) {
      EquipmentType.dumbbell =>
        'For a movement with one arm, such as a row, log the dumbbell you hold. With one in each hand, log one of '
            'them or both together, and stay with your choice.',
      EquipmentType.barbell || EquipmentType.ezBar || EquipmentType.trapBar =>
        'Include the bar, usually 20 kg or 45 lb, and the plates on both sides.',
      EquipmentType.bodyweight => 'Log the weight you added, and the repetitions.',
      _ => 'Log the weight you selected or loaded, in the same way every time.',
    },
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final calculation = exercise.calculationProfile;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('How to Log It', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(_advice(exercise), style: theme.textTheme.bodyMedium!.copyWith(height: 1.45)),
          if (calculation.configurationNote case final note?) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(note, style: theme.textTheme.bodySmall),
          ],
          const SizedBox(height: AppSpacing.xs),
          Text(
            [
              'Counted as: ${calculation.resistanceMode.label}',
              if (calculation.bodyweightFactor case final factor?) '${(factor * 100).round()}% of your body weight',
            ].join(' · '),
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _Notes extends ConsumerWidget {
  const _Notes({required this.exerciseId, required this.notes});

  final String exerciseId;
  final List<ExerciseNoteEntity> notes;

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final note = await showDialog<({String text, bool pinned})>(
      context: context,
      builder: (_) => const _NoteDialog(),
    );
    if (note == null) return;
    await ref
        .read(exerciseRepositoryProvider)
        .addExerciseNote(exerciseId: exerciseId, note: note.text, isPinned: note.pinned);
    ref.invalidate(exerciseDetailProvider(exerciseId));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final exercises = ref.read(exerciseRepositoryProvider);
    void reload() => ref.invalidate(exerciseDetailProvider(exerciseId));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSectionHeader(title: 'Your Notes', actionLabel: 'Add Note', onAction: () => _add(context, ref)),
        const SizedBox(height: AppSpacing.xs),
        if (notes.isEmpty)
          Text('Keep the seat height, your grip or anything else to remember here.', style: theme.textTheme.bodySmall),
        for (final n in notes)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: AppCard(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
              child: Row(
                children: [
                  IconButton(
                    tooltip: n.isPinned ? 'Unpin' : 'Pin',
                    icon: Icon(
                      n.isPinned ? Icons.push_pin : Icons.push_pin_outlined,
                      size: 20,
                      color: n.isPinned ? AppColors.gold : null,
                    ),
                    onPressed: () async {
                      await exercises.togglePinExerciseNote(n.id);
                      reload();
                    },
                  ),
                  Expanded(child: Text(n.note, style: theme.textTheme.bodyMedium)),
                  IconButton(
                    tooltip: 'Delete the note',
                    icon: Icon(Icons.delete_outline_rounded, size: 20, color: theme.colorScheme.onSurfaceVariant),
                    onPressed: () async {
                      await exercises.deleteExerciseNote(n.id);
                      reload();
                    },
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _NoteDialog extends StatefulWidget {
  const _NoteDialog();

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  final _text = TextEditingController();
  bool _pinned = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Add Note'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppTextField(
            controller: _text,
            label: 'Note',
            hint: 'Seat at 4, lower slowly',
            maxLines: 3,
            autofocus: true,
            onChanged: (_) => setState(() {}),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _pinned,
            title: const Text('Pin to the top'),
            onChanged: (value) => setState(() => _pinned = value ?? false),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
      FilledButton(
        onPressed: _text.text.trim().isEmpty
            ? null
            : () => Navigator.of(context).pop((text: _text.text.trim(), pinned: _pinned)),
        child: const Text('Save'),
      ),
    ],
  );
}
