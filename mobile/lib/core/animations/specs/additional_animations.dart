import 'package:ironlog/core/animations/exercise_animation_models.dart';
import 'package:ironlog/core/animations/specs/pose_presets.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';

typedef _A = ApparatusType;
typedef _I = ImplementType;

/// Exercises 300 and up move like an exercise that is already drawn: number ->
/// (that exercise, equipment around the lifter, what is held); null keeps its own.
const Map<int, (int, _A?, _I?)> _movesLike = {
  300: (4, _A.declineBench, null),
  301: (6, _A.inclineBench, null),
  302: (10, null, null),
  303: (8, null, null),
  304: (2, null, _I.smithBar),
  305: (15, null, null),
  306: (6, null, _I.dumbbellSingle),
  310: (158, _A.inclineBench, null),
  311: (19, null, null),
  312: (26, null, _I.cableStraightBar),
  313: (27, null, _I.cableHandle),
  314: (22, null, null),
  315: (16, _A.squatRack, null),
  320: (32, _A.none, null),
  321: (32, null, null),
  322: (38, _A.cableLow, _I.cableHandle),
  323: (40, _A.cableCrossover, _I.cableHandle),
  324: (33, null, _I.smithBar),
  325: (15, null, null),
  330: (52, null, null),
  331: (54, null, _I.cableRope),
  332: (50, null, null),
  340: (61, null, _I.cableHandle),
  341: (67, null, null),
  342: (67, null, null),
  343: (66, _A.none, _I.dumbbellSingle),
  350: (71, null, null),
  351: (71, _A.none, null),
  352: (47, null, null),
  353: (38, null, _I.barbell),
  354: (73, _A.preacherBench, _I.cableStraightBar),
  355: (73, _A.cableLow, _I.cableStraightBar),
  356: (73, null, _I.none),
  357: (76, null, _I.weightPlate),
  360: (16, null, null),
  361: (16, null, _I.trapBar),
  362: (96, null, null),
  363: (87, _A.plyoBox, null),
  364: (88, null, null),
  365: (81, _A.none, _I.none),
  366: (81, _A.none, _I.none),
  367: (99, null, null),
  368: (99, _A.floorMat, _I.none),
  369: (96, _A.cableLow, _I.cableRope),
  370: (108, null, null),
  371: (112, _A.none, _I.none),
  372: (120, _A.none, _I.dumbbellPair),
  373: (120, _A.none, _I.none),
  380: (132, null, null),
  381: (216, _A.declineBench, null),
  382: (141, null, null),
  383: (141, null, null),
  384: (141, null, null),
  385: (140, _A.cableHigh, _I.cableHandle),
  386: (140, _A.cableMid, _I.cableHandle),
  387: (141, null, null),
  388: (216, null, null),
  395: (16, null, null),
  396: (83, null, _I.dumbbellPair),
};

List<ExerciseAnimationSpec> additionalAnimationSpecs(List<ExerciseAnimationSpec> drawn) {
  final byId = {for (final s in drawn) s.exerciseId: s};
  final slugs = {for (final m in ExerciseSeedCatalog.muscleGroups) m.id: m.slug};
  return [
    for (final ex in ExerciseSeedCatalog.exercises)
      if (_movesLike[int.parse(ex.id.substring(ex.id.length - 4))] case (final base, final apparatus, final implement)?)
        if (byId[exId(base)]! case final b)
          ExerciseAnimationSpec(
            exerciseId: ex.id,
            motionKey: ex.name.toLowerCase().replaceAll(RegExp('[^a-z]+'), '_'),
            view: b.view,
            apparatus: apparatus ?? b.apparatus,
            implement: implement ?? b.implement,
            startPose: b.startPose,
            endPose: b.endPose,
            primaryMuscleSlug: slugs[ex.primaryMuscleId]!,
            secondaryMuscleSlugs: [for (final m in ex.secondaryMuscleIds) slugs[m]!],
            cycleMode: b.cycleMode,
            tempoMs: b.tempoMs,
            gripWidthScale: b.gripWidthScale,
            apparatusAngleDeg: b.apparatusAngleDeg,
            formCue: ex.instructions,
          ),
  ];
}
