import 'dart:io';

import 'package:flutter/material.dart';
import 'package:ironlog/core/anatomy/anatomy_theme_palette.dart';
import 'package:ironlog/core/animations/exercise_animation_registry.dart';
import 'package:ironlog/core/exercise3d/athlete_scope.dart';
import 'package:ironlog/core/exercise3d/exercise_motion_catalog.dart';
import 'package:ironlog/core/exercise3d/exercise_motion_match.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/exercise_picture.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

/// Small picture of an exercise for lists: the picture the user gave it, or one from its
/// 3D demonstration with the trained muscles in colour.
class ExerciseIllustration extends StatelessWidget {
  const ExerciseIllustration({
    super.key,
    required this.equipment,
    required this.exerciseType,
    this.muscleSlug,
    this.exerciseId,
    this.exerciseName,
    this.assetPath,
    this.size = 48,
  });

  final EquipmentType equipment;
  final ExerciseType exerciseType;
  final String? muscleSlug;
  final String? exerciseId;

  /// Helps to find a similar movement for exercises the user made.
  final String? exerciseName;
  final String? assetPath;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (exerciseId == null && assetPath == null) return _symbol(context);
    final media = ExerciseAnimationRegistry.resolve(exerciseId: exerciseId, assetPath: assetPath);
    if (media.format != ExerciseMediaFormat.motion3d &&
        media.format != ExerciseMediaFormat.lottieJson) {
      final pixels = (size * MediaQuery.devicePixelRatioOf(context)).ceil();
      return _tile(
        context,
        Image(
          image: ResizeImage(
            media.isLocalFile ? FileImage(File(media.path)) : AssetImage(media.path) as ImageProvider,
            width: pixels,
            height: pixels,
            policy: ResizeImagePolicy.fit,
          ),
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (context, _, _) => _movement(context),
        ),
      );
    }
    return _movement(context);
  }

  Widget _movement(BuildContext context) {
    final catalog = ExerciseMotionCatalog.loaded;
    if (catalog != null) return _picture(context, catalog);
    return FutureBuilder<ExerciseMotionCatalog>(
      future: ExerciseMotionCatalog.load(),
      builder: (context, snapshot) =>
          snapshot.hasData ? _picture(context, snapshot.requireData) : _symbol(context),
    );
  }

  Widget _picture(BuildContext context, ExerciseMotionCatalog catalog) {
    final match = ExerciseMotionMatch.find(
      catalog,
      exerciseId: exerciseId,
      name: exerciseName ?? '',
      equipment: equipment.dbValue,
      primaryMuscle: muscleSlug,
    );
    if (match == null) return _symbol(context);
    return _tile(
      context,
      ExercisePicture(
        motion: match.motion,
        bodyModel: AthleteScope.of(context),
        missing: _symbol(context),
      ),
    );
  }

  Widget _tile(BuildContext context, Widget child) {
    final radius = BorderRadius.circular(size * 0.24);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AnatomyThemePalette.of(context).studioBackground,
        borderRadius: radius,
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.6)),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }

  /// Stands in while there is no picture.
  Widget _symbol(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = switch (muscleSlug) {
      'chest' || 'back' || 'shoulders' => scheme.primary,
      'quadriceps' || 'hamstrings' || 'glutes' || 'calves' => AppColors.success,
      _ => scheme.secondary,
    };

    final icon = switch (exerciseType) {
      ExerciseType.cardio || ExerciseType.distance => Icons.directions_run,
      ExerciseType.duration => Icons.timer_outlined,
      ExerciseType.bodyweightReps ||
      ExerciseType.assistedBodyweight => Icons.accessibility_new,
      ExerciseType.weightedReps => switch (equipment) {
        EquipmentType.barbell ||
        EquipmentType.ezBar ||
        EquipmentType.trapBar ||
        EquipmentType.smithMachine => Icons.fitness_center,
        EquipmentType.dumbbell || EquipmentType.kettlebell => Icons.sports_mma,
        EquipmentType.cable ||
        EquipmentType.machine => Icons.settings_input_component,
        _ => Icons.fitness_center,
      },
    };

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(size * 0.26),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Icon(icon, size: size * 0.5, color: accent),
    );
  }
}
