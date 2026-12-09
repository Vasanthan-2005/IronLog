import 'dart:math' as math;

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
            return LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 840;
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
                                    _CalorieAndMacroOverviewCard(
                                      summary: summary,
                                    ),
                                    const SizedBox(height: AppSpacing.md),
                                    _MealWiseSummaryCard(
                                      summary: summary,
                                      onTapMeal: (meal) =>
                                          _openEnterFood(meal: meal),
                                    ),
                                    const SizedBox(height: AppSpacing.md),
                                    _CollapsibleMicronutrientsCard(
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
                                child: _DailyFoodLogSection(
                                  dateKey: _dateKey,
                                  isToday: _isToday,
                                  summary: summary,
                                  onEditEntry: (entry) =>
                                      _openEnterFood(existingEntry: entry),
                                  onDeleteEntry: (id) => ref
                                      .read(nutritionRepositoryProvider)
                                      .deleteFoodEntry(id),
                                ),
                              ),
                            ],
                          )
                        else ...[
                          _CalorieAndMacroOverviewCard(summary: summary),
                          const SizedBox(height: AppSpacing.md),
                          _MealWiseSummaryCard(
                            summary: summary,
                            onTapMeal: (meal) => _openEnterFood(meal: meal),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          _CollapsibleMicronutrientsCard(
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
                            summary: summary,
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

class _CalorieAndMacroOverviewCard extends StatelessWidget {
  const _CalorieAndMacroOverviewCard({required this.summary});

  final DailyNutritionSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final targets = summary.targets;
    final consumedCal = summary.totalCaloriesKcal.round();
    final targetCal = targets.caloriesKcal;
    final remainingCal = targetCal - consumedCal;
    final isOver = remainingCal < 0;
    final calFraction = summary.caloriesProgress.clamp(0.0, 1.0);
    final calPct = targetCal <= 0
        ? 0
        : ((consumedCal * 100) / targetCal).round().clamp(0, 999);

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Clean Radial Calorie Ring
              SizedBox(
                width: 88,
                height: 88,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 82,
                      height: 82,
                      child: CircularProgressIndicator(
                        value: calFraction,
                        strokeWidth: 8,
                        strokeCap: StrokeCap.round,
                        color: isOver ? AppColors.warning : scheme.primary,
                        backgroundColor: scheme.surfaceContainerHighest,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$calPct%',
                          style: AppTypography.metric(context, size: 17).copyWith(
                            color: isOver ? AppColors.warning : scheme.primary,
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
                    Text(
                      'DAILY CALORIES',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.primary,
                        letterSpacing: 0.9,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: _CalorieKpiColumn(
                            label: 'Consumed',
                            value: '$consumedCal',
                            unit: 'kcal',
                            valueColor: scheme.onSurface,
                          ),
                        ),
                        Expanded(
                          child: _CalorieKpiColumn(
                            label: 'Target',
                            value: '$targetCal',
                            unit: 'kcal',
                            valueColor: scheme.onSurfaceVariant,
                          ),
                        ),
                        Expanded(
                          child: _CalorieKpiColumn(
                            label: isOver ? 'Over' : 'Remaining',
                            value: '${remainingCal.abs()}',
                            unit: 'kcal',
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
          const SizedBox(height: AppSpacing.md),
          const Divider(height: 1),
          const SizedBox(height: AppSpacing.md),

          // Three Primary Macronutrients (Protein, Carbs, Fat) with clear Remaining
          _MacroProgressRow(
            label: 'Protein',
            consumed: summary.totalProteinGrams,
            target: targets.proteinGrams,
            color: AppColors.ember,
            icon: Icons.egg_alt_outlined,
          ),
          const SizedBox(height: AppSpacing.sm),
          _MacroProgressRow(
            label: 'Carbs',
            consumed: summary.totalCarbsGrams,
            target: targets.carbsGrams,
            color: AppColors.cyan,
            icon: Icons.grain_rounded,
          ),
          const SizedBox(height: AppSpacing.sm),
          _MacroProgressRow(
            label: 'Fat',
            consumed: summary.totalFatGrams,
            target: targets.fatGrams,
            color: AppColors.gold,
            icon: Icons.water_drop_outlined,
          ),
        ],
      ),
    );
  }
}

class _CalorieKpiColumn extends StatelessWidget {
  const _CalorieKpiColumn({
    required this.label,
    required this.value,
    required this.unit,
    required this.valueColor,
  });

  final String label;
  final String value;
  final String unit;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.metric(context, size: 17).copyWith(
            color: valueColor,
          ),
        ),
        Text(
          unit,
          style: theme.textTheme.labelSmall?.copyWith(
            fontSize: 10,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _MacroProgressRow extends StatelessWidget {
  const _MacroProgressRow({
    required this.label,
    required this.consumed,
    required this.target,
    required this.color,
    required this.icon,
  });

  final String label;
  final double consumed;
  final double target;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final pct = target <= 0 ? 0.0 : (consumed / target).clamp(0.0, 1.0);
    final diff = target - consumed;
    final isOver = diff < -0.05;
    final remLabel = target <= 0
        ? '${consumed.toStringAsFixed(1)} g'
        : isOver
        ? '+${diff.abs().toStringAsFixed(1)} g over'
        : '${diff.abs().toStringAsFixed(1)} g left';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 6),
            Expanded(
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 2,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.titleSmall?.copyWith(fontSize: 13.5),
                  ),
                  Text(
                    '${consumed.toStringAsFixed(1)} / ${target.round()} g · $remLabel',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: isOver
                          ? AppColors.warning
                          : scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                      fontFeatures: AppTypography.tabular,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: LinearProgressIndicator(
            value: pct,
            minHeight: 7,
            color: isOver ? AppColors.warning : color,
            backgroundColor: scheme.surfaceContainerHighest,
          ),
        ),
      ],
    );
  }
}

class _MealWiseSummaryCard extends StatelessWidget {
  const _MealWiseSummaryCard({
    required this.summary,
    required this.onTapMeal,
  });

  final DailyNutritionSummary summary;
  final ValueChanged<MealCategory> onTapMeal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const meals = MealCategory.values;

    Widget buildMealTile(MealCategory meal) {
      final items = summary.entriesByMeal[meal] ?? const <FoodEntryEntity>[];
      final kcal = items.fold<double>(0, (s, e) => s + e.caloriesKcal);
      final prot = items.fold<double>(0, (s, e) => s + e.proteinGrams);
      return Expanded(
        child: InkWell(
          onTap: () => onTapMeal(meal),
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: items.isEmpty
                    ? scheme.outline.withValues(alpha: 0.5)
                    : scheme.primary.withValues(alpha: 0.35),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        meal.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    Text(
                      '${kcal.round()}',
                      style: AppTypography.metric(context, size: 13).copyWith(
                        color: items.isEmpty
                            ? scheme.onSurfaceVariant
                            : scheme.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  items.isEmpty
                      ? '+ Tap to add'
                      : '${items.length} item${items.length == 1 ? '' : 's'} · P ${prot.toStringAsFixed(0)}g',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: AppSpacing.xs),
            child: Text(
              'Meal-Wise Summary',
              style: theme.textTheme.titleSmall,
            ),
          ),
          Row(
            children: [
              buildMealTile(meals[0]),
              const SizedBox(width: AppSpacing.xs),
              buildMealTile(meals[1]),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              buildMealTile(meals[2]),
              const SizedBox(width: AppSpacing.xs),
              buildMealTile(meals[3]),
            ],
          ),
        ],
      ),
    );
  }
}

class _CollapsibleMicronutrientsCard extends StatelessWidget {
  const _CollapsibleMicronutrientsCard({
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
                          'Fiber ${summary.totalFiberGrams.toStringAsFixed(1)} / ${targets.fiberGrams.round()} g · Net carbs ${netCarbs.toStringAsFixed(1)} g',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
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
                  const Divider(height: 16),
                  _MacroProgressRow(
                    label: 'Dietary Fiber',
                    consumed: summary.totalFiberGrams,
                    target: targets.fiberGrams,
                    color: AppColors.success,
                    icon: Icons.spa_outlined,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Calorie Share by Macro',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    child: SizedBox(
                      height: 10,
                      child: hasAnyMacros
                          ? Row(
                              children: [
                                if (pKcal > 0)
                                  Expanded(
                                    flex: math.max(1, pKcal.round()),
                                    child: Container(color: AppColors.ember),
                                  ),
                                if (cKcal > 0)
                                  Expanded(
                                    flex: math.max(1, cKcal.round()),
                                    child: Container(color: AppColors.cyan),
                                  ),
                                if (fKcal > 0)
                                  Expanded(
                                    flex: math.max(1, fKcal.round()),
                                    child: Container(color: AppColors.gold),
                                  ),
                              ],
                            )
                          : Container(color: scheme.surfaceContainerHighest),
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
                    spacing: AppSpacing.sm,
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
                          'Atwater Check: ${(pKcal + cKcal + fKcal).round()} kcal',
                        ),
                      ),
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        avatar: const Icon(Icons.tune_rounded, size: 15),
                        label: const Text('Adjust Daily Targets'),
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
    required this.summary,
    required this.onEditEntry,
    required this.onDeleteEntry,
  });

  final String dateKey;
  final bool isToday;
  final DailyNutritionSummary summary;
  final ValueChanged<FoodEntryEntity> onEditEntry;
  final ValueChanged<String> onDeleteEntry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppSectionHeader(
          title: isToday
              ? "Today's Foods (${summary.entries.length})"
              : 'Daily Food Log (${summary.entries.length})',
          subtitle: 'Tap any food to edit weight, quantity, or macros',
        ),
        const SizedBox(height: AppSpacing.xs),
        if (summary.entries.isEmpty)
          AppCard(
            child: Column(
              children: [
                Icon(
                  Icons.restaurant_menu_outlined,
                  size: 36,
                  color: scheme.primary.withValues(alpha: 0.75),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'No foods logged yet for this day',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  'Tap + Enter Food below to search Indian & fitness foods, log manually, or scan a meal photo.',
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
                for (var i = 0; i < summary.entries.length; i++) ...[
                  if (i > 0) const Divider(height: AppSpacing.xs),
                  _FoodEntryTile(
                    entry: summary.entries[i],
                    onTap: () => onEditEntry(summary.entries[i]),
                    onDelete: () => onDeleteEntry(summary.entries[i].id),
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
              icon: const Icon(Icons.delete_outline_rounded, size: 18),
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
