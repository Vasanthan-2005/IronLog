import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/training_text.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/core/widgets/start_workout.dart';
import 'package:ironlog/data/seed/routine_split_templates.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/entities/routine_models.dart';
import 'package:ironlog/features/splits/split_editor_screen.dart';

/// Plans for the training days of a week: the one that is followed, and those to choose from.
class WorkoutSplitsScreen extends ConsumerWidget {
  const WorkoutSplitsScreen({super.key});

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final chosen = await AppBottomSheet.show<(String, int)>(
      context: context,
      title: 'New Split',
      builder: (_) => const _NewSplit(),
    );
    if (chosen == null) return;
    final (name, trainingDays) = chosen;
    final split = await ref
        .read(routineRepositoryProvider)
        .createCustomSplit(
          name: name.isEmpty ? 'My $trainingDays-Day Split' : name,
          description: '',
          goal: '',
          days: [
            for (var i = 1; i <= trainingDays; i++) SplitDayTemplate(dayName: 'Day $i', notes: '', exercises: const []),
            for (var i = trainingDays; i < 7; i++) RoutineSplitTemplates.restDay,
          ],
        );
    if (!context.mounted) return;
    final navigator = Navigator.of(context);
    unawaited(navigator.push(MaterialPageRoute<void>(builder: (_) => SplitDetailScreen(splitId: split.id))));
    unawaited(navigator.push(MaterialPageRoute<void>(builder: (_) => SplitEditorScreen(split: split))));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(activeSplitProvider);
    void open(WorkoutSplitEntity split) => unawaited(
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SplitDetailScreen(splitId: split.id))),
    );
    return Scaffold(
      appBar: AppBar(
        title: const Text('Workout Splits'),
        actions: [
          IconButton(
            tooltip: 'New Split',
            icon: const Icon(Icons.add_rounded),
            onPressed: () => _create(context, ref),
          ),
        ],
      ),
      body: SafeArea(
        child: AsyncContent(
          value: ref.watch(workoutSplitsProvider),
          onRetry: () => ref.invalidate(workoutSplitsProvider),
          builder: (context, splits) => ListView(
            padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.xl),
            children: [
              if (active != null) ...[
                AppSectionHeader(title: 'Your Split', actionLabel: 'Details', onAction: () => open(active)),
                const SizedBox(height: AppSpacing.xs),
                AppGroup(
                  children: [
                    AppRow(
                      title: active.name,
                      subtitle: splitDaysText(active),
                      onTap: () => open(active),
                    ),
                    for (final day in active.days)
                      if (!day.isRestDay)
                        AppRow(
                          title: day.dayName,
                          subtitle: countOf(day.exercises.length, 'exercise'),
                          trailing: FilledButton.tonal(
                            onPressed: () => startSplitDay(context, ref, active, day),
                            child: const Text('Start'),
                          ),
                        ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
              ] else ...[
                Text(
                  'A split says which muscles you train on which day. Choose one, and each of its days becomes a routine. '
                  'Your logged workouts always stay.',
                  style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
              AppGroup(
                title: active == null ? null : 'Other Splits',
                children: [
                  for (final split in splits)
                    if (split.id != active?.id)
                      AppRow(
                        title: split.name,
                        subtitle: [
                          splitDaysText(split),
                          if (split.goal.isNotEmpty) split.goal,
                        ].join(' · '),
                        onTap: () => open(split),
                      ),
                  AppRow(
                    icon: Icons.add_rounded,
                    title: 'Make Your Own',
                    showsChevron: true,
                    onTap: () => _create(context, ref),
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

/// "4 training days, 3 rest days"
String splitDaysText(WorkoutSplitEntity split) => [
  countOf(split.trainingDayCount, 'training day'),
  if (split.restDayCount > 0) countOf(split.restDayCount, 'rest day'),
].join(', ');

class _NewSplit extends StatefulWidget {
  const _NewSplit();

  @override
  State<_NewSplit> createState() => _NewSplitState();
}

class _NewSplitState extends State<_NewSplit> {
  final _name = TextEditingController();
  int _days = 4;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(AppSpacing.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(controller: _name, label: 'Name', hint: 'My $_days-Day Split'),
        const SizedBox(height: AppSpacing.md),
        Text('Training Days per Week', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: AppSpacing.xs),
        AppSegments(
          options: [for (var i = 1; i <= 7; i++) (i, '$i')],
          selected: _days,
          onChanged: (days) => setState(() => _days = days),
        ),
        const SizedBox(height: AppSpacing.lg),
        AppButton(
          label: 'Choose Exercises',
          onPressed: () => Navigator.of(context).pop((_name.text.trim(), _days)),
        ),
      ],
    ),
  );
}

/// The names of all exercises, also of archived ones a split still has.
final splitExerciseNamesProvider = StreamProvider.autoDispose<Map<String, ExerciseEntity>>(
  (ref) => ref
      .watch(exerciseRepositoryProvider)
      .watchExercises(const ExerciseFilter(includeArchived: true))
      .map((list) => {for (final e in list) e.id: e}),
);

/// "3 × 8–12 reps · 2 min rest"
String splitPrescription(SplitExercisePreset preset) {
  final first = preset.sets.firstOrNull;
  final amount = switch (first) {
    null => '',
    SplitSetPreset(:final durationSeconds?) => ' × ${formatHold(durationSeconds)}',
    SplitSetPreset(:final minReps?, :final maxReps?) when minReps != maxReps => ' × $minReps–$maxReps reps',
    SplitSetPreset(:final maxReps, :final reps) => ' × ${maxReps ?? reps ?? 10} reps',
  };
  return '${preset.sets.length}$amount · ${formatHold(preset.restSeconds)} rest';
}

class SplitDetailScreen extends ConsumerWidget {
  const SplitDetailScreen({super.key, required this.splitId});

  final String splitId;

  Future<void> _activate(BuildContext context, WidgetRef ref, WorkoutSplitEntity split) async {
    final current = ref.read(activeSplitProvider);
    if (current != null) {
      final confirmed = await AppDialog.confirm(
        context: context,
        title: 'Change Your Split?',
        message: 'You follow "${current.name}" now. Its routines and all logged workouts stay.',
        confirmLabel: 'Change',
      );
      if (!confirmed) return;
    }
    await ref.read(routineRepositoryProvider).activateSplit(split.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('You follow "${split.name}" now. Its days are in your routines.')));
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, WorkoutSplitEntity split) async {
    final confirmed = await AppDialog.confirm(
      context: context,
      title: 'Delete Split?',
      message: '"${split.name}" is removed. Its routines and your logged workouts stay.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed) return;
    if (context.mounted) Navigator.of(context).pop();
    await ref.read(routineRepositoryProvider).deleteSplit(split.id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final split = ref.watch(
      workoutSplitsProvider.select((splits) => splits.value?.where((s) => s.id == splitId).firstOrNull),
    );
    if (split == null) return Scaffold(appBar: AppBar(), body: const AppLoadingIndicator());
    final isActive = ref.watch(activeSplitProvider.select((active) => active?.id == splitId));
    final exercises = ref.watch(splitExerciseNamesProvider).value ?? const <String, ExerciseEntity>{};

    return Scaffold(
      appBar: AppBar(
        title: Text(split.name),
        actions: [
          IconButton(
            tooltip: 'Edit Split',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => SplitEditorScreen(split: split))),
          ),
          if (!split.isBuiltIn)
            IconButton(
              tooltip: 'Delete Split',
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () => _delete(context, ref, split),
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.xl),
          children: [
            Text(
              [splitDaysText(split), if (split.goal.isNotEmpty) split.goal].join(' · '),
              style: theme.textTheme.titleSmall,
            ),
            if (split.description.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xxs),
              Text(
                split.description,
                style: theme.textTheme.bodyMedium!.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            if (isActive)
              Row(
                children: [
                  const Icon(Icons.check_circle_rounded, size: 20, color: AppColors.success),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(child: Text('You follow this split', style: theme.textTheme.titleSmall)),
                ],
              )
            else
              AppButton(label: 'Follow This Split', onPressed: () => _activate(context, ref, split)),
            const SizedBox(height: AppSpacing.lg),
            for (final (i, day) in split.days.indexed) ...[
              if (i > 0) const SizedBox(height: AppSpacing.sm),
              _Day(
                number: i + 1,
                day: day,
                exercises: exercises,
                onStart: () => startSplitDay(context, ref, split, day),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({required this.number, required this.day, required this.exercises, required this.onStart});

  final int number;
  final SplitDayTemplate day;
  final Map<String, ExerciseEntity> exercises;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    if (day.isRestDay) {
      return AppGroup(
        children: [AppRow(icon: Icons.hotel_rounded, title: 'Day $number · Rest', subtitle: day.notes)],
      );
    }
    return AppGroup(
      children: [
        AppRow(
          title: 'Day $number · ${day.dayName}',
          subtitle: [
            if (day.targetMuscles.isNotEmpty) day.targetMuscles.join(', '),
            if (day.notes.isNotEmpty) day.notes,
          ].join('\n'),
          trailing: FilledButton.tonal(onPressed: onStart, child: const Text('Start')),
        ),
        for (final preset in day.exercises)
          AppRow(title: exercises[preset.exerciseId]?.name ?? 'Exercise', subtitle: splitPrescription(preset)),
        if (day.exercises.isEmpty) const AppRow(title: 'No exercises yet', subtitle: 'Add them with the pencil above'),
      ],
    );
  }
}
