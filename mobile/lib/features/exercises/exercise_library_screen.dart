import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/features/exercises/custom_exercise_form_screen.dart';
import 'package:ironlog/features/exercises/exercise_detail_screen.dart';

class ExerciseFilterNotifier extends Notifier<ExerciseFilter> {
  @override
  ExerciseFilter build() => const ExerciseFilter();

  void setQuery(String q) => state = state.copyWith(query: q);

  void setMuscle(String? id) => state = state.copyWith(muscleGroupId: () => id);

  void setEquipment(EquipmentType? eq) =>
      state = state.copyWith(equipment: () => eq);

  void setExerciseType(ExerciseType? t) =>
      state = state.copyWith(exerciseType: () => t);

  void toggleFavorites() =>
      state = state.copyWith(favoritesOnly: !state.favoritesOnly);

  void toggleCustom() => state = state.copyWith(customOnly: !state.customOnly);

  void clear() => state = const ExerciseFilter();
}

final exerciseFilterProvider =
    NotifierProvider<ExerciseFilterNotifier, ExerciseFilter>(
      ExerciseFilterNotifier.new,
    );

final filteredExercisesProvider = StreamProvider<List<ExerciseEntity>>((ref) {
  final filter = ref.watch(exerciseFilterProvider);
  return ref.watch(exerciseRepositoryProvider).watchExercises(filter);
});

final recentExercisesProvider = FutureProvider<List<ExerciseEntity>>((ref) {
  ref.watch(currentUserIdProvider);
  return ref.watch(exerciseRepositoryProvider).getRecentExercises(limit: 8);
});

class ExerciseLibraryScreen extends ConsumerStatefulWidget {
  const ExerciseLibraryScreen({
    super.key,
    this.pickerMode = false,
    this.allowMultiSelect = false,
  });

  final bool pickerMode;
  final bool allowMultiSelect;

  @override
  ConsumerState<ExerciseLibraryScreen> createState() =>
      _ExerciseLibraryScreenState();
}

class _ExerciseLibraryScreenState extends ConsumerState<ExerciseLibraryScreen> {
  final _searchController = TextEditingController();
  final Set<String> _selectedIds = {};

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openFilterSheet() {
    AppBottomSheet.show<void>(
      context: context,
      title: 'Filter Exercises',
      builder: (sheetCtx) {
        return Consumer(
          builder: (context, ref, _) {
            final filter = ref.watch(exerciseFilterProvider);
            final notifier = ref.read(exerciseFilterProvider.notifier);
            final muscles =
                ref.watch(muscleGroupsProvider).asData?.value ?? const [];

            return ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                Text(
                  'Muscle Group',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    AppChip(
                      label: 'All',
                      selected: filter.muscleGroupId == null,
                      onTap: () => notifier.setMuscle(null),
                    ),
                    ...muscles.map(
                      (m) => AppChip(
                        label: m.name,
                        selected: filter.muscleGroupId == m.id,
                        onTap: () => notifier.setMuscle(
                          filter.muscleGroupId == m.id ? null : m.id,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Equipment',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    AppChip(
                      label: 'All',
                      selected: filter.equipment == null,
                      onTap: () => notifier.setEquipment(null),
                    ),
                    ...EquipmentType.values.map(
                      (eq) => AppChip(
                        label: eq.label,
                        selected: filter.equipment == eq,
                        onTap: () => notifier.setEquipment(
                          filter.equipment == eq ? null : eq,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Exercise Type',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    AppChip(
                      label: 'All',
                      selected: filter.exerciseType == null,
                      onTap: () => notifier.setExerciseType(null),
                    ),
                    ...ExerciseType.values.map(
                      (t) => AppChip(
                        label: t.label,
                        selected: filter.exerciseType == t,
                        onTap: () => notifier.setExerciseType(
                          filter.exerciseType == t ? null : t,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        label: 'Reset',
                        variant: AppButtonVariant.secondary,
                        onPressed: () {
                          _searchController.clear();
                          notifier.clear();
                          Navigator.of(sheetCtx).pop();
                        },
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: AppButton(
                        label: 'Apply',
                        onPressed: () => Navigator.of(sheetCtx).pop(),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(exerciseFilterProvider);
    final notifier = ref.read(exerciseFilterProvider.notifier);
    final exercisesAsync = ref.watch(filteredExercisesProvider);
    final recentAsync = ref.watch(recentExercisesProvider);
    final muscles = ref.watch(muscleGroupsProvider).asData?.value ?? const [];
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.pickerMode ? 'Select Exercises' : 'Exercise Library',
        ),
        actions: [
          IconButton(
            tooltip: 'Filters',
            icon: Icon(
              filter.hasActiveFilters
                  ? Icons.filter_alt
                  : Icons.filter_alt_outlined,
              color: filter.hasActiveFilters ? theme.colorScheme.primary : null,
            ),
            onPressed: _openFilterSheet,
          ),
          IconButton(
            tooltip: 'Create Custom Exercise',
            icon: const Icon(Icons.add),
            onPressed: () => _openCreateCustomExercise(context),
          ),
        ],
      ),
      floatingActionButton:
          widget.pickerMode &&
              widget.allowMultiSelect &&
              _selectedIds.isNotEmpty
          ? FloatingActionButton.extended(
              onPressed: () => Navigator.of(context).pop(_selectedIds.toList()),
              icon: const Icon(Icons.check),
              label: Text('Add (${_selectedIds.length})'),
            )
          : null,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.xs,
                AppSpacing.md,
                AppSpacing.xs,
              ),
              child: AppTextField(
                controller: _searchController,
                hint: 'Search exercises, muscles, equipment...',
                prefixIcon: Icons.search,
                onChanged: notifier.setQuery,
                suffixIcon: filter.query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          notifier.setQuery('');
                        },
                      )
                    : null,
              ),
            ),
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                children: [
                  AppChip(
                    label: 'Favorites',
                    icon: Icons.star_outline,
                    selected: filter.favoritesOnly,
                    onTap: notifier.toggleFavorites,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  AppChip(
                    label: 'Custom',
                    icon: Icons.tune,
                    selected: filter.customOnly,
                    onTap: notifier.toggleCustom,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  ...muscles.map((mg) {
                    return Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.xs),
                      child: AppChip(
                        label: mg.name,
                        selected: filter.muscleGroupId == mg.id,
                        onTap: () => notifier.setMuscle(
                          filter.muscleGroupId == mg.id ? null : mg.id,
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
            Expanded(
              child: exercisesAsync.when(
                loading: () => const AppLoadingIndicator(),
                error: (e, _) => AppErrorView(message: e.toString()),
                data: (exercises) {
                  if (exercises.isEmpty) {
                    return AppEmptyState(
                      icon: Icons.search_off,
                      title: 'No matching exercises',
                      message:
                          'Try clearing filters or create a custom exercise. '
                          'Running, cycling, sports and similar are logged with "Log Cardio or Sport".',
                      actionLabel: filter.hasActiveFilters
                          ? 'Clear Filters'
                          : 'Create Custom Exercise',
                      onAction: () {
                        if (filter.hasActiveFilters) {
                          _searchController.clear();
                          notifier.clear();
                        } else {
                          _openCreateCustomExercise(context);
                        }
                      },
                    );
                  }

                  final recent = recentAsync.asData?.value ?? const [];
                  final grouped = <String, List<ExerciseEntity>>{};
                  for (final ex in exercises) {
                    final letter = ex.name.isNotEmpty
                        ? ex.name[0].toUpperCase()
                        : '#';
                    grouped.putIfAbsent(letter, () => []).add(ex);
                  }
                  final letters = grouped.keys.toList()..sort();

                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.xs,
                      AppSpacing.md,
                      88,
                    ),
                    itemCount: letters.length + 1,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: AppSpacing.xs,
                              ),
                              child: Text(
                                '${exercises.length} exercises',
                                style: theme.textTheme.labelMedium,
                              ),
                            ),
                            if (recent.isNotEmpty &&
                                !filter.hasActiveFilters) ...[
                              Text('Recent', style: theme.textTheme.titleSmall),
                              const SizedBox(height: AppSpacing.xs),
                              SizedBox(
                                height: 42,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: recent.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(width: AppSpacing.xs),
                                  itemBuilder: (ctx, i) {
                                    final rx = recent[i];
                                    return GestureDetector(
                                      onLongPress: () =>
                                          _openExerciseShowcase(context, rx),
                                      child: ActionChip(
                                        label: Text(rx.name),
                                        onPressed: () =>
                                            _handleTapExercise(context, rx),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                            ],
                          ],
                        );
                      }

                      final letter = letters[index - 1];
                      final items = grouped[letter]!;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(
                              top: AppSpacing.sm,
                              bottom: AppSpacing.xxs,
                            ),
                            child: Text(
                              letter,
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ),
                          ...items.map((ex) {
                            final isSelected = _selectedIds.contains(ex.id);
                            return Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.xs,
                              ),
                              child: AppCard(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.sm,
                                  vertical: AppSpacing.xs,
                                ),
                                borderColor: isSelected
                                    ? theme.colorScheme.primary
                                    : null,
                                onTap: () => _handleTapExercise(context, ex),
                                onLongPress: () =>
                                    _openExerciseShowcase(context, ex),
                                child: Row(
                                  children: [
                                    ExerciseIllustration(
                                      equipment: ex.equipment,
                                      exerciseType: ex.exerciseType,
                                      muscleSlug: ex.primaryMuscleSlug,
                                      exerciseId: ex.id,
                                      exerciseName: ex.name,
                                      assetPath: ex.mediaAssetPath,
                                      size: 56,
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            ex.name,
                                            style: theme.textTheme.titleSmall,
                                          ),
                                          Text(
                                            '${ex.primaryMuscleName ?? ''} • ${ex.equipment.label}',
                                            style: theme.textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (widget.pickerMode &&
                                        widget.allowMultiSelect)
                                      Checkbox(
                                        value: isSelected,
                                        onChanged: (_) =>
                                            _toggleMultiSelect(ex.id),
                                      )
                                    else if (!widget.pickerMode)
                                      IconButton(
                                        icon: Icon(
                                          ex.isFavorite
                                              ? Icons.star
                                              : Icons.star_border,
                                          color: ex.isFavorite
                                              ? AppColors.gold
                                              : theme
                                                    .colorScheme
                                                    .onSurfaceVariant,
                                        ),
                                        onPressed: () => ref
                                            .read(exerciseRepositoryProvider)
                                            .toggleFavorite(ex.id),
                                      ),
                                  ],
                                ),
                              ),
                            );
                          }),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _toggleMultiSelect(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _handleTapExercise(BuildContext context, ExerciseEntity ex) {
    if (widget.pickerMode) {
      if (widget.allowMultiSelect) {
        _toggleMultiSelect(ex.id);
      } else {
        Navigator.of(context).pop(<String>[ex.id]);
      }
      return;
    }
    context.push('/exercises/${ex.id}');
  }

  void _openExerciseShowcase(BuildContext context, ExerciseEntity ex) {
    if (widget.pickerMode) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ExerciseDetailScreen(exerciseId: ex.id),
        ),
      );
      return;
    }
    context.push('/exercises/${ex.id}');
  }

  void _openCreateCustomExercise(BuildContext context) {
    if (widget.pickerMode) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const CustomExerciseFormScreen(),
        ),
      );
      return;
    }
    context.push('/exercises/create');
  }
}
