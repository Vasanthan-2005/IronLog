import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/providers/today_provider.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
import 'package:ironlog/features/nutrition/enter_food_screen.dart';
import 'package:ironlog/features/nutrition/food_parts.dart';
import 'package:ironlog/features/nutrition/nutrition_sheets.dart';

final _whole = NumberFormat.decimalPattern('en_US');

/// What was eaten on a day, and how much of the daily targets that is.
class NutritionDashboardScreen extends ConsumerStatefulWidget {
  const NutritionDashboardScreen({super.key});

  @override
  ConsumerState<NutritionDashboardScreen> createState() => _NutritionDashboardScreenState();
}

class _NutritionDashboardScreenState extends ConsumerState<NutritionDashboardScreen> {
  /// Null for today, so that the page moves on at midnight.
  DateTime? _chosenDay;

  void _choose(DateTime day) {
    final today = ref.read(todayProvider);
    setState(() => _chosenDay = day.isBefore(today) ? day : null);
  }

  Future<void> _pickDay(DateTime day) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: day,
      firstDate: DateTime(2020),
      lastDate: ref.read(todayProvider),
    );
    if (picked != null && mounted) _choose(DateTime(picked.year, picked.month, picked.day));
  }

  void _enterFood(String dateKey, {required MealSlot meal, FoodEntryEntity? entry}) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push('/nutrition/enter', extra: {'dateKey': dateKey, 'meal': meal, 'existingEntry': entry});
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => EnterFoodScreen(dateKey: dateKey, initialMeal: meal, existingEntry: entry),
      ),
    );
  }

  Future<void> _delete(FoodEntryEntity entry) async {
    final repository = ref.read(nutritionRepositoryProvider);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await repository.deleteFoodEntry(entry.id);
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('This food could not be deleted.')));
      return;
    }
    messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text('${entry.foodName} deleted'),
          persist: false,
          action: SnackBarAction(
            label: 'Undo',
            // As a new entry: the cloud has been told that the old one is gone.
            onPressed: () => repository.addFoodEntry(entry.copyWith(id: '')),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final day = _chosenDay ?? today;
    final dateKey = nutritionDateKey(day);
    final summary = ref.watch(dailyNutritionSummaryProvider(dateKey));
    final targets = summary.value?.targets;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nutrition'),
        actions: [
          IconButton(
            tooltip: 'Daily targets',
            icon: const Icon(Icons.tune_rounded),
            onPressed: targets == null
                ? null
                : () => showNutritionTargetsSheet(context, currentTargets: targets),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.md),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: AppButton(
              label: 'Add Food',
              icon: Icons.add_rounded,
              onPressed: () => _enterFood(
                dateKey,
                meal: MealSlot.forNow(summary.value?.entries ?? const [], DateTime.now()),
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: AsyncContent<DailyNutritionSummary>(
          value: summary,
          errorMessage: 'Your foods could not be loaded.',
          onRetry: () => ref.invalidate(dailyNutritionSummaryProvider(dateKey)),
          builder: (context, summary) => Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.lg),
                children: [
                  _DayBar(
                    day: day,
                    isToday: day == today,
                    onBack: () => _choose(DateTime(day.year, day.month, day.day - 1)),
                    onPick: () => _pickDay(day),
                    onForward: day == today
                        ? null
                        : () => _choose(DateTime(day.year, day.month, day.day + 1)),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  _DaySummary(summary: summary),
                  for (final meal in summary.meals) ...[
                    const SizedBox(height: AppSpacing.md),
                    _Meal(
                      meal: meal,
                      entries: summary.entriesByMeal[meal] ?? const [],
                      onAdd: () => _enterFood(dateKey, meal: meal),
                      onEdit: (entry) => _enterFood(dateKey, meal: entry.mealSlot, entry: entry),
                      onDelete: _delete,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  TextButton.icon(
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Add Meal'),
                    onPressed: () => _enterFood(dateKey, meal: MealSlot(summary.meals.length + 1)),
                  ),
                  if (summary.estimatedEntryCount > 0) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'The amounts marked "estimate" were read from a photo. Tap a food to correct it.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DayBar extends StatelessWidget {
  const _DayBar({
    required this.day,
    required this.isToday,
    required this.onBack,
    required this.onPick,
    required this.onForward,
  });

  final DateTime day;
  final bool isToday;
  final VoidCallback onBack;
  final VoidCallback onPick;
  final VoidCallback? onForward;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      IconButton(
        tooltip: 'Previous day',
        icon: const Icon(Icons.chevron_left_rounded),
        onPressed: onBack,
      ),
      Expanded(
        child: TextButton(
          onPressed: onPick,
          child: Text(
            isToday ? 'Today, ${DateFormat.MMMd().format(day)}' : DateFormat.yMMMEd().format(day),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      ),
      IconButton(
        tooltip: 'Next day',
        icon: const Icon(Icons.chevron_right_rounded),
        onPressed: onForward,
      ),
    ],
  );
}

class _DaySummary extends StatelessWidget {
  const _DaySummary({required this.summary});

  final DailyNutritionSummary summary;

  /// How the energy of the day is spread, or null when nothing was eaten.
  String? get _shares {
    final protein = summary.totalProteinGrams * 4;
    final carbs = summary.totalCarbsGrams * 4;
    final fat = summary.totalFatGrams * 9;
    final total = protein + carbs + fat;
    if (total <= 0) return null;
    final proteinShare = (protein * 100 / total).round();
    final carbsShare = (carbs * 100 / total).round();
    final fatShare = (100 - proteinShare - carbsShare).clamp(0, 100);
    return 'Your calories: $proteinShare% from protein, $carbsShare% from carbs, $fatShare% from fat';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final targets = summary.targets;
    final eaten = summary.totalCaloriesKcal.round();
    final left = targets.caloriesKcal - eaten;
    final shares = _shares;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Calories', style: theme.textTheme.bodySmall),
          const SizedBox(height: AppSpacing.xxs),
          Wrap(
            spacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              Text(_whole.format(eaten), style: AppTypography.metric(context, size: 32)),
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Text(
                  targets.caloriesKcal > 0 ? 'of ${_whole.format(targets.caloriesKcal)} kcal' : 'kcal',
                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ),
            ],
          ),
          if (targets.caloriesKcal > 0) ...[
            const SizedBox(height: AppSpacing.xs),
            MeterBar(value: eaten / targets.caloriesKcal),
            const SizedBox(height: AppSpacing.xs),
            Text(
              left >= 0 ? '${_whole.format(left)} kcal left' : '${_whole.format(-left)} kcal over your target',
              style: theme.textTheme.bodyMedium,
            ),
          ],
          const Divider(height: AppSpacing.xxl),
          _Amount(label: 'Protein', eaten: summary.totalProteinGrams, target: targets.proteinGrams),
          _Amount(label: 'Carbs', eaten: summary.totalCarbsGrams, target: targets.carbsGrams),
          _Amount(label: 'Fat', eaten: summary.totalFatGrams, target: targets.fatGrams),
          _Amount(label: 'Fiber', eaten: summary.totalFiberGrams, target: targets.fiberGrams),
          if (shares != null) Text(shares, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _Amount extends StatelessWidget {
  const _Amount({required this.label, required this.eaten, required this.target});

  final String label;
  final double eaten;
  final double target;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
              Text(
                target > 0 ? '${eaten.round()} of ${target.round()} g' : '${eaten.round()} g',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontFeatures: AppTypography.tabular,
                ),
              ),
            ],
          ),
          if (target > 0) ...[
            const SizedBox(height: 6),
            MeterBar(value: eaten / target, height: 6),
          ],
        ],
      ),
    );
  }
}

class _Meal extends StatelessWidget {
  const _Meal({
    required this.meal,
    required this.entries,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
  });

  final MealSlot meal;
  final List<FoodEntryEntity> entries;
  final VoidCallback onAdd;
  final ValueChanged<FoodEntryEntity> onEdit;
  final ValueChanged<FoodEntryEntity> onDelete;

  @override
  Widget build(BuildContext context) {
    double sum(double Function(FoodEntryEntity) of) => entries.fold(0, (total, e) => total + of(e));
    return AppGroup(
      children: [
        AppRow(
          title: meal.label,
          subtitle: entries.isEmpty
              ? 'Nothing yet'
              : '${_whole.format(sum((e) => e.caloriesKcal).round())} kcal\n'
                    '${shortMacros(protein: sum((e) => e.proteinGrams), carbs: sum((e) => e.carbsGrams), fat: sum((e) => e.fatGrams))}',
          trailing: IconButton(
            tooltip: 'Add to ${meal.label}',
            icon: const Icon(Icons.add_rounded),
            onPressed: onAdd,
          ),
          onTap: onAdd,
        ),
        for (final entry in entries)
          _Food(
            key: ValueKey(entry.id),
            entry: entry,
            onTap: () => onEdit(entry),
            onDelete: () => onDelete(entry),
          ),
      ],
    );
  }
}

class _Food extends StatelessWidget {
  const _Food({super.key, required this.entry, required this.onTap, required this.onDelete});

  final FoodEntryEntity entry;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final grams = entry.estimatedGrams;
    final weighed =
        entry.unit == FoodMeasurementUnit.grams || entry.unit == FoodMeasurementUnit.ml;
    final amount = [
      '${amountText(entry.quantity)} ${entry.unit.shortLabel}',
      if (grams != null && !weighed) '(${grams.round()} g)',
    ].join(' ');
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.xxs, AppSpacing.sm),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(entry.foodName, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 2),
                  Text(
                    [
                      amount,
                      '${entry.caloriesKcal.round()} kcal',
                      if (entry.isEstimated) 'estimate',
                    ].join(' · '),
                    style: theme.textTheme.bodyMedium,
                  ),
                  Text(
                    macroText(
                      protein: entry.proteinGrams,
                      carbs: entry.carbsGrams,
                      fat: entry.fatGrams,
                    ),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Delete ${entry.foodName}',
              icon: const Icon(Icons.close_rounded),
              color: theme.colorScheme.onSurfaceVariant,
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}
