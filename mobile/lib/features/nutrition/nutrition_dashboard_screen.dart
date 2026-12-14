import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/features/nutrition/enter_food_screen.dart';
import 'package:ironlog/features/nutrition/nutrition_sheets.dart';

class NutritionDashboardScreen extends ConsumerStatefulWidget {
  const NutritionDashboardScreen({super.key});

  @override
  ConsumerState<NutritionDashboardScreen> createState() =>
      _NutritionDashboardScreenState();
}

class _NutritionDashboardScreenState
    extends ConsumerState<NutritionDashboardScreen> {
  late DateTime _selectedDate = _todayLocal;
  bool _showDetails = false;
  MealCategory? _selectedMealFilter;

  DateTime get _todayLocal {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  String get _dateKey => nutritionDateKey(_selectedDate);

  bool get _isToday {
    final today = _todayLocal;
    return _selectedDate.year == today.year &&
        _selectedDate.month == today.month &&
        _selectedDate.day == today.day;
  }

  Future<void> _pickDate() async {
    final today = _todayLocal;
    final initial = _selectedDate.isAfter(today) ? today : _selectedDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: today,
    );
    if (picked != null && mounted) {
      final normalized = DateTime(picked.year, picked.month, picked.day);
      setState(
        () => _selectedDate = normalized.isAfter(today) ? today : normalized,
      );
    }
  }

  void _stepDate(int daysDelta) {
    final next = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day + daysDelta,
    );
    final today = _todayLocal;
    setState(() {
      _selectedDate = next.isAfter(today) ? today : next;
    });
  }

  MealCategory _suggestMealForCurrentTime() {
    if (_selectedMealFilter != null) return _selectedMealFilter!;
    final hour = DateTime.now().hour;
    if (hour < 11) return MealCategory.breakfast;
    if (hour < 16) return MealCategory.lunch;
    if (hour < 19) return MealCategory.eveningSnacks;
    return MealCategory.dinner;
  }

  void _openEnterFood({
    MealCategory meal = MealCategory.breakfast,
    FoodEntryEntity? existingEntry,
  }) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push(
        '/nutrition/enter',
        extra: {
          'dateKey': _dateKey,
          'meal': existingEntry?.mealCategory ?? meal,
          'existingEntry': existingEntry,
        },
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => EnterFoodScreen(
          dateKey: _dateKey,
          initialMeal: existingEntry?.mealCategory ?? meal,
          existingEntry: existingEntry,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final summaryAsync = ref.watch(dailyNutritionSummaryProvider(_dateKey));
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nutrition & Macros'),
        actions: [
          if (summaryAsync.asData?.value != null)
            IconButton(
              tooltip: 'Nutrition Targets & Server',
              icon: const Icon(Icons.tune_rounded),
              onPressed: () => showNutritionTargetsSheet(
                context,
                currentTargets: summaryAsync.asData!.value.targets,
              ),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.xs,
          AppSpacing.md,
          AppSpacing.md,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: AppButton(
            label: '+ Enter Food',
            icon: Icons.add_rounded,
            onPressed: () => _openEnterFood(meal: _suggestMealForCurrentTime()),
          ),
        ),
      ),
      body: SafeArea(
        child: summaryAsync.when(
          loading: () => const AppLoadingIndicator(),
          error: (err, _) => AppErrorView(
            message: err.toString(),
            onRetry: () =>
                ref.invalidate(dailyNutritionSummaryProvider(_dateKey)),
          ),
          data: (summary) {
            final filteredEntries = _selectedMealFilter == null
                ? summary.entries
                : (summary.entriesByMeal[_selectedMealFilter!] ??
                      const <FoodEntryEntity>[]);

            return LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 860;
                final horizontalPad = isWide ? AppSpacing.lg : AppSpacing.md;

                return Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1120),
                    child: ListView(
                      padding: EdgeInsets.symmetric(
                        horizontal: horizontalPad,
                        vertical: AppSpacing.md,
                      ),
                      children: [
                        _DateStepperBar(
                          selectedDate: _selectedDate,
                          isToday: _isToday,
                          onPreviousDay: () => _stepDate(-1),
                          onPickDate: _pickDate,
                          onNextDay: _isToday ? null : () => _stepDate(1),
                        ),
                        const SizedBox(height: AppSpacing.md),

                        if (isWide)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 5,
                                child: Column(
                                  children: [
                                    _CalorieHeroSection(
                                      summary: summary,
                                      onEditTargets: () =>
                                          showNutritionTargetsSheet(
                                            context,
                                            currentTargets: summary.targets,
                                          ),
                                    ),
                                    const SizedBox(height: AppSpacing.md),
                                    _ThreeMacroBentoRow(summary: summary),
                                    const SizedBox(height: AppSpacing.md),
                                    _CollapsibleNutrientDetailsCard(
                                      summary: summary,
                                      expanded: _showDetails,
                                      onToggle: () => setState(
                                        () => _showDetails = !_showDetails,
                                      ),
                                      onEditTargets: () =>
                                          showNutritionTargetsSheet(
                                            context,
                                            currentTargets: summary.targets,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: AppSpacing.lg),
                              Expanded(
                                flex: 6,
                                child: Column(
                                  children: [
                                    _MealFilterAndQuickAddBar(
                                      summary: summary,
                                      selectedMeal: _selectedMealFilter,
                                      onSelectMeal: (m) => setState(
                                        () => _selectedMealFilter = m,
                                      ),
                                      onAddMealFood: (m) =>
                                          _openEnterFood(meal: m),
                                    ),
                                    const SizedBox(height: AppSpacing.md),
                                    _DailyFoodLogSection(
                                      dateKey: _dateKey,
                                      isToday: _isToday,
                                      entries: filteredEntries,
                                      selectedMealFilter: _selectedMealFilter,
                                      onEditEntry: (entry) =>
                                          _openEnterFood(existingEntry: entry),
                                      onDeleteEntry: (id) => ref
                                          .read(nutritionRepositoryProvider)
                                          .deleteFoodEntry(id),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          )
                        else ...[
                          _CalorieHeroSection(
                            summary: summary,
                            onEditTargets: () => showNutritionTargetsSheet(
                              context,
                              currentTargets: summary.targets,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          _ThreeMacroBentoRow(summary: summary),
                          const SizedBox(height: AppSpacing.md),
                          _MealFilterAndQuickAddBar(
                            summary: summary,
                            selectedMeal: _selectedMealFilter,
                            onSelectMeal: (m) =>
                                setState(() => _selectedMealFilter = m),
                            onAddMealFood: (m) => _openEnterFood(meal: m),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          _CollapsibleNutrientDetailsCard(
                            summary: summary,
                            expanded: _showDetails,
                            onToggle: () =>
                                setState(() => _showDetails = !_showDetails),
                            onEditTargets: () => showNutritionTargetsSheet(
                              context,
                              currentTargets: summary.targets,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          _DailyFoodLogSection(
                            dateKey: _dateKey,
                            isToday: _isToday,
                            entries: filteredEntries,
                            selectedMealFilter: _selectedMealFilter,
                            onEditEntry: (entry) =>
                                _openEnterFood(existingEntry: entry),
                            onDeleteEntry: (id) => ref
                                .read(nutritionRepositoryProvider)
                                .deleteFoodEntry(id),
                          ),
                          if (summary.estimatedEntryCount > 0) ...[
                            const SizedBox(height: AppSpacing.md),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: AppSpacing.xs,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.warning.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(
                                  AppRadius.md,
                                ),
                                border: Border.all(
                                  color: AppColors.warning.withValues(
                                    alpha: 0.3,
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.info_outline_rounded,
                                    size: 16,
                                    color: AppColors.warning,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Includes ${summary.estimatedEntryCount} AI-estimated item(s). Tap any item to refine.',
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(color: scheme.onSurface),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _DateStepperBar extends StatelessWidget {
  const _DateStepperBar({
    required this.selectedDate,
    required this.isToday,
    required this.onPreviousDay,
    required this.onPickDate,
    required this.onNextDay,
  });

  final DateTime selectedDate;
  final bool isToday;
  final VoidCallback onPreviousDay;
  final VoidCallback onPickDate;
  final VoidCallback? onNextDay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs, vertical: 4),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Previous Day',
            icon: const Icon(Icons.chevron_left_rounded),
            onPressed: onPreviousDay,
          ),
          Expanded(
            child: InkWell(
              onTap: onPickDate,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 15,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        isToday
                            ? 'Today · ${DateFormat.MMMd().format(selectedDate)}'
                            : DateFormat.yMMMEd().format(selectedDate),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Next Day',
            icon: const Icon(Icons.chevron_right_rounded),
            onPressed: onNextDay,
          ),
        ],
      ),
    );
  }
}

class _CalorieHeroSection extends StatelessWidget {
  const _CalorieHeroSection({
    required this.summary,
    required this.onEditTargets,
  });

  final DailyNutritionSummary summary;
  final VoidCallback onEditTargets;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final targets = summary.targets;
    final targetCal = targets.caloriesKcal.clamp(1, 20000);
    final consumedCal = summary.totalCaloriesKcal.round();
    final remainingCal = targetCal - consumedCal;
    final isOver = remainingCal < 0;
    final calFraction = (consumedCal / targetCal).clamp(0.0, 1.0);
    final calPct = ((consumedCal / targetCal) * 100).round();

    final pKcal = summary.totalProteinGrams * 4.0;
    final cKcal = summary.totalCarbsGrams * 4.0;
    final fKcal = summary.totalFatGrams * 9.0;
    final hasAnyMacros = (pKcal + cKcal + fKcal) > 0;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.primaryContainer.withValues(alpha: 0.52),
            scheme.surface,
          ],
        ),
        border: Border.all(
          color: scheme.primary.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              // Clean Macro Donut / Progress Ring
              SizedBox(
                width: 96,
                height: 96,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    PieChart(
                      PieChartData(
                        startDegreeOffset: -90,
                        centerSpaceRadius: 31,
                        sectionsSpace: hasAnyMacros ? 2.5 : 0,
                        sections: hasAnyMacros
                            ? [
                                PieChartSectionData(
                                  value: math.max(1, pKcal),
                                  color: AppColors.ember,
                                  radius: 10,
                                  showTitle: false,
                                ),
                                PieChartSectionData(
                                  value: math.max(1, cKcal),
                                  color: AppColors.cyan,
                                  radius: 10,
                                  showTitle: false,
                                ),
                                PieChartSectionData(
                                  value: math.max(1, fKcal),
                                  color: AppColors.gold,
                                  radius: 10,
                                  showTitle: false,
                                ),
                              ]
                            : [
                                PieChartSectionData(
                                  value: 1,
                                  color: scheme.surfaceContainerHighest,
                                  radius: 9,
                                  showTitle: false,
                                ),
                              ],
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$calPct%',
                          style: AppTypography.metric(context, size: 19).copyWith(
                            color: isOver ? AppColors.warning : scheme.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'of goal',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 10,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'DAILY CALORIES',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.primary,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        InkWell(
                          onTap: onEditTargets,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerHighest.withValues(
                                alpha: 0.7,
                              ),
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.tune_rounded,
                                  size: 12,
                                  color: scheme.primary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Targets',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      width: double.infinity,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              '$consumedCal',
                              style: AppTypography.metric(
                                context,
                                size: 28,
                              ).copyWith(fontWeight: FontWeight.w900),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              '/ $targetCal kcal',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      child: LinearProgressIndicator(
                        value: calFraction,
                        minHeight: 7,
                        color: isOver ? AppColors.warning : scheme.primary,
                        backgroundColor: scheme.surfaceContainerHighest,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _HeroStatCell(
                            label: 'Consumed',
                            value: '$consumedCal',
                            valueColor: scheme.onSurface,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _HeroStatCell(
                            label: 'Target',
                            value: '$targetCal',
                            valueColor: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _HeroStatCell(
                            label: 'Remaining',
                            value: isOver
                                ? '+${remainingCal.abs()}'
                                : '$remainingCal',
                            valueColor: isOver
                                ? AppColors.warning
                                : AppColors.success,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroStatCell extends StatelessWidget {
  const _HeroStatCell({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 10,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: AppTypography.metric(context, size: 13).copyWith(
              color: valueColor,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

class _ThreeMacroBentoRow extends StatelessWidget {
  const _ThreeMacroBentoRow({required this.summary});

  final DailyNutritionSummary summary;

  @override
  Widget build(BuildContext context) {
    final t = summary.targets;
    return Row(
      children: [
        Expanded(
          child: _MacroCardTile(
            label: 'Protein',
            consumed: summary.totalProteinGrams,
            target: t.proteinGrams,
            color: AppColors.ember,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: _MacroCardTile(
            label: 'Carbs',
            consumed: summary.totalCarbsGrams,
            target: t.carbsGrams,
            color: AppColors.cyan,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: _MacroCardTile(
            label: 'Fat',
            consumed: summary.totalFatGrams,
            target: t.fatGrams,
            color: AppColors.gold,
          ),
        ),
      ],
    );
  }
}

class _MacroCardTile extends StatelessWidget {
  const _MacroCardTile({
    required this.label,
    required this.consumed,
    required this.target,
    required this.color,
  });

  final String label;
  final double consumed;
  final double target;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pct = target <= 0 ? 0.0 : (consumed / target).clamp(0.0, 1.0);
    final rem = target - consumed;
    final isOver = rem < -0.5;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                '${(pct * 100).round()}%',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontSize: 10,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    consumed.round().toString(),
                    style: AppTypography.metric(context, size: 19),
                  ),
                  Text(
                    '/${target.round()}g',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 6,
              color: isOver ? AppColors.warning : color,
              backgroundColor: scheme.surfaceContainerHighest,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            isOver ? '+${rem.abs().round()}g over' : '${rem.round()}g left',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 10,
              color: isOver ? AppColors.warning : scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _MealFilterAndQuickAddBar extends StatelessWidget {
  const _MealFilterAndQuickAddBar({
    required this.summary,
    required this.selectedMeal,
    required this.onSelectMeal,
    required this.onAddMealFood,
  });

  final DailyNutritionSummary summary;
  final MealCategory? selectedMeal;
  final ValueChanged<MealCategory?> onSelectMeal;
  final ValueChanged<MealCategory> onAddMealFood;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                'Meal-Wise Summary',
                style: theme.textTheme.titleSmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(
              'Filter · + to add',
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              FilterChip(
                label: Text('All (${summary.entries.length})'),
                selected: selectedMeal == null,
                onSelected: (_) => onSelectMeal(null),
              ),
              const SizedBox(width: AppSpacing.xs),
              ...MealCategory.values.map((meal) {
                final items =
                    summary.entriesByMeal[meal] ?? const <FoodEntryEntity>[];
                final kcal = items
                    .fold<double>(0, (s, e) => s + e.caloriesKcal)
                    .round();
                final isSelected = selectedMeal == meal;
                return Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.xs),
                  child: InputChip(
                    label: Text(
                      items.isEmpty ? meal.label : '${meal.label} · $kcal',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                      ),
                    ),
                    selected: isSelected,
                    onSelected: (_) => onSelectMeal(isSelected ? null : meal),
                    onDeleted: () => onAddMealFood(meal),
                    deleteIcon: Icon(
                      Icons.add_circle_outline_rounded,
                      size: 16,
                      color: scheme.primary,
                    ),
                    deleteButtonTooltipMessage: 'Add to ${meal.label}',
                  ),
                );
              }),
            ],
          ),
        ),
      ],
    );
  }
}

class _CollapsibleNutrientDetailsCard extends StatelessWidget {
  const _CollapsibleNutrientDetailsCard({
    required this.summary,
    required this.expanded,
    required this.onToggle,
    required this.onEditTargets,
  });

  final DailyNutritionSummary summary;
  final bool expanded;
  final VoidCallback onToggle;
  final VoidCallback onEditTargets;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final targets = summary.targets;
    final pKcal = summary.totalProteinGrams * 4.0;
    final cKcal = summary.totalCarbsGrams * 4.0;
    final fKcal = summary.totalFatGrams * 9.0;
    final totalMacroKcal = math.max(1.0, pKcal + cKcal + fKcal);
    final hasAnyMacros = (pKcal + cKcal + fKcal) > 0;
    final pPct = hasAnyMacros ? ((pKcal * 100) / totalMacroKcal).round() : 0;
    final cPct = hasAnyMacros ? ((cKcal * 100) / totalMacroKcal).round() : 0;
    final fPct = hasAnyMacros ? math.max(0, 100 - pPct - cPct) : 0;
    final netCarbs = math.max(
      0.0,
      summary.totalCarbsGrams - summary.totalFiberGrams,
    );
    final fibPct = targets.fiberGrams <= 0
        ? 0.0
        : (summary.totalFiberGrams / targets.fiberGrams).clamp(0.0, 1.0);

    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.eco_outlined,
                    size: 18,
                    color: AppColors.success,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Micronutrients & Energy Split',
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(
                          'Fiber ${summary.totalFiberGrams.toStringAsFixed(1)}/${targets.fiberGrams.round()}g · Net Carbs ${netCarbs.toStringAsFixed(1)}g',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            firstChild: const SizedBox.shrink(),
            secondChild: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                0,
                AppSpacing.md,
                AppSpacing.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Divider(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Dietary Fiber', style: theme.textTheme.labelMedium),
                      Text(
                        '${summary.totalFiberGrams.toStringAsFixed(1)} / ${targets.fiberGrams.round()} g',
                        style: AppTypography.metric(context, size: 12),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    child: LinearProgressIndicator(
                      value: fibPct,
                      minHeight: 6,
                      color: AppColors.success,
                      backgroundColor: scheme.surfaceContainerHighest,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Calorie Share by Macro',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: AppSpacing.md,
                    runSpacing: 4,
                    children: [
                      _LegendDot(
                        label: 'Protein $pPct%',
                        color: AppColors.ember,
                      ),
                      _LegendDot(
                        label: 'Carbs $cPct%',
                        color: AppColors.cyan,
                      ),
                      _LegendDot(
                        label: 'Fat $fPct%',
                        color: AppColors.gold,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: 6,
                    children: [
                      Chip(
                        visualDensity: VisualDensity.compact,
                        label: Text(
                          'Net Carbs: ${netCarbs.toStringAsFixed(1)} g',
                        ),
                      ),
                      Chip(
                        visualDensity: VisualDensity.compact,
                        label: Text(
                          'Atwater: ${(pKcal + cKcal + fKcal).round()} kcal',
                        ),
                      ),
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        avatar: const Icon(Icons.tune_rounded, size: 15),
                        label: const Text('Adjust Targets'),
                        onPressed: onEditTargets,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            crossFadeState: expanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 220),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}

class _DailyFoodLogSection extends StatelessWidget {
  const _DailyFoodLogSection({
    required this.dateKey,
    required this.isToday,
    required this.entries,
    required this.selectedMealFilter,
    required this.onEditEntry,
    required this.onDeleteEntry,
  });

  final String dateKey;
  final bool isToday;
  final List<FoodEntryEntity> entries;
  final MealCategory? selectedMealFilter;
  final ValueChanged<FoodEntryEntity> onEditEntry;
  final ValueChanged<String> onDeleteEntry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final titlePrefix = selectedMealFilter != null
        ? selectedMealFilter!.label
        : (isToday ? "Today's Foods" : 'Daily Food Log');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppSectionHeader(
          title: '$titlePrefix (${entries.length})',
          subtitle: 'Tap any entry to edit portion, meal, or weight',
        ),
        const SizedBox(height: AppSpacing.xs),
        if (entries.isEmpty)
          AppCard(
            child: Column(
              children: [
                Icon(
                  Icons.restaurant_menu_outlined,
                  size: 34,
                  color: scheme.primary.withValues(alpha: 0.75),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  selectedMealFilter != null
                      ? 'No items in ${selectedMealFilter!.label}'
                      : 'No foods logged yet for this day',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  'Tap + Enter Food below to search Indian & global foods, enter manually, or scan a meal photo.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          )
        else
          AppCard(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            child: Column(
              children: [
                for (var i = 0; i < entries.length; i++) ...[
                  if (i > 0) const Divider(height: AppSpacing.xs),
                  _FoodEntryTile(
                    entry: entries[i],
                    onTap: () => onEditEntry(entries[i]),
                    onDelete: () => onDeleteEntry(entries[i].id),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _FoodEntryTile extends StatelessWidget {
  const _FoodEntryTile({
    required this.entry,
    required this.onTap,
    required this.onDelete,
  });

  final FoodEntryEntity entry;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final qtyText = entry.quantity == entry.quantity.roundToDouble()
        ? entry.quantity.toInt().toString()
        : entry.quantity.toStringAsFixed(1);
    final gramsLabel = entry.estimatedGrams != null &&
            entry.unit != FoodMeasurementUnit.grams &&
            entry.unit != FoodMeasurementUnit.ml
        ? ' (${entry.estimatedGrams!.round()}g)'
        : '';

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          entry.foodName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(AppRadius.xs),
                        ),
                        child: Text(
                          entry.mealCategory.label,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontSize: 10,
                          ),
                        ),
                      ),
                      if (entry.isEstimated) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.warning.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(AppRadius.xs),
                          ),
                          child: Text(
                            'AI Est.',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: AppColors.warning,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '$qtyText ${entry.unit.shortLabel}$gramsLabel',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        '${entry.caloriesKcal.round()} kcal',
                        style: AppTypography.metric(context, size: 12.5).copyWith(
                          color: scheme.primary,
                        ),
                      ),
                      _MacroMiniBadge(
                        text: 'P ${entry.proteinGrams.toStringAsFixed(1)}g',
                        color: AppColors.ember,
                      ),
                      _MacroMiniBadge(
                        text: 'C ${entry.carbsGrams.toStringAsFixed(1)}g',
                        color: AppColors.cyan,
                      ),
                      _MacroMiniBadge(
                        text: 'F ${entry.fatGrams.toStringAsFixed(1)}g',
                        color: AppColors.gold,
                      ),
                      if (entry.fiberGrams != null && entry.fiberGrams! > 0)
                        _MacroMiniBadge(
                          text: 'Fib ${entry.fiberGrams!.toStringAsFixed(1)}g',
                          color: AppColors.success,
                        ),
                    ],
                  ),
                  if (entry.uncertaintyNote != null &&
                      entry.uncertaintyNote!.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      entry.uncertaintyNote!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            IconButton(
              tooltip: 'Delete entry',
              icon: Icon(
                Icons.delete_outline_rounded,
                size: 18,
                color: scheme.error,
              ),
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}

class _MacroMiniBadge extends StatelessWidget {
  const _MacroMiniBadge({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.xs),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
          fontFeatures: AppTypography.tabular,
        ),
      ),
    );
  }
}
