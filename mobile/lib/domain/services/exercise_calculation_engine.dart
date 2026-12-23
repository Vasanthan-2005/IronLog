import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/domain/entities/calculation_models.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

/// Centralized biomechanics, resistance, fractional muscle contribution,
/// and volume calculation engine for every built-in and custom exercise.
class ExerciseCalculationEngine {
  const ExerciseCalculationEngine._();

  static String _seedId(int num) =>
      '10000000-0000-4000-8000-00000000${num.toString().padLeft(4, '0')}';

  /// Audit lookup for all 110 built-in exercises in [ExerciseSeedCatalog].
  static final Map<String, ExerciseCalculationProfile> builtInProfilesById =
      _buildCatalogProfiles();

  static Map<String, ExerciseCalculationProfile> _buildCatalogProfiles() {
    final map = <String, ExerciseCalculationProfile>{};

    void reg(
      int num, {
      required ResistanceCalculationMode mode,
      required bool isCompound,
      bool isUnilateral = false,
      bool supportsPerHandPairInput = false,
      double? bodyweightFactor,
      double? resistanceRatio,
      int? machineBaseWeightGrams,
      bool ratioKnown = true,
      bool requiresConfiguration = false,
      String? configurationNote,
      List<String> stabilizerMuscleIds = const [],
      List<String>? secondaryOverride,
    }) {
      final id = _seedId(num);
      final seed = ExerciseSeedCatalog.exercises.firstWhere(
        (e) => e.id == id,
        orElse: () => throw StateError('Missing seed exercise #$num'),
      );
      final profile = _assembleProfile(
        id: seed.id,
        name: seed.name,
        equipment: seed.equipment,
        exerciseType: seed.exerciseType,
        primaryMuscleId: seed.primaryMuscleId,
        secondaryMuscleIds: secondaryOverride ?? seed.secondaryMuscleIds,
        stabilizerMuscleIds: stabilizerMuscleIds,
        resistanceMode: mode,
        isCompound: isCompound,
        isUnilateral: isUnilateral,
        supportsPerHandPairInput: supportsPerHandPairInput,
        bodyweightFactor: bodyweightFactor,
        resistanceRatio: resistanceRatio,
        machineBaseWeightGrams: machineBaseWeightGrams,
        ratioKnown: ratioKnown,
        requiresConfiguration: requiresConfiguration,
        configurationNote: configurationNote,
      );
      map[id] = profile;
    }

    const chest = ExerciseSeedCatalog.mgChest;
    const back = ExerciseSeedCatalog.mgBack;
    const shoulders = ExerciseSeedCatalog.mgShoulders;
    const biceps = ExerciseSeedCatalog.mgBiceps;
    const triceps = ExerciseSeedCatalog.mgTriceps;
    const forearms = ExerciseSeedCatalog.mgForearms;
    const quads = ExerciseSeedCatalog.mgQuadriceps;
    const hams = ExerciseSeedCatalog.mgHamstrings;
    const glutes = ExerciseSeedCatalog.mgGlutes;
    const calves = ExerciseSeedCatalog.mgCalves;
    const core = ExerciseSeedCatalog.mgCore;

    // -------------------------------------------------------------------------
    // Chest (1..15, 160, 170)
    // -------------------------------------------------------------------------
    reg(1, mode: ResistanceCalculationMode.externalWeight, isCompound: true, stabilizerMuscleIds: [core, back]);
    reg(2, mode: ResistanceCalculationMode.externalWeight, isCompound: true, stabilizerMuscleIds: [core]);
    reg(3, mode: ResistanceCalculationMode.externalWeight, isCompound: true, stabilizerMuscleIds: [core]);
    reg(4, mode: ResistanceCalculationMode.dumbbellPairOrSingle, isCompound: true, supportsPerHandPairInput: true, stabilizerMuscleIds: [core, forearms]);
    reg(5, mode: ResistanceCalculationMode.dumbbellPairOrSingle, isCompound: true, supportsPerHandPairInput: true, stabilizerMuscleIds: [core, forearms]);
    reg(6, mode: ResistanceCalculationMode.dumbbellPairOrSingle, isCompound: false, supportsPerHandPairInput: true, stabilizerMuscleIds: [biceps, core]);
    reg(
      8,
      mode: ResistanceCalculationMode.cableStack,
      isCompound: false,
      ratioKnown: false,
      requiresConfiguration: true,
      configurationNote: 'Dual-pulley ratio (1:1 vs 2:1) varies by cable station; tracking entered stack load.',
      stabilizerMuscleIds: [core],
    );
    reg(
      10,
      mode: ResistanceCalculationMode.machineWithRatio,
      isCompound: true,
      ratioKnown: false,
      requiresConfiguration: true,
      configurationNote: 'Machine lever-arm leverage varies by manufacturer; tracking selected stack load.',
    );
    reg(
      11,
      mode: ResistanceCalculationMode.machineWithRatio,
      isCompound: false,
      ratioKnown: false,
      requiresConfiguration: true,
      configurationNote: 'Cam leverage ratio is machine-specific; tracking selected stack load.',
    );
    reg(
      13,
      mode: ResistanceCalculationMode.bodyweightPlusExternal,
      isCompound: true,
      bodyweightFactor: 1.0,
      stabilizerMuscleIds: [core],
    );
    reg(
      15,
      mode: ResistanceCalculationMode.bodyweightPercent,
      isCompound: true,
      bodyweightFactor: 0.65,
      secondaryOverride: [triceps, shoulders],
      stabilizerMuscleIds: [core],
    );
    reg(160, mode: ResistanceCalculationMode.dumbbellPairOrSingle, isCompound: true, supportsPerHandPairInput: true, stabilizerMuscleIds: [core]);
    reg(
      170,
      mode: ResistanceCalculationMode.machineWithRatio,
      isCompound: true,
      ratioKnown: false,
      requiresConfiguration: true,
      configurationNote: 'Smith machine bar tare / counterbalance (typically 7–20 kg) varies; enter total or configure tare.',
      stabilizerMuscleIds: [core],
    );

    // -------------------------------------------------------------------------
    // Back (16..31, 157..159, 165, 178)
    // -------------------------------------------------------------------------
    reg(16, mode: ResistanceCalculationMode.externalWeight, isCompound: true, stabilizerMuscleIds: [core, quads]);
    reg(17, mode: ResistanceCalculationMode.externalWeight, isCompound: true, stabilizerMuscleIds: [core, hams]);
    reg(
      19,
      mode: ResistanceCalculationMode.externalWeight,
      isCompound: true,
      requiresConfiguration: true,
      configurationNote: 'Landmine lever angle slightly reduces effective load; tracking loaded plates/bar.',
      stabilizerMuscleIds: [core, hams],
    );
    reg(22, mode: ResistanceCalculationMode.bodyweightPlusExternal, isCompound: true, bodyweightFactor: 1.0, stabilizerMuscleIds: [core, shoulders]);
    reg(24, mode: ResistanceCalculationMode.assistedBodyweight, isCompound: true, bodyweightFactor: 1.0, stabilizerMuscleIds: [core, forearms]);
    reg(
      25,
      mode: ResistanceCalculationMode.cableStack,
      isCompound: true,
      ratioKnown: false,
      requiresConfiguration: true,
      configurationNote: 'Pulley ratio varies by cable tower; tracking selected stack load.',
      stabilizerMuscleIds: [core],
    );
    reg(
      26,
      mode: ResistanceCalculationMode.cableStack,
      isCompound: true,
      ratioKnown: false,
      requiresConfiguration: true,
      configurationNote: 'Pulley ratio varies by cable tower; tracking selected stack load.',
      stabilizerMuscleIds: [core],
    );
    reg(
      27,
      mode: ResistanceCalculationMode.cableStack,
      isCompound: true,
      ratioKnown: false,
      requiresConfiguration: true,
      configurationNote: 'Pulley ratio varies by cable tower; tracking selected stack load.',
      stabilizerMuscleIds: [core],
    );
    reg(
      28,
      mode: ResistanceCalculationMode.cableStack,
      isCompound: false,
      ratioKnown: false,
      requiresConfiguration: true,
      configurationNote: 'Pulley ratio varies by cable tower; tracking selected stack load.',
    );
    reg(30, mode: ResistanceCalculationMode.externalWeight, isCompound: false, stabilizerMuscleIds: [core]);
    reg(
      31,
      mode: ResistanceCalculationMode.bodyweightPercent,
      isCompound: true,
      bodyweightFactor: 0.45,
      stabilizerMuscleIds: [core],
    );
    reg(157, mode: ResistanceCalculationMode.dumbbellPairOrSingle, isCompound: true, isUnilateral: true, stabilizerMuscleIds: [core]);
    reg(158, mode: ResistanceCalculationMode.dumbbellPairOrSingle, isCompound: true, supportsPerHandPairInput: true, stabilizerMuscleIds: [core, hams]);
    reg(159, mode: ResistanceCalculationMode.dumbbellPairOrSingle, isCompound: false, supportsPerHandPairInput: true, stabilizerMuscleIds: [core]);
    reg(165, mode: ResistanceCalculationMode.bodyweightPlusExternal, isCompound: true, bodyweightFactor: 1.0, stabilizerMuscleIds: [core, shoulders]);
    reg(
      178,
      mode: ResistanceCalculationMode.machineWithRatio,
      isCompound: true,
      ratioKnown: false,
      requiresConfiguration: true,
      configurationNote: 'Lever arm leverage is machine-specific; tracking selected stack/plate load.',
    );

    // -------------------------------------------------------------------------
    // Shoulders (32..42, 161, 164)
    // -------------------------------------------------------------------------
    reg(32, mode: ResistanceCalculationMode.externalWeight, isCompound: true, stabilizerMuscleIds: [glutes, back]);
    reg(33, mode: ResistanceCalculationMode.dumbbellPairOrSingle, isCompound: true, supportsPerHandPairInput: true, stabilizerMuscleIds: [core]);
    reg(34, mode: ResistanceCalculationMode.dumbbellPairOrSingle, isCompound: true, supportsPerHandPairInput: true, stabilizerMuscleIds: [core]);
    reg(
      36,
      mode: ResistanceCalculationMode.cableStack,
      isCompound: false,
      isUnilateral: true,
      ratioKnown: false,
      requiresConfiguration: true,
      configurationNote: 'Single-arm functional trainer pulley (2:1 vs 1:1) varies; tracking selected stack.',
      stabilizerMuscleIds: [core, forearms],
    );
    reg(
      37,
      mode: ResistanceCalculationMode.machineWithRatio,
      isCompound: false,
      ratioKnown: false,
      requiresConfiguration: true,
      configurationNote: 'Machine cam ratio varies by unit; tracking selected stack load.',
    );
    reg(38, mode: ResistanceCalculationMode.dumbbellPairOrSingle, isCompound: false, supportsPerHandPairInput: true, stabilizerMuscleIds: [core]);
    reg(
      39,
      mode: ResistanceCalculationMode.machineWithRatio,
      isCompound: false,
      ratioKnown: false,
      requiresConfiguration: true,
      configurationNote: 'Machine cam ratio varies by unit; tracking selected stack load.',
    );
    reg(40, mode: ResistanceCalculationMode.dumbbellPairOrSingle, isCompound: false, supportsPerHandPairInput: true, stabilizerMuscleIds: [core]);
    reg(
      41,
      mode: ResistanceCalculationMode.cableStack,
      isCompound: true,
      ratioKnown: false,
      requiresConfiguration: true,
      configurationNote: 'Pulley ratio varies by cable tower; tracking selected stack load.',
      stabilizerMuscleIds: [core, forearms],
    );
    reg(
      42,
      mode: ResistanceCalculationMode.machineWithRatio,
      isCompound: true,
      ratioKnown: false,
      requiresConfiguration: true,
      configurationNote: 'Machine leverage varies by manufacturer; tracking selected stack load.',
    );
    reg(161, mode: ResistanceCalculationMode.dumbbellPairOrSingle, isCompound: true, supportsPerHandPairInput: true, stabilizerMuscleIds: [core, forearms]);
    reg(164, mode: ResistanceCalculationMode.dumbbellPairOrSingle, isCompound: false, supportsPerHandPairInput: true, stabilizerMuscleIds: [core]);

    // -------------------------------------------------------------------------
    // Biceps (47..54, 163)
    // -------------------------------------------------------------------------
    reg(47, mode: ResistanceCalculationMode.externalWeight, isCompound: false, stabilizerMuscleIds: [core]);
    reg(48, mode: ResistanceCalculationMode.externalWeight, isCompound: false, stabilizerMuscleIds: [core]);
    reg(49, mode: ResistanceCalculationMode.dumbbellPairOrSingle, isCompound: false, isUnilateral: true, stabilizerMuscleIds: [core]);
    reg(50, mode: ResistanceCalculationMode.dumbbellPairOrSingle, isCompound: false, supportsPerHandPairInput: true);
    reg(51, mode: ResistanceCalculationMode.dumbbellPairOrSingle, isCompound: false, supportsPerHandPairInput: true);
    reg(52, mode: ResistanceCalculationMode.externalWeight, isCompound: false);
    reg(53, mode: ResistanceCalculationMode.dumbbellPairOrSingle, isCompound: false, isUnilateral: true);
    reg(
      54,
      mode: ResistanceCalculationMode.cableStack,
      isCompound: false,
      ratioKnown: false,
      requiresConfiguration: true,
      configurationNote: 'Pulley ratio varies by cable tower; tracking selected stack load.',
      stabilizerMuscleIds: [core],
    );
    reg(163, mode: ResistanceCalculationMode.dumbbellPairOrSingle, isCompound: false, supportsPerHandPairInput: true, stabilizerMuscleIds: [core]);

    // -------------------------------------------------------------------------
    // Triceps (59..70, 162)
    // -------------------------------------------------------------------------
    reg(59, mode: ResistanceCalculationMode.externalWeight, isCompound: true, stabilizerMuscleIds: [core]);
    reg(60, mode: ResistanceCalculationMode.externalWeight, isCompound: false);
    reg(
      61,
      mode: ResistanceCalculationMode.cableStack,
      isCompound: false,
      ratioKnown: false,
      requiresConfiguration: true,
      configurationNote: 'Pulley ratio varies by cable tower; tracking selected stack load.',
      stabilizerMuscleIds: [core, forearms],
    );
    reg(
      63,
      mode: ResistanceCalculationMode.cableStack,
      isCompound: false,
      ratioKnown: false,
      requiresConfiguration: true,
      configurationNote: 'Pulley ratio varies by cable tower; tracking selected stack load.',
      stabilizerMuscleIds: [core],
    );
    reg(64, mode: ResistanceCalculationMode.externalWeight, isCompound: false, stabilizerMuscleIds: [core, shoulders]);
    reg(
      66,
      mode: ResistanceCalculationMode.cableStack,
      isCompound: false,
      isUnilateral: true,
      ratioKnown: false,
      requiresConfiguration: true,
      configurationNote: 'Single-arm pulley ratio varies; tracking selected stack load.',
    );
    reg(67, mode: ResistanceCalculationMode.bodyweightPlusExternal, isCompound: true, bodyweightFactor: 1.0, stabilizerMuscleIds: [core]);
    reg(69, mode: ResistanceCalculationMode.bodyweightPercent, isCompound: true, bodyweightFactor: 0.65, stabilizerMuscleIds: [chest]);
    reg(70, mode: ResistanceCalculationMode.bodyweightPercent, isCompound: true, bodyweightFactor: 0.68, stabilizerMuscleIds: [core]);
    reg(
      162,
      mode: ResistanceCalculationMode.cableStack,
      isCompound: false,
      ratioKnown: false,
      requiresConfiguration: true,
      configurationNote: 'Pulley ratio varies by cable tower; tracking selected stack load.',
      stabilizerMuscleIds: [core, forearms],
    );

    // -------------------------------------------------------------------------
    // Forearms (71..78)
    // -------------------------------------------------------------------------
    reg(71, mode: ResistanceCalculationMode.externalWeight, isCompound: false);
    reg(73, mode: ResistanceCalculationMode.dumbbellPairOrSingle, isCompound: false, isUnilateral: true);
    reg(76, mode: ResistanceCalculationMode.cardioOrDistance, isCompound: true, supportsPerHandPairInput: true, stabilizerMuscleIds: [shoulders, calves]);
    reg(78, mode: ResistanceCalculationMode.isometricDuration, isCompound: false, bodyweightFactor: 1.0, stabilizerMuscleIds: [core]);

    // -------------------------------------------------------------------------
    // Quadriceps (81..90)
    // -------------------------------------------------------------------------
    reg(81, mode: ResistanceCalculationMode.externalWeight, isCompound: true, stabilizerMuscleIds: [core, hams, calves]);
    reg(82, mode: ResistanceCalculationMode.externalWeight, isCompound: true, stabilizerMuscleIds: [back, calves]);
    reg(83, mode: ResistanceCalculationMode.externalWeight, isCompound: true, stabilizerMuscleIds: [back]);
    reg(
      84,
      mode: ResistanceCalculationMode.machineWithRatio,
      isCompound: true,
      ratioKnown: false,
      requiresConfiguration: true,
      configurationNote: '45-degree leg press sled tare & mechanical angle factor vary; enter plates or configure ratio/sled.',
      stabilizerMuscleIds: [hams],
    );
    reg(
      85,
      mode: ResistanceCalculationMode.machineWithRatio,
      isCompound: true,
      ratioKnown: false,
      requiresConfiguration: true,
      configurationNote: 'Hack squat carriage weight & rail angle vary; tracking loaded plates unless configured.',
      stabilizerMuscleIds: [core],
    );
    reg(
      86,
      mode: ResistanceCalculationMode.machineWithRatio,
      isCompound: false,
      ratioKnown: false,
      requiresConfiguration: true,
      configurationNote: 'Machine cam ratio varies; tracking selected stack load.',
    );
    reg(87, mode: ResistanceCalculationMode.dumbbellPairOrSingle, isCompound: true, isUnilateral: true, stabilizerMuscleIds: [hams, calves]);
    reg(88, mode: ResistanceCalculationMode.dumbbellPairOrSingle, isCompound: true, isUnilateral: true, stabilizerMuscleIds: [core, calves]);
    reg(
      90,
      mode: ResistanceCalculationMode.machineWithRatio,
      isCompound: true,
      ratioKnown: false,
      requiresConfiguration: true,
      configurationNote: 'Smith bar tare/counterweight varies (typically 7–20 kg); tracking entered weight unless configured.',
      stabilizerMuscleIds: [core],
    );

    // -------------------------------------------------------------------------
    // Hamstrings (96..106)
    // -------------------------------------------------------------------------
    reg(96, mode: ResistanceCalculationMode.externalWeight, isCompound: true, stabilizerMuscleIds: [core, forearms]);
    reg(97, mode: ResistanceCalculationMode.dumbbellPairOrSingle, isCompound: true, supportsPerHandPairInput: true, stabilizerMuscleIds: [core, forearms]);
    reg(
      99,
      mode: ResistanceCalculationMode.machineWithRatio,
      isCompound: false,
      ratioKnown: false,
      requiresConfiguration: true,
      configurationNote: 'Cam leverage ratio varies by machine; tracking selected stack load.',
    );
    reg(
      100,
      mode: ResistanceCalculationMode.machineWithRatio,
      isCompound: false,
      ratioKnown: false,
      requiresConfiguration: true,
      configurationNote: 'Cam leverage ratio varies by machine; tracking selected stack load.',
    );
    reg(106, mode: ResistanceCalculationMode.externalWeight, isCompound: true, stabilizerMuscleIds: [forearms, shoulders]);

    // -------------------------------------------------------------------------
    // Glutes (108..119)
    // -------------------------------------------------------------------------
    reg(108, mode: ResistanceCalculationMode.externalWeight, isCompound: true, stabilizerMuscleIds: [core]);
    reg(109, mode: ResistanceCalculationMode.externalWeight, isCompound: true, stabilizerMuscleIds: [core]);
    reg(
      112,
      mode: ResistanceCalculationMode.cableStack,
      isCompound: false,
      isUnilateral: true,
      ratioKnown: false,
      requiresConfiguration: true,
      configurationNote: 'Pulley ratio varies by cable tower; tracking selected stack load.',
      stabilizerMuscleIds: [core],
    );
    reg(
      113,
      mode: ResistanceCalculationMode.machineWithRatio,
      isCompound: false,
      ratioKnown: false,
      requiresConfiguration: true,
      configurationNote: 'Machine leverage varies; tracking selected stack load.',
    );
    reg(
      119,
      mode: ResistanceCalculationMode.machineWithRatio,
      isCompound: false,
      ratioKnown: false,
      requiresConfiguration: true,
      configurationNote: 'Machine leverage varies; tracking selected stack load.',
    );

    // -------------------------------------------------------------------------
    // Calves (120..122)
    // -------------------------------------------------------------------------
    reg(
      120,
      mode: ResistanceCalculationMode.machineWithRatio,
      isCompound: false,
      ratioKnown: false,
      requiresConfiguration: true,
      configurationNote: 'Machine leverage/shoulder pad tare varies; tracking selected stack.',
    );
    reg(
      121,
      mode: ResistanceCalculationMode.machineWithRatio,
      isCompound: false,
      ratioKnown: false,
      requiresConfiguration: true,
      configurationNote: 'Seated lever ratio varies; tracking loaded plates.',
    );
    reg(
      122,
      mode: ResistanceCalculationMode.machineWithRatio,
      isCompound: false,
      ratioKnown: false,
      requiresConfiguration: true,
      configurationNote: '45-degree leg press sled tare & angle factor vary; tracking loaded plates.',
    );

    // -------------------------------------------------------------------------
    // Core (130..141, 216)
    // -------------------------------------------------------------------------
    reg(130, mode: ResistanceCalculationMode.bodyweightPercent, isCompound: true, bodyweightFactor: 0.45);
    reg(131, mode: ResistanceCalculationMode.bodyweightPercent, isCompound: true, bodyweightFactor: 0.38);
    reg(
      132,
      mode: ResistanceCalculationMode.cableStack,
      isCompound: false,
      ratioKnown: false,
      requiresConfiguration: true,
      configurationNote: 'Pulley ratio varies by cable tower; tracking selected stack load.',
      stabilizerMuscleIds: [shoulders],
    );
    reg(133, mode: ResistanceCalculationMode.bodyweightPercent, isCompound: true, bodyweightFactor: 0.55);
    reg(135, mode: ResistanceCalculationMode.isometricDuration, isCompound: false, bodyweightFactor: 0.65, stabilizerMuscleIds: [glutes]);
    reg(136, mode: ResistanceCalculationMode.isometricDuration, isCompound: false, isUnilateral: true, bodyweightFactor: 0.50);
    reg(140, mode: ResistanceCalculationMode.externalWeight, isCompound: false);
    reg(141, mode: ResistanceCalculationMode.bodyweightPercent, isCompound: false, bodyweightFactor: 0.35);
    reg(216, mode: ResistanceCalculationMode.bodyweightPercent, isCompound: false, bodyweightFactor: 0.35);

    // -------------------------------------------------------------------------
    // Cardio / Conditioning / Warm-up (145..153, 166, 224..234)
    // -------------------------------------------------------------------------
    for (final id in [145, 146, 147, 148, 149, 151, 152, 153, 166, 224, 231, 232, 233, 234]) {
      reg(id, mode: ResistanceCalculationMode.cardioOrDistance, isCompound: true);
    }
    reg(227, mode: ResistanceCalculationMode.bodyweightPercent, isCompound: true, bodyweightFactor: 0.85);

    // Newer exercises follow the same rules as custom ones: equipment, type, name.
    for (final seed in ExerciseSeedCatalog.exercises) {
      map.putIfAbsent(seed.id, () => _inferProfile(
        exerciseId: seed.id,
        exerciseName: seed.name,
        equipment: seed.equipment,
        exerciseType: seed.exerciseType,
        primaryMuscleId: seed.primaryMuscleId,
        secondaryMuscleIds: seed.secondaryMuscleIds,
      ));
    }

    return Map.unmodifiable(map);
  }

  /// Resolves the canonical calculation profile for any built-in or custom exercise,
  /// applying optional DB/snapshot overrides.
  static ExerciseCalculationProfile resolveProfile({
    required String exerciseId,
    required String exerciseName,
    required EquipmentType equipment,
    required ExerciseType exerciseType,
    required String primaryMuscleId,
    List<String> secondaryMuscleIds = const [],
    List<String> stabilizerMuscleIds = const [],
    ResistanceCalculationMode? resistanceModeOverride,
    double? bodyweightFactorOverride,
    double? resistanceRatioOverride,
    int? machineBaseWeightGramsOverride,
    bool? isUnilateralOverride,
    bool? supportsPerHandPairInputOverride,
  }) {
    final seedProfile = builtInProfilesById[exerciseId];
    if (seedProfile != null &&
        resistanceModeOverride == null &&
        bodyweightFactorOverride == null &&
        resistanceRatioOverride == null &&
        machineBaseWeightGramsOverride == null &&
        isUnilateralOverride == null &&
        supportsPerHandPairInputOverride == null &&
        stabilizerMuscleIds.isEmpty) {
      return seedProfile;
    }

    if (seedProfile != null) {
      final effRatio = resistanceRatioOverride ?? seedProfile.resistanceRatio;
      final effBase =
          machineBaseWeightGramsOverride ?? seedProfile.machineBaseWeightGrams;
      final hasUserRatioConfig =
          resistanceRatioOverride != null || machineBaseWeightGramsOverride != null;
      return _assembleProfile(
        id: exerciseId,
        name: exerciseName,
        equipment: equipment,
        exerciseType: exerciseType,
        primaryMuscleId: primaryMuscleId,
        secondaryMuscleIds:
            secondaryMuscleIds.isNotEmpty ? secondaryMuscleIds : seedProfile.secondaryMuscleIds,
        stabilizerMuscleIds:
            stabilizerMuscleIds.isNotEmpty ? stabilizerMuscleIds : seedProfile.stabilizerMuscleIds,
        resistanceMode: resistanceModeOverride ?? seedProfile.resistanceMode,
        isCompound: seedProfile.isCompound,
        isUnilateral: isUnilateralOverride ?? seedProfile.isUnilateral,
        supportsPerHandPairInput:
            supportsPerHandPairInputOverride ?? seedProfile.supportsPerHandPairInput,
        bodyweightFactor: bodyweightFactorOverride ?? seedProfile.bodyweightFactor,
        resistanceRatio: effRatio,
        machineBaseWeightGrams: effBase,
        ratioKnown: hasUserRatioConfig ? true : seedProfile.ratioKnown,
        requiresConfiguration:
            hasUserRatioConfig ? false : seedProfile.requiresConfiguration,
        configurationNote: seedProfile.configurationNote,
      );
    }

    return _inferProfile(
      exerciseId: exerciseId,
      exerciseName: exerciseName,
      equipment: equipment,
      exerciseType: exerciseType,
      primaryMuscleId: primaryMuscleId,
      secondaryMuscleIds: secondaryMuscleIds,
      stabilizerMuscleIds: stabilizerMuscleIds,
      resistanceModeOverride: resistanceModeOverride,
      bodyweightFactorOverride: bodyweightFactorOverride,
      resistanceRatioOverride: resistanceRatioOverride,
      machineBaseWeightGramsOverride: machineBaseWeightGramsOverride,
      isUnilateralOverride: isUnilateralOverride,
      supportsPerHandPairInputOverride: supportsPerHandPairInputOverride,
    );
  }

  /// Rule-based deterministic inference for custom & future exercises.
  static ExerciseCalculationProfile _inferProfile({
    required String exerciseId,
    required String exerciseName,
    required EquipmentType equipment,
    required ExerciseType exerciseType,
    required String primaryMuscleId,
    List<String> secondaryMuscleIds = const [],
    List<String> stabilizerMuscleIds = const [],
    ResistanceCalculationMode? resistanceModeOverride,
    double? bodyweightFactorOverride,
    double? resistanceRatioOverride,
    int? machineBaseWeightGramsOverride,
    bool? isUnilateralOverride,
    bool? supportsPerHandPairInputOverride,
  }) {
    final lower = exerciseName.toLowerCase();
    final inferredUnilateral =
        isUnilateralOverride ??
        (lower.contains('single arm') ||
            lower.contains('single-arm') ||
            lower.contains('one arm') ||
            lower.contains('one-arm') ||
            lower.contains('single leg') ||
            lower.contains('single-leg') ||
            lower.contains('unilateral') ||
            lower.contains('bulgarian') ||
            lower.contains('split squat') ||
            lower.contains('lunge') ||
            lower.contains('concentration') ||
            lower.contains('kickback') ||
            lower.contains('side plank') ||
            (equipment == EquipmentType.dumbbell &&
                lower.contains('row') &&
                !lower.contains('bent over') &&
                !lower.contains('bent-over')));

    late final ResistanceCalculationMode inferredMode;
    double? inferredBwFactor = bodyweightFactorOverride;
    var ratioKnown = true;
    var requiresConfig = false;
    String? configNote;
    var supportsPair = supportsPerHandPairInputOverride ?? false;

    if (resistanceModeOverride != null) {
      inferredMode = resistanceModeOverride;
    } else if (exerciseType == ExerciseType.cardio ||
        exerciseType == ExerciseType.distance) {
      inferredMode = ResistanceCalculationMode.cardioOrDistance;
    } else if (exerciseType == ExerciseType.duration) {
      final looksCardioPrep =
          lower.contains('warm up') ||
          lower.contains('warmup') ||
          lower.contains('stretch') ||
          lower.contains('jump rope') ||
          lower.contains('jumping jack') ||
          lower.contains('jog') ||
          lower.contains('run') ||
          lower.contains('walk') ||
          lower.contains('bike') ||
          lower.contains('row') && equipment == EquipmentType.cardioMachine;
      if (looksCardioPrep) {
        inferredMode = ResistanceCalculationMode.cardioOrDistance;
      } else {
        inferredMode = ResistanceCalculationMode.isometricDuration;
        if (lower.contains('dead hang') || lower.contains('hang')) {
          inferredBwFactor ??= 1.0;
        } else if (lower.contains('side plank')) {
          inferredBwFactor ??= 0.50;
        } else if (lower.contains('plank')) {
          inferredBwFactor ??= 0.65;
        } else if (lower.contains('wall sit') || lower.contains('l-sit')) {
          inferredBwFactor ??= 0.70;
          requiresConfig = bodyweightFactorOverride == null;
          configNote = 'Isometric hold BW % can be tuned in exercise settings.';
        }
      }
    } else if (exerciseType == ExerciseType.assistedBodyweight) {
      inferredMode = ResistanceCalculationMode.assistedBodyweight;
      inferredBwFactor ??= 1.0;
    } else if (exerciseType == ExerciseType.bodyweightReps ||
        (equipment == EquipmentType.bodyweight &&
            !lower.contains('weighted belt') &&
            !lower.contains('back extension'))) {
      if (lower.contains('incline push') || lower.contains('wall push')) {
        inferredMode = ResistanceCalculationMode.bodyweightPercent;
        inferredBwFactor ??= 0.45;
      } else if (lower.contains('decline push') || lower.contains('feet elevated')) {
        inferredMode = ResistanceCalculationMode.bodyweightPercent;
        inferredBwFactor ??= 0.75;
      } else if (lower.contains('diamond push')) {
        inferredMode = ResistanceCalculationMode.bodyweightPercent;
        inferredBwFactor ??= 0.68;
      } else if (lower.contains('push-up') || lower.contains('push up') || lower.contains('pushup')) {
        inferredMode = ResistanceCalculationMode.bodyweightPercent;
        inferredBwFactor ??= 0.65;
      } else if (lower.contains('bench dip')) {
        inferredMode = ResistanceCalculationMode.bodyweightPercent;
        inferredBwFactor ??= 0.65;
      } else if (lower.contains('pull-up') ||
          lower.contains('pull up') ||
          lower.contains('chin-up') ||
          lower.contains('chin up') ||
          lower.contains('muscle-up') ||
          lower.contains('dip')) {
        inferredMode = ResistanceCalculationMode.bodyweightPlusExternal;
        inferredBwFactor ??= 1.0;
      } else if (lower.contains('crunch') || lower.contains('sit-up') || lower.contains('sit up')) {
        inferredMode = ResistanceCalculationMode.bodyweightPercent;
        inferredBwFactor ??= 0.35;
      } else if (lower.contains('leg raise')) {
        inferredMode = ResistanceCalculationMode.bodyweightPercent;
        inferredBwFactor ??= 0.45;
      } else if (lower.contains('knee raise')) {
        inferredMode = ResistanceCalculationMode.bodyweightPercent;
        inferredBwFactor ??= 0.38;
      } else if (lower.contains('back extension') || lower.contains('hyperextension')) {
        inferredMode = ResistanceCalculationMode.bodyweightPercent;
        inferredBwFactor ??= 0.45;
      } else {
        inferredMode = ResistanceCalculationMode.bodyweightPercent;
        inferredBwFactor ??= 0.70;
        requiresConfig = bodyweightFactorOverride == null;
        configNote = 'Using estimated 70% bodyweight multiplier; adjust in exercise settings if desired.';
      }
    } else if (equipment == EquipmentType.resistanceBand) {
      inferredMode = ResistanceCalculationMode.resistanceBand;
      ratioKnown = false;
      requiresConfig = true;
      configNote = 'Enter approximate band tension load for volume tracking.';
    } else if (equipment == EquipmentType.smithMachine || equipment == EquipmentType.machine) {
      inferredMode = ResistanceCalculationMode.machineWithRatio;
      ratioKnown = resistanceRatioOverride != null || machineBaseWeightGramsOverride != null;
      requiresConfig = !ratioKnown;
      if (requiresConfig) {
        configNote = 'Machine leverage / bar tare varies; tracking entered stack or plate load.';
      }
    } else if (equipment == EquipmentType.cable) {
      inferredMode = ResistanceCalculationMode.cableStack;
      ratioKnown = resistanceRatioOverride != null;
      requiresConfig = !ratioKnown;
      if (requiresConfig) {
        configNote = 'Cable pulley ratio varies; tracking selected stack weight.';
      }
    } else if (equipment == EquipmentType.dumbbell) {
      inferredMode = ResistanceCalculationMode.dumbbellPairOrSingle;
      supportsPair = supportsPerHandPairInputOverride ?? !inferredUnilateral;
    } else {
      inferredMode = ResistanceCalculationMode.externalWeight;
    }

    final isCompound =
        secondaryMuscleIds.isNotEmpty ||
        lower.contains('press') ||
        lower.contains('squat') ||
        lower.contains('deadlift') ||
        lower.contains('row') ||
        lower.contains('pull') ||
        lower.contains('dip') ||
        lower.contains('lunge') ||
        lower.contains('thrust');

    return _assembleProfile(
      id: exerciseId,
      name: exerciseName,
      equipment: equipment,
      exerciseType: exerciseType,
      primaryMuscleId: primaryMuscleId,
      secondaryMuscleIds: secondaryMuscleIds,
      stabilizerMuscleIds: stabilizerMuscleIds,
      resistanceMode: inferredMode,
      isCompound: isCompound,
      isUnilateral: inferredUnilateral,
      supportsPerHandPairInput: supportsPair,
      bodyweightFactor: inferredBwFactor,
      resistanceRatio: resistanceRatioOverride,
      machineBaseWeightGrams: machineBaseWeightGramsOverride,
      ratioKnown: ratioKnown,
      requiresConfiguration: requiresConfig,
      configurationNote: configNote,
    );
  }

  static ExerciseCalculationProfile _assembleProfile({
    required String id,
    required String name,
    required EquipmentType equipment,
    required ExerciseType exerciseType,
    required String primaryMuscleId,
    required List<String> secondaryMuscleIds,
    required List<String> stabilizerMuscleIds,
    required ResistanceCalculationMode resistanceMode,
    required bool isCompound,
    required bool isUnilateral,
    required bool supportsPerHandPairInput,
    double? bodyweightFactor,
    double? resistanceRatio,
    int? machineBaseWeightGrams,
    bool ratioKnown = true,
    bool requiresConfiguration = false,
    String? configurationNote,
  }) {
    final seen = <String>{primaryMuscleId};
    final cleanSecondary = <String>[];
    for (final m in secondaryMuscleIds) {
      if (seen.add(m)) cleanSecondary.add(m);
    }
    final cleanStabilizers = <String>[];
    for (final m in stabilizerMuscleIds) {
      if (seen.add(m)) cleanStabilizers.add(m);
    }

    final contributions = <MuscleContributionSpec>[
      MuscleContributionSpec(
        muscleId: primaryMuscleId,
        role: MuscleContributionRole.primary,
        setCredit: 1.0,
        volumeCredit: 1.0,
      ),
      for (final sec in cleanSecondary)
        MuscleContributionSpec(
          muscleId: sec,
          role: MuscleContributionRole.secondary,
          setCredit: 0.5,
          volumeCredit: 0.5,
        ),
      for (final stab in cleanStabilizers)
        MuscleContributionSpec(
          muscleId: stab,
          role: MuscleContributionRole.stabilizer,
          setCredit: 0.0,
          volumeCredit: 0.0,
        ),
    ];

    return ExerciseCalculationProfile(
      exerciseId: id,
      exerciseName: name,
      equipment: equipment,
      exerciseType: exerciseType,
      resistanceMode: resistanceMode,
      isCompound: isCompound,
      isUnilateral: isUnilateral,
      supportsPerHandPairInput: supportsPerHandPairInput && !isUnilateral,
      primaryMuscleId: primaryMuscleId,
      secondaryMuscleIds: List.unmodifiable(cleanSecondary),
      stabilizerMuscleIds: List.unmodifiable(cleanStabilizers),
      bodyweightFactor: bodyweightFactor,
      resistanceRatio: resistanceRatio,
      machineBaseWeightGrams: machineBaseWeightGrams,
      ratioKnown: ratioKnown,
      requiresConfiguration: requiresConfiguration,
      configurationNote: configurationNote,
      contributions: List.unmodifiable(contributions),
    );
  }

  /// Validates input values before saving or evaluating a set.
  static SetValidationResult validateSetInput({
    required ExerciseCalculationProfile profile,
    int? weightGrams,
    int? assistanceGrams,
    int? manualEffectiveLoadGrams,
    int? reps,
    int? durationSeconds,
    int? distanceMm,
    bool isCompleted = false,
    int? bodyweightGrams,
  }) {
    final errors = <String>[];
    final warnings = <String>[];

    if (weightGrams != null && weightGrams < 0) {
      errors.add('Weight cannot be negative.');
    }
    if (assistanceGrams != null && assistanceGrams < 0) {
      errors.add('Assistance cannot be negative.');
    }
    if (manualEffectiveLoadGrams != null && manualEffectiveLoadGrams < 0) {
      errors.add('Manual load override cannot be negative.');
    }
    if (reps != null && reps < 0) {
      errors.add('Reps cannot be negative.');
    }
    if (durationSeconds != null && durationSeconds < 0) {
      errors.add('Duration cannot be negative.');
    }
    if (distanceMm != null && distanceMm < 0) {
      errors.add('Distance cannot be negative.');
    }

    if (isCompleted) {
      if (profile.isDurationBased && (durationSeconds ?? 0) <= 0) {
        errors.add('Completed duration set must have duration > 0 seconds.');
      } else if (profile.resistanceMode.isRepetitionResistance &&
          !profile.isDurationBased &&
          (reps ?? 0) <= 0) {
        errors.add('Completed strength set must have at least 1 rep.');
      }
    }

    if (profile.resistanceMode == ResistanceCalculationMode.assistedBodyweight &&
        bodyweightGrams != null &&
        bodyweightGrams > 0) {
      final assist = assistanceGrams ?? weightGrams ?? 0;
      final bwEffective = (bodyweightGrams * (profile.bodyweightFactor ?? 1.0)).round();
      if (assist > bwEffective) {
        warnings.add('Assistance exceeds bodyweight; effective load clamped to 0.');
      }
    }

    if (profile.dependsOnBodyweight &&
        manualEffectiveLoadGrams == null &&
        (bodyweightGrams == null || bodyweightGrams <= 0)) {
      warnings.add('Bodyweight not recorded; add bodyweight in Profile to estimate effective resistance.');
    }

    return SetValidationResult(
      isValid: errors.isEmpty,
      errors: errors,
      warnings: warnings,
    );
  }

  /// Calculates canonical resistance, external volume, estimated effective volume,
  /// isometric metrics, and working-set credit for a single set.
  static SetCalculationResult calculateSet({
    required ExerciseCalculationProfile profile,
    required WorkoutSetEntity set,
    int? bodyweightGrams,
    LoadInputMode loadInputMode = LoadInputMode.combinedTotal,
    bool excludeWarmupsFromWorking = true,
  }) {
    final safeWeight = (set.weightGrams ?? 0) < 0 ? 0 : (set.weightGrams ?? 0);
    final safeAssist = (set.assistanceGrams ?? 0) < 0 ? 0 : (set.assistanceGrams ?? 0);
    final safeReps = (set.reps ?? 0) < 0 ? 0 : (set.reps ?? 0);
    final safeDuration =
        (set.durationSeconds ?? 0) < 0 ? 0 : (set.durationSeconds ?? 0);
    final safeDistance = (set.distanceMm ?? 0) < 0 ? 0 : (set.distanceMm ?? 0);
    final safeManualOverride = set.manualEffectiveLoadGrams != null &&
            set.manualEffectiveLoadGrams! < 0
        ? 0
        : set.manualEffectiveLoadGrams;

    final qualifiesAsWorking =
        set.isCompleted &&
        profile.resistanceMode != ResistanceCalculationMode.cardioOrDistance &&
        (!excludeWarmupsFromWorking || set.setType.isWorkingSet);
    final workingCredit = qualifiesAsWorking ? set.setType.workingSetCredit : 0.0;

    final effectiveLoadMode = profile.isUnilateral
        ? LoadInputMode.perSideSingle
        : loadInputMode;
    final pairMultiplier =
        (profile.supportsPerHandPairInput &&
                !profile.isUnilateral &&
                effectiveLoadMode == LoadInputMode.perHand)
            ? 2
            : 1;

    final warnings = <String>[];
    var externalLoadGrams = 0;
    int? estimatedEffectiveLoadGrams;
    var bwComponentGrams = 0;
    var effectiveAssistGrams = 0;
    var isEstimated = false;
    var requiresBwInput = false;
    var requiresConfig = profile.requiresConfiguration;

    switch (profile.resistanceMode) {
      case ResistanceCalculationMode.externalWeight:
      case ResistanceCalculationMode.dumbbellPairOrSingle:
        externalLoadGrams = safeWeight * pairMultiplier;
        estimatedEffectiveLoadGrams =
            ((profile.machineBaseWeightGrams ?? 0) +
                    externalLoadGrams * (profile.resistanceRatio ?? 1.0))
                .round();
        break;

      case ResistanceCalculationMode.machineWithRatio:
      case ResistanceCalculationMode.cableStack:
        externalLoadGrams = safeWeight;
        final base = profile.machineBaseWeightGrams ?? 0;
        final ratio = profile.resistanceRatio;
        if (ratio != null || base > 0) {
          estimatedEffectiveLoadGrams =
              (base + externalLoadGrams * (ratio ?? 1.0)).round();
        } else {
          estimatedEffectiveLoadGrams = externalLoadGrams;
        }
        break;

      case ResistanceCalculationMode.resistanceBand:
        externalLoadGrams = safeWeight;
        estimatedEffectiveLoadGrams = externalLoadGrams;
        isEstimated = true;
        if (externalLoadGrams == 0) {
          requiresConfig = true;
          warnings.add('Enter estimated band tension to track resistance load.');
        }
        break;

      case ResistanceCalculationMode.bodyweightPercent:
      case ResistanceCalculationMode.bodyweightPlusExternal:
        externalLoadGrams = safeWeight * pairMultiplier;
        effectiveAssistGrams = safeAssist;
        isEstimated = true;
        if (bodyweightGrams != null && bodyweightGrams > 0) {
          bwComponentGrams =
              (bodyweightGrams * (profile.bodyweightFactor ?? 1.0)).round();
          final combined = bwComponentGrams + externalLoadGrams - effectiveAssistGrams;
          if (combined < 0) {
            warnings.add('Assistance exceeds moved bodyweight; effective load clamped to 0.');
          }
          estimatedEffectiveLoadGrams = combined < 0 ? 0 : combined;
        } else {
          requiresBwInput = true;
        }
        break;

      case ResistanceCalculationMode.assistedBodyweight:
        externalLoadGrams = 0;
        effectiveAssistGrams = set.assistanceGrams != null ? safeAssist : safeWeight;
        isEstimated = true;
        if (bodyweightGrams != null && bodyweightGrams > 0) {
          bwComponentGrams =
              (bodyweightGrams * (profile.bodyweightFactor ?? 1.0)).round();
          if (effectiveAssistGrams > bwComponentGrams) {
            warnings.add('Assistance exceeds bodyweight; effective load clamped to 0.');
          }
          final diff = bwComponentGrams - effectiveAssistGrams;
          estimatedEffectiveLoadGrams = diff < 0 ? 0 : diff;
        } else {
          requiresBwInput = true;
        }
        break;

      case ResistanceCalculationMode.isometricDuration:
        externalLoadGrams = safeWeight * pairMultiplier;
        effectiveAssistGrams = safeAssist;
        if (profile.bodyweightFactor != null && profile.bodyweightFactor! > 0) {
          isEstimated = true;
          if (bodyweightGrams != null && bodyweightGrams > 0) {
            bwComponentGrams =
                (bodyweightGrams * profile.bodyweightFactor!).round();
            final diff =
                bwComponentGrams + externalLoadGrams - effectiveAssistGrams;
            estimatedEffectiveLoadGrams = diff < 0 ? 0 : diff;
          } else {
            requiresBwInput = true;
          }
        } else {
          estimatedEffectiveLoadGrams = externalLoadGrams;
        }
        break;

      case ResistanceCalculationMode.cardioOrDistance:
        externalLoadGrams = safeWeight * pairMultiplier;
        estimatedEffectiveLoadGrams = externalLoadGrams;
        break;
    }

    var isManualOverride = false;
    if (safeManualOverride != null) {
      estimatedEffectiveLoadGrams = safeManualOverride;
      isManualOverride = true;
      isEstimated = false;
      requiresBwInput = false;
    }

    var extVol = 0;
    var effVol = 0;
    var bwVol = 0;
    var isoDur = 0;
    var completedDur = 0;
    var isoExtLoad = 0;
    int? isoEffLoad;

    if (set.isCompleted) {
      if (profile.isDurationBased) {
        // Duration-based exercises (Plank, Dead Hang, Jump Rope, Custom Holds, etc.)
        // accumulate completed seconds and NEVER convert duration into kg tonnage.
        if (!excludeWarmupsFromWorking || set.setType.isWorkingSet) {
          completedDur = safeDuration;
          if (profile.resistanceMode ==
              ResistanceCalculationMode.isometricDuration) {
            isoDur = safeDuration;
            isoExtLoad = externalLoadGrams;
            isoEffLoad = estimatedEffectiveLoadGrams;
          }
        }
      } else if (profile.resistanceMode ==
          ResistanceCalculationMode.cardioOrDistance) {
        if (!excludeWarmupsFromWorking || set.setType.isWorkingSet) {
          completedDur = safeDuration;
        }
      } else if (safeReps > 0) {
        if (!excludeWarmupsFromWorking || set.setType.isWorkingSet) {
          extVol = externalLoadGrams * safeReps;
          if (estimatedEffectiveLoadGrams != null) {
            effVol = estimatedEffectiveLoadGrams * safeReps;
            if (profile.resistanceMode.usesBodyweight && !isManualOverride) {
              bwVol = effVol;
            }
          }
        }
      }
    }

    return SetCalculationResult(
      setId: set.id,
      exerciseId: profile.exerciseId,
      setType: set.setType,
      resistanceMode: profile.resistanceMode,
      isCompleted: set.isCompleted,
      qualifiesAsWorkingSet: qualifiesAsWorking,
      workingSetCredit: workingCredit,
      reps: safeReps,
      durationSeconds: safeDuration,
      distanceMm: safeDistance,
      externalLoadGrams: externalLoadGrams,
      estimatedEffectiveLoadGrams: estimatedEffectiveLoadGrams,
      bodyweightLoadComponentGrams: bwComponentGrams,
      assistanceGrams: effectiveAssistGrams,
      externalVolumeGramReps: extVol,
      estimatedEffectiveVolumeGramReps: effVol,
      bodyweightVolumeGramReps: bwVol,
      isometricDurationSeconds: isoDur,
      completedDurationSeconds: completedDur,
      isometricExternalLoadGrams: isoExtLoad,
      isometricEffectiveLoadGrams: isoEffLoad,
      isEstimated: isEstimated,
      isManualOverride: isManualOverride,
      requiresBodyweightInput: requiresBwInput,
      requiresConfiguration: requiresConfig,
      isUnilateral: profile.isUnilateral,
      warnings: warnings,
    );
  }

  /// Calculates full exercise-level metrics and separated volume series.
  static ExerciseVolumeSummary calculateWorkoutExercise({
    required ExerciseCalculationProfile profile,
    required List<WorkoutSetEntity> sets,
    int? bodyweightGrams,
    LoadInputMode loadInputMode = LoadInputMode.combinedTotal,
    bool excludeWarmupsFromWorking = true,
  }) {
    final results = <SetCalculationResult>[];
    var completedCount = 0;
    var workingCount = 0;
    var workingCredit = 0.0;
    var totalReps = 0;
    var extVol = 0;
    var rawAllExtVol = 0;
    var rawAllEffVol = 0;
    var effVol = 0;
    var bwVol = 0;
    var isoDuration = 0;
    var isoSets = 0;
    var totalDurVol = 0;
    var rawAllDur = 0;
    var bestDur = 0;
    var peakExt = 0;
    int? peakEff;
    var unresolvedBw = false;

    for (final s in sets) {
      final res = calculateSet(
        profile: profile,
        set: s,
        bodyweightGrams: bodyweightGrams,
        loadInputMode: loadInputMode,
        excludeWarmupsFromWorking: excludeWarmupsFromWorking,
      );
      results.add(res);

      if (res.isCompleted) {
        completedCount++;
        if (profile.isDurationBased) {
          rawAllDur += res.durationSeconds;
          if (!excludeWarmupsFromWorking || res.setType.isWorkingSet) {
            totalDurVol += res.completedDurationSeconds;
            if (res.durationSeconds > bestDur) {
              bestDur = res.durationSeconds;
            }
          }
        } else if (profile.resistanceMode.isRepetitionResistance) {
          totalReps += res.reps;
          if (profile.resistanceMode != ResistanceCalculationMode.cardioOrDistance) {
            rawAllExtVol += res.externalLoadGrams * res.reps;
            final setEffLoad =
                res.estimatedEffectiveLoadGrams ?? res.externalLoadGrams;
            rawAllEffVol += setEffLoad * res.reps;
          }
        } else if (profile.resistanceMode ==
                ResistanceCalculationMode.cardioOrDistance &&
            res.durationSeconds > 0) {
          rawAllDur += res.durationSeconds;
          totalDurVol += res.completedDurationSeconds;
          if (res.durationSeconds > bestDur) {
            bestDur = res.durationSeconds;
          }
        }
        if (res.qualifiesAsWorkingSet) {
          workingCount++;
          workingCredit += res.workingSetCredit;
          extVol += res.externalVolumeGramReps;
          effVol += res.estimatedEffectiveVolumeGramReps;
          bwVol += res.bodyweightVolumeGramReps;
          if (res.externalLoadGrams > peakExt) {
            peakExt = res.externalLoadGrams;
          }
          if (res.estimatedEffectiveLoadGrams != null &&
              (peakEff == null || res.estimatedEffectiveLoadGrams! > peakEff)) {
            peakEff = res.estimatedEffectiveLoadGrams;
          }
          if (profile.resistanceMode == ResistanceCalculationMode.isometricDuration) {
            isoSets++;
            isoDuration += res.isometricDurationSeconds;
          }
          if (res.requiresBodyweightInput) {
            unresolvedBw = true;
          }
        }
      }
    }

    return ExerciseVolumeSummary(
      exerciseId: profile.exerciseId,
      exerciseName: profile.exerciseName,
      profile: profile,
      completedSetCount: completedCount,
      workingSetCount: workingCount,
      totalWorkingSetCredit: workingCredit,
      totalReps: totalReps,
      externalVolumeGramReps: extVol,
      rawAllSetsExternalVolumeGramReps: rawAllExtVol,
      rawAllSetsEstimatedEffectiveVolumeGramReps: rawAllEffVol,
      estimatedEffectiveVolumeGramReps: effVol,
      bodyweightVolumeGramReps: bwVol,
      isometricDurationSeconds: isoDuration,
      isometricSetCount: isoSets,
      totalDurationSeconds: totalDurVol,
      rawAllSetsDurationSeconds: rawAllDur,
      bestDurationSeconds: bestDur,
      peakExternalLoadGrams: peakExt,
      peakEstimatedEffectiveLoadGrams: peakEff,
      hasUnresolvedBodyweight: unresolvedBw,
      requiresConfiguration: profile.requiresConfiguration,
      setResults: results,
    );
  }

  /// Calculates full workout totals and deduplicated fractional muscle stimulation.
  static WorkoutCalculationSummary calculateWorkout({
    required List<({
      String workoutExerciseId,
      ExerciseCalculationProfile profile,
      List<WorkoutSetEntity> sets,
      LoadInputMode loadInputMode,
    })> exercises,
    int? bodyweightGrams,
    bool excludeWarmupsFromWorking = true,
  }) {
    var completedCount = 0;
    var workingCount = 0;
    var totalReps = 0;
    var extVol = 0;
    var rawAllExtVol = 0;
    var rawAllEffVol = 0;
    var effVol = 0;
    var bwVol = 0;
    var isoDuration = 0;
    var isoSets = 0;
    var durVolSec = 0;
    var durSetCount = 0;
    var unresolvedBw = false;
    var configHints = 0;
    final exMap = <String, ExerciseVolumeSummary>{};
    final muscleMap = <String, MuscleStimulationBucket>{};

    for (final item in exercises) {
      final exSummary = calculateWorkoutExercise(
        profile: item.profile,
        sets: item.sets,
        bodyweightGrams: bodyweightGrams,
        loadInputMode: item.loadInputMode,
        excludeWarmupsFromWorking: excludeWarmupsFromWorking,
      );
      exMap[item.workoutExerciseId] = exSummary;

      completedCount += exSummary.completedSetCount;
      workingCount += exSummary.workingSetCount;
      totalReps += exSummary.totalReps;
      extVol += exSummary.externalVolumeGramReps;
      rawAllExtVol += exSummary.rawAllSetsExternalVolumeGramReps;
      rawAllEffVol += exSummary.rawAllSetsEstimatedEffectiveVolumeGramReps;
      effVol += exSummary.estimatedEffectiveVolumeGramReps;
      bwVol += exSummary.bodyweightVolumeGramReps;
      isoDuration += exSummary.isometricDurationSeconds;
      isoSets += exSummary.isometricSetCount;
      if (item.profile.isDurationBased) {
        durVolSec += exSummary.totalDurationSeconds;
        durSetCount += exSummary.completedSetCount;
      }
      if (exSummary.hasUnresolvedBodyweight) unresolvedBw = true;
      if (exSummary.requiresConfiguration && exSummary.completedSetCount > 0) {
        configHints++;
      }

      if (exSummary.workingSetCount > 0) {
        for (final contrib in item.profile.contributions) {
          final existing = muscleMap[contrib.muscleId] ??
              MuscleStimulationBucket(muscleId: contrib.muscleId);
          switch (contrib.role) {
            case MuscleContributionRole.primary:
              muscleMap[contrib.muscleId] = MuscleStimulationBucket(
                muscleId: contrib.muscleId,
                directSets:
                    existing.directSets +
                    (exSummary.totalWorkingSetCredit * contrib.setCredit),
                indirectSets: existing.indirectSets,
                stabilizerExposures: existing.stabilizerExposures,
                externalVolumeGramReps:
                    existing.externalVolumeGramReps +
                    (exSummary.externalVolumeGramReps * contrib.volumeCredit)
                        .round(),
                effectiveVolumeGramReps:
                    existing.effectiveVolumeGramReps +
                    (exSummary.estimatedEffectiveVolumeGramReps *
                            contrib.volumeCredit)
                        .round(),
                isometricDurationSeconds:
                    existing.isometricDurationSeconds +
                    exSummary.isometricDurationSeconds,
              );
            case MuscleContributionRole.secondary:
              muscleMap[contrib.muscleId] = MuscleStimulationBucket(
                muscleId: contrib.muscleId,
                directSets: existing.directSets,
                indirectSets:
                    existing.indirectSets +
                    (exSummary.totalWorkingSetCredit * contrib.setCredit),
                stabilizerExposures: existing.stabilizerExposures,
                externalVolumeGramReps:
                    existing.externalVolumeGramReps +
                    (exSummary.externalVolumeGramReps * contrib.volumeCredit)
                        .round(),
                effectiveVolumeGramReps:
                    existing.effectiveVolumeGramReps +
                    (exSummary.estimatedEffectiveVolumeGramReps *
                            contrib.volumeCredit)
                        .round(),
                isometricDurationSeconds:
                    existing.isometricDurationSeconds +
                    exSummary.isometricDurationSeconds,
              );
            case MuscleContributionRole.stabilizer:
              muscleMap[contrib.muscleId] = MuscleStimulationBucket(
                muscleId: contrib.muscleId,
                directSets: existing.directSets,
                indirectSets: existing.indirectSets,
                stabilizerExposures:
                    existing.stabilizerExposures + exSummary.workingSetCount,
                externalVolumeGramReps: existing.externalVolumeGramReps,
                effectiveVolumeGramReps: existing.effectiveVolumeGramReps,
                isometricDurationSeconds: existing.isometricDurationSeconds,
              );
          }
        }
      }
    }

    return WorkoutCalculationSummary(
      completedSetCount: completedCount,
      workingSetCount: workingCount,
      totalReps: totalReps,
      externalVolumeGramReps: extVol,
      rawAllSetsExternalVolumeGramReps: rawAllExtVol,
      rawAllSetsEstimatedEffectiveVolumeGramReps: rawAllEffVol,
      estimatedEffectiveVolumeGramReps: effVol,
      bodyweightVolumeGramReps: bwVol,
      isometricDurationSeconds: isoDuration,
      isometricSetCount: isoSets,
      totalDurationVolumeSeconds: durVolSec,
      durationExerciseSetCount: durSetCount,
      hasUnresolvedBodyweight: unresolvedBw,
      exercisesWithConfigurationHints: configHints,
      exerciseSummaries: exMap,
      muscleStimulation: muscleMap,
    );
  }
}
