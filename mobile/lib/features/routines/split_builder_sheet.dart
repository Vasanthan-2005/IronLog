import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/training_text.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/data/seed/routine_split_templates.dart';

/// Creates a folder with a routine for each training day of the week.
Future<void> showSplitBuilder(BuildContext context) => AppBottomSheet.show<void>(
  context: context,
  title: 'Routines for a Week',
  builder: (_) => const _SplitBuilder(),
);

class _SplitBuilder extends ConsumerStatefulWidget {
  const _SplitBuilder();

  @override
  ConsumerState<_SplitBuilder> createState() => _SplitBuilderState();
}

class _SplitBuilderState extends ConsumerState<_SplitBuilder> {
  final _folder = TextEditingController();
  late SplitProgramTemplate _template;
  late int _dayCount;
  var _names = <TextEditingController>[];
  bool _hasExercises = true;
  bool _isSaving = false;

  List<SplitDayTemplate> get _trainingDays => [for (final day in _template.days) if (!day.isRestDay) day];

  @override
  void initState() {
    super.initState();
    _apply(RoutineSplitTemplates.forDaysCount(5), 5);
  }

  void _apply(SplitProgramTemplate template, int dayCount) {
    for (final name in _names) {
      name.dispose();
    }
    _template = template;
    _dayCount = dayCount;
    _folder.text = template.title;
    final days = _trainingDays;
    _names = [
      for (var i = 0; i < dayCount; i++)
        TextEditingController(text: i < days.length ? days[i].dayName : 'Day ${i + 1}'),
    ];
  }

  @override
  void dispose() {
    _folder.dispose();
    for (final name in _names) {
      name.dispose();
    }
    super.dispose();
  }

  Future<void> _create() async {
    final folder = _folder.text.trim().isEmpty ? '$_dayCount-Day Split' : _folder.text.trim();
    final templates = _trainingDays;
    final days = [
      for (var i = 0; i < _dayCount; i++)
        SplitDayTemplate(
          dayName: _names[i].text.trim().isEmpty ? 'Day ${i + 1}' : _names[i].text.trim(),
          notes: i < templates.length ? templates[i].notes : '',
          exercises: _hasExercises && i < templates.length ? templates[i].exercises : const [],
        ),
    ];
    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() => _isSaving = true);
    try {
      await ref.read(routineRepositoryProvider).createSplitProgram(folderName: folder, days: days);
      if (mounted) Navigator.of(context).pop();
      messenger?.showSnackBar(SnackBar(content: Text('"$folder" has ${countOf(days.length, 'new routine')}.')));
    } catch (_) {
      messenger?.showSnackBar(const SnackBar(content: Text('The routines could not be created.')));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final days = _trainingDays;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Training Days per Week', style: theme.textTheme.titleSmall),
          const SizedBox(height: AppSpacing.xs),
          AppSegments(
            options: [for (var i = 1; i <= 7; i++) (i, '$i')],
            selected: _dayCount,
            onChanged: (count) => setState(() => _apply(RoutineSplitTemplates.forDaysCount(count), count)),
          ),
          const SizedBox(height: AppSpacing.md),
          Text('Based On', style: theme.textTheme.titleSmall),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final preset in RoutineSplitTemplates.presets)
                AppChip(
                  label: preset.title,
                  selected: _template.id == preset.id && _dayCount == preset.daysPerWeek,
                  onTap: () => setState(() => _apply(preset, preset.daysPerWeek)),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('With Exercises'),
            subtitle: const Text('Common ones for each day, which you can change'),
            value: _hasExercises,
            onChanged: (value) => setState(() => _hasExercises = value),
          ),
          const SizedBox(height: AppSpacing.xs),
          AppTextField(controller: _folder, label: 'Folder Name'),
          for (final (i, name) in _names.indexed) ...[
            const SizedBox(height: AppSpacing.sm),
            AppTextField(
              controller: name,
              label: _hasExercises && i < days.length && days[i].exercises.isNotEmpty
                  ? 'Day ${i + 1} · ${countOf(days[i].exercises.length, 'exercise')}'
                  : 'Day ${i + 1}',
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            label: 'Create ${countOf(_dayCount, 'Routine')}',
            isLoading: _isSaving,
            onPressed: _create,
          ),
        ],
      ),
    );
  }
}
