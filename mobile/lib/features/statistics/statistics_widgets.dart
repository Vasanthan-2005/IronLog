import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/theme/app_typography.dart';
import 'package:ironlog/core/utils/training_text.dart';
import 'package:ironlog/core/widgets/app_widgets.dart';
import 'package:ironlog/domain/entities/analytics_models.dart';
import 'package:ironlog/domain/services/training_statistics.dart';

// Parts that the overview and the reports are made of.

/// A chart with its number in words: of the whole period, or of what was tapped.
class StatsChartCard extends StatelessWidget {
  const StatsChartCard({
    super.key,
    required this.title,
    required this.value,
    required this.caption,
    required this.chart,
    this.choice,
    this.legend = const [],
    this.footnote,
    this.footer,
  });

  final String title;
  final String value;
  final String caption;
  final Widget chart;
  final Widget? choice;
  final List<Widget> legend;
  final String? footnote;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: theme.textTheme.titleMedium),
          if (choice != null) ...[const SizedBox(height: AppSpacing.sm), choice!],
          const SizedBox(height: AppSpacing.sm),
          Text(value, style: AppTypography.metric(context)),
          Text(caption, style: theme.textTheme.bodySmall),
          if (legend.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Wrap(spacing: AppSpacing.md, runSpacing: 4, children: legend),
          ],
          const SizedBox(height: AppSpacing.md),
          chart,
          if (footnote != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(footnote!, style: theme.textTheme.bodySmall),
          ],
          ?footer,
        ],
      ),
    );
  }
}

class StatsLegendItem extends StatelessWidget {
  const StatsLegendItem({super.key, required this.color, required this.label, required this.value});

  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MergeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
          ),
          const SizedBox(width: 6),
          Text(label, style: theme.textTheme.bodySmall),
          const SizedBox(width: 4),
          Text(value, style: theme.textTheme.bodySmall!.copyWith(color: theme.colorScheme.onSurface, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

/// Explains the two bars of a [MuscleShareRow].
class MuscleShareLegend extends StatelessWidget {
  const MuscleShareLegend({super.key});

  @override
  Widget build(BuildContext context) {
    Widget entry(Color color, double height, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 16,
          height: height,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppRadius.pill)),
        ),
        const SizedBox(width: 6),
        Text(text, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
    return Wrap(
      spacing: AppSpacing.md,
      children: [entry(AppColors.gym, 6, 'This period'), entry(AppColors.rest, 3, 'Period before')],
    );
  }
}

/// A muscle with how much of the training went to it.
class MuscleShareRow extends StatelessWidget {
  const MuscleShareRow({
    super.key,
    required this.name,
    required this.amount,
    required this.share,
    required this.most,
    this.before,
  });

  final String name;
  final String amount;

  /// The share in the period before.
  final double? before;

  /// 0 to 1.
  final double share;

  /// The share of the most trained muscle, whose bar is full.
  final double most;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final percent = share * 100;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(child: Text(name, style: theme.textTheme.titleSmall)),
                Text(amount, style: theme.textTheme.bodySmall),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 46),
                  child: Text(
                    percent > 0 && percent < 1 ? '<1%' : '${percent.round()}%',
                    textAlign: TextAlign.end,
                    style: AppTypography.metric(context, size: 14),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            MeterBar(value: most == 0 ? 0 : share / most, color: AppColors.gym, height: 6),
            if (before case final before?) ...[
              const SizedBox(height: 2),
              Semantics(
                label: '${(before * 100).round()} percent in the period before',
                child: MeterBar(value: most == 0 ? 0 : before / most, color: AppColors.rest, height: 3),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Personal records, each the way to its exercise.
class RecordRows extends StatelessWidget {
  const RecordRows({super.key, required this.records, required this.units});

  final List<RecentPersonalRecord> records;
  final TrainingUnits units;

  /// The day on which it was set.
  static DateTime dayOfRecord(RecentPersonalRecord r) =>
      dayOf(DateTime.fromMillisecondsSinceEpoch(r.achievedAtMs, isUtc: true).toLocal());

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        for (final (i, r) in records.indexed) ...[
          if (i > 0) const Divider(),
          InkWell(
            onTap: () => unawaited(context.push('/exercises/${r.exerciseId}')),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs + 2),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(r.exerciseName, style: theme.textTheme.titleSmall),
                        Text(
                          '${r.recordType.label} · ${formatDay(dayOfRecord(r))}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    recordText(r.recordType, r.valuePrimary, units),
                    style: AppTypography.metric(context, size: 16),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
