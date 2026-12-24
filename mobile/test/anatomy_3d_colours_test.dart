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

double _toSrgb(double c) => c <= 0.0031308
    ? c * 12.92
    : 1.055 * math.pow(math.min(c, 1.0), 1 / 2.4) - 0.055;

/// What the 3D engine shows for a material where the plain body has [grey].
List<double> _onBody(Float64List material, double grey) {
  final x = AnatomyTint.toLinear(grey);
  return [
    for (var i = 0; i < 3; i++)
      _toSrgb(material[i] / AnatomyTint.textureRange * x + material[i + 3]),
  ];
}

/// How different two colours look (CIELAB distance): about 2 is just visible side
/// by side, black and white are 100 apart.
double _visibleDifference(List<double> a, List<double> b) {
  List<double> lab(List<double> c) {
    final l = [for (final v in c) AnatomyTint.toLinear(v)];
    double f(double t) =>
        t > 0.008856 ? math.pow(t, 1 / 3).toDouble() : 7.787 * t + 16 / 116;
    final x = f((0.4124 * l[0] + 0.3576 * l[1] + 0.1805 * l[2]) / 0.9505);
    final y = f(0.2126 * l[0] + 0.7152 * l[1] + 0.0722 * l[2]);
    final z = f((0.0193 * l[0] + 0.1192 * l[1] + 0.9505 * l[2]) / 1.089);
    return [116 * y - 16, 500 * (x - y), 200 * (y - z)];
  }

  final p = lab(a);
  final q = lab(b);
  return math.sqrt(
    math.pow(p[0] - q[0], 2) +
        math.pow(p[1] - q[1], 2) +
        math.pow(p[2] - q[2], 2),
  );
}

Map<String, dynamic> _readModel(String name) {
  final bytes = File('assets/anatomy/$name.glb').readAsBytesSync();
  final length = ByteData.sublistView(bytes).getUint32(12, Endian.little);
  return jsonDecode(utf8.decode(bytes.sublist(20, 20 + length)))
      as Map<String, dynamic>;
}

void main() {
  final palettes = {
    for (final b in Brightness.values)
      b: AnatomyThemePalette.fromColorScheme(
        b == Brightness.dark
            ? const ColorScheme.dark()
            : const ColorScheme.light(),
      ),
  };

  group('Colours of the 3D body', () {
    testWidgets('are the colours that the 2D map paints', (tester) async {
      Future<Uint8List> bytes(ui.Image image) async {
        final data = await tester.runAsync(
          () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
        );
        return data!.buffer.asUint8List();
      }

      for (final model in ['male', 'female']) {
        final figure = (await tester.runAsync(
          () => AnatomyFigure.load(model, front: true),
        ))!;
        final plain = await bytes(figure.plain);
        for (final palette in palettes.values) {
          for (final (group, muscle, score) in const [
            ('chest', 'chest_mid', 1.0),
            ('quadriceps', 'quadriceps', 0.6),
            ('biceps', 'biceps', 0.35),
            ('calves', 'gastrocnemius', 0.1),
          ]) {
            final highlight = AnatomyHighlight.resolve(
              muscleIntensity: {group: score},
            );
            final colour = highlight.subColor(muscle, palette)!;
            final painted = await bytes(
              (await tester.runAsync(() => figure.paint({muscle: colour})))!,
            );
            final material = AnatomyTint.bodyMaterials(
              colorOf: (k) => highlight.subColor(k, palette),
            )['muscle_mat_$muscle']!;

            final differences = <double>[];
            for (var i = 0; i < plain.length; i += 4) {
              final grey = plain[i] / 255;
              final changed = [
                for (var c = 0; c < 3; c++)
                  (painted[i + c] - plain[i + c]).abs(),
              ].reduce(math.max);
              // Not the fabric, which only lets the colour shine through.
              if (plain[i + 3] < 255 || changed < 25 || grey < 0.35) continue;
              differences.add(
                _visibleDifference([
                  for (var c = 0; c < 3; c++) painted[i + c] / 255,
                ], _onBody(material, grey)),
              );
            }
            differences.sort();
            expect(
              differences.length,
              greaterThan(500),
              reason: '$model $group',
            );
            expect(
              differences[differences.length ~/ 2],
              lessThan(6),
              reason: '$model $group: typical difference between 2D and 3D',
            );
          }
        }
      }
    });

    test('match the 2D mix on dark and bright fibres in both themes', () {
      final differences = <double>[];
      for (final palette in palettes.values) {
        for (final score in [0.1, 0.3, 0.45, 0.6, 0.8, 1.0]) {
          final overlay = palette.overlayColorForScore(score)!;
          final material = AnatomyTint.bodyMaterials(
            colorOf: (_) => overlay,
          )['muscle_mat_lats']!;
          for (var grey = 0.40; grey <= 0.80; grey += 0.05) {
            final difference = _visibleDifference(
              AnatomyTint.onGrey(overlay, grey),
              _onBody(material, grey),
            );
            differences.add(difference);
            expect(
              difference,
              lessThan(12),
              reason: 'score $score on grey ${grey.toStringAsFixed(2)}',
            );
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
      final selected = AnatomyTint.bodyMaterials(
        colorOf: colorOf,
        selectedSubKey: 'biceps',
      );
      expect(selected['muscle_mat_biceps'], normal['muscle_mat_biceps']);
      expect(
        selected['body_mat_base']![0],
        lessThan(normal['body_mat_base']![0] / 2),
      );
      // A muscle without training can be found as well: it stays white.
      final untrained = AnatomyTint.bodyMaterials(
        colorOf: colorOf,
        selectedSubKey: 'lats',
      );
      expect(
        untrained['muscle_mat_lats']![0],
        greaterThanOrEqualTo(normal['muscle_mat_lats']![0]),
      );
      expect(
        untrained['muscle_mat_biceps']![0],
        lessThan(normal['muscle_mat_biceps']![0]),
      );
    });
  });

  group('The 2D map', () {
    testWidgets('shows every muscle of the 3D body, and knows it when tapped', (
      tester,
    ) async {
      for (final model in ['male', 'female']) {
        final seen = <String>{};
        for (final front in [true, false]) {
          final figure = (await tester.runAsync(
            () => AnatomyFigure.load(model, front: front),
          ))!;
          seen.addAll(figure.visibleMuscles);

          // Corners are background, and a finger just beside the arm still finds it.
          expect(figure.muscleAt(0.01, 0.01), isNull);
          expect(figure.muscleAt(0.5, 0.05), isNull, reason: 'the head');
          final row = [
            for (var x = 0; x < figure.width; x++)
              figure.muscleAt(x / figure.width, 0.27, reach: 0),
          ];
          final edge = row.indexWhere((m) => m != null);
          expect(
            figure.muscleAt((edge - 3) / figure.width, 0.27),
            row[edge],
          );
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
        final figure = (await tester.runAsync(
          () => AnatomyFigure.load(model, front: false),
        ))!;
        final images = (await tester.runAsync(() async {
          final painted = await figure.paint({'gluteus_maximus': overlay});
          expect(await figure.paint({'gluteus_maximus': overlay}), painted);
          expect(await figure.paint(const {}), figure.plain);
          return [
            for (final image in [figure.plain, painted])
              (await image.toByteData())!.buffer.asUint8List(),
          ];
        }))!;
        var coloured = 0;
        for (var y = 0; y < figure.height; y++) {
          for (var x = 0; x < figure.width; x++) {
            final i = (y * figure.width + x) * 4;
            final changed = [
              for (var c = 0; c < 3; c++)
                (images[1][i + c] - images[0][i + c]).abs(),
            ].reduce(math.max);
            expect(images[1][i + 3], images[0][i + 3]);
            if (changed < 12) continue;
            coloured++;
            // The soft border may reach into the neighbouring muscle.
            final around = {
              for (var dy = -2; dy <= 2; dy++)
                for (var dx = -2; dx <= 2; dx++)
                  figure.muscleAt(
                    (x + dx + 0.5) / figure.width,
                    (y + dy + 0.5) / figure.height,
                    reach: 0,
                  ),
            };
            if (!around.contains('gluteus_maximus')) {
              fail('$model: $around at $x, $y changed its colour');
            }
          }
        }
        // They are visible although shorts cover them.
        expect(
          coloured / (figure.width * figure.height),
          inInclusiveRange(0.02, 0.09),
        );
      }
    });
  });

  group('Strength of the muscles', () {
    test('the hardest working part has the colour of the group in the map', () {
      final profile = AnatomyCatalog.buildWorkoutProfile(const [
        AnatomyExerciseInput(
          exerciseId: 'bench',
          exerciseName: 'Barbell Bench Press',
          equipment: EquipmentType.barbell,
          primaryMuscleSlug: 'chest',
          secondaryMuscleSlugs: ['triceps', 'shoulders'],
          completedSets: 4,
          totalVolumeGramReps: 3200000,
        ),
        AnatomyExerciseInput(
          exerciseId: 'curl',
          exerciseName: 'Barbell Curl',
          equipment: EquipmentType.barbell,
          primaryMuscleSlug: 'biceps',
          completedSets: 2,
          totalVolumeGramReps: 500000,
        ),
      ]);
      final highlight = AnatomyHighlight.resolve(profile: profile);
      for (final palette in palettes.values) {
        for (final group in ['chest', 'triceps', 'shoulders', 'biceps']) {
          final colours = {
            for (final s in AnatomyCatalog.subMusclesForParent(group))
              highlight.subColor(s.subKey, palette),
          };
          expect(colours, contains(highlight.groupColor(group, palette)));
        }
        expect(highlight.groupColor('calves', palette), isNull);
        expect(highlight.subColor('soleus', palette), isNull);
      }
      expect(
        highlight.subScores['chest_upper']!,
        lessThan(highlight.subScores['chest_mid']!),
      );
    });

    test('an exercise colours its main and supporting groups evenly', () {
      final highlight = AnatomyHighlight.resolve(
        primaryMuscleSlug: 'back',
        secondaryMuscleSlugs: const ['biceps', 'Lats'],
      );
      final palette = palettes[Brightness.dark]!;
      for (final s in AnatomyCatalog.subMusclesForParent('back')) {
        expect(
          highlight.subColor(s.subKey, palette),
          palette.overlayColorForScore(1.0),
        );
      }
      expect(
        highlight.subColor('biceps', palette),
        palette.overlayColorForScore(0.45, isSecondary: true),
      );
      expect(highlight.subScores.keys, isNot(contains('triceps')));
    });
  });

  for (final name in ['male', 'female']) {
    group('The $name 3D model', () {
      test('has every muscle on both sides, and a colour for every part', () {
        final model = _readModel(name);
        final nodes = {
          for (final n in model['nodes'] as List<dynamic>)
            (n as Map<String, dynamic>)['name'] as String,
        };
        for (final spec in AnatomyCatalog.subMuscles) {
          final region = 'region-${spec.subKey.replaceAll('_', '-')}';
          expect(nodes, containsAll(['$region-left', '$region-right']));
        }
        final used = {
          for (final m in model['materials'] as List<dynamic>)
            (m as Map<String, dynamic>)['name'] as String,
        };
        final colours = AnatomyTint.bodyMaterials(colorOf: (_) => null);
        expect(colours.keys, containsAll(used));
        expect(used, containsAll(['body_mat_base', 'cloth_mat_base']));
        // Everything but the chosen muscle steps back, hair and eyes as well.
        final selected = AnatomyTint.bodyMaterials(
          colorOf: (_) => null,
          selectedSubKey: 'biceps',
        );
        for (final material in used) {
          if (material.endsWith('_mat_biceps')) continue;
          expect(
            selected[material]![0],
            lessThan(colours[material]![0] / 2),
            reason: material,
          );
        }
      });

      test('finds the muscle that was tapped', () {
        final file = File('assets/anatomy/${name}_touch.bin');
        final touch = AnatomyTouchModel.parse(
          ByteData.sublistView(file.readAsBytesSync()),
        );
        expect(touch.muscles, {
          for (final s in AnatomyCatalog.subMuscles) s.subKey,
        });

        // Points and answers come from a separate renderer with the full model.
        final fixture = jsonDecode(
          File('test/fixtures/anatomy_tap_cases.json').readAsStringSync(),
        ) as Map<String, dynamic>;
        final model =
            (fixture['models'] as Map<String, dynamic>)[name]
                as Map<String, dynamic>;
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
              focus: [
                for (final v in c['focus'] as List<dynamic>)
                  (v as num).toDouble(),
              ],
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
