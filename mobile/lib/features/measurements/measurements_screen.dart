import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/providers/today_provider.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/utils/training_text.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/measurement_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/features/measurements/body_metric.dart';
import 'package:ironlog/features/measurements/measurement_form.dart';
import 'package:ironlog/features/statistics/statistics_widgets.dart';

class MeasurementsScreen extends ConsumerWidget {
  const MeasurementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(bodyMeasurementsProvider);
    final units = ref.watch(
      userSettingsProvider.select(
        (settings) => (
          settings.value?.weightUnit ?? WeightUnit.kg,
          settings.value?.measurementUnit ?? BodyMeasurementUnit.cm,
        ),
      ),
    );
    final bodyUnits = BodyUnits(units.$1, units.$2);
    final hasEntries = entries.value?.isNotEmpty ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Body Measurements'),
        actions: [
          IconButton(
            tooltip: 'Progress Photos',
            icon: const Icon(Icons.photo_library_outlined),
            onPressed: () => context.push('/measurements/photos'),
          ),
        ],
      ),
      floatingActionButton: hasEntries
          ? FloatingActionButton.extended(
              onPressed: () => showMeasurementForm(context, units: bodyUnits),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Log Entry'),
            )
          : null,
      body: SafeArea(
        child: AsyncContent(
          value: entries,
          onRetry: () => ref.invalidate(bodyMeasurementsProvider),
          builder: (context, entries) => entries.isEmpty
              ? AppEmptyState(
                  icon: Icons.straighten_rounded,
                  title: 'No Measurements Logged',
                  message: 'Log your weight, body fat or what the measuring tape says. One of them is enough.',
                  actionLabel: 'Add Measurement',
                  onAction: () => showMeasurementForm(context, units: bodyUnits),
                )
              : _Measurements(entries: entries, units: bodyUnits),
        ),
      ),
    );
  }
}

class _Measurements extends ConsumerWidget {
  const _Measurements({required this.entries, required this.units});

  /// From the latest to the oldest.
  final List<BodyMeasurementEntity> entries;
  final BodyUnits units;

  String _summary(BodyMeasurementEntity entry) {
    final parts = [
      for (final metric in BodyMetric.values)
        if (metric.of(entry) case final value?)
          metric == BodyMetric.weight ? units.textOf(metric, value) : '${metric.label} ${units.textOf(metric, value)}',
    ];
    const shown = 3;
    return [...parts.take(shown), if (parts.length > shown) '${parts.length - shown} more'].join(' · ');
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, BodyMeasurementEntity entry) async {
    final confirmed = await AppDialog.confirm(
      context: context,
      title: 'Delete Measurement?',
      message: 'The entry of ${formatDay(entry.measuredLocal)} is removed. Your photos stay.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (confirmed) await ref.read(measurementRepositoryProvider).deleteMeasurement(entry.id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(todayProvider);
    final values = {
      for (final metric in BodyMetric.values)
        if (metric.valuesIn(entries) case final list when list.isNotEmpty) metric: list,
    };
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, 0),
          sliver: SliverList.list(
            children: [
              if (values.isNotEmpty) ...[
                _MetricChart(values: values, units: units),
                const SizedBox(height: AppSpacing.lg),
                Text('Latest Values', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xxs),
                  child: StatGrid(
                    tiles: [
                      for (final MapEntry(key: metric, value: list) in values.entries)
                        StatTile(
                          label: metric.label,
                          value: units.textOf(metric, list.last.value),
                          note: list.length < 2
                              ? formatDay(list.last.date, now: now)
                              : '${units.changeOf(metric, list[list.length - 2].value, list.last.value) ?? 'No change'}'
                                    ' since ${formatDay(list[list.length - 2].date, now: now)}',
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
              Text('History', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: AppSpacing.xs),
            ],
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, 96),
          sliver: SliverAppGroup(
            itemCount: entries.length,
            itemBuilder: (context, i) => AppRow(
              title: formatDay(entries[i].measuredLocal, now: now),
              subtitle: [
                _summary(entries[i]),
                if (entries[i].notes.isNotEmpty) entries[i].notes,
              ].where((line) => line.isNotEmpty).join('\n'),
              onTap: () => showMeasurementForm(context, units: units, entry: entries[i]),
              trailing: IconButton(
                tooltip: 'Delete',
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
                onPressed: () => _delete(context, ref, entries[i]),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// One metric over time; which one is chosen above it.
class _MetricChart extends StatefulWidget {
  const _MetricChart({required this.values, required this.units});

  final Map<BodyMetric, List<({DateTime date, int value})>> values;
  final BodyUnits units;

  @override
  State<_MetricChart> createState() => _MetricChartState();
}

class _MetricChartState extends State<_MetricChart> {
  BodyMetric? _metric;
  int? _point;

  @override
  void didUpdateWidget(_MetricChart old) {
    super.didUpdateWidget(old);
    if (widget.values != old.values) _point = null;
  }

  @override
  Widget build(BuildContext context) {
    final units = widget.units;
    final metric = widget.values.containsKey(_metric) ? _metric! : widget.values.keys.first;
    final list = widget.values[metric]!;
    final shown = (_point ?? list.length - 1).clamp(0, list.length - 1);
    final change = units.changeOf(metric, list.first.value, list[shown].value);
    return StatsChartCard(
      title: 'Progress',
      choice: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final option in widget.values.keys)
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.xs),
                child: AppChip(
                  label: option.label,
                  selected: option == metric,
                  onTap: () => setState(() {
                    _metric = option;
                    _point = null;
                  }),
                ),
              ),
          ],
        ),
      ),
      value: units.textOf(metric, list[shown].value),
      caption: [
        formatDay(list[shown].date),
        if (shown > 0) '${change ?? 'no change'} since ${formatDay(list.first.date)}',
      ].join(' · '),
      chart: TrendChart(
        points: [for (final point in list) (date: point.date, value: units.toShown(metric, point.value))],
        color: AppColors.body,
        selected: _point,
        onSelected: (i) => setState(() => _point = i),
        semantics: [
          for (final point in list) '${formatDay(point.date)}: ${units.textOf(metric, point.value)}',
        ],
      ),
    );
  }
}
