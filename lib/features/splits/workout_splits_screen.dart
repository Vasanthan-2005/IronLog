import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/data/seed/routine_split_templates.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/entities/routine_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/training_calculators.dart';
import 'package:ironlog/features/exercises/exercise_library_screen.dart';

final _splitExerciseCatalogProvider = StreamProvider<Map<String, ExerciseEntity>>((
  ref,
) {
  return ref
      .watch(exerciseRepositoryProvider)
      .watchExercises(const ExerciseFilter(includeArchived: true))
      .map((list) => {for (final e in list) e.id: e});
});

class WorkoutSplitsScreen extends ConsumerWidget {
  const WorkoutSplitsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final splitsAsync = ref.watch(workoutSplitsProvider);
    final settingsAsync = ref.watch(userSettingsProvider);
    final exerciseMap =
        ref.watch(_splitExerciseCatalogProvider).asData?.value ??
        const <String, ExerciseEntity>{};
    final theme = Theme.of(context);
    final settings = settingsAsync.asData?.value;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Workout Splits'),
        actions: [
          FilledButton.icon(
            onPressed: () => _openCreateSplitDialog(context, ref, exerciseMap),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Custom'),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: splitsAsync.when(
        loading: () => const AppLoadingIndicator(),
        error: (e, _) => AppErrorView(message: e.toString()),
        data: (splits) {
          WorkoutSplitEntity? activeSplit;
          if (settings?.activeSplitId != null) {
            for (final s in splits) {
              if (s.id == settings!.activeSplitId) {
                activeSplit = s;
                break;
              }
            }
          }

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              if (activeSplit != null) ...[
                _ActiveSplitBanner(
                  split: activeSplit,
                  exerciseMap: exerciseMap,
                  onPreview: () => _openSplitDetail(
                    context,
                    ref,
                    activeSplit!,
                    isActive: true,
                    exerciseMap: exerciseMap,
                  ),
                  onStartDay: (day) => _startTrainingDay(
                    context,
                    ref,
                    activeSplit!,
                    day,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ] else ...[
                AppCard(
                  child: Row(
                    children: [
                      Icon(
                        Icons.calendar_view_week_rounded,
                        color: theme.colorScheme.primary,
                        size: 28,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'No Active Training Split',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Preview and activate any science-backed program or build your own below. Switching splits always preserves your past workout logs.',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
              ],

              AppSectionHeader(
                title: 'Programs (${splits.length})',
                actionLabel: '+ Custom Split',
                onAction: () =>
                    _openCreateSplitDialog(context, ref, exerciseMap),
              ),
              const SizedBox(height: AppSpacing.xs),

              for (final split in splits) ...[
                _SplitProgramCard(
                  split: split,
                  isActive: activeSplit?.id == split.id,
                  onTap: () => _openSplitDetail(
                    context,
                    ref,
                    split,
                    isActive: activeSplit?.id == split.id,
                    exerciseMap: exerciseMap,
                  ),
                  onActivate: () => _activateSplit(
                    context,
                    ref,
                    split,
                    currentlyActive: activeSplit,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
            ],
          );
        },
      ),
    );
  }

  Future<void> _activateSplit(
    BuildContext context,
    WidgetRef ref,
    WorkoutSplitEntity split, {
    WorkoutSplitEntity? currentlyActive,
  }) async {
    if (currentlyActive != null && currentlyActive.id == split.id) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${split.name} is already active.')),
      );
      return;
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Activate ${split.name}?'),
        content: Text(
          currentlyActive == null
              ? 'This creates real connected workout routines for every training day in your ${split.trainingDayCount}-day schedule.'
              : 'Switch from "${currentlyActive.name}" to "${split.name}"? All previous workout logs, PRs, and routines are safely preserved.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Activate Split'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    await ref.read(routineRepositoryProvider).activateSplit(split.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Active split set to ${split.name}')),
    );
  }

  Future<void> _startTrainingDay(
    BuildContext context,
    WidgetRef ref,
    WorkoutSplitEntity split,
    SplitDayTemplate day,
  ) async {
    if (day.isRestDay) return;
    final active = ref.read(activeWorkoutProvider).asData?.value;
    if (active != null) {
      if (context.mounted) {
        context.push('/workout/active');
      }
      return;
    }

    var routineId = day.linkedRoutineId;
    if (routineId == null) {
      final activated = await ref
          .read(routineRepositoryProvider)
          .activateSplit(split.id);
      for (final d in activated.days) {
        if (!d.isRestDay && d.dayName == day.dayName) {
          routineId = d.linkedRoutineId;
          break;
        }
      }
    }
    if (routineId == null) return;
    await ref.read(workoutRepositoryProvider).startRoutineWorkout(routineId);
    if (!context.mounted) return;
    context.push('/workout/active');
  }

  void _openSplitDetail(
    BuildContext context,
    WidgetRef ref,
    WorkoutSplitEntity split, {
    required bool isActive,
    required Map<String, ExerciseEntity> exerciseMap,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _SplitDetailScreen(
          splitId: split.id,
          initialSplit: split,
        ),
      ),
    );
  }

  Future<void> _openCreateSplitDialog(
    BuildContext context,
    WidgetRef ref,
    Map<String, ExerciseEntity> exerciseMap,
  ) async {
    final nameCtrl = TextEditingController();
    final goalCtrl = TextEditingController(text: 'Strength & Hypertrophy');
    final descCtrl = TextEditingController();
    var trainingDays = 4;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Create Custom Split'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppTextField(
                  controller: nameCtrl,
                  label: 'Program Name',
                  hint: 'e.g., My 4-Day Torso/Limbs Split',
                ),
                const SizedBox(height: AppSpacing.sm),
                AppTextField(
                  controller: goalCtrl,
                  label: 'Training Goal',
                ),
                const SizedBox(height: AppSpacing.sm),
                AppTextField(
                  controller: descCtrl,
                  label: 'Program Notes',
                  maxLines: 2,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text('Training Days per Week: $trainingDays'),
                Slider(
                  value: trainingDays.toDouble(),
                  min: 1,
                  max: 7,
                  divisions: 6,
                  label: '$trainingDays days',
                  onChanged: (v) => setState(() => trainingDays = v.round()),
                ),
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
              child: const Text('Create & Customize'),
            ),
          ],
        ),
      ),
    );

    if (ok == true) {
      final splitName = nameCtrl.text.trim().isEmpty
          ? 'Custom $trainingDays-Day Split'
          : nameCtrl.text.trim();
      final days = <SplitDayTemplate>[
        for (var i = 0; i < trainingDays; i++)
          SplitDayTemplate(
            dayName: 'Day ${i + 1}',
            notes: 'Custom training session',
            targetMuscles: const ['Full Body'],
            recommendedRestSummary: 'Auto scientific rest per exercise',
            exercises: const [],
          ),
        for (var r = trainingDays; r < 7; r++) RoutineSplitTemplates.restDay,
      ];
      final created = await ref.read(routineRepositoryProvider).createCustomSplit(
        name: splitName,
        description: descCtrl.text.trim().isEmpty
            ? 'Custom user-designed split with $trainingDays training days per week.'
            : descCtrl.text.trim(),
        goal: goalCtrl.text.trim(),
        days: days,
      );
      if (context.mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => _SplitDetailScreen(
              splitId: created.id,
              initialSplit: created,
              startEditing: true,
            ),
          ),
        );
      }
    }
    nameCtrl.dispose();
    goalCtrl.dispose();
    descCtrl.dispose();
  }
}

class _ActiveSplitBanner extends StatelessWidget {
  const _ActiveSplitBanner({
    required this.split,
    required this.exerciseMap,
    required this.onPreview,
    required this.onStartDay,
  });

  final WorkoutSplitEntity split;
  final Map<String, ExerciseEntity> exerciseMap;
  final VoidCallback onPreview;
  final ValueChanged<SplitDayTemplate> onStartDay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final trainingDays = split.days.where((d) => !d.isRestDay).toList();
    return AppCard(
      onTap: onPreview,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  'ACTIVE SPLIT',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  split.frequencyLabel,
                  style: theme.textTheme.labelSmall,
                  textAlign: TextAlign.right,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            split.name,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(split.goal, style: theme.textTheme.bodySmall),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: trainingDays.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (ctx, i) {
                final d = trainingDays[i];
                return FilledButton.tonalIcon(
                  onPressed: () => onStartDay(d),
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: Text(
                    d.dayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SplitProgramCard extends StatelessWidget {
  const _SplitProgramCard({
    required this.split,
    required this.isActive,
    required this.onTap,
    required this.onActivate,
  });

  final WorkoutSplitEntity split;
  final bool isActive;
  final VoidCallback onTap;
  final VoidCallback onActivate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muscles = <String>{
      for (final d in split.days)
        if (!d.isRestDay) ...d.targetMuscles,
    }.take(5).toList();

    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            split.name,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (!split.isBuiltIn) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(AppRadius.xs),
                            ),
                            child: Text(
                              'CUSTOM',
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${split.trainingDayCount} training · ${split.restDayCount} rest · ${split.goal}',
                      style: theme.textTheme.bodySmall,
                      maxLines: 2,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              if (isActive)
                Chip(
                  label: const Text('Active'),
                  backgroundColor:
                      theme.colorScheme.primary.withValues(alpha: 0.16),
                  side: BorderSide(color: theme.colorScheme.primary),
                )
              else
                FilledButton.tonal(
                  onPressed: onActivate,
                  child: const Text('Activate'),
                ),
            ],
          ),
          if (split.description.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              split.description,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < split.days.length; i++)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: split.days[i].isRestDay
                        ? theme.colorScheme.surfaceContainerHighest
                              .withValues(alpha: 0.6)
                        : theme.colorScheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Text(
                    split.days[i].isRestDay
                        ? 'D${i + 1}: Rest'
                        : 'D${i + 1}: ${split.days[i].dayName.split('(').first.trim()}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: split.days[i].isRestDay
                          ? theme.colorScheme.onSurfaceVariant
                          : theme.colorScheme.primary,
                    ),
                  ),
                ),
            ],
          ),
          if (muscles.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Targets: ${muscles.join(' · ')} · Tap to preview & customize',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SplitDetailScreen extends ConsumerStatefulWidget {
  const _SplitDetailScreen({
    required this.splitId,
    required this.initialSplit,
    this.startEditing = false,
  });

  final String splitId;
  final WorkoutSplitEntity initialSplit;
  final bool startEditing;

  @override
  ConsumerState<_SplitDetailScreen> createState() => _SplitDetailScreenState();
}

class _SplitDetailScreenState extends ConsumerState<_SplitDetailScreen> {
  late bool _editing;
  late TextEditingController _nameCtrl;
  late TextEditingController _goalCtrl;
  late TextEditingController _descCtrl;
  late List<SplitDayTemplate> _draftDays;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _editing = widget.startEditing;
    _nameCtrl = TextEditingController(text: widget.initialSplit.name);
    _goalCtrl = TextEditingController(text: widget.initialSplit.goal);
    _descCtrl = TextEditingController(text: widget.initialSplit.description);
    _draftDays = List<SplitDayTemplate>.from(widget.initialSplit.days);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _goalCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final splits = ref.watch(workoutSplitsProvider).asData?.value ?? const [];
    final liveSplit = splits.firstWhere(
      (s) => s.id == widget.splitId,
      orElse: () => widget.initialSplit,
    );
    final settings = ref.watch(userSettingsProvider).asData?.value;
    final isActive = settings?.activeSplitId == liveSplit.id;
    final exerciseMap =
        ref.watch(_splitExerciseCatalogProvider).asData?.value ??
        const <String, ExerciseEntity>{};
    final theme = Theme.of(context);
    final displayDays = _editing ? _draftDays : liveSplit.days;

    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Customize Split' : liveSplit.name),
        actions: [
          if (!liveSplit.isBuiltIn && !_editing)
            IconButton(
              icon: Icon(
                Icons.delete_outline,
                color: theme.colorScheme.error,
              ),
              tooltip: 'Delete custom split',
              onPressed: () async {
                await ref.read(routineRepositoryProvider).deleteSplit(liveSplit.id);
                if (context.mounted) Navigator.of(context).pop();
              },
            ),
          if (_editing)
            TextButton(
              onPressed: _saving
                  ? null
                  : () => setState(() {
                      _editing = false;
                      _draftDays = List<SplitDayTemplate>.from(liveSplit.days);
                    }),
              child: const Text('Cancel'),
            )
          else
            IconButton(
              icon: const Icon(Icons.edit_rounded),
              tooltip: 'Customize schedule & exercises',
              onPressed: () => setState(() {
                _editing = true;
                _nameCtrl.text = liveSplit.name;
                _goalCtrl.text = liveSplit.goal;
                _descCtrl.text = liveSplit.description;
                _draftDays = List<SplitDayTemplate>.from(liveSplit.days);
              }),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          if (_editing) ...[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppTextField(controller: _nameCtrl, label: 'Split Name'),
                  const SizedBox(height: AppSpacing.xs),
                  AppTextField(controller: _goalCtrl, label: 'Training Goal'),
                  const SizedBox(height: AppSpacing.xs),
                  AppTextField(
                    controller: _descCtrl,
                    label: 'Program Description',
                    maxLines: 3,
                  ),
                ],
              ),
            ),
          ] else ...[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          liveSplit.frequencyLabel,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (isActive)
                        Chip(
                          label: const Text('Active'),
                          backgroundColor: theme.colorScheme.primary
                              .withValues(alpha: 0.16),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Goal: ${liveSplit.goal}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (liveSplit.description.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(liveSplit.description, style: theme.textTheme.bodySmall),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  if (!isActive)
                    AppButton(
                      label: 'Activate This Split',
                      icon: Icons.bolt_rounded,
                      onPressed: () async {
                        await ref
                            .read(routineRepositoryProvider)
                            .activateSplit(liveSplit.id);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Activated ${liveSplit.name} — workout history intact.',
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
          ],

          const SizedBox(height: AppSpacing.md),
          AppSectionHeader(
            title: 'Weekly Schedule (${displayDays.length} days)',
            actionLabel: _editing ? '+ Training Day' : null,
            onAction: _editing
                ? () => setState(() {
                    _draftDays.add(
                      SplitDayTemplate(
                        dayName: 'Day ${_draftDays.length + 1}',
                        notes: 'Custom training session',
                        targetMuscles: const ['Mixed'],
                        recommendedRestSummary: 'Auto scientific rest',
                        exercises: const [],
                      ),
                    );
                  })
                : null,
          ),

          if (_editing) ...[
            const SizedBox(height: AppSpacing.xs),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () => setState(
                  () => _draftDays.add(RoutineSplitTemplates.restDay),
                ),
                icon: const Icon(Icons.hotel_rounded, size: 18),
                label: const Text('Add Rest Day'),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.xs),

          for (var i = 0; i < displayDays.length; i++)
            _buildDayCard(
              context,
              dayIndex: i,
              day: displayDays[i],
              totalDays: displayDays.length,
              liveSplit: liveSplit,
              exerciseMap: exerciseMap,
            ),

          if (_editing) ...[
            const SizedBox(height: AppSpacing.md),
            AppButton(
              label: 'Save Split Changes',
              icon: Icons.save_rounded,
              isLoading: _saving,
              onPressed: () => _saveEdits(liveSplit),
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }

  Widget _buildDayCard(
    BuildContext context, {
    required int dayIndex,
    required SplitDayTemplate day,
    required int totalDays,
    required WorkoutSplitEntity liveSplit,
    required Map<String, ExerciseEntity> exerciseMap,
  }) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 15,
                  backgroundColor: day.isRestDay
                      ? theme.colorScheme.surfaceContainerHighest
                      : theme.colorScheme.primary.withValues(alpha: 0.16),
                  child: Icon(
                    day.isRestDay
                        ? Icons.self_improvement_rounded
                        : Icons.fitness_center_rounded,
                    size: 16,
                    color: day.isRestDay
                        ? theme.colorScheme.onSurfaceVariant
                        : theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Day ${dayIndex + 1}: ${day.dayName}',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (day.targetMuscles.isNotEmpty)
                        Text(
                          day.targetMuscles.join(' · '),
                          style: theme.textTheme.labelSmall,
                        ),
                    ],
                  ),
                ),
                if (_editing) ...[
                  if (dayIndex > 0)
                    IconButton(
                      icon: const Icon(Icons.arrow_upward, size: 18),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() {
                        final item = _draftDays.removeAt(dayIndex);
                        _draftDays.insert(dayIndex - 1, item);
                      }),
                    ),
                  if (dayIndex < totalDays - 1)
                    IconButton(
                      icon: const Icon(Icons.arrow_downward, size: 18),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() {
                        final item = _draftDays.removeAt(dayIndex);
                        _draftDays.insert(dayIndex + 1, item);
                      }),
                    ),
                  IconButton(
                    icon: Icon(
                      day.isRestDay
                          ? Icons.fitness_center_rounded
                          : Icons.hotel_rounded,
                      size: 18,
                    ),
                    tooltip: day.isRestDay
                        ? 'Convert to Training Day'
                        : 'Convert to Rest Day',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(() {
                      _draftDays[dayIndex] = day.isRestDay
                          ? SplitDayTemplate(
                              dayName: 'Day ${dayIndex + 1} Training',
                              notes: 'Customized training session',
                              targetMuscles: const ['Full Body'],
                              exercises: const [],
                            )
                          : RoutineSplitTemplates.restDay;
                    }),
                  ),
                  if (totalDays > 1)
                    IconButton(
                      icon: Icon(
                        Icons.delete_outline,
                        size: 18,
                        color: theme.colorScheme.error,
                      ),
                      visualDensity: VisualDensity.compact,
                      onPressed: () =>
                          setState(() => _draftDays.removeAt(dayIndex)),
                    ),
                ] else if (!day.isRestDay) ...[
                  FilledButton.tonalIcon(
                    onPressed: () => _startDayWorkout(context, liveSplit, day),
                    icon: const Icon(Icons.play_arrow_rounded, size: 16),
                    label: const Text('Start'),
                  ),
                ],
              ],
            ),
            if (day.notes.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(day.notes, style: theme.textTheme.bodySmall),
            ],
            if (!day.isRestDay && day.recommendedRestSummary.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Rest Plan: ${day.recommendedRestSummary}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
            if (!day.isRestDay) ...[
              const Divider(height: AppSpacing.md),
              if (day.exercises.isEmpty)
                Text(
                  'No exercises assigned yet.',
                  style: theme.textTheme.bodySmall,
                )
              else
                for (var exIdx = 0; exIdx < day.exercises.length; exIdx++)
                  _buildExerciseRow(
                    context,
                    dayIndex: dayIndex,
                    exIndex: exIdx,
                    day: day,
                    preset: day.exercises[exIdx],
                    exercise: exerciseMap[day.exercises[exIdx].exerciseId],
                  ),
              if (_editing) ...[
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: () => _renameDayDialog(context, dayIndex, day),
                      icon: const Icon(Icons.edit_note, size: 18),
                      label: const Text('Rename Day'),
                    ),
                    const Spacer(),
                    FilledButton.tonalIcon(
                      onPressed: () => _pickExercisesForDay(
                        context,
                        dayIndex,
                        exerciseMap,
                      ),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Add Exercises'),
                    ),
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildExerciseRow(
    BuildContext context, {
    required int dayIndex,
    required int exIndex,
    required SplitDayTemplate day,
    required SplitExercisePreset preset,
    required ExerciseEntity? exercise,
  }) {
    final theme = Theme.of(context);
    final name = exercise?.name ?? preset.exerciseId;
    final setCount = preset.sets.length;
    final sample = preset.sets.isNotEmpty ? preset.sets.first : null;
    final repLabel = sample?.durationSeconds != null
        ? '${sample!.durationSeconds}s'
        : sample?.minReps != null && sample?.maxReps != null
        ? '${sample!.minReps}-${sample.maxReps} reps'
        : '${sample?.reps ?? 10} reps';

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Text(
            '${exIndex + 1}.',
            style: AppTypography.metric(context, size: 12),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '$setCount sets × $repLabel · ${preset.restSeconds}s rest',
                  style: theme.textTheme.labelSmall,
                ),
              ],
            ),
          ),
          if (_editing) ...[
            if (exIndex > 0)
              IconButton(
                icon: const Icon(Icons.keyboard_arrow_up, size: 18),
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() {
                  final list = List<SplitExercisePreset>.from(day.exercises);
                  final item = list.removeAt(exIndex);
                  list.insert(exIndex - 1, item);
                  _draftDays[dayIndex] = day.copyWith(exercises: list);
                }),
              ),
            if (exIndex < day.exercises.length - 1)
              IconButton(
                icon: const Icon(Icons.keyboard_arrow_down, size: 18),
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() {
                  final list = List<SplitExercisePreset>.from(day.exercises);
                  final item = list.removeAt(exIndex);
                  list.insert(exIndex + 1, item);
                  _draftDays[dayIndex] = day.copyWith(exercises: list);
                }),
              ),
            IconButton(
              icon: const Icon(Icons.tune, size: 18),
              visualDensity: VisualDensity.compact,
              onPressed: () => _editExercisePrescriptionDialog(
                context,
                dayIndex,
                exIndex,
                day,
                preset,
                name,
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close, size: 18),
              visualDensity: VisualDensity.compact,
              onPressed: () => setState(() {
                final list = List<SplitExercisePreset>.from(day.exercises)
                  ..removeAt(exIndex);
                _draftDays[dayIndex] = day.copyWith(exercises: list);
              }),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _renameDayDialog(
    BuildContext context,
    int dayIndex,
    SplitDayTemplate day,
  ) async {
    final nameCtrl = TextEditingController(text: day.dayName);
    final notesCtrl = TextEditingController(text: day.notes);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Edit Day ${dayIndex + 1}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppTextField(controller: nameCtrl, label: 'Day Title'),
            const SizedBox(height: AppSpacing.xs),
            AppTextField(controller: notesCtrl, label: 'Focus Notes', maxLines: 2),
          ],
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
    if (ok == true) {
      setState(() {
        _draftDays[dayIndex] = day.copyWith(
          dayName: nameCtrl.text.trim().isEmpty
              ? day.dayName
              : nameCtrl.text.trim(),
          notes: notesCtrl.text.trim(),
        );
      });
    }
    nameCtrl.dispose();
    notesCtrl.dispose();
  }

  Future<void> _editExercisePrescriptionDialog(
    BuildContext context,
    int dayIndex,
    int exIndex,
    SplitDayTemplate day,
    SplitExercisePreset preset,
    String exerciseName,
  ) async {
    var sets = preset.sets.length.clamp(1, 10);
    final first = preset.sets.isNotEmpty
        ? preset.sets.first
        : const SplitSetPreset(reps: 10, minReps: 8, maxReps: 12);
    var minReps = first.minReps ?? first.reps ?? 8;
    var maxReps = first.maxReps ?? first.reps ?? 12;
    var restSeconds = preset.restSeconds;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Text(exerciseName),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Sets'),
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.remove_circle_outline),
                        onPressed: sets > 1
                            ? () => setModalState(() => sets--)
                            : null,
                      ),
                      Text('$sets'),
                      IconButton(
                        icon: const Icon(Icons.add_circle_outline),
                        onPressed: sets < 10
                            ? () => setModalState(() => sets++)
                            : null,
                      ),
                    ],
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Min Reps: $minReps'),
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.remove),
                        onPressed: minReps > 1
                            ? () => setModalState(() {
                                minReps--;
                                if (maxReps < minReps) maxReps = minReps;
                              })
                            : null,
                      ),
                      IconButton(
                        icon: const Icon(Icons.add),
                        onPressed: minReps < 30
                            ? () => setModalState(() {
                                minReps++;
                                if (maxReps < minReps) maxReps = minReps;
                              })
                            : null,
                      ),
                    ],
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Max Reps: $maxReps'),
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.remove),
                        onPressed: maxReps > minReps
                            ? () => setModalState(() => maxReps--)
                            : null,
                      ),
                      IconButton(
                        icon: const Icon(Icons.add),
                        onPressed: maxReps < 40
                            ? () => setModalState(() => maxReps++)
                            : null,
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text('Rest: ${restSeconds}s'),
              Slider(
                value: restSeconds.toDouble().clamp(30, 300),
                min: 30,
                max: 300,
                divisions: 18,
                label: '${restSeconds}s',
                onChanged: (v) => setModalState(() => restSeconds = v.round()),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Apply'),
            ),
          ],
        ),
      ),
    );

    if (ok == true) {
      final mid = ((minReps + maxReps) / 2).round();
      final updatedSets = List.generate(
        sets,
        (_) => SplitSetPreset(reps: mid, minReps: minReps, maxReps: maxReps),
      );
      final list = List<SplitExercisePreset>.from(day.exercises);
      list[exIndex] = preset.copyWith(sets: updatedSets, restSeconds: restSeconds);
      setState(() {
        _draftDays[dayIndex] = day.copyWith(exercises: list);
      });
    }
  }

  Future<void> _pickExercisesForDay(
    BuildContext context,
    int dayIndex,
    Map<String, ExerciseEntity> exerciseMap,
  ) async {
    final pickedIds = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute(
        builder: (_) => const ExerciseLibraryScreen(
          pickerMode: true,
          allowMultiSelect: true,
        ),
      ),
    );
    if (pickedIds == null || pickedIds.isEmpty) return;

    final day = _draftDays[dayIndex];
    final updatedList = List<SplitExercisePreset>.from(day.exercises);
    for (final id in pickedIds) {
      final ex = exerciseMap[id];
      final recRest = ex == null
          ? 90
          : TrainingCalculators.recommendRestSeconds(
              exerciseName: ex.name,
              equipment: ex.equipment,
              exerciseType: ex.exerciseType,
              primaryMuscleSlug: ex.primaryMuscleSlug,
            );
      final specs = TrainingCalculators.buildDefaultSetSpecs(
        ex?.exerciseType ?? ExerciseType.weightedReps,
      );
      updatedList.add(
        SplitExercisePreset(
          exerciseId: id,
          restSeconds: recRest,
          sets: [
            for (final spec in specs)
              SplitSetPreset(
                reps: spec.reps,
                durationSeconds: spec.durationSeconds,
                minReps: spec.reps != null ? (spec.reps! - 2).clamp(1, 30) : null,
                maxReps: spec.reps,
              ),
          ],
        ),
      );
    }
    setState(() {
      _draftDays[dayIndex] = day.copyWith(exercises: updatedList);
    });
  }

  Future<void> _saveEdits(WorkoutSplitEntity current) async {
    setState(() => _saving = true);
    try {
      await ref.read(routineRepositoryProvider).saveSplit(
        current.copyWith(
          name: _nameCtrl.text.trim().isEmpty
              ? current.name
              : _nameCtrl.text.trim(),
          goal: _goalCtrl.text.trim().isEmpty
              ? current.goal
              : _goalCtrl.text.trim(),
          description: _descCtrl.text.trim(),
          days: _draftDays,
        ),
      );
      if (mounted) {
        setState(() => _editing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Split program updated')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _startDayWorkout(
    BuildContext context,
    WorkoutSplitEntity split,
    SplitDayTemplate day,
  ) async {
    final active = ref.read(activeWorkoutProvider).asData?.value;
    if (active != null) {
      if (context.mounted) context.push('/workout/active');
      return;
    }
    var routineId = day.linkedRoutineId;
    if (routineId == null) {
      final activated = await ref
          .read(routineRepositoryProvider)
          .activateSplit(split.id);
      for (final d in activated.days) {
        if (!d.isRestDay && d.dayName == day.dayName) {
          routineId = d.linkedRoutineId;
          break;
        }
      }
    }
    if (routineId == null) return;
    await ref.read(workoutRepositoryProvider).startRoutineWorkout(routineId);
    if (context.mounted) context.push('/workout/active');
  }
}
