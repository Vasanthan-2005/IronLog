import 'package:ironlog/core/anatomy/anatomy_catalog.dart';

/// How much of a set of an exercise counts for each muscle, from 0 to 1.
///
/// A full share means that the muscle does the main work and that a hard set of the exercise is a
/// hard set for this muscle. A bench press for example is a full set for the chest, about half a
/// set for the triceps and the front of the shoulder, and only a little for the trunk.
///
/// The shares are estimates. They follow what the joints do in the exercise and the usual way of
/// counting supporting work as part of a set. They are not measurements of a muscle.
abstract final class MuscleEngagement {
  /// From here on a muscle counts as one that the exercise trains directly.
  static const double mainShare = 0.75;

  /// Shares per single muscle.
  ///
  /// Built-in exercises have their own numbers. Exercises that someone added are recognized by
  /// their name as long as that agrees with the main muscle chosen for them. Otherwise only the
  /// chosen muscles count.
  static Map<String, double> of({
    String exerciseId = '',
    required String name,
    String primaryMuscleSlug = '',
    List<String> secondaryMuscleSlugs = const [],
  }) {
    final primary = AnatomyCatalog.normalizeParentSlug(primaryMuscleSlug);
    final builtIn = _byNumber[_numberOf(exerciseId)];
    if (builtIn != null && (!_isMuscle(primary) || _trains(builtIn, primary, 0.4))) return builtIn;

    final known = _byName(name);
    if (known != null && (!_isMuscle(primary) || _trains(known, primary, mainShare))) return known;
    return _fromChosenMuscles(name, primary, secondaryMuscleSlugs);
  }

  /// The shares of a movement of the 3D demonstrations.
  static Map<String, double>? ofMovement(String key) => _byNumber[int.tryParse(key)] ?? _others[key];

  static bool _isMuscle(String slug) => AnatomyCatalog.subMusclesForParent(slug).isNotEmpty;

  static bool _trains(Map<String, double> shares, String group, double atLeast) =>
      AnatomyCatalog.subMusclesForParent(group).any((s) => (shares[s.subKey] ?? 0) >= atLeast);

  static int? _numberOf(String exerciseId) =>
      exerciseId.startsWith(_builtInPrefix) ? int.tryParse(exerciseId.substring(_builtInPrefix.length)) : null;

  static const _builtInPrefix = '10000000-0000-4000-8000-';

  /// Without a known movement: the main muscle in full, the supporting ones in part.
  static Map<String, double> _fromChosenMuscles(String name, String primary, List<String> secondary) {
    final result = <String, double>{};
    void add(String group, double scale) {
      final parts = AnatomyCatalog.subMuscleWeightsForExercise(exerciseName: name, muscleSlug: group);
      parts.forEach((key, weight) {
        final share = weight * scale;
        if (share > (result[key] ?? 0)) result[key] = share;
      });
    }

    add(primary, 1);
    for (final slug in secondary) {
      final group = AnatomyCatalog.normalizeParentSlug(slug);
      if (group != primary) add(group, 0.4);
    }
    return result;
  }

  static Map<String, double>? _byName(String name) {
    final text = ' ${name.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), ' ').trim()} ';
    for (final (words, number) in _nameRules) {
      if (words.split(' ').every((w) => _hasWord(text, w))) return _byNumber[number];
    }
    return null;
  }

  /// "a|b" is one or the other, "!a" must not be there. Words match from their beginning.
  static bool _hasWord(String text, String word) => word.startsWith('!')
      ? !_hasWord(text, word.substring(1))
      : word.split('|').any((w) => text.contains(' $w'));

  // ---- Movements

  static const _bench = {
    'chest_mid': 1.0,
    'chest_lower': 0.8,
    'chest_upper': 0.6,
    'triceps': 0.55,
    'anterior_deltoid': 0.5,
  };
  static final _dumbbellBench = {..._bench, 'triceps': 0.45};
  static const _inclinePress = {
    'chest_upper': 1.0,
    'chest_mid': 0.7,
    'chest_lower': 0.3,
    'anterior_deltoid': 0.65,
    'triceps': 0.5,
  };
  static const _declinePress = {
    'chest_lower': 1.0,
    'chest_mid': 0.85,
    'chest_upper': 0.3,
    'triceps': 0.55,
    'anterior_deltoid': 0.35,
  };
  static const _fly = {
    'chest_mid': 1.0,
    'chest_lower': 0.7,
    'chest_upper': 0.55,
    'anterior_deltoid': 0.35,
    'biceps': 0.12,
  };
  static const _inclineFly = {
    'chest_upper': 1.0,
    'chest_mid': 0.65,
    'chest_lower': 0.2,
    'anterior_deltoid': 0.5,
    'biceps': 0.15,
  };
  static const _pushUp = {
    'chest_mid': 1.0,
    'chest_lower': 0.75,
    'chest_upper': 0.5,
    'triceps': 0.55,
    'anterior_deltoid': 0.5,
    'rectus_abdominis': 0.25,
    'obliques': 0.15,
  };

  static const _deadlift = {
    'lower_back': 1.0,
    'gluteus_maximus': 0.85,
    'hamstrings': 0.7,
    'quadriceps': 0.45,
    'traps_upper': 0.5,
    'traps_mid_lower': 0.5,
    'lats': 0.35,
    'adductors': 0.4,
    'forearm_flexors': 0.5,
    'forearm_extensors': 0.25,
    'gluteus_medius': 0.25,
    'rectus_abdominis': 0.15,
    'obliques': 0.15,
  };
  static const _row = {
    'traps_mid_lower': 1.0,
    'lats': 0.95,
    'posterior_deltoid': 0.5,
    'rotator_cuff': 0.4,
    'biceps': 0.45,
    'brachialis': 0.4,
    'forearm_flexors': 0.35,
    'lower_back': 0.4,
  };
  static const _supportedRow = {
    'traps_mid_lower': 1.0,
    'lats': 0.9,
    'posterior_deltoid': 0.45,
    'rotator_cuff': 0.35,
    'biceps': 0.45,
    'brachialis': 0.4,
    'forearm_flexors': 0.3,
  };
  static const _oneArmRow = {
    'lats': 1.0,
    'traps_mid_lower': 0.9,
    'posterior_deltoid': 0.4,
    'rotator_cuff': 0.35,
    'biceps': 0.45,
    'brachialis': 0.4,
    'forearm_flexors': 0.35,
    'obliques': 0.15,
    'lower_back': 0.15,
  };
  static const _pullUp = {
    'lats': 1.0,
    'traps_mid_lower': 0.6,
    'biceps': 0.5,
    'brachialis': 0.5,
    'rotator_cuff': 0.35,
    'posterior_deltoid': 0.3,
    'forearm_flexors': 0.4,
    'rectus_abdominis': 0.2,
  };
  static final _chinUp = {..._pullUp, 'biceps': 0.7, 'brachialis': 0.6, 'posterior_deltoid': 0.2};
  static const _pulldown = {
    'lats': 1.0,
    'traps_mid_lower': 0.55,
    'biceps': 0.4,
    'brachialis': 0.4,
    'rotator_cuff': 0.35,
    'posterior_deltoid': 0.3,
    'forearm_flexors': 0.3,
  };
  static final _closePulldown = {..._pulldown, 'biceps': 0.55, 'brachialis': 0.5, 'posterior_deltoid': 0.2};
  static const _shrug = {
    'traps_upper': 1.0,
    'traps_mid_lower': 0.4,
    'forearm_flexors': 0.45,
    'lateral_deltoid': 0.1,
  };

  static const _overheadPress = {
    'anterior_deltoid': 1.0,
    'lateral_deltoid': 0.6,
    'triceps': 0.6,
    'chest_upper': 0.3,
    'traps_upper': 0.35,
    'traps_mid_lower': 0.2,
    'rectus_abdominis': 0.2,
    'obliques': 0.1,
  };
  static const _seatedPress = {
    'anterior_deltoid': 1.0,
    'lateral_deltoid': 0.65,
    'triceps': 0.55,
    'chest_upper': 0.25,
    'traps_upper': 0.3,
  };
  static const _lateralRaise = {
    'lateral_deltoid': 1.0,
    'anterior_deltoid': 0.3,
    'traps_upper': 0.3,
    'posterior_deltoid': 0.2,
    'rotator_cuff': 0.15,
  };
  static const _frontRaise = {
    'anterior_deltoid': 1.0,
    'lateral_deltoid': 0.35,
    'chest_upper': 0.35,
    'traps_upper': 0.2,
  };
  static const _rearFly = {
    'posterior_deltoid': 1.0,
    'traps_mid_lower': 0.6,
    'rotator_cuff': 0.4,
    'lateral_deltoid': 0.25,
  };

  static const _curl = {
    'biceps': 1.0,
    'brachialis': 0.6,
    'forearm_flexors': 0.35,
    'forearm_extensors': 0.25,
  };
  static const _hammerCurl = {
    'brachialis': 1.0,
    'biceps': 0.7,
    'forearm_extensors': 0.6,
    'forearm_flexors': 0.25,
  };
  static const _preacherCurl = {'biceps': 1.0, 'brachialis': 0.7, 'forearm_flexors': 0.3};
  static const _triceps = {'triceps': 1.0};
  static const _pushdown = {'triceps': 1.0, 'forearm_flexors': 0.15};
  static const _tricepsDip = {
    'triceps': 1.0,
    'chest_lower': 0.65,
    'chest_mid': 0.45,
    'anterior_deltoid': 0.5,
  };
  static const _wristCurl = {'forearm_flexors': 1.0};

  static const _squat = {
    'quadriceps': 1.0,
    'gluteus_maximus': 0.75,
    'adductors': 0.55,
    'lower_back': 0.45,
    'hamstrings': 0.3,
    'gluteus_medius': 0.3,
    'rectus_abdominis': 0.2,
    'soleus': 0.2,
  };
  static const _frontSquat = {
    'quadriceps': 1.0,
    'gluteus_maximus': 0.65,
    'adductors': 0.5,
    'lower_back': 0.35,
    'rectus_abdominis': 0.3,
    'traps_mid_lower': 0.25,
    'gluteus_medius': 0.25,
    'hamstrings': 0.2,
    'soleus': 0.2,
  };
  static const _legPress = {
    'quadriceps': 1.0,
    'gluteus_maximus': 0.6,
    'adductors': 0.5,
    'hamstrings': 0.25,
  };
  static const _lunge = {
    'quadriceps': 1.0,
    'gluteus_maximus': 0.8,
    'gluteus_medius': 0.5,
    'adductors': 0.5,
    'hamstrings': 0.4,
    'gastrocnemius': 0.2,
    'soleus': 0.2,
  };
  static const _romanianDeadlift = {
    'hamstrings': 1.0,
    'gluteus_maximus': 0.8,
    'lower_back': 0.6,
    'adductors': 0.4,
    'forearm_flexors': 0.35,
    'traps_upper': 0.2,
    'traps_mid_lower': 0.2,
    'lats': 0.2,
  };
  static const _legCurl = {'hamstrings': 1.0, 'gastrocnemius': 0.3};
  static const _hipThrust = {
    'gluteus_maximus': 1.0,
    'hamstrings': 0.45,
    'gluteus_medius': 0.4,
    'adductors': 0.35,
    'quadriceps': 0.35,
  };
  static const _gluteKickback = {'gluteus_maximus': 1.0, 'hamstrings': 0.4, 'gluteus_medius': 0.4};
  static const _calfRaise = {'gastrocnemius': 1.0, 'soleus': 0.65};

  static const _crunch = {'rectus_abdominis': 1.0, 'obliques': 0.35};
  static const _hangingRaise = {
    'rectus_abdominis': 1.0,
    'obliques': 0.5,
    'forearm_flexors': 0.35,
  };

  static const _run = {
    'gastrocnemius': 1.0,
    'soleus': 0.9,
    'quadriceps': 0.9,
    'hamstrings': 0.75,
    'gluteus_maximus': 0.65,
    'gluteus_medius': 0.45,
    'tibialis_anterior': 0.4,
  };
  static const _walk = {
    'gastrocnemius': 0.8,
    'soleus': 0.8,
    'quadriceps': 0.6,
    'gluteus_maximus': 0.6,
    'hamstrings': 0.45,
    'gluteus_medius': 0.4,
    'tibialis_anterior': 0.4,
  };
  static const _cycle = {
    'quadriceps': 1.0,
    'gluteus_maximus': 0.6,
    'hamstrings': 0.45,
    'gastrocnemius': 0.4,
    'soleus': 0.4,
  };
  static const _climb = {
    'gluteus_maximus': 1.0,
    'quadriceps': 0.9,
    'gastrocnemius': 0.7,
    'soleus': 0.7,
    'hamstrings': 0.5,
    'gluteus_medius': 0.4,
    'tibialis_anterior': 0.3,
  };

  /// By the number of the exercise, which is also the number of its demonstration.
  static final Map<int, Map<String, double>> _byNumber = {
    // Chest
    1: _bench,
    2: _inclinePress,
    3: _declinePress,
    4: _dumbbellBench,
    5: {..._inclinePress, 'triceps': 0.45},
    6: {..._fly, 'anterior_deltoid': 0.4, 'biceps': 0.15},
    8: {..._fly, 'chest_lower': 0.85, 'chest_upper': 0.4, 'anterior_deltoid': 0.3},
    10: {..._bench, 'triceps': 0.5},
    11: _fly,
    13: {
      'chest_lower': 1.0,
      'chest_mid': 0.75,
      'chest_upper': 0.2,
      'triceps': 0.7,
      'anterior_deltoid': 0.5,
    },
    15: _pushUp,
    160: {..._bench, 'chest_lower': 0.7, 'chest_upper': 0.5, 'triceps': 0.6, 'anterior_deltoid': 0.4},
    170: {..._bench, 'triceps': 0.5, 'anterior_deltoid': 0.45},
    300: {..._declinePress, 'triceps': 0.45},
    301: _inclineFly,
    302: _inclinePress,
    303: {..._inclineFly, 'biceps': 0.2},
    304: _inclinePress,
    305: {..._pushUp, 'chest_lower': 0.9, 'chest_upper': 0.35, 'triceps': 0.5, 'anterior_deltoid': 0.4},
    306: {
      'chest_lower': 1.0,
      'chest_mid': 0.9,
      'chest_upper': 0.3,
      'lats': 0.6,
      'triceps': 0.3,
      'rotator_cuff': 0.25,
    },

    // Back
    16: _deadlift,
    17: _row,
    19: {..._row, 'lower_back': 0.35},
    22: _pullUp,
    24: _pullUp,
    25: _pulldown,
    26: _closePulldown,
    27: {..._supportedRow, 'lower_back': 0.2},
    28: {
      'lats': 1.0,
      'rotator_cuff': 0.35,
      'posterior_deltoid': 0.25,
      'triceps': 0.25,
      'rectus_abdominis': 0.25,
      'chest_lower': 0.15,
    },
    30: _shrug,
    31: {'lower_back': 1.0, 'gluteus_maximus': 0.6, 'hamstrings': 0.55},
    157: _oneArmRow,
    158: {..._row, 'biceps': 0.4},
    159: _shrug,
    165: _chinUp,
    178: _supportedRow,
    310: _supportedRow,
    311: _supportedRow,
    312: {..._closePulldown, 'biceps': 0.6},
    313: {..._oneArmRow, 'obliques': 0.2},
    314: {..._supportedRow, 'lats': 0.85, 'rectus_abdominis': 0.2, 'gluteus_maximus': 0.15},
    315: {
      'lower_back': 1.0,
      'traps_upper': 0.7,
      'traps_mid_lower': 0.6,
      'gluteus_maximus': 0.6,
      'hamstrings': 0.45,
      'forearm_flexors': 0.55,
      'lats': 0.35,
      'quadriceps': 0.2,
    },

    // Shoulders
    32: _overheadPress,
    33: _seatedPress,
    34: {..._seatedPress, 'lateral_deltoid': 0.7, 'triceps': 0.45, 'chest_upper': 0.3},
    36: _lateralRaise,
    37: _lateralRaise,
    38: _frontRaise,
    39: {..._rearFly, 'traps_mid_lower': 0.65},
    40: _rearFly,
    41: {
      'posterior_deltoid': 1.0,
      'traps_mid_lower': 0.75,
      'rotator_cuff': 0.6,
      'lateral_deltoid': 0.3,
      'traps_upper': 0.25,
      'biceps': 0.2,
    },
    42: {..._seatedPress, 'lateral_deltoid': 0.55},
    161: {
      'lateral_deltoid': 1.0,
      'traps_upper': 0.7,
      'anterior_deltoid': 0.4,
      'biceps': 0.35,
      'brachialis': 0.35,
      'traps_mid_lower': 0.3,
      'forearm_extensors': 0.25,
    },
    164: _lateralRaise,
    320: {
      'anterior_deltoid': 1.0,
      'chest_upper': 0.7,
      'triceps': 0.5,
      'lateral_deltoid': 0.3,
      'chest_mid': 0.3,
      'rectus_abdominis': 0.25,
      'obliques': 0.25,
    },
    321: {..._overheadPress, 'quadriceps': 0.35, 'gluteus_maximus': 0.25, 'chest_upper': 0.25},
    322: _frontRaise,
    323: _rearFly,
    324: {..._seatedPress, 'lateral_deltoid': 0.55},
    325: {
      'anterior_deltoid': 1.0,
      'triceps': 0.6,
      'lateral_deltoid': 0.5,
      'chest_upper': 0.4,
      'traps_upper': 0.3,
      'rectus_abdominis': 0.2,
    },

    // Biceps
    47: _curl,
    48: {..._curl, 'brachialis': 0.65, 'forearm_flexors': 0.3},
    49: _curl,
    50: {..._curl, 'brachialis': 0.5, 'forearm_flexors': 0.3},
    51: _hammerCurl,
    52: _preacherCurl,
    53: {'biceps': 1.0, 'brachialis': 0.6, 'forearm_flexors': 0.25},
    54: _curl,
    163: _curl,
    330: _preacherCurl,
    331: _hammerCurl,
    332: _preacherCurl,

    // Triceps
    59: {
      'triceps': 1.0,
      'chest_mid': 0.65,
      'chest_lower': 0.5,
      'chest_upper': 0.4,
      'anterior_deltoid': 0.5,
    },
    60: _pushdown,
    61: _pushdown,
    63: _triceps,
    64: _triceps,
    66: {'triceps': 1.0, 'posterior_deltoid': 0.15},
    67: _tricepsDip,
    69: {'triceps': 1.0, 'anterior_deltoid': 0.4, 'chest_lower': 0.35},
    70: {
      'triceps': 1.0,
      'chest_mid': 0.65,
      'chest_lower': 0.5,
      'chest_upper': 0.35,
      'anterior_deltoid': 0.5,
      'rectus_abdominis': 0.25,
    },
    162: _pushdown,
    340: _pushdown,
    341: _tricepsDip,
    342: {..._tricepsDip, 'anterior_deltoid': 0.35},
    343: {'triceps': 1.0, 'posterior_deltoid': 0.15},

    // Forearms
    71: _wristCurl,
    73: _wristCurl,
    76: {
      'forearm_flexors': 1.0,
      'traps_upper': 0.6,
      'obliques': 0.45,
      'forearm_extensors': 0.4,
      'rectus_abdominis': 0.35,
      'gluteus_medius': 0.35,
      'traps_mid_lower': 0.3,
      'gastrocnemius': 0.25,
      'quadriceps': 0.2,
    },
    78: {'forearm_flexors': 1.0, 'lats': 0.3, 'forearm_extensors': 0.3, 'rotator_cuff': 0.2},
    350: {'forearm_extensors': 1.0},
    351: _wristCurl,
    352: {'forearm_extensors': 1.0, 'brachialis': 0.85, 'biceps': 0.5, 'forearm_flexors': 0.3},
    353: {'forearm_flexors': 1.0, 'forearm_extensors': 1.0, 'anterior_deltoid': 0.3},
    354: _wristCurl,
    355: _wristCurl,
    356: {'forearm_flexors': 1.0, 'forearm_extensors': 0.2},
    357: {'forearm_flexors': 1.0, 'forearm_extensors': 0.35},

    // Front of the thighs
    81: _squat,
    82: _frontSquat,
    83: {..._frontSquat, 'lower_back': 0.25, 'biceps': 0.15},
    84: _legPress,
    85: {..._legPress, 'gluteus_maximus': 0.5, 'adductors': 0.45, 'hamstrings': 0.15},
    86: {'quadriceps': 1.0},
    87: {..._lunge, 'adductors': 0.55, 'hamstrings': 0.35},
    88: _lunge,
    90: {..._squat, 'gluteus_maximus': 0.65, 'lower_back': 0.2, 'hamstrings': 0.2},
    361: {
      'quadriceps': 1.0,
      'gluteus_maximus': 0.9,
      'hamstrings': 0.55,
      'lower_back': 0.6,
      'traps_upper': 0.45,
      'traps_mid_lower': 0.35,
      'forearm_flexors': 0.5,
      'adductors': 0.45,
    },
    363: _lunge,
    364: {..._lunge, 'gluteus_maximus': 0.85},
    365: {..._squat, 'gluteus_maximus': 0.6, 'lower_back': 0.2, 'hamstrings': 0.2},
    366: {'quadriceps': 1.0, 'gluteus_maximus': 0.3, 'adductors': 0.3, 'soleus': 0.2},
    396: {
      'quadriceps': 1.0,
      'anterior_deltoid': 0.8,
      'gluteus_maximus': 0.65,
      'lateral_deltoid': 0.5,
      'triceps': 0.5,
      'adductors': 0.45,
      'rectus_abdominis': 0.25,
      'lower_back': 0.25,
    },

    // Back of the thighs
    96: _romanianDeadlift,
    97: {..._romanianDeadlift, 'lower_back': 0.5},
    99: {..._legCurl, 'gastrocnemius': 0.35},
    100: {..._legCurl, 'gastrocnemius': 0.25},
    106: {
      'hamstrings': 1.0,
      'gluteus_maximus': 0.95,
      'lower_back': 0.6,
      'quadriceps': 0.3,
      'rectus_abdominis': 0.3,
      'forearm_flexors': 0.3,
      'obliques': 0.2,
      'anterior_deltoid': 0.15,
    },
    362: {'hamstrings': 1.0, 'lower_back': 0.8, 'gluteus_maximus': 0.7, 'adductors': 0.35},
    367: _legCurl,
    368: {..._legCurl, 'gluteus_maximus': 0.2, 'lower_back': 0.2},

    // Glutes and inner thighs
    108: _hipThrust,
    109: {..._hipThrust, 'hamstrings': 0.4, 'quadriceps': 0.25},
    112: {..._gluteKickback, 'lower_back': 0.15},
    113: {'gluteus_medius': 1.0, 'gluteus_maximus': 0.35},
    119: {'adductors': 1.0, 'hamstrings': 0.15, 'gluteus_maximus': 0.15},
    360: {
      'gluteus_maximus': 1.0,
      'adductors': 0.85,
      'quadriceps': 0.7,
      'lower_back': 0.65,
      'hamstrings': 0.6,
      'forearm_flexors': 0.45,
      'traps_upper': 0.4,
      'traps_mid_lower': 0.35,
      'gluteus_medius': 0.35,
    },
    369: {'gluteus_maximus': 1.0, 'hamstrings': 0.7, 'lower_back': 0.35, 'adductors': 0.35},
    370: _hipThrust,
    371: {..._gluteKickback, 'quadriceps': 0.2},

    // Calves and shins
    120: _calfRaise,
    121: {'soleus': 1.0, 'gastrocnemius': 0.35},
    122: _calfRaise,
    372: _calfRaise,
    373: {'tibialis_anterior': 1.0},

    // Trunk
    130: _hangingRaise,
    131: {..._hangingRaise, 'obliques': 0.45},
    132: {..._crunch, 'obliques': 0.4},
    133: {
      'rectus_abdominis': 1.0,
      'obliques': 0.55,
      'lats': 0.4,
      'triceps': 0.2,
      'anterior_deltoid': 0.2,
    },
    135: {'rectus_abdominis': 1.0, 'obliques': 0.6, 'anterior_deltoid': 0.2, 'quadriceps': 0.15},
    136: {
      'obliques': 1.0,
      'gluteus_medius': 0.5,
      'rectus_abdominis': 0.45,
      'lower_back': 0.3,
      'lateral_deltoid': 0.2,
    },
    140: {'obliques': 1.0, 'rectus_abdominis': 0.6},
    141: {'rectus_abdominis': 1.0, 'obliques': 0.8},
    216: _crunch,
    380: _crunch,
    381: {..._crunch, 'obliques': 0.4, 'quadriceps': 0.2},
    382: {..._crunch, 'obliques': 0.45},
    383: {..._crunch, 'obliques': 0.4, 'quadriceps': 0.2},
    384: {
      'rectus_abdominis': 1.0,
      'obliques': 0.6,
      'quadriceps': 0.35,
      'anterior_deltoid': 0.3,
      'triceps': 0.2,
    },
    385: {
      'obliques': 1.0,
      'rectus_abdominis': 0.6,
      'anterior_deltoid': 0.2,
      'lats': 0.2,
      'gluteus_maximus': 0.15,
    },
    386: {'obliques': 1.0, 'rectus_abdominis': 0.6, 'anterior_deltoid': 0.15},
    387: {'rectus_abdominis': 1.0, 'obliques': 0.5},
    388: {'rectus_abdominis': 1.0, 'obliques': 0.4, 'quadriceps': 0.2},

    // Whole body and cardio
    395: {
      'lower_back': 1.0,
      'gluteus_maximus': 0.9,
      'traps_upper': 0.8,
      'quadriceps': 0.75,
      'hamstrings': 0.7,
      'anterior_deltoid': 0.4,
      'lateral_deltoid': 0.35,
      'traps_mid_lower': 0.4,
      'gastrocnemius': 0.35,
      'forearm_flexors': 0.4,
    },
    145: _run,
    146: {..._climb, 'gastrocnemius': 0.9, 'soleus': 0.8, 'quadriceps': 0.6},
    147: _run,
    148: {
      'quadriceps': 0.9,
      'lats': 0.9,
      'traps_mid_lower': 0.9,
      'gluteus_maximus': 0.7,
      'hamstrings': 0.55,
      'lower_back': 0.5,
      'biceps': 0.45,
      'brachialis': 0.4,
      'forearm_flexors': 0.4,
      'posterior_deltoid': 0.35,
      'rectus_abdominis': 0.3,
    },
    149: _cycle,
    151: _climb,
    152: {..._cycle, 'gluteus_maximus': 0.8, 'triceps': 0.15, 'lats': 0.15},
    153: {
      'gastrocnemius': 1.0,
      'soleus': 0.9,
      'quadriceps': 0.4,
      'forearm_flexors': 0.35,
      'tibialis_anterior': 0.2,
      'lateral_deltoid': 0.15,
    },
    166: {
      'anterior_deltoid': 0.6,
      'lateral_deltoid': 0.6,
      'rectus_abdominis': 0.4,
      'gastrocnemius': 0.4,
      'quadriceps': 0.4,
    },
    224: _cycle,
    227: {
      'quadriceps': 1.0,
      'chest_mid': 0.6,
      'chest_lower': 0.45,
      'chest_upper': 0.35,
      'gluteus_maximus': 0.6,
      'anterior_deltoid': 0.5,
      'triceps': 0.5,
      'rectus_abdominis': 0.5,
      'gastrocnemius': 0.5,
      'soleus': 0.4,
    },
    231: _walk,
    232: _run,
    233: {
      'gastrocnemius': 1.0,
      'soleus': 0.8,
      'lateral_deltoid': 0.7,
      'gluteus_medius': 0.6,
      'quadriceps': 0.4,
      'traps_upper': 0.3,
    },
    234: {
      'hamstrings': 0.6,
      'gluteus_maximus': 0.6,
      'obliques': 0.5,
      'quadriceps': 0.4,
      'rectus_abdominis': 0.35,
      'lateral_deltoid': 0.35,
    },
  };

  static final Map<String, Map<String, double>> _others = {
    'hiking': _climb,
    'treadmill_walk': _walk,
    'swimming': {
      'lats': 1.0,
      'anterior_deltoid': 0.6,
      'traps_mid_lower': 0.6,
      'lateral_deltoid': 0.5,
      'posterior_deltoid': 0.5,
      'triceps': 0.5,
      'rotator_cuff': 0.4,
      'rectus_abdominis': 0.4,
      'gluteus_maximus': 0.4,
      'chest_mid': 0.35,
      'quadriceps': 0.3,
    },
    'football': {
      'quadriceps': 1.0,
      'hamstrings': 0.7,
      'gluteus_maximus': 0.7,
      'gastrocnemius': 0.7,
      'adductors': 0.7,
      'soleus': 0.5,
      'gluteus_medius': 0.5,
      'tibialis_anterior': 0.4,
      'rectus_abdominis': 0.4,
      'obliques': 0.4,
    },
    'basketball': {
      'quadriceps': 1.0,
      'gastrocnemius': 0.8,
      'gluteus_maximus': 0.7,
      'soleus': 0.6,
      'anterior_deltoid': 0.6,
      'hamstrings': 0.5,
      'triceps': 0.5,
      'lateral_deltoid': 0.4,
      'gluteus_medius': 0.4,
      'forearm_flexors': 0.4,
      'rectus_abdominis': 0.35,
    },
    'volleyball': {
      'anterior_deltoid': 1.0,
      'quadriceps': 0.9,
      'lateral_deltoid': 0.7,
      'rotator_cuff': 0.7,
      'gluteus_maximus': 0.7,
      'gastrocnemius': 0.7,
      'triceps': 0.6,
      'posterior_deltoid': 0.5,
      'lats': 0.5,
      'rectus_abdominis': 0.5,
      'obliques': 0.5,
      'hamstrings': 0.4,
    },
    'cricket': {
      'anterior_deltoid': 1.0,
      'forearm_flexors': 0.8,
      'obliques': 0.8,
      'posterior_deltoid': 0.7,
      'lateral_deltoid': 0.7,
      'forearm_extensors': 0.7,
      'rotator_cuff': 0.6,
      'triceps': 0.5,
      'lats': 0.5,
      'quadriceps': 0.5,
      'gluteus_maximus': 0.5,
      'rectus_abdominis': 0.4,
    },
    'tennis': {
      'anterior_deltoid': 1.0,
      'rotator_cuff': 0.8,
      'obliques': 0.8,
      'forearm_flexors': 0.8,
      'forearm_extensors': 0.8,
      'quadriceps': 0.8,
      'posterior_deltoid': 0.7,
      'lateral_deltoid': 0.7,
      'gastrocnemius': 0.7,
      'chest_mid': 0.5,
      'triceps': 0.5,
      'lats': 0.5,
      'rectus_abdominis': 0.5,
      'gluteus_maximus': 0.5,
      'soleus': 0.5,
    },
    'badminton': {
      'anterior_deltoid': 1.0,
      'forearm_flexors': 0.9,
      'rotator_cuff': 0.8,
      'quadriceps': 0.8,
      'lateral_deltoid': 0.7,
      'forearm_extensors': 0.7,
      'gastrocnemius': 0.7,
      'posterior_deltoid': 0.6,
      'triceps': 0.6,
      'obliques': 0.6,
      'gluteus_maximus': 0.5,
      'soleus': 0.5,
      'rectus_abdominis': 0.4,
    },
    'table_tennis': {
      'anterior_deltoid': 1.0,
      'forearm_flexors': 0.9,
      'forearm_extensors': 0.8,
      'lateral_deltoid': 0.6,
      'posterior_deltoid': 0.6,
      'rotator_cuff': 0.6,
      'obliques': 0.6,
      'quadriceps': 0.5,
      'biceps': 0.4,
      'gluteus_maximus': 0.35,
      'gastrocnemius': 0.35,
    },
    'skating': {
      'quadriceps': 1.0,
      'gluteus_maximus': 0.9,
      'gluteus_medius': 0.8,
      'adductors': 0.7,
      'hamstrings': 0.6,
      'gastrocnemius': 0.5,
      'soleus': 0.4,
      'lower_back': 0.4,
      'obliques': 0.4,
      'tibialis_anterior': 0.4,
      'rectus_abdominis': 0.35,
    },
    'dancing': {
      'gastrocnemius': 1.0,
      'soleus': 0.8,
      'quadriceps': 0.7,
      'gluteus_maximus': 0.6,
      'gluteus_medius': 0.5,
      'obliques': 0.5,
      'hamstrings': 0.4,
      'rectus_abdominis': 0.4,
      'tibialis_anterior': 0.4,
      'lateral_deltoid': 0.3,
    },
    'other_sport': {
      'quadriceps': 1.0,
      'gluteus_maximus': 0.8,
      'gastrocnemius': 0.8,
      'hamstrings': 0.7,
      'gluteus_medius': 0.6,
      'soleus': 0.6,
      'adductors': 0.5,
      'rectus_abdominis': 0.4,
      'obliques': 0.4,
      'tibialis_anterior': 0.4,
    },
  };

  /// Words of a name and the movement they stand for. The first line that fits counts.
  static const _nameRules = [
    // Wrists and grip
    ('reverse wrist curl', 350),
    ('wrist extension', 350),
    ('wrist curl', 71),
    ('wrist roller|forearm roller', 353),
    ('roller forearm|wrist', 353),
    ('farmer|suitcase', 76),
    ('dead hang', 78),
    ('gripper', 356),
    ('pinch', 357),
    // Curls
    ('nordic', 368),
    ('leg|hamstring curl seated', 100),
    ('leg|hamstring curl standing', 367),
    ('leg|hamstring curl', 99),
    ('reverse curl', 352),
    ('hammer curl', 51),
    ('cross curl', 51),
    ('preacher curl', 52),
    ('spider curl', 332),
    ('concentration curl', 53),
    ('incline curl', 50),
    ('curl', 163),
    // Triceps
    ('close|narrow bench', 59),
    ('skull', 60),
    ('triceps|tricep kickback', 343),
    ('triceps|tricep dip', 67),
    ('bench dip', 69),
    ('assisted dip', 341),
    ('machine dip', 342),
    ('chest dip', 13),
    ('dip', 67),
    ('pushdown|pressdown', 162),
    ('push down triceps|tricep|rope|cable', 162),
    ('overhead extension triceps|tricep|rope|dumbbell|cable', 64),
    ('triceps|tricep extension', 60),
    ('french press', 64),
    // Trunk
    ('leg raise hanging|captain', 130),
    ('knee raise hanging|captain', 131),
    ('knee|toes to bar', 130),
    ('leg raise', 383),
    ('reverse crunch', 382),
    ('bicycle crunch', 141),
    ('oblique|side crunch', 140),
    ('cable crunch', 132),
    ('crunch', 216),
    ('sit up', 381),
    ('situp', 381),
    ('side plank', 136),
    ('plank', 135),
    ('russian twist', 140),
    ('twist', 140),
    ('woodchop|chop', 385),
    ('pallof', 386),
    ('dead bug', 387),
    ('hollow', 388),
    ('rollout', 133),
    ('ab wheel', 133),
    ('mountain climber', 384),
    // Shoulders
    ('face pull', 41),
    ('rear|reverse fly|flye|flies|raise|delt|pec', 40),
    ('lateral|side raise', 164),
    ('front raise', 38),
    ('upright row', 161),
    ('arnold', 34),
    ('landmine press', 320),
    ('push press', 321),
    ('thruster', 396),
    ('pike push', 325),
    ('handstand push', 325),
    ('shoulder press smith|machine', 42),
    ('shoulder|overhead|military press seated|dumbbell', 33),
    ('shoulder|overhead|military press', 32),
    // Chest
    ('leg press calf|calves', 122),
    ('leg press', 84),
    ('floor press', 160),
    ('incline push up', 305),
    ('diamond push', 70),
    ('push up', 15),
    ('pushup|pushups', 15),
    ('press up', 15),
    ('incline press|bench', 2),
    ('decline press|bench', 3),
    ('incline|low fly|flye|flies|crossover', 301),
    ('fly|flye|flies|crossover', 6),
    ('pec deck', 11),
    ('pullover', 306),
    ('squeeze press', 4),
    ('dumbbell bench', 4),
    ('bench press', 1),
    ('chest press', 10),
    // Back
    ('shrug', 30),
    ('straight arm pull|pulldown', 28),
    ('chin up', 165),
    ('chinup|chinups', 165),
    ('pull up', 22),
    ('pullup|pullups', 22),
    ('pulldown close|neutral|reverse|underhand', 26),
    ('pulldown', 25),
    ('pull down', 25),
    ('inverted|australian row', 314),
    ('row machine|supported|seal|seated|cable', 178),
    ('row one|single|dumbbell|kroc|meadows', 157),
    ('t bar row', 19),
    ('row !rower !rowing', 17),
    // Legs and hips
    ('romanian|stiff|straight deadlift|leg', 96),
    ('rdl', 96),
    ('sumo deadlift', 360),
    ('trap|hex bar', 361),
    ('rack pull', 315),
    ('deadlift', 16),
    ('good morning', 362),
    ('hyperextension', 31),
    ('back extension', 31),
    ('pull through', 369),
    ('kettlebell swing', 106),
    ('swing', 106),
    ('clean|snatch', 395),
    ('hip thrust', 108),
    ('glute bridge', 109),
    ('hip bridge', 109),
    ('kickback', 112),
    ('abduct', 113),
    ('abductor|clamshell|monster', 113),
    ('adduct', 119),
    ('leg extension', 86),
    ('wall sit', 366),
    ('split squat', 87),
    ('front squat', 82),
    ('goblet squat', 83),
    ('hack squat', 85),
    ('smith squat', 90),
    ('bodyweight squat', 365),
    ('squat', 81),
    ('step up', 363),
    ('lunge', 88),
    ('seated calf|calves', 121),
    ('tibialis', 373),
    ('calf|calves', 120),
    // Whole body and cardio
    ('burpee', 227),
    ('jumping jack', 233),
    ('jump rope', 153),
    ('skipping', 153),
    ('rower|rowing', 148),
    ('elliptical', 152),
    ('stair', 151),
    ('bike|cycling|cycle', 149),
    ('incline walk', 146),
    ('walk', 231),
    ('run|running|jog|jogging|sprint', 147),
  ];
}
