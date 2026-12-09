import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/nutrition_models.dart';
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
      body: SafeArea(
        child: summaryAsync.when(
          loading: () => const AppLoadingIndicator(),
          error: (err, _) => AppErrorView(
            message: err.toString(),
            onRetry: () =>
                ref.invalidate(dailyNutritionSummaryProvider(_dateKey)),
          ),
          data: (summary) {
            final targets = summary.targets;
            final remainingCal =
                targets.caloriesKcal - summary.totalCaloriesKcal.round();

            return ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                // Date Navigation Bar
                AppCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Previous Day',
                        icon: const Icon(Icons.chevron_left_rounded),
                        onPressed: () => setState(() {
                          _selectedDate = _selectedDate.subtract(
                            const Duration(days: 1),
                          );
                        }),
                      ),
                      Expanded(
                        child: InkWell(
                          onTap: _pickDate,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.calendar_today_outlined,
                                  size: 15,
                                  color: scheme.primary,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  _isToday
                                      ? 'Today · ${DateFormat.MMMd().format(_selectedDate)}'
                                      : DateFormat.yMMMEd().format(
                                          _selectedDate,
                                        ),
                                  style: theme.textTheme.titleSmall,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Next Day',
                        icon: const Icon(Icons.chevron_right_rounded),
                        onPressed: _isToday
                            ? null
                            : () {
                                final next = DateTime(
                                  _selectedDate.year,
                                  _selectedDate.month,
                                  _selectedDate.day + 1,
                                );
                                final today = _todayLocal;
                                setState(() {
                                  _selectedDate =
                                      next.isAfter(today) ? today : next;
                                });
                              },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Daily Calorie & Macro Progress Hero Card
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        scheme.primary.withValues(alpha: 0.14),
                        scheme.surface,
                      ],
                    ),
                    border: Border.all(
                      color: scheme.primary.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'DAILY CALORIES',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.primary,
                                    letterSpacing: 0.8,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                RichText(
                                  text: TextSpan(
                                    children: [
                                      TextSpan(
                                        text:
                                            '${summary.totalCaloriesKcal.round()}',
                                        style: AppTypography.metric(
                                          context,
                                          size: 28,
                                        ),
                                      ),
                                      TextSpan(
                                        text: ' / ${targets.caloriesKcal} kcal',
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              color: scheme.onSurfaceVariant,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: (remainingCal >= 0
                                      ? AppColors.success
                                      : AppColors.warning)
                                  .withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                            ),
                            child: Text(
                              remainingCal >= 0
                                  ? '$remainingCal kcal left'
                                  : '${remainingCal.abs()} kcal over',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: remainingCal >= 0
                                    ? AppColors.success
                                    : AppColors.warning,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        child: LinearProgressIndicator(
                          value: summary.caloriesProgress.clamp(0.0, 1.0),
                          minHeight: 8,
                          backgroundColor: scheme.surfaceContainerHighest,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Macro & Fiber Progress Bars
                      _MacroProgressRow(
                        label: 'Protein',
                        consumed: summary.totalProteinGrams,
                        target: targets.proteinGrams,
                        color: AppColors.ember,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      _MacroProgressRow(
                        label: 'Carbs',
                        consumed: summary.totalCarbsGrams,
                        target: targets.carbsGrams,
                        color: AppColors.cyan,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      _MacroProgressRow(
                        label: 'Fat',
                        consumed: summary.totalFatGrams,
                        target: targets.fatGrams,
                        color: AppColors.gold,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      _MacroProgressRow(
                        label: 'Fiber',
                        consumed: summary.totalFiberGrams,
                        target: targets.fiberGrams,
                        color: AppColors.success,
                      ),

                      if (summary.estimatedEntryCount > 0) ...[
                        const SizedBox(height: AppSpacing.sm),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xs,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.warning.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.info_outline_rounded,
                                size: 15,
                                color: AppColors.warning,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Includes ${summary.estimatedEntryCount} AI-estimated item(s). Tap any item to refine.',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: AppColors.warning,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Primary Entry Actions: Offline Manual + Online AI Scan
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        label: 'Add Food',
                        icon: Icons.add_rounded,
                        onPressed: () => showAddEditFoodEntrySheet(
                          context,
                          dateKey: _dateKey,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: AppButton(
                        label: 'Scan Photo (AI)',
                        icon: Icons.camera_alt_outlined,
                        variant: AppButtonVariant.tonal,
                        onPressed: () => context.push(
                          '/nutrition/scan',
                          extra: {'dateKey': _dateKey},
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                // Unified Daily Food Log (no fixed meal compartments)
                AppSectionHeader(
                  title: _isToday
                      ? "Today's Foods (${summary.entries.length})"
                      : 'Daily Food Log (${summary.entries.length})',
                  subtitle: 'Every item logged for this day contributes to totals above',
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
                          'Tap Add Food for offline South Indian, Tamil, veg, fruit & fitness foods or scan a meal photo.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  )
                else
                  AppCard(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    child: Column(
                      children: [
                        for (var i = 0; i < summary.entries.length; i++) ...[
                          if (i > 0) const Divider(height: AppSpacing.xs),
                          _FoodEntryTile(
                            entry: summary.entries[i],
                            onTap: () => showAddEditFoodEntrySheet(
                              context,
                              dateKey: _dateKey,
                              existingEntry: summary.entries[i],
                            ),
                            onDelete: () => ref
                                .read(nutritionRepositoryProvider)
                                .deleteFoodEntry(summary.entries[i].id),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MacroProgressRow extends StatelessWidget {
  const _MacroProgressRow({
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
    final pct = target <= 0 ? 0.0 : (consumed / target).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: theme.textTheme.labelMedium),
            Text(
              '${consumed.toStringAsFixed(1)} / ${target.round()} g',
              style: AppTypography.metric(context, size: 13),
            ),
          ],
        ),
        const SizedBox(height: 3),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: LinearProgressIndicator(
            value: pct,
            minHeight: 6,
            color: color,
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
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
    final qtyText = entry.quantity == entry.quantity.roundToDouble()
        ? entry.quantity.toInt().toString()
        : entry.quantity.toStringAsFixed(1);
    final fiberPart = entry.fiberGrams != null
        ? ' · Fib ${entry.fiberGrams!.toStringAsFixed(1)}g'
        : '';

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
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
                  const SizedBox(height: 2),
                  Text(
                    '$qtyText ${entry.unit.shortLabel} · ${entry.caloriesKcal.round()} kcal · P ${entry.proteinGrams.toStringAsFixed(1)}g · C ${entry.carbsGrams.toStringAsFixed(1)}g · F ${entry.fatGrams.toStringAsFixed(1)}g$fiberPart',
                    style: theme.textTheme.bodySmall,
                  ),
                  if (entry.uncertaintyNote != null &&
                      entry.uncertaintyNote!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      entry.uncertaintyNote!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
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
