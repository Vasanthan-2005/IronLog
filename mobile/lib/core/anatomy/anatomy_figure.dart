import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

/// The flat drawing of one side of the body: its outline and the shape of every muscle.
///
/// It has the same muscles as the 3D body, from which `tools/exercise3d/body/figures2d.py`
/// traced it, so colors and taps mean the same in both views.
class AnatomyFigure {
  AnatomyFigure._(this.body, this.hair, this.muscles, this._outlines);

  /// The space in which the shapes are drawn.
  static const Size size = Size(1080, 2040);
  static const double _middle = 540;
  static const String _asset = 'assets/anatomy/figures.json';

  final Path body;
  final Path hair;

  /// The shapes of a muscle; a large one has several.
  final Map<String, List<Path>> muscles;

  /// The points on the edges of the right half, measured from the middle of the body.
  final Map<String, List<List<int>>> _outlines;

  static Map<String, AnatomyFigure> _ready = const {};
  static Future<void>? _loading;

  static String _name(String bodyModel, bool front) =>
      '${bodyModel == 'female' ? 'female' : 'male'}_${front ? 'front' : 'back'}';

  /// The figure if [load] is done.
  static AnatomyFigure? peek(String bodyModel, {required bool front}) => _ready[_name(bodyModel, front)];

  /// Reads all four figures, once. After a failure the next call tries again.
  static Future<void> load() => _loading ??= () async {
    try {
      final bytes = Uint8List.sublistView(await rootBundle.load(_asset));
      final json = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      _ready = {
        for (final MapEntry(:key, :value) in (json['figures'] as Map<String, dynamic>).entries)
          key: AnatomyFigure._fromJson(value as Map<String, dynamic>),
      };
    } catch (error, stack) {
      _loading = null;
      FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack, library: 'anatomy'));
    }
  }();

  factory AnatomyFigure._fromJson(Map<String, dynamic> json) {
    List<List<int>> outlines(Object? value) => [
      for (final o in value! as List<dynamic>) (o as List<dynamic>).cast<int>(),
    ];
    Path joined(Object? value) {
      final path = Path();
      for (final outline in outlines(value)) {
        path.addPath(_smooth(outline), Offset.zero);
      }
      return path;
    }

    final muscles = {
      for (final MapEntry(:key, :value) in (json['muscles'] as Map<String, dynamic>).entries) key: outlines(value),
    };
    return AnatomyFigure._(joined(json['body']), joined(json['hair']), {
      for (final MapEntry(:key, :value) in muscles.entries)
        key: [
          for (final outline in value) ...[
            _smooth(outline, middle: _middle),
            _smooth(outline, middle: _middle, mirrored: true),
          ],
        ],
    }, muscles);
  }

  /// A closed curve along the points `x, y, x, y, …`.
  static Path _smooth(List<int> points, {double middle = 0, bool mirrored = false}) {
    final n = points.length ~/ 2;
    Offset at(int i) {
      final k = i % n * 2;
      return Offset(middle + (mirrored ? -points[k] : points[k]), points[k + 1].toDouble());
    }

    final path = Path();
    final start = (at(0) + at(1)) / 2;
    path.moveTo(start.dx, start.dy);
    for (var i = 1; i <= n; i++) {
      final corner = at(i);
      final end = (corner + at(i + 1)) / 2;
      path.quadraticBezierTo(corner.dx, corner.dy, end.dx, end.dy);
    }
    return path..close();
  }

  /// Whether the muscle belongs to this side: some are seen from the other one as a thin edge only.
  static bool isMainlySeenFrom(String muscle, String bodyModel, {required bool front}) {
    double area({required bool front}) => peek(bodyModel, front: front)?._areaOf(muscle) ?? 0;
    return area(front: front) > 0.4 * area(front: !front);
  }

  double _areaOf(String muscle) {
    var area = 0.0;
    for (final outline in _outlines[muscle] ?? const <List<int>>[]) {
      var twice = 0;
      for (var i = 0, last = outline.length - 2; i < outline.length; last = i, i += 2) {
        twice += outline[last] * outline[i + 1] - outline[i] * outline[last + 1];
      }
      area += twice.abs() / 2;
    }
    return area;
  }

  /// The muscle at a place of the drawing, or null for the head, the hands, the feet and the
  /// background. [reach] is how far beside a muscle a finger still finds it.
  String? muscleAt(Offset place, {double reach = 44}) {
    for (final MapEntry(key: muscle, value: shapes) in muscles.entries) {
      if (shapes.any((shape) => shape.contains(place))) return muscle;
    }
    // Both halves are the same, so one is enough.
    final x = (place.dx - _middle).abs();
    String? nearest;
    var best = reach * reach;
    for (final MapEntry(key: muscle, value: outlines) in _outlines.entries) {
      for (final outline in outlines) {
        for (var i = 0; i < outline.length; i += 2) {
          final distance = math.pow(outline[i] - x, 2) + math.pow(outline[i + 1] - place.dy, 2).toDouble();
          if (distance < best) {
            best = distance.toDouble();
            nearest = muscle;
          }
        }
      }
    }
    return nearest;
  }
}
