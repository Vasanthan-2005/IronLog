import 'package:flutter/material.dart';
import 'package:ironlog/core/anatomy/anatomy_catalog.dart';
import 'package:ironlog/core/widgets/anatomical_3d_viewer.dart';
import 'package:ironlog/domain/entities/workout_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

/// Launches the full-screen interactive 360-degree Filament 3D anatomical viewer modal.
Future<void> showRotatable3DMuscleModal(
  BuildContext context, {
  required Map<String, double> muscleIntensity,
  required Map<String, int> muscleSetCounts,
  required List<ExerciseSummaryLine> exercises,
  required WeightUnit weightUnit,
  String bodyModel = 'male',
  WorkoutAnatomyProfile? anatomyProfile,
  String? initialSelectedSlug,
  String initialViewPreset = 'front',
  AnatomyMuscleStats? Function(String subKey, String parentSlug)? statsLookup,
}) {
  final effectiveProfile =
      anatomyProfile ??
      AnatomyCatalog.buildWorkoutProfile([
        for (final ex in exercises)
          AnatomyExerciseInput(
            exerciseId: ex.exerciseId,
            exerciseName: ex.exerciseName,
            equipment: EquipmentType.other,
            primaryMuscleSlug: ex.primaryMuscleSlug,
            completedSets: ex.completedSets,
            totalVolumeGramReps: ex.totalVolumeGramReps,
          ),
      ]);

  String? initialSubKey;
  if (initialSelectedSlug != null && initialSelectedSlug.isNotEmpty) {
    if (AnatomyCatalog.subMuscleByKey.containsKey(initialSelectedSlug)) {
      initialSubKey = initialSelectedSlug;
    } else {
      final matches = AnatomyCatalog.subMusclesForParent(initialSelectedSlug);
      if (matches.isNotEmpty) {
        initialSubKey = matches.first.subKey;
      }
    }
  }

  return showAnatomical3DModal(
    context,
    bodyModel: bodyModel,
    profile: effectiveProfile,
    muscleIntensity: muscleIntensity,
    muscleSetCounts: muscleSetCounts,
    initialSelectedSubKey: initialSubKey,
    initialViewPreset: initialViewPreset,
    weightUnit: weightUnit,
    statsLookup: statsLookup,
  );
}
