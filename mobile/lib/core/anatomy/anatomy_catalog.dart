import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:ironlog/core/anatomy/muscle_engagement.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

/// How much a muscle was trained, in words. The same four steps and colours everywhere.
enum AnatomyActivationTier {
  inactive('Not trained'),
  low('Low'),
  moderate('Moderate'),
  high('High'),
  veryHigh('Very high');

  const AnatomyActivationTier(this.label);
  final String label;

  static AnatomyActivationTier fromScore(double score) {
    if (score <= 0.02) return AnatomyActivationTier.inactive;
    if (score < 0.30) return AnatomyActivationTier.low;
    if (score < 0.60) return AnatomyActivationTier.moderate;
    if (score < 0.85) return AnatomyActivationTier.high;
    return AnatomyActivationTier.veryHigh;
  }

  /// A score in the middle of this step, for legends.
  double get typicalScore => switch (this) {
    inactive => 0,
    low => 0.18,
    moderate => 0.45,
    high => 0.73,
    veryHigh => 1,
  };
}

enum MuscleInvolvementRole {
  primary('Main muscle'),
  secondary('Supporting'),
  inactive('Not trained');

  const MuscleInvolvementRole(this.label);
  final String label;
}

@immutable
class AnatomySubMuscleSpec {
  const AnatomySubMuscleSpec({
    required this.subKey,
    required this.displayName,
    required this.shortLabel,
    required this.parentSlug,
    required this.parentName,
    required this.focusTarget,
    required this.focusDir,
  });

  final String subKey;
  final String displayName;
  final String shortLabel;
  final String parentSlug;
  final String parentName;
  final List<double> focusTarget;
  final List<double> focusDir;
}

/// An exercise of a finished workout, as the muscle map needs it.
@immutable
class AnatomyExerciseInput {
  const AnatomyExerciseInput({
    required this.exerciseId,
    required this.exerciseName,
    required this.equipment,
    required this.primaryMuscleSlug,
    this.secondaryMuscleSlugs = const [],
    required this.completedSets,
    this.totalVolumeGramReps = 0,
    this.hardSets,
    this.intensity,
    this.workoutId = '',
    this.performedAtMs,
  });

  final String exerciseId;
  final String exerciseName;
  final EquipmentType equipment;
  final String primaryMuscleSlug;
  final List<String> secondaryMuscleSlugs;
  final int completedSets;
  final int totalVolumeGramReps;

  /// Sets counted by effort. Without it every completed set counts in full.
  final double? hardSets;

  /// Average load as a part of the estimated best single lift, 0 to 1.
  final double? intensity;
  final String workoutId;
  final int? performedAtMs;
}

/// What one exercise did for one muscle.
@immutable
class AnatomyExerciseContribution {
  const AnatomyExerciseContribution({
    required this.exerciseId,
    required this.exerciseName,
    required this.role,
    required this.sets,
    required this.volumeGramReps,
    required this.weight,
    this.hardSets = 0,
    this.intensity,
    this.workouts = 1,
    this.lastPerformedMs,
  });

  final String exerciseId;
  final String exerciseName;
  final MuscleInvolvementRole role;

  /// Sets of the exercise.
  final int sets;

  /// The part of its volume that counts for this muscle.
  final int volumeGramReps;

  /// How much of a set counts for this muscle, 0 to 1.
  final double weight;

  /// Hard sets for this muscle: sets by effort, times [weight].
  final double hardSets;
  final double? intensity;
  final int workouts;
  final int? lastPerformedMs;
}

/// How much every muscle was trained in some workouts, estimated from the logged sets.
///
/// This is not a measurement of muscle activity. It counts hard sets per muscle and compares them
/// with fixed steps, so that the same training always gets the same colour.
@immutable
class WorkoutAnatomyProfile {
  const WorkoutAnatomyProfile({
    required this.subMuscleScores,
    required this.secondarySubKeys,
    required this.primarySubKeys,
    required this.contributionsBySubKey,
    required this.parentScores,
    required this.parentSetCounts,
    this.hardSetsBySubKey = const {},
    this.hardSetsByParent = const {},
    this.weeks,
  });

  static const empty = WorkoutAnatomyProfile(
    subMuscleScores: {},
    secondarySubKeys: {},
    primarySubKeys: {},
    contributionsBySubKey: {},
    parentScores: {},
    parentSetCounts: {},
  );

  /// 0 to 1, see [AnatomyActivationTier]. Muscles that were hardly trained are left out.
  final Map<String, double> subMuscleScores;
  final Set<String> secondarySubKeys;
  final Set<String> primarySubKeys;

  /// The exercises that trained a muscle, the most effective first.
  final Map<String, List<AnatomyExerciseContribution>> contributionsBySubKey;
  final Map<String, double> parentScores;
  final Map<String, int> parentSetCounts;

  /// Hard sets in the whole period.
  final Map<String, double> hardSetsBySubKey;
  final Map<String, double> hardSetsByParent;

  /// Weeks that the sets are spread over; null for a single day or workout.
  final double? weeks;

  bool get isEmpty => subMuscleScores.isEmpty;

  MuscleInvolvementRole roleForSubKey(String subKey) {
    if (primarySubKeys.contains(subKey)) return MuscleInvolvementRole.primary;
    if (secondarySubKeys.contains(subKey)) return MuscleInvolvementRole.secondary;
    return MuscleInvolvementRole.inactive;
  }
}

abstract final class AnatomyCatalog {
  /// The 26 muscles that can be selected, matching `muscle_mat_*` in the 3D models.
  /// `focusTarget` (metres) and `focusDir` tell the camera where to look at them from.
  static const List<AnatomySubMuscleSpec> subMuscles = [
    AnatomySubMuscleSpec(
      subKey: 'chest_upper',
      displayName: 'Upper Chest (Clavicular Pectoralis)',
      shortLabel: 'Upper Chest',
      parentSlug: 'chest',
      parentName: 'Chest',
      focusTarget: [0.0, 1.6, 0.04],
      focusDir: [0.0, 0.03, 1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'chest_mid',
      displayName: 'Mid Chest (Sternocostal Pectoralis)',
      shortLabel: 'Mid Chest',
      parentSlug: 'chest',
      parentName: 'Chest',
      focusTarget: [0.0, 1.55, 0.09],
      focusDir: [0.0, 0.03, 1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'chest_lower',
      displayName: 'Lower Chest (Abdominal Pectoralis)',
      shortLabel: 'Lower Chest',
      parentSlug: 'chest',
      parentName: 'Chest',
      focusTarget: [0.0, 1.45, 0.11],
      focusDir: [0.0, 0.03, 1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'anterior_deltoid',
      displayName: 'Anterior Deltoid',
      shortLabel: 'Front Delt',
      parentSlug: 'shoulders',
      parentName: 'Shoulders',
      focusTarget: [0.2, 1.58, 0.01],
      focusDir: [0.5, 0.03, 0.87],
    ),
    AnatomySubMuscleSpec(
      subKey: 'lateral_deltoid',
      displayName: 'Lateral Deltoid',
      shortLabel: 'Side Delt',
      parentSlug: 'shoulders',
      parentName: 'Shoulders',
      focusTarget: [0.25, 1.56, -0.05],
      focusDir: [1.0, 0.03, 0.15],
    ),
    AnatomySubMuscleSpec(
      subKey: 'posterior_deltoid',
      displayName: 'Posterior Deltoid',
      shortLabel: 'Rear Delt',
      parentSlug: 'shoulders',
      parentName: 'Shoulders',
      focusTarget: [0.22, 1.56, -0.1],
      focusDir: [0.5, 0.03, -0.87],
    ),
    AnatomySubMuscleSpec(
      subKey: 'biceps',
      displayName: 'Biceps Brachii',
      shortLabel: 'Biceps',
      parentSlug: 'biceps',
      parentName: 'Biceps',
      focusTarget: [0.25, 1.41, 0.0],
      focusDir: [0.15, 0.03, 1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'brachialis',
      displayName: 'Brachialis',
      shortLabel: 'Brachialis',
      parentSlug: 'biceps',
      parentName: 'Biceps',
      focusTarget: [0.29, 1.39, -0.03],
      focusDir: [0.93, 0.03, 0.37],
    ),
    AnatomySubMuscleSpec(
      subKey: 'triceps',
      displayName: 'Triceps Brachii',
      shortLabel: 'Triceps',
      parentSlug: 'triceps',
      parentName: 'Triceps',
      focusTarget: [0.24, 1.39, -0.08],
      focusDir: [0.25, 0.03, -1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'forearm_flexors',
      displayName: 'Forearm Flexors',
      shortLabel: 'Forearm Flex',
      parentSlug: 'forearms',
      parentName: 'Forearms',
      focusTarget: [0.31, 1.18, -0.02],
      focusDir: [0.1, 0.03, 1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'forearm_extensors',
      displayName: 'Forearm Extensors & Brachioradialis',
      shortLabel: 'Forearm Ext',
      parentSlug: 'forearms',
      parentName: 'Forearms',
      focusTarget: [0.35, 1.23, -0.03],
      focusDir: [0.75, 0.03, -0.66],
    ),
    AnatomySubMuscleSpec(
      subKey: 'traps_upper',
      displayName: 'Upper Trapezius',
      shortLabel: 'Upper Traps',
      parentSlug: 'back',
      parentName: 'Back',
      focusTarget: [0.0, 1.72, -0.05],
      focusDir: [0.0, 0.03, -1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'traps_mid_lower',
      displayName: 'Mid & Lower Trapezius / Rhomboids',
      shortLabel: 'Mid/Low Traps',
      parentSlug: 'back',
      parentName: 'Back',
      focusTarget: [0.0, 1.58, -0.12],
      focusDir: [0.0, 0.03, -1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'rotator_cuff',
      displayName: 'Rotator Cuff & Teres Major/Minor',
      shortLabel: 'Rotator Cuff',
      parentSlug: 'back',
      parentName: 'Back',
      focusTarget: [0.15, 1.54, -0.12],
      focusDir: [0.14, 0.03, -0.99],
    ),
    AnatomySubMuscleSpec(
      subKey: 'lats',
      displayName: 'Latissimus Dorsi',
      shortLabel: 'Lats',
      parentSlug: 'back',
      parentName: 'Back',
      focusTarget: [0.0, 1.38, -0.08],
      focusDir: [0.0, 0.03, -1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'lower_back',
      displayName: 'Lower Back (Erector Spinae)',
      shortLabel: 'Lower Back',
      parentSlug: 'back',
      parentName: 'Back',
      focusTarget: [0.0, 1.26, -0.08],
      focusDir: [0.0, 0.03, -1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'rectus_abdominis',
      displayName: 'Rectus Abdominis (Abs)',
      shortLabel: 'Abs',
      parentSlug: 'core',
      parentName: 'Core',
      focusTarget: [0.0, 1.27, 0.1],
      focusDir: [0.0, 0.03, 1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'obliques',
      displayName: 'External Obliques',
      shortLabel: 'Obliques',
      parentSlug: 'core',
      parentName: 'Core',
      focusTarget: [0.13, 1.3, 0.03],
      focusDir: [0.72, 0.03, 0.7],
    ),
    AnatomySubMuscleSpec(
      subKey: 'gluteus_maximus',
      displayName: 'Gluteus Maximus',
      shortLabel: 'Glute Max',
      parentSlug: 'glutes',
      parentName: 'Glutes',
      focusTarget: [0.0, 1.01, -0.11],
      focusDir: [0.22, 0.03, -1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'gluteus_medius',
      displayName: 'Gluteus Medius & TFL',
      shortLabel: 'Glute Med',
      parentSlug: 'glutes',
      parentName: 'Glutes',
      focusTarget: [0.15, 1.13, -0.04],
      focusDir: [0.79, 0.03, -0.62],
    ),
    AnatomySubMuscleSpec(
      subKey: 'quadriceps',
      displayName: 'Quadriceps Femoris',
      shortLabel: 'Quads',
      parentSlug: 'quadriceps',
      parentName: 'Quadriceps',
      focusTarget: [0.0, 0.81, 0.04],
      focusDir: [0.0, 0.03, 1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'adductors',
      displayName: 'Hip Adductors',
      shortLabel: 'Adductors',
      parentSlug: 'quadriceps',
      parentName: 'Quadriceps',
      focusTarget: [0.0, 0.81, 0.0],
      focusDir: [0.0, 0.03, 1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'hamstrings',
      displayName: 'Hamstrings',
      shortLabel: 'Hamstrings',
      parentSlug: 'hamstrings',
      parentName: 'Hamstrings',
      focusTarget: [0.0, 0.74, -0.06],
      focusDir: [0.0, 0.03, -1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'gastrocnemius',
      displayName: 'Gastrocnemius (Upper Calf)',
      shortLabel: 'Gastrocnemius',
      parentSlug: 'calves',
      parentName: 'Calves',
      focusTarget: [0.0, 0.44, -0.08],
      focusDir: [0.0, 0.03, -1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'soleus',
      displayName: 'Soleus & Achilles',
      shortLabel: 'Soleus',
      parentSlug: 'calves',
      parentName: 'Calves',
      focusTarget: [0.0, 0.32, -0.06],
      focusDir: [0.22, 0.03, -1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'tibialis_anterior',
      displayName: 'Tibialis Anterior',
      shortLabel: 'Tibialis',
      parentSlug: 'calves',
      parentName: 'Calves',
      focusTarget: [0.0, 0.39, -0.01],
      focusDir: [0.22, 0.03, 1.0],
    ),
  ];

  static final Map<String, AnatomySubMuscleSpec> subMuscleByKey = {
    for (final s in subMuscles) s.subKey: s,
  };

  static List<AnatomySubMuscleSpec> subMusclesForParent(String parentSlug) {
    final normalized = normalizeParentSlug(parentSlug);
    return subMuscles
        .where((s) => s.parentSlug == normalized)
        .toList(growable: false);
  }

  static String normalizeParentSlug(String slug) {
    return switch (slug.trim().toLowerCase()) {
      'chest' => 'chest',
      'shoulders' || 'delts' || 'deltoids' => 'shoulders',
      'back' || 'lats' || 'traps' => 'back',
      'biceps' || 'arms_biceps' => 'biceps',
      'triceps' || 'arms_triceps' => 'triceps',
      'forearms' || 'forearm' => 'forearms',
      'quadriceps' || 'quads' => 'quadriceps',
      'hamstrings' => 'hamstrings',
      'glutes' || 'glute' => 'glutes',
      'calves' || 'calf' => 'calves',
      'core' || 'abs' || 'abdominals' => 'core',
      _ => slug.trim().toLowerCase(),
    };
  }

  /// The parts of a muscle group that an exercise trains, for exercises whose movement is not known.
  static Map<String, double> subMuscleWeightsForExercise({
    required String exerciseName,
    required String muscleSlug,
  }) {
    final lower = exerciseName.toLowerCase();
    final norm = normalizeParentSlug(muscleSlug);

    Map<String, double> base;
    switch (norm) {
      case 'chest':
        if (lower.contains('incline')) {
          base = {'chest_upper': 1.0, 'chest_mid': 0.48, 'chest_lower': 0.15};
        } else if (lower.contains('decline') || lower.contains('dip')) {
          base = {'chest_lower': 1.0, 'chest_mid': 0.56, 'chest_upper': 0.16};
        } else {
          base = {'chest_mid': 1.0, 'chest_upper': 0.54, 'chest_lower': 0.52};
        }
        break;
      case 'shoulders':
        if (lower.contains('rear') ||
            lower.contains('reverse') ||
            lower.contains('face pull')) {
          base = {
            'posterior_deltoid': 1.0,
            'lateral_deltoid': 0.25,
          };
        } else if (lower.contains('lateral') || lower.contains('upright')) {
          base = {
            'lateral_deltoid': 1.0,
            'anterior_deltoid': 0.35,
          };
        } else if (lower.contains('arnold')) {
          base = {
            'anterior_deltoid': 1.0,
            'lateral_deltoid': 0.84,
            'posterior_deltoid': 0.22,
          };
        } else {
          base = {
            'anterior_deltoid': 1.0,
            'lateral_deltoid': 0.62,
            'posterior_deltoid': 0.16,
          };
        }
        break;
      case 'biceps':
        if (lower.contains('hammer') ||
            lower.contains('reverse') ||
            lower.contains('cross-body')) {
          base = {'brachialis': 1.0, 'biceps': 0.68};
        } else {
          base = {'biceps': 1.0, 'brachialis': 0.58};
        }
        break;
      case 'triceps':
        base = {'triceps': 1.0};
        break;
      case 'forearms':
        if (lower.contains('reverse') || lower.contains('extension')) {
          base = {'forearm_extensors': 1.0, 'forearm_flexors': 0.25};
        } else if (lower.contains('wrist curl')) {
          base = {'forearm_flexors': 1.0, 'forearm_extensors': 0.20};
        } else {
          base = {'forearm_flexors': 1.0, 'forearm_extensors': 0.65};
        }
        break;
      case 'back':
        if (lower.contains('shrug')) {
          base = {'traps_upper': 1.0, 'traps_mid_lower': 0.42};
        } else if (lower.contains('deadlift') ||
            lower.contains('hyperextension') ||
            lower.contains('good morning') ||
            lower.contains('rack pull')) {
          base = {
            'lower_back': 1.0,
            'lats': 0.45,
            'traps_upper': 0.52,
            'traps_mid_lower': 0.45,
          };
        } else if (lower.contains('face pull') || lower.contains('external')) {
          base = {
            'rotator_cuff': 1.0,
            'traps_mid_lower': 0.78,
          };
        } else if (lower.contains('pulldown') ||
            lower.contains('pull up') ||
            lower.contains('pull-up') ||
            lower.contains('chin up') ||
            lower.contains('chin-up') ||
            lower.contains('pullover')) {
          base = {
            'lats': 1.0,
            'rotator_cuff': 0.54,
            'traps_mid_lower': 0.46,
          };
        } else {
          base = {
            'traps_mid_lower': 0.94,
            'lats': 0.90,
            'rotator_cuff': 0.68,
            'lower_back': lower.contains('bent') || lower.contains('t-bar')
                ? 0.48
                : 0.22,
          };
        }
        break;
      case 'core':
        if (lower.contains('oblique') ||
            lower.contains('twist') ||
            lower.contains('side plank') ||
            lower.contains('woodchop')) {
          base = {'obliques': 1.0, 'rectus_abdominis': 0.45};
        } else {
          base = {'rectus_abdominis': 1.0, 'obliques': 0.34};
        }
        break;
      case 'glutes':
        if (lower.contains('abduct') ||
            lower.contains('clamshell') ||
            lower.contains('lateral')) {
          base = {'gluteus_medius': 1.0, 'gluteus_maximus': 0.32};
        } else {
          base = {'gluteus_maximus': 1.0, 'gluteus_medius': 0.44};
        }
        break;
      case 'quadriceps':
        if (lower.contains('adduct') || lower.contains('sumo')) {
          base = {'adductors': 1.0, 'quadriceps': 0.55};
        } else if (lower.contains('extension')) {
          base = {'quadriceps': 1.0};
        } else {
          base = {'quadriceps': 1.0, 'adductors': 0.42};
        }
        break;
      case 'hamstrings':
        base = {'hamstrings': 1.0};
        break;
      case 'calves':
        if (lower.contains('seated')) {
          base = {'soleus': 1.0, 'gastrocnemius': 0.42};
        } else if (lower.contains('tibialis')) {
          base = {'tibialis_anterior': 1.0};
        } else {
          base = {'gastrocnemius': 1.0, 'soleus': 0.58};
        }
        break;
      default:
        base = const {};
        break;
    }

    return base;
  }

  /// Hard sets at which a muscle reaches the steps low, moderate, high and very high, and the
  /// strongest colour. A day is judged by what one workout can do for a muscle; longer periods by
  /// their average week. Ten to twenty hard sets a week are the usual advice for building muscle.
  static const List<double> _daySteps = [0.3, 2, 5, 9, 14];
  static const List<double> _weekSteps = [0.5, 4, 10, 18, 28];
  static const List<double> _stepScores = [0.10, 0.30, 0.60, 0.85, 1.0];

  /// The place of [hardSets] on the scale from 0 to 1.
  static double activationScore(double hardSets, {double? weeks}) {
    final steps = weeks == null ? _daySteps : _weekSteps;
    final value = weeks == null ? hardSets : hardSets / math.max(1, weeks);
    if (value < steps.first) return 0;
    for (var i = 1; i < steps.length; i++) {
      if (value < steps[i]) {
        final part = (value - steps[i - 1]) / (steps[i] - steps[i - 1]);
        return _stepScores[i - 1] + (_stepScores[i] - _stepScores[i - 1]) * part;
      }
    }
    return 1;
  }

  /// The muscles that one exercise trains, as a preview: the main muscle strong, the others
  /// according to their share.
  static WorkoutAnatomyProfile exerciseProfile({
    String exerciseId = '',
    required String exerciseName,
    String primaryMuscleSlug = '',
    List<String> secondaryMuscleSlugs = const [],
    Map<String, double>? shares,
  }) {
    final engaged = shares ??
        MuscleEngagement.of(
          exerciseId: exerciseId,
          name: exerciseName,
          primaryMuscleSlug: primaryMuscleSlug,
          secondaryMuscleSlugs: secondaryMuscleSlugs,
        );
    final scores = <String, double>{};
    final groups = <String, double>{};
    engaged.forEach((key, share) {
      final group = subMuscleByKey[key]?.parentSlug;
      if (group == null || share < 0.12) return;
      final score = share * previewScore;
      scores[key] = score;
      groups[group] = math.max(groups[group] ?? 0, score);
    });
    return WorkoutAnatomyProfile(
      subMuscleScores: scores,
      parentScores: groups,
      primarySubKeys: {
        for (final e in engaged.entries)
          if (e.value >= MuscleEngagement.mainShare) e.key,
      },
      secondarySubKeys: {
        for (final key in scores.keys)
          if (engaged[key]! < MuscleEngagement.mainShare) key,
      },
      contributionsBySubKey: const {},
      parentSetCounts: const {},
    );
  }

  /// Colour strength of the main muscle in the preview of an exercise.
  static const double previewScore = 0.84;

  /// Adds up what the exercises did for every muscle. [weeks] is how long the period is that they
  /// come from; leave it out for a single day or workout.
  static WorkoutAnatomyProfile buildWorkoutProfile(
    List<AnatomyExerciseInput> exercises, {
    double? weeks,
  }) {
    final subSets = <String, double>{};
    final parentHardSets = <String, double>{};
    final parentSets = <String, int>{};
    final parts = <String, Map<String, _Contribution>>{};

    for (final ex in exercises) {
      if (ex.completedSets <= 0) continue;
      final hardSets = ex.hardSets ?? ex.completedSets.toDouble();
      final primary = normalizeParentSlug(ex.primaryMuscleSlug);
      if (subMusclesForParent(primary).isNotEmpty) {
        parentSets[primary] = (parentSets[primary] ?? 0) + ex.completedSets;
      }

      final groupShares = <String, double>{};
      MuscleEngagement.of(
        exerciseId: ex.exerciseId,
        name: ex.exerciseName,
        primaryMuscleSlug: ex.primaryMuscleSlug,
        secondaryMuscleSlugs: ex.secondaryMuscleSlugs,
      ).forEach((key, share) {
        final group = subMuscleByKey[key]?.parentSlug;
        if (group == null || share <= 0) return;
        subSets[key] = (subSets[key] ?? 0) + hardSets * share;
        groupShares[group] = math.max(groupShares[group] ?? 0, share);
        parts
            .putIfAbsent(key, () => {})
            .putIfAbsent(ex.exerciseId, () => _Contribution(ex.exerciseId, ex.exerciseName, share))
            .add(ex, hardSets);
      });
      // A set counts once for a group, however many of its parts it trains.
      groupShares.forEach(
        (group, share) => parentHardSets[group] = (parentHardSets[group] ?? 0) + hardSets * share,
      );
    }
    if (parts.isEmpty) return WorkoutAnatomyProfile.empty;

    Map<String, double> scored(Map<String, double> sets) {
      final result = <String, double>{};
      sets.forEach((key, value) {
        final score = activationScore(value, weeks: weeks);
        if (score > 0) result[key] = score;
      });
      return result;
    }

    final contributions = {
      for (final e in parts.entries)
        e.key: List<AnatomyExerciseContribution>.unmodifiable(
          e.value.values.map((c) => c.result).toList()
            ..sort((a, b) {
              final byWork = b.hardSets.compareTo(a.hardSets);
              return byWork != 0 ? byWork : a.exerciseName.compareTo(b.exerciseName);
            }),
        ),
    };
    bool isMain(List<AnatomyExerciseContribution> list) =>
        list.any((c) => c.role == MuscleInvolvementRole.primary);
    return WorkoutAnatomyProfile(
      subMuscleScores: scored(subSets),
      parentScores: scored(parentHardSets),
      hardSetsBySubKey: subSets,
      hardSetsByParent: parentHardSets,
      primarySubKeys: {
        for (final e in contributions.entries)
          if (isMain(e.value)) e.key,
      },
      secondarySubKeys: {
        for (final e in contributions.entries)
          if (!isMain(e.value)) e.key,
      },
      contributionsBySubKey: contributions,
      parentSetCounts: parentSets,
      weeks: weeks,
    );
  }

  /// Why a muscle was trained, in one or two plain sentences.
  static String reasonFor(String subKey, List<AnatomyExerciseContribution> contributions) {
    final spec = subMuscleByKey[subKey];
    final work = _work[subKey];
    if (spec == null || work == null || contributions.isEmpty) return '';
    final several = contributions.length > 1;
    final isMain = contributions.any((c) => c.role == MuscleInvolvementRole.primary);
    final who = several ? 'These exercises' : 'This exercise';
    final verb = '${several ? work.$2 : work.$1} ${work.$3}';
    return isMain
        ? '$who $verb, which directly trains this muscle.'
        : '$who $verb along the way, so this muscle helps without being the main one.';
  }

  /// What an exercise does when it trains a muscle.
  static const Map<String, (String, String, String)> _work = {
    'chest_upper': ('pushes', 'push', 'the arms up and forward'),
    'chest_mid': ('brings', 'bring', 'the arms forward and together'),
    'chest_lower': ('pushes', 'push', 'the arms forward and down'),
    'anterior_deltoid': ('raises', 'raise', 'the upper arms to the front'),
    'lateral_deltoid': ('lifts', 'lift', 'the arms out to the side'),
    'posterior_deltoid': ('pulls', 'pull', 'the upper arms back'),
    'biceps': ('bends', 'bend', 'the elbows against a load'),
    'brachialis': ('bends', 'bend', 'the elbows against a load'),
    'triceps': ('straightens', 'straighten', 'the elbows against a load'),
    'forearm_flexors': ('needs', 'need', 'a firm grip or bend the wrists'),
    'forearm_extensors': ('keeps', 'keep', 'the wrists straight or lift the back of the hands'),
    'traps_upper': ('lifts', 'lift', 'the shoulders or hold them up under load'),
    'traps_mid_lower': ('pulls', 'pull', 'the shoulder blades together'),
    'rotator_cuff': ('turns', 'turn', 'and steady the upper arms in the shoulders'),
    'lats': ('pulls', 'pull', 'the upper arms down or back'),
    'lower_back': ('keeps', 'keep', 'the back straight under load'),
    'rectus_abdominis': ('bends', 'bend', 'the trunk or keep it from arching'),
    'obliques': ('turns', 'turn', 'the trunk or keep it from turning'),
    'gluteus_maximus': ('straightens', 'straighten', 'the hips against a load'),
    'gluteus_medius': ('moves', 'move', 'the legs outward or keep the hips level'),
    'quadriceps': ('straightens', 'straighten', 'the knees against a load'),
    'adductors': ('draws', 'draw', 'the thighs inward or steady them'),
    'hamstrings': ('bends', 'bend', 'the knees or straighten the hips'),
    'gastrocnemius': ('lifts', 'lift', 'the heels'),
    'soleus': ('lifts', 'lift', 'the heels'),
    'tibialis_anterior': ('pulls', 'pull', 'the toes up'),
  };
}

class _Contribution {
  _Contribution(this.id, this.name, this.share);

  final String id;
  final String name;
  final double share;
  final Set<String> _workouts = {};
  int _sets = 0;
  int _volume = 0;
  double _hardSets = 0;
  double _intensity = 0;
  int _intensitySets = 0;
  int? _last;

  void add(AnatomyExerciseInput ex, double hardSets) {
    _workouts.add(ex.workoutId);
    _sets += ex.completedSets;
    _volume += ex.totalVolumeGramReps;
    _hardSets += hardSets;
    if (ex.intensity case final value?) {
      _intensity += value * ex.completedSets;
      _intensitySets += ex.completedSets;
    }
    if (ex.performedAtMs case final at?) _last = math.max(_last ?? at, at);
  }

  AnatomyExerciseContribution get result => AnatomyExerciseContribution(
    exerciseId: id,
    exerciseName: name,
    role: share >= MuscleEngagement.mainShare ? MuscleInvolvementRole.primary : MuscleInvolvementRole.secondary,
    sets: _sets,
    volumeGramReps: (_volume * share).round(),
    weight: share,
    hardSets: _hardSets * share,
    intensity: _intensitySets == 0 ? null : _intensity / _intensitySets,
    workouts: _workouts.length,
    lastPerformedMs: _last,
  );
}
