import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:ironlog/domain/enums/workout_enums.dart';

enum AnatomyActivationTier {
  inactive('Inactive'),
  low('Low'),
  moderate('Moderate'),
  high('High');

  const AnatomyActivationTier(this.label);
  final String label;

  static AnatomyActivationTier fromScore(double score) {
    if (score <= 0.02) return AnatomyActivationTier.inactive;
    if (score < 0.36) return AnatomyActivationTier.low;
    if (score < 0.68) return AnatomyActivationTier.moderate;
    return AnatomyActivationTier.high;
  }
}

enum MuscleInvolvementRole {
  primary('Primary'),
  secondary('Secondary'),
  inactive('Not Targeted');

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

@immutable
class AnatomyRegionRecord {
  const AnatomyRegionRecord({
    required this.id,
    required this.nodeName,
    required this.subKey,
    required this.materialName,
    required this.muscleSlug,
    required this.label,
    required this.side,
    required this.focusTarget,
    required this.focusDir,
  });

  final String id;
  final String nodeName;
  final String subKey;
  final String materialName;
  final String muscleSlug;
  final String label;
  final String side;
  final List<double> focusTarget;
  final List<double> focusDir;

  factory AnatomyRegionRecord.fromJson(Map<String, dynamic> json) {
    return AnatomyRegionRecord(
      id: json['id'] as String? ?? '',
      nodeName: json['nodeName'] as String? ?? '',
      subKey: json['subKey'] as String? ?? '',
      materialName: json['materialName'] as String? ?? '',
      muscleSlug: json['muscleSlug'] as String? ?? '',
      label: json['label'] as String? ?? '',
      side: json['side'] as String? ?? 'center',
      focusTarget: (json['focusTarget'] as List<dynamic>? ?? const [0, 0.92, 0])
          .map((e) => (e as num).toDouble())
          .toList(growable: false),
      focusDir: (json['focusDir'] as List<dynamic>? ?? const [0, 0.06, 1])
          .map((e) => (e as num).toDouble())
          .toList(growable: false),
    );
  }
}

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
  });

  final String exerciseId;
  final String exerciseName;
  final EquipmentType equipment;
  final String primaryMuscleSlug;
  final List<String> secondaryMuscleSlugs;
  final int completedSets;
  final int totalVolumeGramReps;
}

@immutable
class AnatomyExerciseContribution {
  const AnatomyExerciseContribution({
    required this.exerciseId,
    required this.exerciseName,
    required this.role,
    required this.sets,
    required this.volumeGramReps,
    required this.weight,
  });

  final String exerciseId;
  final String exerciseName;
  final MuscleInvolvementRole role;
  final int sets;
  final int volumeGramReps;
  final double weight;
}

@immutable
class WorkoutAnatomyProfile {
  const WorkoutAnatomyProfile({
    required this.subMuscleScores,
    required this.secondarySubKeys,
    required this.primarySubKeys,
    required this.contributionsBySubKey,
    required this.parentScores,
    required this.parentSetCounts,
  });

  static const empty = WorkoutAnatomyProfile(
    subMuscleScores: {},
    secondarySubKeys: {},
    primarySubKeys: {},
    contributionsBySubKey: {},
    parentScores: {},
    parentSetCounts: {},
  );

  final Map<String, double> subMuscleScores;
  final Set<String> secondarySubKeys;
  final Set<String> primarySubKeys;
  final Map<String, List<AnatomyExerciseContribution>> contributionsBySubKey;
  final Map<String, double> parentScores;
  final Map<String, int> parentSetCounts;

  MuscleInvolvementRole roleForSubKey(String subKey) {
    if (primarySubKeys.contains(subKey)) return MuscleInvolvementRole.primary;
    if (secondarySubKeys.contains(subKey)) return MuscleInvolvementRole.secondary;
    return MuscleInvolvementRole.inactive;
  }
}

abstract final class AnatomyCatalog {
  static List<AnatomyRegionRecord>? _cachedRegions;
  static Future<void>? _loadFuture;

  /// Canonical list of all 26 individual selectable sub-muscles matching `muscle_mat_*` in Z-Anatomy GLBs.
  static const List<AnatomySubMuscleSpec> subMuscles = [
    AnatomySubMuscleSpec(
      subKey: 'chest_upper',
      displayName: 'Upper Chest (Clavicular Pectoralis)',
      shortLabel: 'Upper Chest',
      parentSlug: 'chest',
      parentName: 'Chest',
      focusTarget: [0.0, 1.58, 0.04],
      focusDir: [0.0, 0.06, 1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'chest_mid',
      displayName: 'Mid Chest (Sternocostal Pectoralis)',
      shortLabel: 'Mid Chest',
      parentSlug: 'chest',
      parentName: 'Chest',
      focusTarget: [0.0, 1.52, 0.06],
      focusDir: [0.0, 0.06, 1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'chest_lower',
      displayName: 'Lower Chest (Abdominal Pectoralis)',
      shortLabel: 'Lower Chest',
      parentSlug: 'chest',
      parentName: 'Chest',
      focusTarget: [0.0, 1.47, 0.06],
      focusDir: [0.0, 0.06, 1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'anterior_deltoid',
      displayName: 'Anterior Deltoid',
      shortLabel: 'Front Delt',
      parentSlug: 'shoulders',
      parentName: 'Shoulders',
      focusTarget: [0.17, 1.57, 0.0],
      focusDir: [0.40, 0.06, 1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'lateral_deltoid',
      displayName: 'Lateral Deltoid',
      shortLabel: 'Side Delt',
      parentSlug: 'shoulders',
      parentName: 'Shoulders',
      focusTarget: [0.22, 1.57, -0.03],
      focusDir: [0.85, 0.06, 0.30],
    ),
    AnatomySubMuscleSpec(
      subKey: 'posterior_deltoid',
      displayName: 'Posterior Deltoid',
      shortLabel: 'Rear Delt',
      parentSlug: 'shoulders',
      parentName: 'Shoulders',
      focusTarget: [0.18, 1.56, -0.07],
      focusDir: [0.45, 0.06, -1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'biceps',
      displayName: 'Biceps Brachii',
      shortLabel: 'Biceps',
      parentSlug: 'biceps',
      parentName: 'Biceps',
      focusTarget: [0.21, 1.45, -0.01],
      focusDir: [0.25, 0.06, 1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'brachialis',
      displayName: 'Brachialis',
      shortLabel: 'Brachialis',
      parentSlug: 'biceps',
      parentName: 'Biceps',
      focusTarget: [0.24, 1.37, -0.03],
      focusDir: [0.65, 0.06, 0.70],
    ),
    AnatomySubMuscleSpec(
      subKey: 'triceps',
      displayName: 'Triceps Brachii',
      shortLabel: 'Triceps',
      parentSlug: 'triceps',
      parentName: 'Triceps',
      focusTarget: [0.22, 1.43, -0.07],
      focusDir: [0.35, 0.06, -1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'forearm_flexors',
      displayName: 'Forearm Flexors',
      shortLabel: 'Forearm Flex',
      parentSlug: 'forearms',
      parentName: 'Forearms',
      focusTarget: [0.27, 1.15, 0.0],
      focusDir: [0.35, 0.06, 1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'forearm_extensors',
      displayName: 'Forearm Extensors & Brachioradialis',
      shortLabel: 'Forearm Ext',
      parentSlug: 'forearms',
      parentName: 'Forearms',
      focusTarget: [0.30, 1.16, -0.01],
      focusDir: [0.65, 0.06, 0.60],
    ),
    AnatomySubMuscleSpec(
      subKey: 'traps_upper',
      displayName: 'Upper Trapezius',
      shortLabel: 'Upper Traps',
      parentSlug: 'back',
      parentName: 'Back',
      focusTarget: [0.0, 1.72, -0.05],
      focusDir: [0.0, 0.08, -1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'traps_mid_lower',
      displayName: 'Mid & Lower Trapezius / Rhomboids',
      shortLabel: 'Mid/Low Traps',
      parentSlug: 'back',
      parentName: 'Back',
      focusTarget: [0.0, 1.56, -0.10],
      focusDir: [0.0, 0.06, -1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'rotator_cuff',
      displayName: 'Rotator Cuff & Teres Major/Minor',
      shortLabel: 'Rotator Cuff',
      parentSlug: 'back',
      parentName: 'Back',
      focusTarget: [0.16, 1.55, -0.08],
      focusDir: [0.40, 0.06, -1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'lats',
      displayName: 'Latissimus Dorsi',
      shortLabel: 'Lats',
      parentSlug: 'back',
      parentName: 'Back',
      focusTarget: [0.0, 1.36, -0.08],
      focusDir: [0.0, 0.06, -1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'lower_back',
      displayName: 'Lower Back (Erector Spinae)',
      shortLabel: 'Lower Back',
      parentSlug: 'back',
      parentName: 'Back',
      focusTarget: [0.0, 1.32, -0.08],
      focusDir: [0.0, 0.06, -1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'rectus_abdominis',
      displayName: 'Rectus Abdominis (Abs)',
      shortLabel: 'Abs',
      parentSlug: 'core',
      parentName: 'Core',
      focusTarget: [0.0, 1.24, 0.09],
      focusDir: [0.0, 0.06, 1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'obliques',
      displayName: 'External Obliques',
      shortLabel: 'Obliques',
      parentSlug: 'core',
      parentName: 'Core',
      focusTarget: [0.09, 1.25, 0.04],
      focusDir: [0.48, 0.06, 1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'gluteus_maximus',
      displayName: 'Gluteus Maximus',
      shortLabel: 'Glute Max',
      parentSlug: 'glutes',
      parentName: 'Glutes',
      focusTarget: [0.0, 0.99, -0.07],
      focusDir: [0.22, 0.06, -1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'gluteus_medius',
      displayName: 'Gluteus Medius & TFL',
      shortLabel: 'Glute Med',
      parentSlug: 'glutes',
      parentName: 'Glutes',
      focusTarget: [0.13, 1.06, -0.02],
      focusDir: [0.75, 0.06, -0.50],
    ),
    AnatomySubMuscleSpec(
      subKey: 'quadriceps',
      displayName: 'Quadriceps Femoris',
      shortLabel: 'Quads',
      parentSlug: 'quadriceps',
      parentName: 'Quadriceps',
      focusTarget: [0.0, 0.72, 0.02],
      focusDir: [0.0, 0.06, 1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'adductors',
      displayName: 'Hip Adductors',
      shortLabel: 'Adductors',
      parentSlug: 'quadriceps',
      parentName: 'Quadriceps',
      focusTarget: [0.0, 0.79, 0.01],
      focusDir: [0.0, 0.06, 1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'hamstrings',
      displayName: 'Hamstrings',
      shortLabel: 'Hamstrings',
      parentSlug: 'hamstrings',
      parentName: 'Hamstrings',
      focusTarget: [0.0, 0.70, -0.05],
      focusDir: [0.0, 0.06, -1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'gastrocnemius',
      displayName: 'Gastrocnemius (Upper Calf)',
      shortLabel: 'Gastrocnemius',
      parentSlug: 'calves',
      parentName: 'Calves',
      focusTarget: [0.0, 0.42, -0.07],
      focusDir: [0.0, 0.06, -1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'soleus',
      displayName: 'Soleus & Achilles',
      shortLabel: 'Soleus',
      parentSlug: 'calves',
      parentName: 'Calves',
      focusTarget: [0.0, 0.30, -0.06],
      focusDir: [0.22, 0.06, -1.0],
    ),
    AnatomySubMuscleSpec(
      subKey: 'tibialis_anterior',
      displayName: 'Tibialis Anterior',
      shortLabel: 'Tibialis',
      parentSlug: 'calves',
      parentName: 'Calves',
      focusTarget: [0.0, 0.27, 0.0],
      focusDir: [0.22, 0.06, 1.0],
    ),
  ];

  static final Map<String, AnatomySubMuscleSpec> subMuscleByKey = {
    for (final s in subMuscles) s.subKey: s,
  };

  static Future<List<AnatomyRegionRecord>> loadManifest() async {
    if (_cachedRegions != null) return _cachedRegions!;
    _loadFuture ??= _readManifest();
    await _loadFuture;
    return _cachedRegions ?? const [];
  }

  static Future<void> _readManifest() async {
    try {
      final raw = await rootBundle.loadString(
        'assets/anatomy/anatomy_manifest.json',
      );
      final parsed = jsonDecode(raw) as Map<String, dynamic>;
      final list = (parsed['regions'] as List<dynamic>? ?? const [])
          .map(
            (e) => AnatomyRegionRecord.fromJson(e as Map<String, dynamic>),
          )
          .toList(growable: false);
      _cachedRegions = list;
    } catch (_) {
      _cachedRegions = const [];
    }
  }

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

  static Map<String, double> subMuscleWeightsForExercise({
    required String exerciseName,
    required String muscleSlug,
    bool isPrimary = true,
  }) {
    final lower = exerciseName.toLowerCase();
    final norm = normalizeParentSlug(muscleSlug);
    final roleScale = isPrimary ? 1.0 : 0.48;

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

    if (base.isEmpty) return const {};
    return {
      for (final e in base.entries) e.key: e.value * roleScale,
    };
  }

  /// Expands coarse parent muscle intensity map into 26 sub-muscle scores.
  static Map<String, double> expandParentScoresToSubKeys(
    Map<String, double> parentScores,
  ) {
    final out = <String, double>{};
    for (final entry in parentScores.entries) {
      final norm = normalizeParentSlug(entry.key);
      for (final spec in subMuscles) {
        if (spec.parentSlug == norm) {
          out[spec.subKey] = entry.value.clamp(0.0, 1.0);
        }
      }
    }
    return out;
  }

  /// Builds an accurate sub-muscle activation profile exclusively from the supplied exercise inputs.
  static WorkoutAnatomyProfile buildWorkoutProfile(
    List<AnatomyExerciseInput> exercises,
  ) {
    if (exercises.isEmpty) return WorkoutAnatomyProfile.empty;

    final rawSubScores = <String, double>{};
    final rawParentScores = <String, double>{};
    final parentSets = <String, int>{};
    final primarySubKeys = <String>{};
    final secondarySubKeys = <String>{};
    final contributions = <String, List<AnatomyExerciseContribution>>{};

    for (final ex in exercises) {
      final effectiveSets = ex.completedSets;
      if (effectiveSets <= 0) continue;

      final volumeKg = math.max(0.0, ex.totalVolumeGramReps / 1000.0);
      // Combine completed sets and sqrt-damped volume so high-load lifts never erase isometric/arm work.
      final workload =
          effectiveSets + (volumeKg > 0 ? math.sqrt(volumeKg) * 0.28 : 0.0);

      final primarySlug = normalizeParentSlug(ex.primaryMuscleSlug);
      parentSets[primarySlug] = (parentSets[primarySlug] ?? 0) + effectiveSets;
      rawParentScores[primarySlug] =
          (rawParentScores[primarySlug] ?? 0.0) + workload;

      final primaryWeights = subMuscleWeightsForExercise(
        exerciseName: ex.exerciseName,
        muscleSlug: primarySlug,
        isPrimary: true,
      );
      for (final w in primaryWeights.entries) {
        final add = workload * w.value;
        rawSubScores[w.key] = (rawSubScores[w.key] ?? 0.0) + add;
        primarySubKeys.add(w.key);
        contributions
            .putIfAbsent(w.key, () => [])
            .add(
              AnatomyExerciseContribution(
                exerciseId: ex.exerciseId,
                exerciseName: ex.exerciseName,
                role: MuscleInvolvementRole.primary,
                sets: effectiveSets,
                volumeGramReps: ex.totalVolumeGramReps,
                weight: w.value,
              ),
            );
      }

      for (final secRaw in ex.secondaryMuscleSlugs) {
        final secSlug = normalizeParentSlug(secRaw);
        if (secSlug == primarySlug) continue;
        rawParentScores[secSlug] =
            (rawParentScores[secSlug] ?? 0.0) + workload * 0.48;
        final secWeights = subMuscleWeightsForExercise(
          exerciseName: ex.exerciseName,
          muscleSlug: secSlug,
          isPrimary: false,
        );
        for (final w in secWeights.entries) {
          final add = workload * w.value;
          rawSubScores[w.key] = (rawSubScores[w.key] ?? 0.0) + add;
          if (!primarySubKeys.contains(w.key)) {
            secondarySubKeys.add(w.key);
          }
          contributions
              .putIfAbsent(w.key, () => [])
              .add(
                AnatomyExerciseContribution(
                  exerciseId: ex.exerciseId,
                  exerciseName: ex.exerciseName,
                  role: MuscleInvolvementRole.secondary,
                  sets: effectiveSets,
                  volumeGramReps: ex.totalVolumeGramReps,
                  weight: w.value,
                ),
              );
        }
      }
    }

    Map<String, double> normalizeRobust(Map<String, double> rawMap) {
      final positive = rawMap.values.where((v) => v > 0).toList()..sort();
      if (positive.isEmpty) return const <String, double>{};
      final p85Idx = ((positive.length - 1) * 0.85)
          .round()
          .clamp(0, positive.length - 1);
      final p85 = positive[p85Idx];
      final maxVal = positive.last;
      final scaleRef = math.max(1e-6, p85 * 0.65 + maxVal * 0.35);
      final denom = math.log(1.0 + scaleRef);
      return {
        for (final e in rawMap.entries)
          if (e.value > 0)
            e.key: (math.log(1.0 + e.value) / denom).clamp(0.14, 1.0),
      };
    }

    final normalizedSubs = normalizeRobust(rawSubScores);
    final normalizedParents = normalizeRobust(rawParentScores);

    return WorkoutAnatomyProfile(
      subMuscleScores: normalizedSubs,
      secondarySubKeys: secondarySubKeys,
      primarySubKeys: primarySubKeys,
      contributionsBySubKey: {
        for (final e in contributions.entries)
          e.key: List.unmodifiable(
            e.value..sort((a, b) => (b.sets * b.weight).compareTo(a.sets * a.weight)),
          ),
      },
      parentScores: normalizedParents,
      parentSetCounts: parentSets,
    );
  }
}
