import 'package:flutter/material.dart';
import 'package:ironlog/core/anatomy/anatomy_catalog.dart';
import 'package:ironlog/core/widgets/anatomical_3d_viewer.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

/// Opens the 3D body in full screen with the muscles that [anatomyProfile] says were trained.
/// [initialSelected] is a muscle or a muscle group.
Future<void> showRotatable3DMuscleModal(
  BuildContext context, {
  required WorkoutAnatomyProfile anatomyProfile,
  required WeightUnit weightUnit,
  String bodyModel = 'male',
  String? initialSelected,
  String initialViewPreset = 'front',
  String? periodLabel,
}) {
  final selected = initialSelected == null
      ? null
      : AnatomyCatalog.subMuscleByKey.containsKey(initialSelected)
      ? initialSelected
      : AnatomyCatalog.subMusclesForParent(initialSelected).firstOrNull?.subKey;
  return showAnatomical3DModal(
    context,
    bodyModel: bodyModel,
    profile: anatomyProfile,
    initialSelectedSubKey: selected,
    initialViewPreset: initialViewPreset,
    weightUnit: weightUnit,
    periodLabel: periodLabel,
  );
}
