import 'dart:collection';

import 'package:ironlog/core/animations/exercise_animation_models.dart';
import 'package:ironlog/core/animations/specs/arms_animations.dart';
import 'package:ironlog/core/animations/specs/back_animations.dart';
import 'package:ironlog/core/animations/specs/chest_animations.dart';
import 'package:ironlog/core/animations/specs/core_cardio_animations.dart';
import 'package:ironlog/core/animations/specs/legs_animations.dart';
import 'package:ironlog/core/animations/specs/pose_presets.dart';
import 'package:ironlog/core/animations/specs/shoulders_animations.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

/// Scalable central registry mapping every exercise ID and asset path to a
/// dedicated [ExerciseAnimationSpec] or external animation asset (`.json`, `.gif`, `.webp`, `.png`).
///
/// To add future exercises or plug in external Lottie/GIF assets:
/// - Register an asset override in [assetPathOverrides] (keyed by exercise ID), OR
/// - Append an explicit [ExerciseAnimationSpec] into the muscle-group spec list.
abstract final class ExerciseAnimationRegistry {
  /// Optional mapping from `exerciseId` -> bundled `.json` (Lottie), `.gif`, or image asset.
  /// Any entry added here automatically takes precedence over the rig spec.
  static final Map<String, String> _assetPathOverrides = {};

  static final Map<String, ExerciseAnimationSpec> _customSpecs = {};

  /// All 230 built-in exercise specifications keyed by deterministic UUID.
  static final Map<String, ExerciseAnimationSpec> builtInSpecs =
      UnmodifiableMapView<String, ExerciseAnimationSpec>({
        for (final spec in [
          ...chestAnimationSpecs,
          ...backAnimationSpecs,
          ...shoulderAnimationSpecs,
          ...armAnimationSpecs,
          ...legAnimationSpecs,
          ...coreCardioAnimationSpecs,
        ])
          spec.exerciseId: spec,
      });

  /// Canonical storage URI persisted in the `exercise_media` table.
  static String rigUriForExercise(String exerciseId) =>
      'rig://exercise/$exerciseId';

  /// Registers a runtime or future asset path override (`.json` Lottie, `.gif`, etc.).
  static void registerAssetOverride(String exerciseId, String assetPath) {
    _assetPathOverrides[exerciseId] = assetPath;
  }

  /// Registers a dedicated [ExerciseAnimationSpec] for a custom or newly added exercise.
  static void registerCustomSpec(ExerciseAnimationSpec spec) {
    _customSpecs[spec.exerciseId] = spec;
  }

  /// Clears runtime overrides (intended for tests).
  static void clearRuntimeOverrides() {
    _assetPathOverrides.clear();
    _customSpecs.clear();
  }

  /// Determines [ExerciseAnimationFormat] from a file extension or `rig://` scheme.
  static ExerciseAnimationFormat detectFormat(String? assetPath) {
    if (assetPath == null ||
        assetPath.isEmpty ||
        assetPath.startsWith('rig://') ||
        assetPath.startsWith('generated://')) {
      return ExerciseAnimationFormat.anatomicalRig;
    }
    final lower = assetPath.toLowerCase();
    if (lower.endsWith('.json')) return ExerciseAnimationFormat.lottieJson;
    if (lower.endsWith('.gif')) return ExerciseAnimationFormat.gif;
    if (lower.endsWith('.webp')) return ExerciseAnimationFormat.webp;
    return ExerciseAnimationFormat.staticImage;
  }

  /// Resolves the best animation asset/spec for a given [exerciseId], explicit
  /// [assetPath], or custom [exercise] entity.
  static ExerciseAnimationResolution resolve({
    String? exerciseId,
    String? assetPath,
    ExerciseEntity? exercise,
    List<String> secondaryMuscleSlugs = const [],
  }) {
    final resolvedId = exerciseId ?? exercise?.id;

    // 1. Explicit external file/asset path (e.g. Lottie JSON or GIF passed directly).
    if (assetPath != null &&
        assetPath.isNotEmpty &&
        !assetPath.startsWith('rig://') &&
        !assetPath.startsWith('generated://')) {
      final fmt = detectFormat(assetPath);
      final isFilePath =
          assetPath.startsWith('/') ||
          (assetPath.length > 2 && assetPath[1] == ':');
      return ExerciseAnimationResolution(
        format: fmt,
        assetPath: assetPath,
        isLocalFile: isFilePath,
        spec: resolvedId != null ? builtInSpecs[resolvedId] : null,
      );
    }

    // 2. Runtime asset override for this exerciseId.
    if (resolvedId != null && _assetPathOverrides.containsKey(resolvedId)) {
      final overridePath = _assetPathOverrides[resolvedId]!;
      final fmt = detectFormat(overridePath);
      final isFilePath =
          overridePath.startsWith('/') ||
          (overridePath.length > 2 && overridePath[1] == ':');
      return ExerciseAnimationResolution(
        format: fmt,
        assetPath: overridePath,
        isLocalFile: isFilePath,
        spec: builtInSpecs[resolvedId] ?? _customSpecs[resolvedId],
      );
    }

    // 3. Dedicated built-in or registered custom anatomical rig spec by exact ID.
    final exactSpec = resolvedId != null
        ? (_customSpecs[resolvedId] ?? builtInSpecs[resolvedId])
        : null;
    if (exactSpec != null) {
      if (exactSpec.assetPath != null &&
          detectFormat(exactSpec.assetPath) !=
              ExerciseAnimationFormat.anatomicalRig) {
        return ExerciseAnimationResolution(
          format: detectFormat(exactSpec.assetPath),
          assetPath: exactSpec.assetPath!,
          isLocalFile: false,
          spec: exactSpec,
        );
      }
      return ExerciseAnimationResolution(
        format: ExerciseAnimationFormat.anatomicalRig,
        assetPath: exactSpec.canonicalRigUri,
        isLocalFile: false,
        spec: exactSpec,
      );
    }

    // 4. Handle direct `rig://exercise/<id>` URIs even without separate exerciseId param.
    if (assetPath != null && assetPath.startsWith('rig://exercise/')) {
      final parsedId = assetPath.substring('rig://exercise/'.length);
      final uriSpec = _customSpecs[parsedId] ?? builtInSpecs[parsedId];
      if (uriSpec != null) {
        return ExerciseAnimationResolution(
          format: ExerciseAnimationFormat.anatomicalRig,
          assetPath: uriSpec.canonicalRigUri,
          isLocalFile: false,
          spec: uriSpec,
        );
      }
    }

    // 5. Fallback heuristic strictly for user-created custom exercises not in seed catalog.
    final customSpec = _synthesizeCustomExerciseSpec(
      exerciseId: resolvedId ?? 'custom',
      exercise: exercise,
      secondaryMuscleSlugs: secondaryMuscleSlugs,
    );
    return ExerciseAnimationResolution(
      format: ExerciseAnimationFormat.anatomicalRig,
      assetPath: customSpec.canonicalRigUri,
      isLocalFile: false,
      spec: customSpec,
      fallbackEquipment: exercise?.equipment ?? EquipmentType.dumbbell,
      fallbackPrimaryMuscleSlug: exercise?.primaryMuscleSlug ?? 'chest',
      fallbackSecondaryMuscleSlugs: secondaryMuscleSlugs,
    );
  }

  static ExerciseAnimationSpec _synthesizeCustomExerciseSpec({
    required String exerciseId,
    ExerciseEntity? exercise,
    List<String> secondaryMuscleSlugs = const [],
  }) {
    final name = (exercise?.name ?? '').toLowerCase();
    final eq = exercise?.equipment ?? EquipmentType.dumbbell;
    final primary = exercise?.primaryMuscleSlug ?? 'chest';

    final ImplementType implement = switch (eq) {
      EquipmentType.barbell => ImplementType.barbell,
      EquipmentType.ezBar => ImplementType.ezBar,
      EquipmentType.trapBar => ImplementType.trapBar,
      EquipmentType.smithMachine => ImplementType.smithBar,
      EquipmentType.dumbbell => ImplementType.dumbbellPair,
      EquipmentType.kettlebell => ImplementType.kettlebell,
      EquipmentType.cable => ImplementType.cableHandle,
      EquipmentType.resistanceBand => ImplementType.band,
      _ => ImplementType.none,
    };

    if (name.contains('curl')) {
      return PosePresets.curlVariant(
        num: 9001,
        motionKey: 'custom_curl_$exerciseId',
        primary: primary,
        secondary: secondaryMuscleSlugs,
        implement: implement == ImplementType.none
            ? ImplementType.dumbbellPair
            : implement,
      ).copyWithId(exerciseId);
    }
    if (name.contains('squat')) {
      return PosePresets.squatVariant(
        num: 9002,
        motionKey: 'custom_squat_$exerciseId',
        primary: primary,
        secondary: secondaryMuscleSlugs,
        apparatus: eq == EquipmentType.barbell
            ? ApparatusType.squatRack
            : ApparatusType.none,
        implement: implement,
      ).copyWithId(exerciseId);
    }
    if (name.contains('row')) {
      return PosePresets.rowVariant(
        num: 9003,
        motionKey: 'custom_row_$exerciseId',
        primary: primary,
        secondary: secondaryMuscleSlugs,
        apparatus: ApparatusType.none,
        implement: implement == ImplementType.none
            ? ImplementType.dumbbellPair
            : implement,
      ).copyWithId(exerciseId);
    }
    if (name.contains('pull') || name.contains('chin')) {
      return PosePresets.pullUpVariant(
        num: 9004,
        motionKey: 'custom_pull_$exerciseId',
        primary: primary,
        secondary: secondaryMuscleSlugs,
        apparatus: eq == EquipmentType.cable
            ? ApparatusType.latMachine
            : ApparatusType.pullUpRig,
      ).copyWithId(exerciseId);
    }
    if (primary == 'shoulders' ||
        name.contains('raise') ||
        name.contains('shoulder')) {
      return PosePresets.shoulderPressVariant(
        num: 9005,
        motionKey: 'custom_shoulder_$exerciseId',
        primary: primary,
        secondary: secondaryMuscleSlugs,
        apparatus: ApparatusType.uprightBench,
        implement: implement,
      ).copyWithId(exerciseId);
    }
    if (primary == 'triceps' ||
        name.contains('pushdown') ||
        name.contains('extension')) {
      return PosePresets.tricepsPushdownOrExt(
        num: 9006,
        motionKey: 'custom_triceps_$exerciseId',
        secondary: secondaryMuscleSlugs,
        apparatus: eq == EquipmentType.cable
            ? ApparatusType.cableHigh
            : ApparatusType.none,
        implement: implement,
      ).copyWithId(exerciseId);
    }
    if (primary == 'quadriceps' ||
        primary == 'hamstrings' ||
        primary == 'glutes' ||
        primary == 'calves') {
      return PosePresets.deadliftHingeVariant(
        num: 9007,
        motionKey: 'custom_lower_$exerciseId',
        primary: primary,
        secondary: secondaryMuscleSlugs,
        apparatus: ApparatusType.none,
        implement: implement,
      ).copyWithId(exerciseId);
    }

    return PosePresets.benchPressVariant(
      num: 9000,
      motionKey: 'custom_press_$exerciseId',
      primary: primary,
      secondary: secondaryMuscleSlugs,
      apparatus: eq == EquipmentType.bodyweight
          ? ApparatusType.floorMat
          : ApparatusType.flatBench,
      implement: implement,
    ).copyWithId(exerciseId);
  }
}

extension on ExerciseAnimationSpec {
  ExerciseAnimationSpec copyWithId(String id) => ExerciseAnimationSpec(
    exerciseId: id,
    motionKey: motionKey,
    view: view,
    apparatus: apparatus,
    implement: implement,
    startPose: startPose,
    endPose: endPose,
    primaryMuscleSlug: primaryMuscleSlug,
    secondaryMuscleSlugs: secondaryMuscleSlugs,
    cycleMode: cycleMode,
    tempoMs: tempoMs,
    gripWidthScale: gripWidthScale,
    apparatusAngleDeg: apparatusAngleDeg,
    assetPath: assetPath,
    formCue: formCue,
  );
}
