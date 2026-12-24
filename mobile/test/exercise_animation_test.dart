import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/anatomy/anatomy_figure.dart';
import 'package:ironlog/core/animations/exercise_animation_registry.dart';
import 'package:ironlog/core/exercise3d/exercise_motion_catalog.dart';
import 'package:ironlog/core/widgets/anatomy_heatmap.dart';
import 'package:ironlog/core/widgets/exercise_animation.dart';
import 'package:ironlog/core/widgets/exercise_illustration.dart';
import 'package:ironlog/core/widgets/exercise_motion_player.dart';
import 'package:ironlog/core/widgets/exercise_picture.dart';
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

String _idOf(String name) => ExerciseSeedCatalog.exercises.firstWhere((e) => e.name == name).id;

ExerciseEntity _custom(String name, EquipmentType equipment, String muscle) => ExerciseEntity(
  id: 'custom-uuid-999',
  name: name,
  equipment: equipment,
  primaryMuscleId: 'any',
  primaryMuscleSlug: muscle,
  exerciseType: ExerciseType.weightedReps,
  isCustom: true,
  createdAtMs: 0,
  updatedAtMs: 0,
);

void main() {
  group('Exercise media', () {
    test('own files win, everything else is a 3D demonstration', () {
      const cases = {
        'assets/animations/bench.json': ExerciseMediaFormat.lottieJson,
        'assets/animations/curl.gif': ExerciseMediaFormat.gif,
        'assets/animations/squat.webp': ExerciseMediaFormat.webp,
        '/data/user/0/app/photo.jpg': ExerciseMediaFormat.staticImage,
        'rig://exercise/123': ExerciseMediaFormat.motion3d,
        'generated://exercise/123': ExerciseMediaFormat.motion3d,
        '': ExerciseMediaFormat.motion3d,
      };
      for (final e in cases.entries) {
        expect(ExerciseAnimationRegistry.detectFormat(e.key), e.value, reason: e.key);
        final media = ExerciseAnimationRegistry.resolve(exerciseId: 'x', assetPath: e.key);
        expect(media.format, e.value, reason: e.key);
      }
      expect(
        ExerciseAnimationRegistry.resolve(assetPath: '/data/user/0/app/photo.jpg').isLocalFile,
        isTrue,
      );
    });

    test('a file can be registered for an exercise', () {
      const id = 'synthetic-lottie-override-id';
      ExerciseAnimationRegistry.registerAssetOverride(id, 'assets/animations/custom_pulse.json');
      addTearDown(() => ExerciseAnimationRegistry.removeAssetOverride(id));
      final media = ExerciseAnimationRegistry.resolve(exerciseId: id);
      expect(media.format, ExerciseMediaFormat.lottieJson);
      expect(media.path, 'assets/animations/custom_pulse.json');
    });
  });

  group('Exercise widgets', () {
    Future<void> show(WidgetTester tester, Widget child) async {
      await tester.runAsync(ExerciseMotionCatalog.load);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(body: ListView(children: [child])),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }

    testWidgets('a built-in exercise shows its own demonstration', (tester) async {
      await show(tester, ExerciseAnimation(exerciseId: _idOf('Barbell Bench Press')));
      final player = tester.widget<ExerciseMotionPlayer>(find.byType(ExerciseMotionPlayer));
      expect(player.motion.name, 'Barbell Bench Press');
      expect(player.exact, isTrue);
      expect(find.byTooltip('Pause'), findsOneWidget);
    });

    testWidgets('an exercise the user made shows a similar movement and says so', (tester) async {
      await show(
        tester,
        ExerciseAnimation(exercise: _custom('Custom Bay Squat', EquipmentType.barbell, 'quadriceps')),
      );
      final player = tester.widget<ExerciseMotionPlayer>(find.byType(ExerciseMotionPlayer));
      expect(player.motion.name, contains('Squat'));
      expect(player.motion.equipment, 'barbell');
      expect(find.textContaining('Similar movement shown'), findsOneWidget);
    });

    testWidgets('own animations are played as they are', (tester) async {
      await show(
        tester,
        DefaultAssetBundle(
          bundle: _InMemoryTestAssetBundle(),
          child: const ExerciseAnimation(assetPath: 'test/pulse.json', height: 180),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(Lottie), findsOneWidget);
      expect(find.byType(ExerciseMotionPlayer), findsNothing);
    });

    testWidgets('lists show a picture of the end position', (tester) async {
      await show(
        tester,
        Row(
          children: [
            ExerciseIllustration(
              equipment: EquipmentType.barbell,
              exerciseType: ExerciseType.weightedReps,
              exerciseId: _idOf('Barbell Back Squat'),
            ),
            const ExerciseIllustration(
              equipment: EquipmentType.dumbbell,
              exerciseType: ExerciseType.weightedReps,
              muscleSlug: 'biceps',
              exerciseId: 'custom-uuid-1',
              exerciseName: 'Zottman Curl',
            ),
            const ExerciseIllustration(
              equipment: EquipmentType.barbell,
              exerciseType: ExerciseType.weightedReps,
            ),
          ],
        ),
      );
      final pictures = tester.widgetList<ExercisePicture>(find.byType(ExercisePicture)).toList();
      expect(pictures, hasLength(2));
      expect(pictures.first.motion.name, 'Barbell Back Squat');
      expect(pictures.first.phase, 1);
      expect(pictures.last.motion.name, contains('Curl'));
      expect(find.byIcon(Icons.fitness_center), findsOneWidget, reason: 'no exercise, only a symbol');
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'preloads 3D anatomy assets and renders interactive Z-Anatomy AnatomicalBodyMap (male & female)',
      (WidgetTester tester) async {
        for (final model in ['male', 'female']) {
          for (final front in [true, false]) {
            final figure = await tester.runAsync(
              () => AnatomyFigure.load(model, front: front),
            );
            expect(figure, isNotNull);
            expect(AnatomyFigure.peek(model, front: front), figure);
          }
        }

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

    testWidgets('a tapped muscle on the 2D map is the one that 3D shows', (
      tester,
    ) async {
      for (final model in ['male', 'female']) {
        for (final front in [true, false]) {
          await tester.runAsync(() => AnatomyFigure.load(model, front: front));
        }
        final opened = <(String?, String)>[];
        final selected = <String?>[];
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 390,
                child: AnatomicalBodyMap(
                  key: ValueKey(model),
                  bodyModel: model,
                  muscleIntensity: const {'quadriceps': 1.0, 'back': 0.5},
                  onOpen3DViewModal: (muscle, view) =>
                      opened.add((muscle, view)),
                  onSubMuscleSelected: selected.add,
                ),
              ),
            ),
          ),
        );
        final figures = find.byWidgetPredicate(
          (w) =>
              w is CustomPaint &&
              '${w.painter.runtimeType}' == '_FigurePainter',
        );
        // The engine colours the pictures outside the test clock.
        for (var i = 0; i < 100 && figures.evaluate().length < 2; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();
        expect(figures, findsNWidgets(2));
        Future<void> tapAt(int side, double x, double y) async {
          final figure = AnatomyFigure.peek(model, front: side == 0)!;
          final box = tester.getRect(figures.at(side));
          final height = math.min(
            box.height,
            box.width * figure.height / figure.width,
          );
          final width = height * figure.width / figure.height;
          await tester.tapAt(
            box.center + Offset((x - 0.5) * width, (y - 0.5) * height),
          );
          await tester.pump(const Duration(milliseconds: 300));
        }

        await tapAt(0, 0.38, 0.655); // the front of the thigh
        await tapAt(1, 0.5 - 0.09, 0.53); // the buttock
        await tapAt(0, 0.5, 0.05); // the head
        expect(opened, [
          ('quadriceps', 'front'),
          ('gluteus_maximus', 'back'),
          (null, 'front'),
        ]);
        expect(selected, ['quadriceps', 'gluteus_maximus']);
      }
    });
  });
}
