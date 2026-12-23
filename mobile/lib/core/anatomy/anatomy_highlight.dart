import 'package:flutter/material.dart';
import 'package:ironlog/core/anatomy/anatomy_catalog.dart';
import 'package:ironlog/core/anatomy/anatomy_theme_palette.dart';

/// Decides which muscles are coloured and how strongly.
///
/// The 2D map and the 3D body both use this class, so a muscle group always has
/// the same colour in both. The 3D body is more detailed: the hardest working
/// part of a group has exactly the colour of the group in the 2D map, and the
/// other parts of that group are lighter according to their own share.
@immutable
class AnatomyHighlight {
  const AnatomyHighlight._({
    required this.groupScores,
    required this.subScores,
    required this.supportingGroups,
  });

  /// Strength of a supporting muscle group when a single exercise is shown.
  static const double supportingScore = 0.45;

  /// Below this a muscle counts as not trained.
  static const double inactiveBelow = 0.01;

  factory AnatomyHighlight.resolve({
    String? primaryMuscleSlug,
    List<String> secondaryMuscleSlugs = const [],
    Map<String, double> muscleIntensity = const {},
    WorkoutAnatomyProfile? profile,
    Map<String, double> subMuscleIntensities = const {},
  }) {
    final groups = <String, double>{};
    void raise(String slug, double value) {
      final score = value.clamp(0.0, 1.0);
      if (score > (groups[slug] ?? 0.0)) groups[slug] = score;
    }

    // What is known about the single parts of each group.
    final parts = <String, double>{
      ...?profile?.subMuscleScores,
      ...subMuscleIntensities,
    };

    for (final e in muscleIntensity.entries) {
      raise(AnatomyCatalog.normalizeParentSlug(e.key), e.value);
    }
    for (final e in (profile?.parentScores ?? const {}).entries) {
      raise(AnatomyCatalog.normalizeParentSlug(e.key), e.value);
    }
    for (final scores in [
      profile?.subMuscleScores ?? const <String, double>{},
      subMuscleIntensities,
    ]) {
      for (final e in scores.entries) {
        final spec = AnatomyCatalog.subMuscleByKey[e.key];
        if (spec != null) raise(spec.parentSlug, e.value);
      }
    }

    final supporting = <String>{};
    if (primaryMuscleSlug != null && primaryMuscleSlug.trim().isNotEmpty) {
      final primary = AnatomyCatalog.normalizeParentSlug(primaryMuscleSlug);
      groups[primary] = 1.0;
      for (final slug in secondaryMuscleSlugs) {
        final group = AnatomyCatalog.normalizeParentSlug(slug);
        if (group == primary) continue;
        groups[group] = supportingScore;
        supporting.add(group);
      }
    }

    final subs = <String, double>{};
    for (final entry in groups.entries) {
      if (entry.value <= inactiveBelow) continue;
      final specs = AnatomyCatalog.subMusclesForParent(entry.key);
      var strongest = 0.0;
      for (final spec in specs) {
        final own = parts[spec.subKey] ?? 0.0;
        if (own > strongest) strongest = own;
      }
      for (final spec in specs) {
        // Without details about the parts, the whole group is coloured evenly.
        final share = strongest > inactiveBelow
            ? (parts[spec.subKey] ?? 0.0) / strongest
            : 1.0;
        final score = entry.value * share;
        if (score > inactiveBelow) subs[spec.subKey] = score;
      }
    }

    return AnatomyHighlight._(
      groupScores: Map.unmodifiable(groups),
      subScores: Map.unmodifiable(subs),
      supportingGroups: Set.unmodifiable(supporting),
    );
  }

  /// Strength per muscle group (0..1), as painted in the 2D map.
  final Map<String, double> groupScores;

  /// Strength per single muscle (0..1), as painted on the 3D body.
  final Map<String, double> subScores;

  /// Groups that only support the shown exercise; they get a lighter colour.
  final Set<String> supportingGroups;

  /// Translucent colour of a muscle group, or null when it is not trained.
  Color? groupColor(String slug, AnatomyThemePalette palette) {
    return palette.overlayColorForScore(
      groupScores[slug] ?? 0.0,
      isSecondary: supportingGroups.contains(slug),
    );
  }

  /// Translucent colour of a single muscle, or null when it is not trained.
  Color? subColor(String subKey, AnatomyThemePalette palette) {
    return palette.overlayColorForScore(
      subScores[subKey] ?? 0.0,
      isSecondary: supportingGroups.contains(
        AnatomyCatalog.subMuscleByKey[subKey]?.parentSlug,
      ),
    );
  }
}
