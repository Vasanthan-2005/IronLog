import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/animations/exercise_animation_models.dart';
import 'package:ironlog/core/animations/exercise_animation_registry.dart';
import 'package:ironlog/core/animations/exercise_sprite_atlas.dart';
import 'package:ironlog/core/widgets/anatomy_heatmap.dart';
import 'package:ironlog/core/widgets/exercise_animation.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:lottie/lottie.dart';

void main() {
  tearDown(ExerciseAnimationRegistry.clearRuntimeOverrides);

  group('ExerciseAnimation Registry & Mapping', () {
    test('every seeded exercise has a unique dedicated animation spec', () {
      expect(
        ExerciseAnimationRegistry.builtInSpecs.length,
        ExerciseSeedCatalog.exercises.length,
      );

      final seenMotionKeys = <String>{};
      for (final ex in ExerciseSeedCatalog.exercises) {
        final spec = ExerciseAnimationRegistry.builtInSpecs[ex.id];
        expect(
          spec,
          isNotNull,
          reason: 'Missing dedicated animation spec for ${ex.name} (${ex.id})',
        );
        expect(
          seenMotionKeys.add(spec!.motionKey),
          isTrue,
          reason:
              'Duplicate generic motionKey "${spec.motionKey}" on ${ex.name}',
        );
        expect(spec.formCue.trim(), isNotEmpty);
      }
    });

    test(
      'prompt showcase exercises map to distinct biomechanics & equipment',
      () {
        String idByName(String name) =>
            ExerciseSeedCatalog.exercises.firstWhere((e) => e.name == name).id;

        final bench = ExerciseAnimationRegistry.resolve(
          exerciseId: idByName('Barbell Bench Press'),
        ).spec!;
        expect(bench.apparatus, ApparatusType.flatBench);
        expect(bench.implement, ImplementType.barbell);
        expect(bench.primaryMuscleSlug, 'chest');

        final curl = ExerciseAnimationRegistry.resolve(
          exerciseId: idByName('Bicep Curl (Dumbbell)'),
        ).spec!;
        expect(curl.implement, ImplementType.dumbbellPair);
        expect(curl.primaryMuscleSlug, 'biceps');

        final pullUp = ExerciseAnimationRegistry.resolve(
          exerciseId: idByName('Pull-Up'),
        ).spec!;
        expect(pullUp.apparatus, ApparatusType.pullUpRig);
        expect(pullUp.view, BodyView.back);

        final squat = ExerciseAnimationRegistry.resolve(
          exerciseId: idByName('Barbell Back Squat'),
        ).spec!;
        expect(squat.apparatus, ApparatusType.squatRack);
        expect(squat.implement, ImplementType.barbell);
        expect(squat.primaryMuscleSlug, 'quadriceps');

        final pulldown = ExerciseAnimationRegistry.resolve(
          exerciseId: idByName('Wide-Grip Lat Pulldown'),
        ).spec!;
        expect(pulldown.apparatus, ApparatusType.latMachine);
        expect(pulldown.implement, ImplementType.cableWideBar);

        final press = ExerciseAnimationRegistry.resolve(
          exerciseId: idByName('Seated Dumbbell Shoulder Press'),
        ).spec!;
        expect(press.apparatus, ApparatusType.uprightBench);
        expect(press.implement, ImplementType.dumbbellPair);
        expect(press.primaryMuscleSlug, 'shoulders');

        final dbRow = ExerciseAnimationRegistry.resolve(
          exerciseId: idByName('Dumbbell Row'),
        ).spec!;
        expect(dbRow.view, BodyView.benchBrace);
        expect(dbRow.implement, ImplementType.dumbbellSingle);
      },
    );

    test('detects GIF, Lottie JSON, WebP, images, and runtime overrides', () {
      expect(
        ExerciseAnimationRegistry.detectFormat('assets/animations/bench.json'),
        ExerciseAnimationFormat.lottieJson,
      );
      expect(
        ExerciseAnimationRegistry.detectFormat('assets/animations/curl.gif'),
        ExerciseAnimationFormat.gif,
      );
      expect(
        ExerciseAnimationRegistry.detectFormat('assets/animations/squat.webp'),
        ExerciseAnimationFormat.webp,
      );
      expect(
        ExerciseAnimationRegistry.detectFormat('rig://exercise/123'),
        ExerciseAnimationFormat.anatomicalRig,
      );

      final exId = ExerciseSeedCatalog.exercises.first.id;
      ExerciseAnimationRegistry.registerAssetOverride(
        exId,
        'assets/animations/lottie_pulse_demo.json',
      );
      final overridden = ExerciseAnimationRegistry.resolve(exerciseId: exId);
      expect(overridden.format, ExerciseAnimationFormat.lottieJson);
      expect(overridden.assetPath, 'assets/animations/lottie_pulse_demo.json');
    });

    test('synthesizes movement spec for custom user exercises', () {
      final now = DateTime.now().millisecondsSinceEpoch;
      final customCurl = ExerciseEntity(
        id: 'custom-uuid-999',
        name: 'Custom Bay Squat',
        equipment: EquipmentType.barbell,
        primaryMuscleId: ExerciseSeedCatalog.mgQuadriceps,
        primaryMuscleSlug: 'quadriceps',
        exerciseType: ExerciseType.weightedReps,
        isCustom: true,
        createdAtMs: now,
        updatedAtMs: now,
      );

      final resolved = ExerciseAnimationRegistry.resolve(exercise: customCurl);
      expect(resolved.format, ExerciseAnimationFormat.anatomicalRig);
      expect(resolved.spec, isNotNull);
      expect(resolved.spec!.apparatus, ApparatusType.squatRack);
    });
  });

  group('ExerciseAnimation Widget', () {
    testWidgets(
      'renders looping rig, supports pause/play toggle, and handles narrow width',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final benchId = ExerciseSeedCatalog.exercises
            .firstWhere((e) => e.name == 'Barbell Bench Press')
            .id;

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(),
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: ExerciseAnimation(
                  exerciseId: benchId,
                  secondaryMuscleSlugs: const ['shoulders', 'triceps'],
                  showMuscleLegend: true,
                ),
              ),
            ),
          ),
        );

        await tester.pump(const Duration(milliseconds: 120));
        expect(find.byTooltip('Pause animation'), findsOneWidget);
        expect(find.text('Primary'), findsOneWidget);
        expect(find.text('Secondary'), findsOneWidget);

        await tester.tap(find.byTooltip('Pause animation'));
        await tester.pump();
        expect(find.byTooltip('Play animation'), findsOneWidget);
      },
    );

    testWidgets(
      'renders compact static thumbnail and bundled Lottie JSON asset',
      (WidgetTester tester) async {
        final squatId = ExerciseSeedCatalog.exercises
            .firstWhere((e) => e.name == 'Barbell Back Squat')
            .id;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  ExerciseAnimation(
                    exerciseId: squatId,
                    width: 44,
                    height: 44,
                    autoPlay: false,
                    showPlaybackControl: false,
                    compact: true,
                  ),
                  const ExerciseAnimation(
                    assetPath: 'assets/animations/lottie_pulse_demo.json',
                    height: 180,
                  ),
                ],
              ),
            ),
          ),
        );

        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byType(Lottie), findsOneWidget);
        expect(find.byType(CustomPaint), findsWidgets);
      },
    );

    testWidgets(
      'preloads 3D anatomy sprite atlas and renders 3D AnatomicalBodyMap',
      (WidgetTester tester) async {
        await tester.runAsync(() => ExerciseSpriteAtlas.preload());
        expect(ExerciseSpriteAtlas.isLoaded, isTrue);
        expect(ExerciseSpriteAtlas.get('body_front'), isNotNull);
        expect(ExerciseSpriteAtlas.get('body_back'), isNotNull);
        expect(ExerciseSpriteAtlas.get('f_torso'), isNotNull);
        expect(ExerciseSpriteAtlas.get('b_torso'), isNotNull);
        expect(ExerciseSpriteAtlas.get('s_torso'), isNotNull);

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SizedBox(
                height: 280,
                child: AnatomicalBodyMap(
                  muscleIntensity: {
                    'chest': 1.0,
                    'back': 0.7,
                    'quadriceps': 0.5,
                  },
                ),
              ),
            ),
          ),
        );

        await tester.pump(const Duration(milliseconds: 120));
        expect(find.text('Front'), findsOneWidget);
        expect(find.text('Back'), findsOneWidget);
        expect(find.byType(CustomPaint), findsWidgets);
      },
    );
  });
}
