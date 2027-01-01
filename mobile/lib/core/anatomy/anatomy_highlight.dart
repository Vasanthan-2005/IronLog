import 'package:flutter/material.dart';
import 'package:ironlog/core/anatomy/anatomy_catalog.dart';
import 'package:ironlog/core/anatomy/anatomy_figure.dart';
import 'package:ironlog/core/anatomy/anatomy_theme_palette.dart';

/// Decides which muscles are coloured and how strongly.
///
/// The 2D map, the 3D body and the moving athletes of the exercises all use
/// this class, so a muscle has the same colour everywhere. With a [profile] every
/// muscle gets the colour of what was done for it. Without one, only muscle
/// groups are known, and each group is coloured evenly.
@immutable
class AnatomyHighlight {
  const AnatomyHighlight._({required this.groupScores, required this.subScores});

  /// Strength of a supporting muscle group when only the groups are known.
  static const double supportingScore = 0.4;

  /// Below this a muscle counts as not trained.
  static const double inactiveBelow = 0.02;

  factory AnatomyHighlight.resolve({
    String? primaryMuscleSlug,
    List<String> secondaryMuscleSlugs = const [],
    Map<String, double> muscleIntensity = const {},
    WorkoutAnatomyProfile? profile,
    Map<String, double> subMuscleIntensities = const {},
  }) {
    final groups = <String, double>{};
    final subs = <String, double>{};
    void raise(Map<String, double> scores, String key, double value) {
      final score = value.clamp(0.0, 1.0);
      if (score > inactiveBelow && score > (scores[key] ?? 0)) scores[key] = score;
    }

    for (final scores in [profile?.subMuscleScores ?? const <String, double>{}, subMuscleIntensities]) {
      for (final e in scores.entries) {
        final spec = AnatomyCatalog.subMuscleByKey[e.key];
        if (spec == null) continue;
        raise(subs, e.key, e.value);
        raise(groups, spec.parentSlug, e.value);
      }
    }
    if (subs.isEmpty) {
      muscleIntensity.forEach((slug, value) => raise(groups, AnatomyCatalog.normalizeParentSlug(slug), value));
      if (primaryMuscleSlug != null && primaryMuscleSlug.trim().isNotEmpty) {
        raise(groups, AnatomyCatalog.normalizeParentSlug(primaryMuscleSlug), AnatomyCatalog.previewScore);
        for (final slug in secondaryMuscleSlugs) {
          raise(groups, AnatomyCatalog.normalizeParentSlug(slug), supportingScore);
        }
      }
      for (final e in groups.entries) {
        for (final spec in AnatomyCatalog.subMusclesForParent(e.key)) {
          raise(subs, spec.subKey, e.value);
        }
      }
    }
    return AnatomyHighlight._(groupScores: Map.unmodifiable(groups), subScores: Map.unmodifiable(subs));
  }

  /// Strength per muscle group (0..1): that of its hardest working part.
  final Map<String, double> groupScores;

  /// Strength per single muscle (0..1), as painted on the bodies.
  final Map<String, double> subScores;

  /// Translucent colour of a muscle group, or null when it is not trained.
  Color? groupColor(String slug, AnatomyThemePalette palette) => palette.overlayColorForScore(groupScores[slug] ?? 0);

  /// Translucent colour of a single muscle, or null when it is not trained.
  Color? subColor(String subKey, AnatomyThemePalette palette) => palette.overlayColorForScore(subScores[subKey] ?? 0);

  /// The colour of every trained muscle of the 2D figures.
  Map<String, Color> figureColors(AnatomyThemePalette palette) => {
    for (final muscle in AnatomyFigure.muscles) muscle: ?subColor(muscle, palette),
  };
}
