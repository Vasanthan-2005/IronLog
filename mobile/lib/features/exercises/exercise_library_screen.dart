
import 'package:collection/collection.dart';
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

/// Lives as long as the list is open: the next time it starts without a filter.
final exerciseFilterProvider = NotifierProvider.autoDispose<ExerciseFilterNotifier, ExerciseFilter>(
  ExerciseFilterNotifier.new,
);

/// Every exercise by name. Searching and filtering work with this list, so a typed letter shows
/// its result at once and does not go to the database.
final allExercisesProvider = StreamProvider<List<ExerciseEntity>>((ref) {
  ref.watch(currentUserIdProvider);
  return ref
      .watch(exerciseRepositoryProvider)
      .watchExercises(const ExerciseFilter())
      .map((all) => all.sortedBy((e) => e.name.toLowerCase()));
});

final filteredExercisesProvider = Provider.autoDispose<AsyncValue<List<ExerciseEntity>>>((ref) {
  final filter = ref.watch(exerciseFilterProvider);
  return ref.watch(allExercisesProvider).whenData(filter.apply);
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
              child: AsyncContent<List<ExerciseEntity>>(
                value: ref.watch(filteredExercisesProvider),
                onRetry: () => ref.invalidate(allExercisesProvider),
                errorMessage: 'The exercises could not be read.',
                builder: (context, exercises) => exercises.isEmpty ? _nothingFound(filter) : _list(exercises, filter),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _nothingFound(ExerciseFilter filter) => Center(
    child: SingleChildScrollView(
      child: AppEmptyState(
        icon: Icons.search_off_rounded,
        title: 'No matching exercises',
        message:
            'Try clearing filters or create a custom exercise. '
            'Running, cycling, sports and similar are logged with "Log Cardio or Sport".',
        actionLabel: filter.hasActiveFilters ? 'Clear Filters' : 'Create Custom Exercise',
        onAction: () {
          if (filter.hasActiveFilters) {
            _searchController.clear();
            ref.read(exerciseFilterProvider.notifier).clear();
          } else {
            _openCreateCustomExercise(context);
          }
        },
      ),
    ),
  );

  Widget _list(List<ExerciseEntity> exercises, ExerciseFilter filter) {
    final theme = Theme.of(context);
    final recent = filter.hasActiveFilters
        ? const <ExerciseEntity>[]
        : ref.watch(recentExercisesProvider).value ?? const <ExerciseEntity>[];
    // The letters and the exercises follow each other in one list, so only visible rows are
    // built. What a search finds comes with the best matches first, without letters.
    final rows = <Object>[];
    if (filter.query.trim().isEmpty) {
      var letter = '';
      for (final e in exercises) {
        final first = e.name.isEmpty ? '#' : e.name[0].toUpperCase();
        if (first != letter) rows.add(letter = first);
        rows.add(e);
      }
    } else {
      rows.addAll(exercises);
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, 88),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: rows.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) return _ListHead(count: exercises.length, recent: recent, onTap: _open, onShow: _show);
        return switch (rows[index - 1]) {
          final String letter => Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.xxs),
            child: Text(letter, style: theme.textTheme.labelLarge!.copyWith(color: theme.colorScheme.primary)),
          ),
          final ExerciseEntity e => _ExerciseRow(
            key: ValueKey(e.id),
            exercise: e,
            isSelected: _selectedIds.contains(e.id),
            onTap: () => _open(e),
            onShow: () => _show(e),
            trailing: widget.pickerMode
                ? widget.allowMultiSelect
                      ? Checkbox(value: _selectedIds.contains(e.id), onChanged: (_) => _toggleMultiSelect(e.id))
                      : null
                : IconButton(
                    tooltip: e.isFavorite ? 'Remove from Favorites' : 'Add to Favorites',
                    icon: Icon(
                      e.isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
                      color: e.isFavorite ? AppColors.gold : theme.colorScheme.onSurfaceVariant,
                    ),
                    onPressed: () => ref.read(exerciseRepositoryProvider).toggleFavorite(e.id),
                  ),
          ),
          _ => const SizedBox.shrink(),
        };
      },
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

  void _open(ExerciseEntity ex) {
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

  void _show(ExerciseEntity ex) {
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

/// How many there are, and what was trained lately.
class _ListHead extends StatelessWidget {
  const _ListHead({required this.count, required this.recent, required this.onTap, required this.onShow});

  final int count;
  final List<ExerciseEntity> recent;
  final ValueChanged<ExerciseEntity> onTap;
  final ValueChanged<ExerciseEntity> onShow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (recent.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Text('Recent', style: theme.textTheme.titleSmall),
          const SizedBox(height: AppSpacing.xs),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(
              children: [
                for (final e in recent)
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.xs),
                    child: GestureDetector(
                      onLongPress: () => onShow(e),
                      child: AppChip(label: e.name, onTap: () => onTap(e)),
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        Text(count == 1 ? '1 exercise' : '$count exercises', style: theme.textTheme.bodySmall),
      ],
    );
  }
}

class _ExerciseRow extends StatelessWidget {
  const _ExerciseRow({
    super.key,
    required this.exercise,
    required this.isSelected,
    required this.onTap,
    required this.onShow,
    this.trailing,
  });

  final ExerciseEntity exercise;
  final bool isSelected;
  final VoidCallback onTap;

  /// Holding a row opens the exercise, also while choosing.
  final VoidCallback onShow;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final e = exercise;
    return Material(
      color: isSelected ? theme.colorScheme.primary.withValues(alpha: 0.12) : Colors.transparent,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onShow,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Row(
            children: [
              ExerciseIllustration(
                equipment: e.equipment,
                exerciseType: e.exerciseType,
                muscleSlug: e.primaryMuscleSlug,
                exerciseId: e.id,
                exerciseName: e.name,
                assetPath: e.mediaAssetPath,
                size: 56,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.name, style: theme.textTheme.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      [?e.primaryMuscleName, e.equipment.label, if (e.isCustom) 'Custom'].join(' · '),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}
