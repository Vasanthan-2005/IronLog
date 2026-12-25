import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/anatomy/anatomy_catalog.dart';
import 'package:ironlog/core/exercise3d/athlete_scope.dart';
import 'package:ironlog/core/exercise3d/exercise_motion_catalog.dart';
import 'package:ironlog/core/exercise3d/exercise_motion_match.dart';
import 'package:ironlog/core/exercise3d/motion_muscles.dart';
import 'package:ironlog/core/widgets/exercise_motion_player.dart';
import 'package:ironlog/core/widgets/exercise_picture.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/domain/entities/activity_models.dart';
import 'package:ironlog/features/activities/activity_demo.dart';

const _folder = 'assets/exercise3d';

final ExerciseMotionCatalog _catalog = ExerciseMotionCatalog.fromJson(
  jsonDecode(File('$_folder/motions.json').readAsStringSync()) as Map<String, dynamic>,
);

/// Reads one recording the way the native player does.
class _Recording {
  _Recording(ByteData data, int offset, int jointCount) {
    var p = offset;
    int number() => data.getUint16((p += 2) - 2, Endian.little);
    double real() => data.getFloat32((p += 4) - 4, Endian.little);
    double turn() => data.getInt16((p += 2) - 2, Endian.little) / 32767;
    void turns(int n) {
      for (var i = 0; i < n; i++) {
        final q = [turn(), turn(), turn(), turn()];
        final length = q.fold(0.0, (a, b) => a + b * b);
        if ((length - 1).abs() > 0.001) badTurns++;
      }
    }

    void reals(int n) {
      for (var i = 0; i < n; i++) {
        if (real().abs() > 12) farAway++;
      }
    }

    frames = number();
    final props = number();
    final flags = [for (var j = 0; j < jointCount; j++) data.getUint8(p++)];
    moving = flags.where((f) => f == 2).length;
    for (final f in flags) {
      if (f != 0) turns(f == 1 ? 1 : frames);
    }
    reals(number() == 0 ? 3 : 3 * frames);
    for (var i = 0; i < props; i++) {
      pieces.add(number());
      number();
      final f = number();
      reals(f & 1 != 0 ? 3 * frames : 3);
      turns(f & 2 != 0 ? frames : 1);
      if (f & 4 != 0) reals(f & 8 != 0 ? 3 * frames : 3);
    }
    end = p;
  }

  late final int frames;
  late final int moving;
  late final int end;
  final List<int> pieces = [];
  int badTurns = 0;
  int farAway = 0;
}

void main() {
  group('Recorded movements', () {
    test('every exercise of the catalogue has its own 3D demonstration', () {
      for (final ex in ExerciseSeedCatalog.exercises) {
        final motion = _catalog.forExerciseId(ex.id);
        expect(motion, isNotNull, reason: ex.name);
        expect(motion!.name, ex.name);
        expect(motion.equipment, ex.equipment.dbValue, reason: ex.name);
        expect(motion.cues, isNotEmpty, reason: ex.name);
        for (final cue in motion.cues) {
          expect(cue.text.trim(), isNotEmpty, reason: ex.name);
        }

        // The colours belong to the muscles that the catalogue names.
        final group = ExerciseSeedCatalog.muscleGroups.firstWhere((g) => g.id == ex.primaryMuscleId);
        final muscles = MotionMuscles.of(motion);
        expect(muscles.isEmpty, isFalse, reason: ex.name);
        if (AnatomyCatalog.subMusclesForParent(group.slug).isNotEmpty) {
          expect(muscles.primary, AnatomyCatalog.normalizeParentSlug(group.slug), reason: ex.name);
        }
      }
    });

    test('recordings of both athletes are complete and use existing equipment', () {
      final data = ByteData.sublistView(File('$_folder/motions.bin').readAsBytesSync());
      final starts = <int>{};
      final ends = <int>{0};
      for (final motion in _catalog.motions.values) {
        for (final model in ['male', 'female']) {
          final take = motion.takeFor(model);
          final name = '${motion.name} ($model)';
          final rec = _Recording(data, take.offset, _catalog.joints.length);
          starts.add(take.offset);
          ends.add(rec.end);
          expect(rec.frames, greaterThan(1), reason: name);
          expect(rec.moving, greaterThan(0), reason: '$name stands still');
          expect(rec.badTurns, 0, reason: name);
          expect(rec.farAway, 0, reason: name);
          for (final piece in rec.pieces) {
            final file = File('$_folder/gym/${_catalog.pieces[piece]}.glb');
            expect(file.existsSync(), isTrue, reason: '$name: ${file.path}');
          }
          for (var i = 3; i < 6; i++) {
            expect(take.view[i], inInclusiveRange(0.05, 4), reason: name);
          }
        }
      }
      // One after the other, without gaps, to the end of the file
      expect(ends..add(data.lengthInBytes), {...starts, data.lengthInBytes});
    });

    test('pictures of both athletes and the athletes themselves are there', () {
      for (final motion in _catalog.motions.values) {
        for (final model in ['male', 'female']) {
          expect(File(motion.pictureAsset(model)).existsSync(), isTrue, reason: motion.name);
        }
      }
      for (final file in ['athlete_male', 'athlete_female', 'gym/soft_floor', 'gym/soft_shadow']) {
        expect(File('$_folder/$file.glb').existsSync(), isTrue, reason: file);
      }
    });

    test('every cardio activity and every sport has a movement and pictures', () {
      final sports = <String>{};
      for (final type in ActivityType.values) {
        final motion = _catalog.motions[activityMotionKey(type)];
        expect(motion, isNotNull, reason: type.label);
        expect(motion!.cues, isNotEmpty, reason: type.label);
        expect(MotionMuscles.of(motion).isEmpty, isFalse, reason: type.label);
        for (final model in ['male', 'female']) {
          expect(File(motion.pictureAsset(model)).lengthSync(), greaterThan(4000), reason: type.label);
        }
        // No sport borrows the picture of another one.
        if (type.kind == ActivityKind.sport) {
          expect(sports.add(motion.key), isTrue, reason: type.label);
        }
      }
    });

    test('a repetition goes from the start to the end position and back', () {
      final bench = _catalog.motions['1']!;
      expect(bench.phaseAt(0), 0);
      expect(bench.phaseAt(bench.endMark + 0.001), 1);
      expect(bench.phaseAt(1), closeTo(0, 1e-9));
      var last = 0.0;
      for (var p = 0.0; p <= bench.endMark; p += 0.02) {
        expect(bench.phaseAt(p), greaterThanOrEqualTo(last));
        last = bench.phaseAt(p);
      }
      expect(bench.cues.map((c) => c.text), [
        'Arms extended',
        'Lower to the chest',
        'Pause',
        'Press up',
      ]);
      expect(bench.cueIndexAt(0), 0);
      expect(bench.cueIndexAt(bench.endMark + 0.001), 2);
      expect(bench.cueIndexAt(0.99), 3);
    });
  });

  group('Movements for exercises the user made', () {
    String? nameFor(String name, {String equipment = '', String? muscle}) => ExerciseMotionMatch.find(
      _catalog,
      exerciseId: 'b7a4f3f0-0000-4000-8000-0000000000aa',
      name: name,
      equipment: equipment,
      primaryMuscle: muscle,
    )?.motion.name;

    test('the movement in the name decides', () {
      expect(nameFor('Paused Back Squat', equipment: 'barbell', muscle: 'quadriceps'), 'Barbell Back Squat');
      expect(nameFor('DB Incline Bench', equipment: 'dumbbell', muscle: 'chest'), contains('Incline Dumbbell'));
      expect(nameFor('My RDL', equipment: 'barbell', muscle: 'hamstrings'), contains('Romanian Deadlift'));
      expect(nameFor('Weighted Pullups', equipment: 'bodyweight', muscle: 'back'), contains('Pull-Up'));
      expect(nameFor('Seal Row', equipment: 'dumbbell', muscle: 'back'), contains('Row'));
      expect(nameFor('Zottman Curls', equipment: 'dumbbell', muscle: 'biceps'), contains('Curl'));
      expect(nameFor('Side planks', equipment: 'bodyweight', muscle: 'core'), contains('Plank'));
    });

    test('without a known word, equipment and muscle decide', () {
      final match = ExerciseMotionMatch.find(_catalog, name: 'Xyz', equipment: 'barbell', primaryMuscle: 'chest')!;
      expect(match.motion.primaryMuscle, 'chest');
      expect(match.motion.equipment, 'barbell');
      expect(match.exact, isFalse);
    });

    test('a built-in exercise always gets its own movement', () {
      for (final ex in ExerciseSeedCatalog.exercises) {
        final match = ExerciseMotionMatch.find(_catalog, exerciseId: ex.id, name: 'Something else')!;
        expect(match.motion.name, ex.name);
        expect(match.exact, isTrue);
      }
    });
  });

  group('Muscle colours', () {
    test('main and supporting muscles differ, and cardio shows the working muscles', () {
      final bench = MotionMuscles.of(_catalog.motions['1']!);
      expect(bench.primary, 'chest');
      expect(bench.secondary, containsAll(['triceps', 'shoulders']));
      final strength = bench.highlight.subScores;
      expect(strength['chest_mid'], AnatomyCatalog.previewScore);
      expect(strength['triceps'], inExclusiveRange(0.3, 0.6));
      expect(strength['anterior_deltoid'], inExclusiveRange(0.3, 0.6));

      // Values of the exercise itself win over those of the movement
      final own = MotionMuscles.of(
        _catalog.motions['1']!,
        primaryMuscle: 'triceps',
        secondaryMuscles: const ['chest'],
      );
      expect(own.primary, 'triceps');
      expect(own.secondary, ['chest']);
    });
  });

  group('Player', () {
    Future<void> show(
      WidgetTester tester, {
      String key = '1',
      Size size = const Size(390, 780),
      Brightness brightness = Brightness.dark,
      bool stillMotion = false,
      bool exact = true,
      String bodyModel = 'male',
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(size: size, disableAnimations: stillMotion),
          child: MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: AthleteScope(
              bodyModel: bodyModel,
              child: Scaffold(
                body: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    ExerciseMotionPlayer(catalog: _catalog, motion: _catalog.motions[key]!, exact: exact),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    double phase(WidgetTester tester) =>
        tester.widget<ExercisePicture>(find.byType(ExercisePicture).first).phase;

    testWidgets('plays, pauses, slows down and replays', (tester) async {
      await show(tester);
      final bench = _catalog.motions['1']!;
      expect(find.text('Arms extended'), findsOneWidget);

      // Half a second after the start hold the bar is on its way down
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 1000));
      expect(find.text('Lower to the chest'), findsOneWidget);
      final before = phase(tester);
      expect(before, inExclusiveRange(0, 1));

      await tester.tap(find.byTooltip('Pause'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(phase(tester), before, reason: 'paused');

      await tester.tap(find.byTooltip('Replay from the start'));
      await tester.pump();
      expect(phase(tester), 0);
      expect(find.byTooltip('Pause'), findsOneWidget);

      // Quarter speed: after the time of a whole repetition only a quarter is done
      for (final (now, next) in const [('1×', '½×'), ('½×', '¼×')]) {
        await tester.tap(find.text(now));
        await tester.pump();
        expect(find.text(next), findsOneWidget);
      }
      await tester.pump(const Duration(milliseconds: 1));
      final step = Duration(milliseconds: (bench.seconds * 1000).round());
      await tester.pump(step);
      expect(phase(tester), closeTo(bench.phaseAt(0.25), 0.05));
    });

    testWidgets('jumps to the start and the end position', (tester) async {
      await show(tester);
      await tester.tap(find.text('End'));
      await tester.pump();
      expect(phase(tester), 1);
      expect(find.text('Pause'), findsOneWidget, reason: 'cue of the end position');
      expect(find.byTooltip('Play'), findsOneWidget, reason: 'stands still to look at');

      await tester.tap(find.text('Start'));
      await tester.pump();
      expect(phase(tester), 0);
    });

    testWidgets('any moment can be chosen on the timeline', (tester) async {
      await show(tester);
      final bar = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter.runtimeType.toString() == '_TimelinePainter',
      );
      final box = tester.getRect(bar);
      final gesture = await tester.startGesture(Offset(box.left + 12, box.center.dy));
      await gesture.moveTo(Offset(box.left + box.width * 0.3, box.center.dy));
      await gesture.moveTo(Offset(box.center.dx, box.center.dy));
      await tester.pump();
      expect(phase(tester), closeTo(_catalog.motions['1']!.phaseAt(0.5), 0.05));
      await gesture.up();
      await tester.pump();
      expect(find.byTooltip('Pause'), findsOneWidget, reason: 'goes on afterwards');
    });

    testWidgets('starts with the athlete of the user and can switch', (tester) async {
      await show(tester, bodyModel: 'female');
      String shown() => tester.widget<ExercisePicture>(find.byType(ExercisePicture).first).bodyModel;
      expect(shown(), 'female');
      await tester.tap(find.text('Male'));
      await tester.pump();
      expect(shown(), 'male');
    });

    testWidgets('names the muscles and the stand-in movement', (tester) async {
      await show(tester, exact: false);
      expect(find.textContaining('Main', findRichText: true), findsOneWidget);
      expect(find.textContaining('Chest', findRichText: true), findsWidgets);
      expect(find.text('Similar movement shown: Barbell Bench Press'), findsOneWidget);
    });

    testWidgets('does not start by itself when animations are switched off', (tester) async {
      await show(tester, stillMotion: true);
      expect(find.byTooltip('Play'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      expect(phase(tester), 0);
    });

    testWidgets('fits narrow phones, tablets and the light theme', (tester) async {
      for (final (size, brightness) in [
        (const Size(320, 560), Brightness.dark),
        (const Size(800, 360), Brightness.light),
        (const Size(1280, 800), Brightness.light),
      ]) {
        await show(tester, size: size, brightness: brightness);
        expect(tester.takeException(), isNull, reason: '$size');
      }
    });

    testWidgets('opens full screen with the same exercise', (tester) async {
      await show(tester);
      await tester.tap(find.byTooltip('Full screen'));
      // The movement goes on, so there is no moment at which everything is still.
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.widgetWithText(AppBar, 'Barbell Bench Press'), findsOneWidget);
      expect(find.byTooltip('Full screen'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
