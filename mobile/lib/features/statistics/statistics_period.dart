import 'package:flutter/material.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/training_text.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/domain/services/training_statistics.dart';

/// What the statistics are about: the days, and maybe only one muscle or kind of equipment.
@immutable
class StatisticsScope {
  const StatisticsScope({
    this.range = StatsRange.quarter,
    this.back = 0,
    this.custom,
    this.muscleId,
    this.equipment,
  });

  final StatsRange range;

  /// How many periods before the current one.
  final int back;
  final DateTimeRange? custom;
  final String? muscleId;
  final EquipmentType? equipment;

  bool get hasFilter => muscleId != null || equipment != null;

  StatisticsScope withRange(StatsRange range, {int back = 0, DateTimeRange? custom}) => StatisticsScope(
    range: range,
    back: back,
    custom: custom ?? this.custom,
    muscleId: muscleId,
    equipment: equipment,
  );

  StatisticsScope withFilter({String? muscleId, EquipmentType? equipment}) => StatisticsScope(
    range: range,
    back: back,
    custom: custom,
    muscleId: muscleId,
    equipment: equipment,
  );

  StatsPeriod period({required DateTime now, required int weekStartDay, DateTime? first}) => StatsPeriod.of(
    range,
    now: now,
    weekStartDay: weekStartDay,
    back: back,
    first: first,
    customStart: custom?.start,
    customEnd: custom?.end,
  );

  /// Only what the filter lets through.
  List<TrainingSession> apply(List<TrainingSession> sessions) => hasFilter
      ? [for (final s in sessions) ?s.only(muscleId: muscleId, equipment: equipment)]
      : sessions;
}

/// The choice of the period. It stays above the statistics, so that a chart further down can be
/// seen for another time without scrolling back.
class StatisticsPeriodBar extends StatelessWidget {
  const StatisticsPeriodBar({super.key, required this.scope, required this.onChanged, this.trailing});

  final StatisticsScope scope;
  final ValueChanged<StatisticsScope> onChanged;
  final Widget? trailing;

  static Future<void> pickCustom(
    BuildContext context,
    StatisticsScope scope,
    ValueChanged<StatisticsScope> onChanged,
  ) async {
    final today = dayOf(DateTime.now());
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: today,
      initialDateRange:
          scope.custom ?? DateTimeRange(start: DateTime(today.year, today.month, today.day - 29), end: today),
    );
    if (picked != null) onChanged(scope.withRange(StatsRange.custom, custom: picked));
  }

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.7))),
    ),
    child: Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
            child: Row(
              children: [
                for (final range in StatsRange.values.skip(1)) ...[
                  if (range != StatsRange.week) const SizedBox(width: AppSpacing.xs),
                  AppChip(
                    label: range.label,
                    selected: range == scope.range,
                    onTap: () => range == StatsRange.custom
                        ? pickCustom(context, scope, onChanged)
                        : onChanged(scope.withRange(range)),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (trailing != null) ...[trailing!, const SizedBox(width: AppSpacing.xxs)],
      ],
    ),
  );
}

/// Which days these are, and the way to the ones before and after.
class StatisticsPeriodHeader extends StatelessWidget {
  const StatisticsPeriodHeader({
    super.key,
    required this.scope,
    required this.period,
    required this.now,
    required this.onChanged,
    this.compared = false,
  });

  final StatisticsScope scope;
  final StatsPeriod period;
  final DateTime now;
  final ValueChanged<StatisticsScope> onChanged;

  /// Says what the changes are measured against.
  final bool compared;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final before = compared ? period.before(now) : null;
    final dates = formatDays(period.start, period.lastDay, now: now);
    final title = periodTitle(period, now);
    final notes = [
      if (title != dates && period.range != StatsRange.month && period.range != StatsRange.year)
        period.range == StatsRange.all ? 'Since ${formatDay(period.start, now: now)}' : dates,
      if (before != null) 'Compared with ${formatDays(before.start, before.lastDay, now: now)}',
    ];
    return Row(
      children: [
        if (scope.range.canStep)
          IconButton(
            tooltip: 'Earlier',
            icon: const Icon(Icons.chevron_left_rounded),
            onPressed: () => onChanged(scope.withRange(scope.range, back: scope.back + 1)),
          ),
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            onTap: scope.range == StatsRange.custom
                ? () => StatisticsPeriodBar.pickCustom(context, scope, onChanged)
                : scope.back > 0
                ? () => onChanged(scope.withRange(scope.range))
                : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
                  Text(title, textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
                  for (final note in notes)
                    Text(note, textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ),
        ),
        if (scope.range.canStep)
          IconButton(
            tooltip: 'Later',
            icon: const Icon(Icons.chevron_right_rounded),
            onPressed: scope.back == 0 ? null : () => onChanged(scope.withRange(scope.range, back: scope.back - 1)),
          ),
      ],
    );
  }
}

/// Lets the user limit the statistics to a muscle or a kind of equipment. Null when nothing was
/// changed.
Future<StatisticsScope?> pickStatisticsFilter(
  BuildContext context,
  StatisticsScope scope, {
  required List<MuscleGroupEntity> muscles,
  required Set<EquipmentType> equipment,
}) => AppBottomSheet.show<StatisticsScope>(
  context: context,
  title: 'Filter',
  builder: (context) {
    var muscleId = scope.muscleId;
    var chosen = scope.equipment;
    return StatefulBuilder(
      builder: (context, setState) {
        final theme = Theme.of(context);
        Widget chips(List<Widget> children) =>
            Wrap(spacing: AppSpacing.xs, runSpacing: AppSpacing.xs, children: children);
        return SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Muscle', style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.xs),
              chips([
                for (final m in muscles)
                  AppChip(
                    label: m.name,
                    selected: m.id == muscleId,
                    onTap: () => setState(() => muscleId = m.id == muscleId ? null : m.id),
                  ),
              ]),
              const SizedBox(height: AppSpacing.lg),
              Text('Equipment', style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.xs),
              chips([
                for (final e in EquipmentType.values)
                  if (equipment.contains(e) || e == chosen)
                    AppChip(
                      label: e.label,
                      selected: e == chosen,
                      onTap: () => setState(() => chosen = e == chosen ? null : e),
                    ),
              ]),
              const SizedBox(height: AppSpacing.xl),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Reset',
                      variant: AppButtonVariant.secondary,
                      onPressed: () => Navigator.of(context).pop(scope.withFilter()),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: AppButton(
                      label: 'Show',
                      onPressed: () =>
                          Navigator.of(context).pop(scope.withFilter(muscleId: muscleId, equipment: chosen)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  },
);
