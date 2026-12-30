import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:ironlog/core/anatomy/anatomy_tint.dart';

/// One picture of the 2D body map together with the muscles that are seen on it.
///
/// The muscle map has the size of the picture. Every pixel holds the muscle that
/// lies there, a second muscle that shares the pixel, and the share of that second
/// one, which keeps the borders smooth. It has the same muscles as the 3D body, so
/// colours and taps mean the same in both views. The belly map says how strongly a
/// colour glows at a spot: fully in the middle of a muscle, less towards its edges
/// and tendons. All three are drawn from the 3D body, which has the same belly map.
class AnatomyFigure {
  AnatomyFigure._({
    required this.plain,
    required this.width,
    required this.height,
    required this._pixels,
    required this._map,
    required this._shade,
  });

  /// The numbers 1 to 26 of the muscle map.
  static const List<String> muscles = [
    'chest_upper',
    'chest_mid',
    'chest_lower',
    'anterior_deltoid',
    'lateral_deltoid',
    'posterior_deltoid',
    'rotator_cuff',
    'biceps',
    'brachialis',
    'triceps',
    'forearm_extensors',
    'forearm_flexors',
    'rectus_abdominis',
    'obliques',
    'traps_upper',
    'traps_mid_lower',
    'lats',
    'lower_back',
    'gluteus_maximus',
    'gluteus_medius',
    'quadriceps',
    'adductors',
    'hamstrings',
    'tibialis_anterior',
    'gastrocnemius',
    'soleus',
  ];

  /// The size of every picture.
  static const ui.Size size = ui.Size(540, 1020);

  /// Added to the number where clothing covers the muscle.
  static const int _fabric = 32;

  static const int _keepColoured = 6;

  static final Map<String, Future<AnatomyFigure?>> _loading = {};
  static final Map<String, AnatomyFigure> _ready = {};

  /// The picture as it is when nothing is trained.
  final ui.Image plain;
  final int width;
  final int height;

  final Uint8List _pixels; // red, green, blue, opacity
  final Uint8List _map; // muscle, second muscle, share of the second, unused
  final Uint8List _shade; // strength of the colour, four bytes per pixel
  final Map<String, ui.Image> _coloured = {};

  static String _name(String bodyModel, bool front) =>
      'body_${front ? 'front' : 'back'}${bodyModel == 'female' ? '_female' : ''}';

  /// The figure if it has been loaded before.
  static AnatomyFigure? peek(String bodyModel, {required bool front}) => _ready[_name(bodyModel, front)];

  /// Loads the front and the back, which [isMainlySeenFrom] compares.
  static Future<void> loadBoth(String bodyModel) => Future.wait([
    for (final front in const [true, false]) load(bodyModel, front: front),
  ]);

  /// Whether the muscle belongs to this side: some are seen from the other one as a thin edge only.
  static bool isMainlySeenFrom(String muscle, String bodyModel, {required bool front}) {
    int area({required bool front}) => peek(bodyModel, front: front)?._areas[muscle] ?? 0;
    return area(front: front) > 0.4 * area(front: !front);
  }

  /// Null when the pictures cannot be read; a later call tries again.
  static Future<AnatomyFigure?> load(String bodyModel, {required bool front}) {
    final name = _name(bodyModel, front);
    return _loading.putIfAbsent(name, () async {
      try {
        final picture = await _decode('assets/anatomy/$name.png');
        final map = await _decode('assets/anatomy/${name}_map.png');
        final shade = await _decode('assets/anatomy/${name}_shade.png');
        for (final other in [map, shade]) {
          if (picture.width != other.width || picture.height != other.height) {
            throw FormatException('A map of $name has another size');
          }
        }
        final figure = AnatomyFigure._(
          plain: picture,
          width: picture.width,
          height: picture.height,
          pixels: await _bytes(picture),
          map: await _bytes(map),
          shade: await _bytes(shade),
        );
        map.dispose();
        shade.dispose();
        return _ready[name] = figure;
      } catch (error) {
        debugPrint('Body map $name could not be loaded: $error');
        _loading.removeWhere((key, _) => key == name);
        return null;
      }
    });
  }

  static Future<ui.Image> _decode(String asset) async {
    final data = await rootBundle.load(asset);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  }

  static Future<Uint8List> _bytes(ui.Image image) async {
    final data = await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
    return data!.buffer.asUint8List();
  }

  /// The muscle at a place of the picture (0..1 from the top left), or null for
  /// the head, hands, feet, joints and the background. [reach] is how far around
  /// the finger a muscle still counts, as a part of the picture's height.
  String? muscleAt(double x, double y, {double reach = 0.02}) {
    final cx = (x * width).floor();
    final cy = (y * height).floor();
    int at(int px, int py) {
      if (px < 0 || py < 0 || px >= width || py >= height) return 0;
      return _map[(py * width + px) * 4] % _fabric;
    }

    final centre = at(cx, cy);
    if (centre > 0) return muscles[centre - 1];
    final radius = (reach * height).round();
    var best = 0;
    var nearest = radius * radius + 1;
    for (var dy = -radius; dy <= radius; dy++) {
      for (var dx = -radius; dx <= radius; dx++) {
        final distance = dx * dx + dy * dy;
        if (distance >= nearest) continue;
        final muscle = at(cx + dx, cy + dy);
        if (muscle > 0) {
          best = muscle;
          nearest = distance;
        }
      }
    }
    return best > 0 ? muscles[best - 1] : null;
  }

  /// How many pixels show each muscle.
  late final Map<String, int> _areas = () {
    final counts = List.filled(_fabric, 0);
    for (var i = 0; i < _map.length; i += 4) {
      counts[_map[i] % _fabric]++;
    }
    return {
      for (final (i, muscle) in muscles.indexed)
        if (counts[i + 1] > 0) muscle: counts[i + 1],
    };
  }();

  /// All muscles that can be seen in this picture.
  Set<String> get visibleMuscles => _areas.keys.toSet();

  static String _key(Map<String, ui.Color> colours, String? selected) =>
      [selected, for (final muscle in muscles) colours[muscle]?.toARGB32() ?? 0].join(',');

  /// The coloured picture if it has been painted before.
  ui.Image? painted(Map<String, ui.Color> colours, {String? selected}) =>
      colours.isEmpty && selected == null ? plain : _coloured[_key(colours, selected)];

  /// Paints the muscles of [colours] (key of the muscle -> translucent colour)
  /// with the same colour rule as the 3D body. As there, everything but the
  /// [selected] muscle gets darker.
  Future<ui.Image> paint(Map<String, ui.Color> colours, {String? selected}) async {
    final ready = painted(colours, selected: selected);
    if (ready != null) return ready;
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      // Half a million pixels, away from the thread that draws the screen.
      await compute(_mix, (pixels: _pixels, map: _map, shade: _shade, looks: _looksOf(colours, selected))),
      width,
      height,
      ui.PixelFormat.rgba8888,
      done.complete,
    );
    final image = await done.future;
    if (_coloured.length >= _keepColoured) {
      _coloured.remove(_coloured.keys.first);
    }
    return _coloured[_key(colours, selected)] = image;
  }

  /// Linear brightness of the 256 values of a picture.
  static final Float64List _linear = Float64List.fromList([
    for (var v = 0; v < 256; v++) AnatomyTint.toLinear(v / 255),
  ]);

  static const int _steps = 4095;

  /// The way back: value of the picture for a linear brightness in [_steps] steps.
  static final Uint8List _display = Uint8List.fromList([
    for (var i = 0; i <= _steps; i++) (AnatomyTint.toSrgb(i / _steps) * 255).round(),
  ]);

  /// What becomes of every number of the muscle map: a factor for the surface and a glow.
  /// Null leaves the picture as it is.
  static List<Float64List?> _looksOf(Map<String, ui.Color> colours, String? selected) {
    final materials = AnatomyTint.bodyMaterials(colorOf: (key) => colours[key], selectedSubKey: selected);
    final looks = List<Float64List?>.filled(_fabric * 2, null);
    for (var i = -1; i < muscles.length; i++) {
      // Number 0 is the body without a muscle: head, hands, feet and joints.
      final part = i < 0 ? 'base' : muscles[i];
      if (selected == null && colours[part] == null) continue;
      for (final (offset, prefix) in [(0, i < 0 ? 'body_mat_' : 'muscle_mat_'), (_fabric, 'cloth_mat_')]) {
        final look = Float64List.fromList(materials['$prefix$part']!);
        for (var k = 0; k < 3; k++) {
          // The picture already shows the natural white of the surface.
          look[k] /= AnatomyTint.textureRange * AnatomyTint.naturalWhite[k];
        }
        looks[i + 1 + offset] = look;
      }
    }
    return looks;
  }

  /// Does what the 3D engine does: surface times factor, plus the glow of the muscle.
  static Uint8List _mix(_Mix job) {
    final (:pixels, :map, :shade, :looks) = job;
    final out = Uint8List(pixels.length);
    for (var i = 0; i < pixels.length; i += 4) {
      final opacity = pixels[i + 3];
      if (opacity == 0) continue;
      final share = map[i + 2];
      final first = looks[map[i]];
      final second = share == 0 ? null : looks[map[i + 1]];
      final strength = _linear[shade[i]];
      for (var k = 0; k < 3; k++) {
        final own = pixels[i + k];
        var value = own;
        if (first != null) {
          final light = _linear[own] * first[k] + first[k + 3] * strength;
          value = light >= 1 ? 255 : _display[(light * _steps).round()];
        }
        if (share > 0) {
          var other = own;
          if (second != null) {
            final light = _linear[own] * second[k] + second[k + 3] * strength;
            other = light >= 1 ? 255 : _display[(light * _steps).round()];
          }
          value += ((other - value) * share / 255).round();
        }
        // The engine expects colours that are already multiplied by the opacity.
        out[i + k] = opacity == 255 ? value : (value * opacity + 127) ~/ 255;
      }
      out[i + 3] = opacity;
    }
    return out;
  }
}

typedef _Mix = ({Uint8List pixels, Uint8List map, Uint8List shade, List<Float64List?> looks});
