import 'package:ironlog/core/anatomy/anatomy_catalog.dart';
import 'package:ironlog/core/anatomy/anatomy_highlight.dart';
import 'package:ironlog/core/exercise3d/exercise_motion_catalog.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

/// The muscles that a demonstration shows in colour.
class MotionMuscles {
  MotionMuscles._(this.primary, this.secondary, this.highlight);

  /// Uses the muscles of the exercise when they are given. Groups that are not muscles, such as
  /// "cardio", give way to the muscles that do the work in the movement.
  factory MotionMuscles.of(
    ExerciseMotion motion, {
    String? exerciseName,
    String? primaryMuscle,
    List<String>? secondaryMuscles,
  }) {
    bool isMuscle(String slug) => AnatomyCatalog.subMusclesForParent(slug).isNotEmpty;
    final given = primaryMuscle != null && isMuscle(primaryMuscle);
    final primary = AnatomyCatalog.normalizeParentSlug(given ? primaryMuscle : motion.primaryMuscle);
    if (!isMuscle(primary)) return MotionMuscles._('', const [], AnatomyHighlight.resolve());
    final secondary = {
      for (final slug in (given ? secondaryMuscles : null) ?? motion.secondaryMuscles)
        if (isMuscle(slug)) AnatomyCatalog.normalizeParentSlug(slug),
    }..remove(primary);

    return MotionMuscles._(
      primary,
      secondary.toList(growable: false),
      // The same rule as in the muscle map of the exercise
      AnatomyHighlight.resolve(
        primaryMuscleSlug: primary,
        secondaryMuscleSlugs: secondary.toList(),
        profile: AnatomyCatalog.buildWorkoutProfile([
          AnatomyExerciseInput(
            exerciseId: motion.key,
            exerciseName: exerciseName ?? motion.name,
            equipment: EquipmentType.fromDb(motion.equipment),
            primaryMuscleSlug: primary,
            secondaryMuscleSlugs: secondary.toList(),
            completedSets: 1,
          ),
        ]),
      ),
    );
  }

  /// Slug of the main muscle group; empty when there is none.
  final String primary;
  final List<String> secondary;
  final AnatomyHighlight highlight;

  bool get isEmpty => primary.isEmpty;

  static String nameOf(String slug) => AnatomyCatalog.subMusclesForParent(slug).first.parentName;
}
