import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/anatomy/anatomy_figure.dart';
import 'package:ironlog/core/animations/exercise_animation_registry.dart';
import 'package:ironlog/core/exercise3d/exercise_motion_catalog.dart';
import 'package:ironlog/core/widgets/anatomical_3d_viewer.dart';
import 'package:ironlog/core/widgets/anatomy_heatmap.dart';
import 'package:ironlog/core/widgets/exercise_animation.dart';
import 'package:ironlog/core/widgets/exercise_illustration.dart';
import 'package:ironlog/core/widgets/exercise_motion_player.dart';
import 'package:ironlog/core/widgets/exercise_picture.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/domain/entities/exercise_models.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

class _InMemoryTestAssetBundle extends CachingAssetBundle {
  /// One white pixel
  static const String _gif = 'R0lGODlhAQABAIAAAP///wAAACwAAAAAAQABAAACAkQBADs=';

  @override
  Future<ByteData> load(String key) async =>
      key == 'test/pulse.gif' ? ByteData.sublistView(base64Decode(_gif)) : rootBundle.load(key);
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
        // Animations of early versions, no longer part of the app
        'assets/animations/bench.json': ExerciseMediaFormat.motion3d,
        'assets/animations/curl.gif': ExerciseMediaFormat.gif,
        'assets/animations/squat.webp': ExerciseMediaFormat.webp,
        '/data/user/0/app/photo.jpg': ExerciseMediaFormat.staticImage,
        'rig://exercise/123': ExerciseMediaFormat.motion3d,
        'generated://exercise/123': ExerciseMediaFormat.motion3d,
        '': ExerciseMediaFormat.motion3d,
      };
      for (final e in cases.entries) {
        expect(ExerciseAnimationRegistry.detectFormat(e.key), e.value, reason: e.key);
        final media = ExerciseAnimationRegistry.resolve(e.key);
        expect(media.format, e.value, reason: e.key);
      }
      expect(
        ExerciseAnimationRegistry.resolve('/data/user/0/app/photo.jpg').isLocalFile,
        isTrue,
      );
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
          child: const ExerciseAnimation(assetPath: 'test/pulse.gif', height: 180),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(Image), findsOneWidget);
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
        await tester.runAsync(AnatomyFigure.load);

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: AnatomicalBodyMap(
                  bodyModel: 'male',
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
        // Inline widget shows side-by-side Front & Back figures (not direct 3D).
        expect(find.text('Front'), findsOneWidget);
        expect(find.text('Back'), findsOneWidget);
        expect(find.text('Male 3D Anatomy'), findsNothing);
        expect(find.text('Open in 3D'), findsOneWidget);

        // Tapping anatomy opens the full 360-degree 3D modal.
        await tester.tap(find.text('Open in 3D'));
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('3D Muscular Anatomy'), findsOneWidget);
        expect(find.text('Left'), findsOneWidget);
        expect(find.text('Right'), findsOneWidget);
        expect(find.text('Male 3D Anatomy'), findsOneWidget);
        expect(find.textContaining('Mid Chest'), findsWidgets);

        await tester.tap(find.textContaining('Mid Chest').first);
        await tester.pump();
        expect(
          find.text('Mid Chest (Sternocostal Pectoralis)'),
          findsOneWidget,
        );
        expect(find.text('Very high'), findsWidgets);
        expect(find.byTooltip('Clear selection'), findsOneWidget);

        await tester.tap(find.byTooltip('Close'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('3D Muscular Anatomy'), findsNothing);

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: AnatomicalBodyMap(
                  bodyModel: 'female',
                  muscleIntensity: {'glutes': 1.0},
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 120));
        expect(find.text('Open in 3D'), findsOneWidget);

        await tester.tap(find.text('Open in 3D'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('Female 3D Anatomy'), findsOneWidget);
      },
    );

    testWidgets('a tapped muscle on the 2D map is the one that 3D shows', (tester) async {
      await tester.runAsync(AnatomyFigure.load);
      final figures = find.byWidgetPredicate((w) => w is CustomPaint && '${w.painter.runtimeType}' == '_BodyPainter');
      Future<void> tapAt(int side, double x, double y) async {
        final box = tester.getRect(figures.at(side));
        expect(box.height / box.width, closeTo(AnatomyFigure.size.height / AnatomyFigure.size.width, 0.02));
        await tester.tapAt(box.topLeft + Offset(x * box.width, y * box.height));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
      }

      Widget map(String model, {ValueChanged<String?>? onSelected}) => MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Align(
              child: SizedBox(
                width: 390,
                child: AnatomicalBodyMap(
                  bodyModel: model,
                  height: 400,
                  muscleIntensity: const {'quadriceps': 1.0, 'back': 0.5},
                  onSubMuscleSelected: onSelected,
                ),
              ),
            ),
          ),
        ),
      );

      for (final model in ['male', 'female']) {
        // Selected in place
        final selected = <String?>[];
        await tester.pumpWidget(map(model, onSelected: selected.add));
        expect(figures, findsNWidgets(2));
        await tapAt(0, 0.38, 0.655); // the front of the thigh
        await tapAt(1, 0.5 - 0.09, 0.49); // the buttock
        await tapAt(0, 0.5, 0.05); // the head
        expect(selected, ['quadriceps', 'gluteus_maximus', null]);
        expect(find.text('3D Muscular Anatomy'), findsNothing);

        // Or opened in 3D
        await tester.pumpWidget(map(model));
        await tapAt(0, 0.38, 0.655);
        final viewer = tester.widget<Anatomical3DViewer>(find.byType(Anatomical3DViewer));
        expect(viewer.selectedSubKey, 'quadriceps');
        expect(viewer.initialViewPreset, 'front');
        expect(viewer.bodyModel, model);
        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();
      }
    });
  });
}
