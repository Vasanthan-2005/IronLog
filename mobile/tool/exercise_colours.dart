// Writes the colours of all exercise demonstrations for the picture renderer.
// flutter test tool/exercise_colours.dart   ->   build/exercise_colours.json
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/anatomy/anatomy_theme_palette.dart';
import 'package:ironlog/core/anatomy/anatomy_tint.dart';
import 'package:ironlog/core/exercise3d/exercise_motion_catalog.dart';
import 'package:ironlog/core/exercise3d/motion_muscles.dart';

void main() {
  test('export the colours of the exercise pictures', () {
    final catalog = ExerciseMotionCatalog.fromJson(
      jsonDecode(File('assets/exercise3d/motions.json').readAsStringSync()) as Map<String, dynamic>,
    );
    final palette = AnatomyThemePalette.fromColorScheme(const ColorScheme.dark());
    final out = <String, Object>{};
    for (final motion in catalog.motions.values) {
      final highlight = MotionMuscles.of(motion).highlight;
      out[motion.key] = {
        for (final e in AnatomyTint.bodyMaterials(
          colorOf: (subKey) => highlight.subColor(subKey, palette),
        ).entries)
          e.key: [for (final v in e.value) double.parse(v.toStringAsFixed(5))],
      };
    }
    File('build/exercise_colours.json')
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(jsonEncode(out));
  });
}
