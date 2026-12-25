import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:ironlog/core/anatomy/anatomy_catalog.dart';
import 'package:ironlog/core/anatomy/anatomy_theme_palette.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

/// Said wherever the colours of the muscles are explained.
const String muscleEstimateNote =
    'Estimated from your logged sets, repetitions and weights. Not a measurement of muscle activity.';

/// What is known about one muscle: how much it was trained, by which exercises and why.
class MuscleActivationPanel extends StatelessWidget {
  const MuscleActivationPanel({
    super.key,
    required this.subKey,
    required this.score,
    this.profile,
    this.periodLabel,
    this.weightUnit = WeightUnit.kg,
    this.isOnMap = false,
    this.onClose,
  });

  final String subKey;

  /// 0 to 1, as coloured on the body.
  final double score;
  final WorkoutAnatomyProfile? profile;

  /// The days or the workout that the numbers belong to, such as "This week".
  final String? periodLabel;
  final WeightUnit weightUnit;

  /// Shown with the 2D map, not with the 3D body.
  final bool isOnMap;
  final VoidCallback? onClose;

  /// Exercises that only touch a muscle are left out of the list, unless there are no others.
  static const double _listed = 0.2;
  static const int _most = 4;

  @override
  Widget build(BuildContext context) {
    final spec = AnatomyCatalog.subMuscleByKey[subKey];
    if (spec == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall;
    final all = profile?.contributionsBySubKey[subKey] ?? const <AnatomyExerciseContribution>[];
    final main = all.where((c) => c.weight >= _listed).toList();
    final exercises = main.isEmpty ? all : main;
    final hardSets = profile?.hardSetsBySubKey[subKey] ?? 0;
    final weeks = profile?.weeks;
    final last = exercises.map((c) => c.lastPerformedMs).nonNulls.fold(0, (a, b) => a > b ? a : b);
    final sets = exercises.fold(0, (sum, c) => sum + c.sets);
    final volume = exercises.fold(0, (sum, c) => sum + c.volumeGramReps);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.sm, AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(spec.displayName, style: theme.textTheme.titleMedium)),
                if (onClose != null)
                  IconButton(
                    onPressed: onClose,
                    icon: const Icon(Icons.close_rounded, size: 20),
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Clear selection',
                  ),
              ],
            ),
            Row(
              children: [
                MuscleLevelDot(score: score, isOnMap: isOnMap),
                const SizedBox(width: 6),
                Text(AnatomyActivationTier.fromScore(score).label, style: theme.textTheme.titleSmall),
                if (periodLabel != null) ...[
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text('· $periodLabel', style: muted, overflow: TextOverflow.ellipsis),
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            if (exercises.isEmpty)
              Text(
                score > 0 ? 'This exercise trains this muscle.' : 'Nothing you logged in this time trains this muscle.',
                style: theme.textTheme.bodyMedium,
              )
            else ...[
              _Figures([
                _Figure('Sets', '$sets'),
                if (volume > 0) _Figure('Volume', _volume(volume)),
                _Figure(
                  weeks != null && weeks > 1.5 ? 'Hard sets a week' : 'Hard sets',
                  _count(weeks != null && weeks > 1.5 ? hardSets / weeks : hardSets),
                ),
                if (last > 0)
                  _Figure('Last trained', DateFormat.MMMd().format(DateTime.fromMillisecondsSinceEpoch(last))),
              ]),
              const SizedBox(height: AppSpacing.sm),
              for (final c in exercises.take(_most))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            text: c.exerciseName,
                            children: [
                              if (c.role == MuscleInvolvementRole.secondary)
                                TextSpan(text: '  supporting', style: muted),
                            ],
                          ),
                          style: theme.textTheme.bodyMedium,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        [
                          '${c.sets} ${c.sets == 1 ? 'set' : 'sets'}',
                          if (c.volumeGramReps > 0) _volume(c.volumeGramReps),
                        ].join(' · '),
                        style: muted,
                      ),
                    ],
                  ),
                ),
              if (exercises.length > _most)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text('and ${exercises.length - _most} more', style: muted),
                ),
              const SizedBox(height: AppSpacing.sm),
              Text(AnatomyCatalog.reasonFor(subKey, exercises), style: theme.textTheme.bodyMedium),
              const SizedBox(height: AppSpacing.xs),
              Text(muscleEstimateNote, style: muted),
            ],
          ],
        ),
      ),
    );
  }

  String _count(double sets) => NumberFormat('0.#').format(sets);

  String _volume(int gramReps) {
    final kg = gramReps / 1000;
    final value = weightUnit == WeightUnit.kg ? kg : kg * 2.20462;
    return '${NumberFormat.decimalPattern().format(value.round())} ${weightUnit.label}';
  }
}

/// Up to four numbers next to each other; two in a row where the text is large.
class _Figures extends StatelessWidget {
  const _Figures(this.figures);

  final List<_Figure> figures;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final column = MediaQuery.textScalerOf(context).scale(76);
      final fits = constraints.maxWidth >= column * figures.length;
      return Wrap(
        runSpacing: AppSpacing.xs,
        children: [
          for (final f in figures)
            SizedBox(width: (constraints.maxWidth / (fits ? figures.length : 2)).floorToDouble(), child: f),
        ],
      );
    },
  );
}

class _Figure extends StatelessWidget {
  const _Figure(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: theme.textTheme.titleMedium),
          ),
          Text(label, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

/// A dot in the colour that the muscle has on the body.
class MuscleLevelDot extends StatelessWidget {
  const MuscleLevelDot({super.key, required this.score, this.size = 10, this.isOnMap = false});

  final double score;
  final double size;

  /// Not trained muscles are gray on the 2D map and white on the 3D body.
  final bool isOnMap;

  @override
  Widget build(BuildContext context) {
    final palette = AnatomyThemePalette.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: isOnMap ? palette.mapColorForScore(score) : palette.colorForScore(score),
        shape: BoxShape.circle,
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant, width: 0.5),
      ),
    );
  }
}

/// The steps from not trained to very high, with the colours used on the body.
class MuscleLevelLegend extends StatelessWidget {
  const MuscleLevelLegend({super.key, this.isOnMap = false});

  final bool isOnMap;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 9,
    runSpacing: 4,
    alignment: WrapAlignment.center,
    children: [
      for (final step in AnatomyActivationTier.values)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            MuscleLevelDot(score: step.typicalScore, size: 9, isOnMap: isOnMap),
            const SizedBox(width: 4),
            Text(step.label, style: Theme.of(context).textTheme.bodySmall!.copyWith(fontSize: 11)),
          ],
        ),
    ],
  );
}
