import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/animations/anatomical_rig_painter.dart';
import 'package:ironlog/core/animations/exercise_animation_models.dart';
import 'package:ironlog/core/animations/exercise_animation_registry.dart';
import 'package:ironlog/core/animations/exercise_sprite_atlas.dart';
import 'package:ironlog/core/widgets/anatomy_heatmap.dart';
import 'package:ironlog/core/widgets/exercise_animation.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:lottie/lottie.dart';

class _InMemoryTestAssetBundle extends CachingAssetBundle {
  static const String _minimalLottie =
      '{"v":"5.7.4","fr":30,"ip":0,"op":30,"w":100,"h":100,"nm":"TestPulse","ddd":0,"assets":[],"layers":[]}';

  @override
  Future<ByteData> load(String key) async {
    if (key.endsWith('.json')) {
      final bytes = utf8.encode(_minimalLottie);
      return ByteData.view(Uint8List.fromList(bytes).buffer);
    }
    return rootBundle.load(key);
  }
}

void main() {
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

        // Verify painting all 5 keyframes across the full cycle executes cleanly.
        for (final p in [0.0, 0.25, 0.5, 0.75, 1.0]) {
          final recorder = ui.PictureRecorder();
          final canvas = Canvas(recorder);
          AnatomicalRigPainter(
            spec: spec,
            progress: p,
            cyclePhase: p <= 0.5 ? p * 2.0 : (1.0 - p) * 2.0,
            isDark: true,
          ).paint(canvas, const Size(260, 200));
          final picture = recorder.endRecording();
          picture.dispose();
        }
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

        final arnold = ExerciseAnimationRegistry.resolve(
          exerciseId: idByName('Arnold Press'),
        ).spec!;
        expect(arnold.apparatus, ApparatusType.uprightBench);
        expect(arnold.implement, ImplementType.dumbbellPair);
        expect(arnold.primaryMuscleSlug, 'shoulders');
        expect(arnold.secondaryMuscleSlugs, contains('triceps'));
        // Arnold Press starts adducted/palms-in and rotates outward overhead at endPose.
        expect(arnold.startPose.adductL, greaterThan(arnold.endPose.adductL));
        expect(
          arnold.endPose.upperArmLDeg,
          greaterThan(arnold.startPose.upperArmLDeg),
        );

        final dbRow = ExerciseAnimationRegistry.resolve(
          exerciseId: idByName('Dumbbell Row'),
        ).spec!;
        expect(dbRow.view, BodyView.benchBrace);
        expect(dbRow.implement, ImplementType.dumbbellSingle);

        final walk = ExerciseAnimationRegistry.resolve(
          exerciseId: idByName('Walking'),
        ).spec!;
        expect(walk.cycleMode, CycleMode.circular);
        expect(walk.primaryMuscleSlug, 'cardio');

        final jog = ExerciseAnimationRegistry.resolve(
          exerciseId: idByName('Jogging'),
        ).spec!;
        expect(jog.cycleMode, CycleMode.circular);
        expect(jog.primaryMuscleSlug, 'cardio');

        final warmUp = ExerciseAnimationRegistry.resolve(
          exerciseId: idByName('Warm Up'),
        ).spec!;
        expect(warmUp.cycleMode, CycleMode.circular);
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

      const syntheticId = 'synthetic-lottie-override-id';
      ExerciseAnimationRegistry.registerAssetOverride(
        syntheticId,
        'assets/animations/custom_pulse.json',
      );
      final overridden = ExerciseAnimationRegistry.resolve(
        exerciseId: syntheticId,
      );
      expect(overridden.format, ExerciseAnimationFormat.lottieJson);
      expect(overridden.assetPath, 'assets/animations/custom_pulse.json');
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
                  DefaultAssetBundle(
                    bundle: _InMemoryTestAssetBundle(),
                    child: const ExerciseAnimation(
                      assetPath: 'test/pulse.json',
                      height: 180,
                    ),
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
      'preloads 3D anatomy assets and renders interactive Z-Anatomy AnatomicalBodyMap (male & female)',
      (WidgetTester tester) async {
        await tester.runAsync(() => ExerciseSpriteAtlas.preload());
        expect(ExerciseSpriteAtlas.isLoaded, isTrue);
        expect(ExerciseSpriteAtlas.get('body_front'), isNotNull);
        expect(ExerciseSpriteAtlas.get('body_back'), isNotNull);
        expect(ExerciseSpriteAtlas.get('body_front_female'), isNotNull);
        expect(ExerciseSpriteAtlas.get('body_back_female'), isNotNull);

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SizedBox(
                height: 460,
                child: AnatomicalBodyMap(
                  bodyModel: 'male',
                  muscleIntensity: {
                    'chest': 1.0,
                    'back': 0.7,
                    'quadriceps': 0.5,
                  },
                  muscleSetCounts: {'chest': 12, 'back': 8, 'quadriceps': 6},
                ),
              ),
            ),
          ),
        );

        await tester.pump(const Duration(milliseconds: 120));
        // Inline widget shows side-by-side Front & Back figures (not direct 3D).
        expect(find.text('Front'), findsOneWidget);
        expect(find.text('Back'), findsOneWidget);
        expect(find.text('Male 3D Z-Anatomy Filament View'), findsNothing);
        expect(find.text('Tap for Male 3D'), findsOneWidget);

        // Tapping anatomy opens the full 360-degree 3D modal.
        await tester.tap(find.text('Tap for Male 3D'));
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('3D Muscular Anatomy'), findsOneWidget);
        expect(find.text('Left'), findsOneWidget);
        expect(find.text('Right'), findsOneWidget);
        expect(find.text('Male 3D Z-Anatomy Filament View'), findsOneWidget);
        expect(find.textContaining('Mid Chest'), findsWidgets);

        await tester.tap(find.textContaining('Mid Chest').first);
        await tester.pump();
        expect(
          find.text('Mid Chest (Sternocostal Pectoralis)'),
          findsOneWidget,
        );
        expect(find.text('Group: Chest · Primary'), findsOneWidget);
        expect(find.byTooltip('Clear selection'), findsOneWidget);

        await tester.tap(find.byTooltip('Close'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('3D Muscular Anatomy'), findsNothing);

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SizedBox(
                height: 460,
                child: AnatomicalBodyMap(
                  bodyModel: 'female',
                  muscleIntensity: {'glutes': 1.0},
                  muscleSetCounts: {'glutes': 8},
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 120));
        expect(find.text('Tap for Female 3D'), findsOneWidget);

        await tester.tap(find.text('Front').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('Female 3D Z-Anatomy Filament View'), findsOneWidget);
      },
    );
  });
}
