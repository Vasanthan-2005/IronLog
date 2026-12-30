import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/anatomy/anatomy_catalog.dart';
import 'package:ironlog/core/anatomy/anatomy_figure.dart';
import 'package:ironlog/core/anatomy/anatomy_highlight.dart';
import 'package:ironlog/core/anatomy/anatomy_theme_palette.dart';
import 'package:ironlog/core/anatomy/anatomy_tint.dart';
import 'package:ironlog/core/anatomy/anatomy_touch_model.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

double _toSrgb(double c) => c <= 0.0031308 ? c * 12.92 : 1.055 * math.pow(math.min(c, 1.0), 1 / 2.4) - 0.055;

/// What the 3D engine shows for a material where the plain body has [grey]. The belly
/// map of the body says how strong the glow is at that spot (0..1).
List<double> _onBody(Float64List material, double grey, {double belly = 1}) {
  final x = AnatomyTint.toLinear(grey);
  return [for (var i = 0; i < 3; i++) _toSrgb(material[i] / AnatomyTint.textureRange * x + material[i + 3] * belly)];
}

/// How different two colours look (CIELAB distance): about 2 is just visible side
/// by side, black and white are 100 apart.
double _visibleDifference(List<double> a, List<double> b) {
  List<double> lab(List<double> c) {
    final l = [for (final v in c) AnatomyTint.toLinear(v)];
    double f(double t) => t > 0.008856 ? math.pow(t, 1 / 3).toDouble() : 7.787 * t + 16 / 116;
    final x = f((0.4124 * l[0] + 0.3576 * l[1] + 0.1805 * l[2]) / 0.9505);
    final y = f(0.2126 * l[0] + 0.7152 * l[1] + 0.0722 * l[2]);
    final z = f((0.0193 * l[0] + 0.1192 * l[1] + 0.9505 * l[2]) / 1.089);
    return [116 * y - 16, 500 * (x - y), 200 * (y - z)];
  }

  final p = lab(a);
  final q = lab(b);
  return math.sqrt(math.pow(p[0] - q[0], 2) + math.pow(p[1] - q[1], 2) + math.pow(p[2] - q[2], 2));
}

Map<String, dynamic> _readModel(String name) {
  final bytes = File(name).readAsBytesSync();
  final length = ByteData.sublistView(bytes).getUint32(12, Endian.little);
  return jsonDecode(utf8.decode(bytes.sublist(20, 20 + length))) as Map<String, dynamic>;
}

void main() {
  final palettes = {
    for (final b in Brightness.values)
      b: AnatomyThemePalette.fromColorScheme(
        b == Brightness.dark ? const ColorScheme.dark() : const ColorScheme.light(),
      ),
  };

  group('Colours of the 3D body', () {
    testWidgets('are the colours that the 2D map paints', (tester) async {
      Future<Uint8List> bytes(ui.Image image) async {
        final data = await tester.runAsync(() => image.toByteData(format: ui.ImageByteFormat.rawRgba));
        return data!.buffer.asUint8List();
      }

      for (final model in ['male', 'female']) {
        final figure = (await tester.runAsync(() => AnatomyFigure.load(model, front: true)))!;
        final plain = await bytes(figure.plain);
        final shade = await bytes(
          (await tester.runAsync(() async {
            final name = 'body_front${model == 'female' ? '_female' : ''}_shade.png';
            final codec = await ui.instantiateImageCodec(File('assets/anatomy/$name').readAsBytesSync());
            return (await codec.getNextFrame()).image;
          }))!,
        );
        for (final palette in palettes.values) {
          for (final (group, muscle, score) in const [
            ('chest', 'chest_mid', 1.0),
            ('quadriceps', 'quadriceps', 0.6),
            ('biceps', 'biceps', 0.35),
            ('calves', 'gastrocnemius', 0.1),
          ]) {
            final highlight = AnatomyHighlight.resolve(muscleIntensity: {group: score});
            final colour = highlight.subColor(muscle, palette)!;
            final painted = await bytes((await tester.runAsync(() => figure.paint({muscle: colour})))!);
            final material = AnatomyTint.bodyMaterials(
              colorOf: (k) => highlight.subColor(k, palette),
            )['muscle_mat_$muscle']!;

            final differences = <double>[];
            for (var i = 0; i < plain.length; i += 4) {
              final grey = plain[i] / 255;
              final changed = [for (var c = 0; c < 3; c++) (painted[i + c] - plain[i + c]).abs()].reduce(math.max);
              // Not the fabric, which only lets the colour shine through.
              if (plain[i + 3] < 255 || changed < 25 || grey < 0.35) continue;
              final belly = AnatomyTint.toLinear(shade[i] / 255);
              differences.add(
                _visibleDifference([
                  for (var c = 0; c < 3; c++) painted[i + c] / 255,
                ], _onBody(material, grey, belly: belly)),
              );
            }
            differences.sort();
            expect(differences.length, greaterThan(500), reason: '$model $group');
            expect(
              differences[differences.length ~/ 2],
              lessThan(2),
              reason: '$model $group: typical difference between 2D and 3D',
            );
          }
        }
      }
    });

    test('are the colours of the legend', () {
      for (final palette in palettes.values) {
        for (final score in const [0.1, 0.35, 0.6, 1.0]) {
          final material = AnatomyTint.bodyMaterials(
            colorOf: (k) => k == 'biceps' ? palette.overlayColorForScore(score) : null,
          )['muscle_mat_biceps']!;
          final legend = palette.colorForScore(score);
          expect(
            _visibleDifference(_onBody(material, 0.57), [legend.r, legend.g, legend.b]),
            lessThan(12),
            reason: 'score $score',
          );
        }
      }
    });

    test('glow in the middle of every muscle and less at its edges', () {
      for (final path in [
        'assets/anatomy/male.glb',
        'assets/anatomy/female.glb',
        'assets/exercise3d/athlete_male.glb',
        'assets/exercise3d/athlete_female.glb',
      ]) {
        final model = _readModel(path);
        final textures = model['textures'] as List;
        final images = model['images'] as List;
        final muscles = [
          for (final m in (model['materials'] as List).cast<Map<String, dynamic>>())
            if (RegExp('^(muscle|cloth)_mat_(?!base)').hasMatch(m['name'] as String)) m,
        ];
        expect(muscles.length, greaterThanOrEqualTo(26), reason: path);
        for (final m in muscles) {
          final glow = m['emissiveTexture'] as Map<String, dynamic>?;
          expect(glow, isNotNull, reason: '$path ${m['name']}');
          final image = images[(textures[glow!['index'] as int] as Map)['source'] as int] as Map;
          expect(image['name'], 'belly', reason: '$path ${m['name']}');
        }
      }
    });

    test('match the mix on dark and bright fibres in both themes', () {
      final differences = <double>[];
      for (final palette in palettes.values) {
        for (final score in [0.1, 0.3, 0.45, 0.6, 0.8, 1.0]) {
          final overlay = palette.overlayColorForScore(score)!;
          final material = AnatomyTint.bodyMaterials(colorOf: (_) => overlay)['muscle_mat_lats']!;
          for (var grey = 0.40; grey <= 0.80; grey += 0.05) {
            final difference = _visibleDifference(AnatomyTint.onGrey(overlay, grey), _onBody(material, grey));
            differences.add(difference);
            expect(difference, lessThan(12), reason: 'score $score on grey ${grey.toStringAsFixed(2)}');
          }
        }
      }
      final average = differences.reduce((a, b) => a + b) / differences.length;
      expect(average, lessThan(5));
    });

    test('are natural white where nothing is trained', () {
      final materials = AnatomyTint.bodyMaterials(colorOf: (_) => null);
      for (final MapEntry(key: name, value: material) in materials.entries) {
        if (name.startsWith('prop_')) {
          // Hair and eyes have a coloured texture of their own.
          expect(material, [1, 1, 1, 0, 0, 0], reason: name);
          continue;
        }
        final colour = _onBody(material, 0.8);
        expect(colour[0], closeTo(0.8, 0.01));
        expect(colour[0] - colour[2], inInclusiveRange(0.0, 0.03));
        expect(material.sublist(3), everyElement(0));
      }
    });

    test('of everything else get darker while a muscle is selected', () {
      final overlay = palettes[Brightness.dark]!.overlayColorForScore(1.0)!;
      Color? colorOf(String key) => key == 'biceps' ? overlay : null;
      final normal = AnatomyTint.bodyMaterials(colorOf: colorOf);
      final selected = AnatomyTint.bodyMaterials(colorOf: colorOf, selectedSubKey: 'biceps');
      expect(selected['muscle_mat_biceps'], normal['muscle_mat_biceps']);
      expect(selected['body_mat_base']![0], lessThan(normal['body_mat_base']![0] / 2));
      // A muscle without training can be found as well: it stays white.
      final untrained = AnatomyTint.bodyMaterials(colorOf: colorOf, selectedSubKey: 'lats');
      expect(untrained['muscle_mat_lats']![0], greaterThanOrEqualTo(normal['muscle_mat_lats']![0]));
      expect(untrained['muscle_mat_biceps']![0], lessThan(normal['muscle_mat_biceps']![0]));
    });
  });

  group('The 2D map', () {
    testWidgets('shows every muscle of the 3D body, and knows it when tapped', (tester) async {
      for (final model in ['male', 'female']) {
        final seen = <String>{};
        for (final front in [true, false]) {
          final figure = (await tester.runAsync(() => AnatomyFigure.load(model, front: front)))!;
          seen.addAll(figure.visibleMuscles);

          // Corners are background, and a finger just beside the arm still finds it.
          expect(figure.muscleAt(0.01, 0.01), isNull);
          expect(figure.muscleAt(0.5, 0.035), isNull, reason: 'the head');
          final row = [for (var x = 0; x < figure.width; x++) figure.muscleAt(x / figure.width, 0.27, reach: 0)];
          final edge = row.indexWhere((m) => m != null);
          expect(figure.muscleAt((edge - 3) / figure.width, 0.27), row[edge]);
          expect(figure.muscleAt((edge - 40) / figure.width, 0.27), isNull);
          // Both halves of the body are the same.
          expect(row.lastWhere((m) => m != null), row[edge]);
        }
        expect(seen, {for (final s in AnatomyCatalog.subMuscles) s.subKey});
        expect(AnatomyFigure.muscles.toSet(), seen);
      }
    });

    testWidgets('colours only the trained muscles', (tester) async {
      final overlay = palettes[Brightness.dark]!.overlayColorForScore(1.0)!;
      for (final model in ['male', 'female']) {
        final figure = (await tester.runAsync(() => AnatomyFigure.load(model, front: false)))!;
        final images = (await tester.runAsync(() async {
          final painted = await figure.paint({'gluteus_maximus': overlay});
          expect(await figure.paint({'gluteus_maximus': overlay}), painted);
          expect(await figure.paint(const {}), figure.plain);
          return [
            for (final image in [figure.plain, painted]) (await image.toByteData())!.buffer.asUint8List(),
          ];
        }))!;
        var coloured = 0;
        var stray = 0; // a corner where three areas meet in one pixel
        for (var y = 0; y < figure.height; y++) {
          for (var x = 0; x < figure.width; x++) {
            final i = (y * figure.width + x) * 4;
            final changed = [for (var c = 0; c < 3; c++) (images[1][i + c] - images[0][i + c]).abs()].reduce(math.max);
            expect(images[1][i + 3], images[0][i + 3]);
            if (changed < 12) continue;
            coloured++;
            // The soft border may reach into the neighbouring muscle.
            final around = {
              for (var dy = -2; dy <= 2; dy++)
                for (var dx = -2; dx <= 2; dx++)
                  figure.muscleAt((x + dx + 0.5) / figure.width, (y + dy + 0.5) / figure.height, reach: 0),
            };
            if (!around.contains('gluteus_maximus')) stray++;
          }
        }
        expect(stray, lessThan(20), reason: '$model: other places changed their colour');
        // They are visible although shorts cover them.
        expect(coloured / (figure.width * figure.height), inInclusiveRange(0.02, 0.09));
      }
    });

    testWidgets('keeps the selected muscle and darkens everything else, as in 3D', (tester) async {
      final figure = (await tester.runAsync(() => AnatomyFigure.load('male', front: true)))!;
      final colours = {
        'quadriceps': palettes[Brightness.dark]!.overlayColorForScore(0.6)!,
        'chest_mid': palettes[Brightness.dark]!.overlayColorForScore(1)!,
      };
      final (before, after) = (await tester.runAsync(() async {
        Future<Uint8List> bytes(ui.Image image) async => (await image.toByteData())!.buffer.asUint8List();
        final selected = await figure.paint(colours, selected: 'quadriceps');
        expect(await figure.paint(colours, selected: 'quadriceps'), selected);
        expect(await figure.paint(colours), isNot(selected));
        return (await bytes(await figure.paint(colours)), await bytes(selected));
      }))!;
      final places = <String, List<int>>{};
      for (var y = 0; y < figure.height; y += 3) {
        for (var x = 0; x < figure.width; x += 3) {
          final i = (y * figure.width + x) * 4;
          if (before[i + 3] < 255) continue;
          final here = figure.muscleAt((x + 0.5) / figure.width, (y + 0.5) / figure.height, reach: 0) ?? 'body';
          final sums = places[here] ??= [0, 0];
          sums[0] += before[i] + before[i + 1] + before[i + 2];
          sums[1] += after[i] + after[i + 1] + after[i + 2];
        }
      }
      double left(String place) => places[place]![1] / places[place]![0];
      expect(left('quadriceps'), closeTo(1, 0.03));
      for (final other in ['chest_mid', 'biceps', 'body']) {
        expect(left(other), inInclusiveRange(0.4, 0.8), reason: other);
      }
    });

    testWidgets('lists a muscle on the side where it is mainly seen', (tester) async {
      for (final model in ['male', 'female']) {
        await tester.runAsync(() => AnatomyFigure.loadBoth(model));
        bool isOn(String muscle, {required bool front}) => AnatomyFigure.isMainlySeenFrom(muscle, model, front: front);
        for (final muscle in ['chest_mid', 'rectus_abdominis', 'quadriceps', 'biceps']) {
          expect(isOn(muscle, front: true), isTrue, reason: '$model $muscle');
          expect(isOn(muscle, front: false), isFalse, reason: '$model $muscle');
        }
        for (final muscle in ['gluteus_maximus', 'hamstrings', 'lats', 'lower_back']) {
          expect(isOn(muscle, front: true), isFalse, reason: '$model $muscle');
          expect(isOn(muscle, front: false), isTrue, reason: '$model $muscle');
        }
        for (final spec in AnatomyCatalog.subMuscles) {
          expect(isOn(spec.subKey, front: true) || isOn(spec.subKey, front: false), isTrue, reason: spec.subKey);
        }
      }
    });
  });

  group('Strength of the muscles', () {
    test('every muscle has the colour of what was done for it', () {
      const bench = AnatomyExerciseInput(
        exerciseId: 'bench',
        exerciseName: 'Barbell Bench Press',
        equipment: EquipmentType.barbell,
        primaryMuscleSlug: 'chest',
        secondaryMuscleSlugs: ['triceps', 'shoulders'],
        completedSets: 4,
        totalVolumeGramReps: 3200000,
      );
      const curl = AnatomyExerciseInput(
        exerciseId: 'curl',
        exerciseName: 'Barbell Curl',
        equipment: EquipmentType.barbell,
        primaryMuscleSlug: 'biceps',
        completedSets: 2,
        totalVolumeGramReps: 500000,
      );
      final both = AnatomyHighlight.resolve(profile: AnatomyCatalog.buildWorkoutProfile(const [bench, curl]));
      final alone = AnatomyHighlight.resolve(profile: AnatomyCatalog.buildWorkoutProfile(const [bench]));
      for (final palette in palettes.values) {
        for (final group in ['chest', 'triceps', 'shoulders', 'biceps']) {
          final colours = {for (final s in AnatomyCatalog.subMusclesForParent(group)) both.subColor(s.subKey, palette)};
          expect(colours, contains(both.groupColor(group, palette)));
        }
        expect(both.groupColor('calves', palette), isNull);
        expect(both.subColor('soleus', palette), isNull);
        // Other training never changes the colour of a muscle.
        expect(both.subColor('chest_mid', palette), alone.subColor('chest_mid', palette));
      }
      expect(both.subScores['chest_upper']!, lessThan(both.subScores['chest_mid']!));
    });

    test('the steps have different colours that get stronger', () {
      for (final palette in palettes.values) {
        final steps = [
          for (final step in AnatomyActivationTier.values.skip(1)) palette.overlayColorForScore(step.typicalScore)!,
        ];
        for (var i = 1; i < steps.length; i++) {
          expect(steps[i].a, greaterThan(steps[i - 1].a));
          expect(steps[i].computeLuminance(), lessThan(steps[i - 1].computeLuminance()));
        }
      }
    });

    test('without details the main and supporting groups are coloured evenly', () {
      final highlight = AnatomyHighlight.resolve(
        primaryMuscleSlug: 'back',
        secondaryMuscleSlugs: const ['biceps', 'Lats'],
      );
      final palette = palettes[Brightness.dark]!;
      for (final s in AnatomyCatalog.subMusclesForParent('back')) {
        expect(highlight.subColor(s.subKey, palette), palette.overlayColorForScore(AnatomyCatalog.previewScore));
      }
      expect(highlight.subColor('biceps', palette), palette.overlayColorForScore(AnatomyHighlight.supportingScore));
      expect(highlight.subScores.keys, isNot(contains('triceps')));
    });
  });

  for (final name in ['male', 'female']) {
    group('The $name 3D model', () {
      test('has every muscle on both sides, and a colour for every part', () {
        final model = _readModel('assets/anatomy/$name.glb');
        final nodes = {for (final n in model['nodes'] as List<dynamic>) (n as Map<String, dynamic>)['name'] as String};
        for (final spec in AnatomyCatalog.subMuscles) {
          final region = 'region-${spec.subKey.replaceAll('_', '-')}';
          expect(nodes, containsAll(['$region-left', '$region-right']));
        }
        final used = {
          for (final m in model['materials'] as List<dynamic>) (m as Map<String, dynamic>)['name'] as String,
        };
        final colours = AnatomyTint.bodyMaterials(colorOf: (_) => null);
        expect(colours.keys, containsAll(used));
        expect(used, containsAll(['body_mat_base', 'cloth_mat_base']));
        // Everything but the chosen muscle steps back, hair and eyes as well.
        final selected = AnatomyTint.bodyMaterials(colorOf: (_) => null, selectedSubKey: 'biceps');
        for (final material in used) {
          if (material.endsWith('_mat_biceps')) continue;
          expect(selected[material]![0], lessThan(colours[material]![0] / 2), reason: material);
        }
      });

      test('finds the muscle that was tapped', () {
        final file = File('assets/anatomy/${name}_touch.bin');
        final touch = AnatomyTouchModel.parse(ByteData.sublistView(file.readAsBytesSync()));
        expect(touch.muscles, {for (final s in AnatomyCatalog.subMuscles) s.subKey});

        // Points and answers come from a separate renderer with the full model.
        final fixture =
            jsonDecode(File('test/fixtures/anatomy_tap_cases.json').readAsStringSync()) as Map<String, dynamic>;
        final model = (fixture['models'] as Map<String, dynamic>)[name] as Map<String, dynamic>;
        final wrong = <String>[];
        final cases = model['cases'] as List<dynamic>;
        for (final c in cases.cast<Map<String, dynamic>>()) {
          final found = touch.muscleAt(
            AnatomyTap(
              x: (c['x'] as num).toDouble(),
              y: (c['y'] as num).toDouble(),
              width: (c['width'] as num).toDouble(),
              height: (c['height'] as num).toDouble(),
              touchRadius: 12,
              yaw: (c['yaw'] as num).toDouble(),
              pitch: (c['pitch'] as num).toDouble(),
              distance: (model['distance'] as num) / (c['zoom'] as num),
              focus: [for (final v in c['focus'] as List<dynamic>) (v as num).toDouble()],
              fovY: (fixture['fovY'] as num).toDouble(),
            ),
          );
          if (found != c['muscle']) wrong.add('$found instead of $c');
        }
        expect(cases.length, greaterThan(200));
        expect(wrong, isEmpty);
      });
    });
  }
}
