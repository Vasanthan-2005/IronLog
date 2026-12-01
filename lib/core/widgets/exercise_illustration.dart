import 'package:flutter/material.dart';
import 'package:ironlog/core/theme/app_tokens.dart';
import 'package:ironlog/core/widgets/exercise_animation.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

/// Original vector-painted illustration thumbnail for exercises.
///
/// When [exerciseId] or [assetPath] is provided, renders a compact static-frame
/// anatomical pose preview via [ExerciseAnimation] with zero scroll-jank overhead.
class ExerciseIllustration extends StatelessWidget {
  const ExerciseIllustration({
    super.key,
    required this.equipment,
    required this.exerciseType,
    this.muscleSlug,
    this.exerciseId,
    this.assetPath,
    this.size = 48,
  });

  final EquipmentType equipment;
  final ExerciseType exerciseType;
  final String? muscleSlug;
  final String? exerciseId;
  final String? assetPath;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (exerciseId != null || assetPath != null) {
      return ExerciseAnimation(
        exerciseId: exerciseId,
        assetPath: assetPath,
        width: size,
        height: size,
        autoPlay: false,
        showPlaybackControl: false,
        showMuscleLegend: false,
        compact: true,
        borderRadius: BorderRadius.circular(size * 0.24),
      );
    }

    final scheme = Theme.of(context).colorScheme;
    final accent = switch (muscleSlug) {
      'chest' => AppColors.ember,
      'back' => AppColors.cyan,
      'shoulders' => AppColors.gold,
      'quadriceps' || 'hamstrings' || 'glutes' || 'calves' => AppColors.success,
      'cardio' => const Color(0xFFF472B6),
      _ => scheme.primary,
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
