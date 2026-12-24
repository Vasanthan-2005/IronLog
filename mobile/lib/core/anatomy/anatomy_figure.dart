import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:ironlog/core/anatomy/anatomy_catalog.dart';
import 'package:ironlog/core/anatomy/anatomy_tint.dart';

/// One picture of the 2D body map together with the muscles that are seen on it.
///
/// The muscle map has the size of the picture. Every pixel holds the muscle that
/// lies there, a second muscle that shares the pixel, and the share of that second
/// one, which keeps the borders smooth. It has the same muscles as the 3D body, so
/// colours and taps mean the same in both views.
class AnatomyFigure {
  AnatomyFigure._({
    required this.plain,
    required this.width,
    required this.height,
    required this._pixels,
    required this._map,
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

  /// Added to the number where clothing covers the muscle.
  static const int _fabric = 32;

  static const int _keepColoured = 4;

  static final Map<String, Future<AnatomyFigure?>> _loading = {};
  static final Map<String, AnatomyFigure> _ready = {};

  /// The picture as it is when nothing is trained.
  final ui.Image plain;
  final int width;
  final int height;

  final Uint8List _pixels; // red, green, blue, opacity
  final Uint8List _map; // muscle, second muscle, share of the second, unused
  final Map<String, ui.Image> _coloured = {};

  static String _name(String bodyModel, bool front) =>
      'body_${front ? 'front' : 'back'}${bodyModel == 'female' ? '_female' : ''}';

  /// The figure if it has been loaded before.
  static AnatomyFigure? peek(String bodyModel, {required bool front}) =>
      _ready[_name(bodyModel, front)];

  /// Null when the pictures cannot be read; a later call tries again.
  static Future<AnatomyFigure?> load(String bodyModel, {required bool front}) {
    final name = _name(bodyModel, front);
    return _loading.putIfAbsent(name, () async {
      try {
        final picture = await _decode('assets/anatomy/$name.png');
        final map = await _decode('assets/anatomy/${name}_map.png');
        if (picture.width != map.width || picture.height != map.height) {
          throw FormatException('The muscle map of $name has another size');
        }
        final figure = AnatomyFigure._(
          plain: picture,
          width: picture.width,
          height: picture.height,
          pixels: await _bytes(picture),
          map: await _bytes(map),
        );
        map.dispose();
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
    final data = await image.toByteData(
      format: ui.ImageByteFormat.rawStraightRgba,
    );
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

  /// All muscles that can be seen in this picture.
  Set<String> get visibleMuscles => {
    for (var i = 0; i < _map.length; i += 4)
      if (_map[i] % _fabric > 0) muscles[_map[i] % _fabric - 1],
  };

  static String _key(Map<String, ui.Color> colours) => [
    for (final muscle in muscles) colours[muscle]?.toARGB32() ?? 0,
  ].join(',');

  /// The coloured picture if it has been painted before.
  ui.Image? painted(Map<String, ui.Color> colours) =>
      colours.isEmpty ? plain : _coloured[_key(colours)];

  /// Paints the muscles of [colours] (key of the muscle -> translucent colour)
  /// with the same colour rule as the 3D body.
  Future<ui.Image> paint(Map<String, ui.Color> colours) async {
    final ready = painted(colours);
    if (ready != null) return ready;
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      _mix(colours),
      width,
      height,
      ui.PixelFormat.rgba8888,
      done.complete,
    );
    final image = await done.future;
    if (_coloured.length >= _keepColoured) {
      _coloured.remove(_coloured.keys.first);
    }
    return _coloured[_key(colours)] = image;
  }

  Uint8List _mix(Map<String, ui.Color> colours) {
    // What every brightness of the picture becomes, per muscle.
    final tables = List<Uint8List?>.filled(_fabric * 2, null);
    for (var i = 0; i < muscles.length; i++) {
      final colour = colours[muscles[i]];
      if (colour == null) continue;
      final group = AnatomyCatalog.subMuscleByKey[muscles[i]]!.parentSlug;
      for (final fabric in [false, true]) {
        final table = Uint8List(256 * 3);
        for (var grey = 0; grey < 256; grey++) {
          final c = AnatomyTint.onPicture(
            colour,
            grey / 255,
            group: group,
            fabric: fabric,
          );
          for (var k = 0; k < 3; k++) {
            table[grey * 3 + k] = (c[k] * 255).round();
          }
        }
        tables[i + 1 + (fabric ? _fabric : 0)] = table;
      }
    }

    final out = Uint8List(_pixels.length);
    for (var i = 0; i < _pixels.length; i += 4) {
      final opacity = _pixels[i + 3];
      if (opacity == 0) continue;
      final share = _map[i + 2];
      final first = tables[_map[i]];
      final second = share == 0 ? null : tables[_map[i + 1]];
      // The body is grey or a warm white whose red has the full brightness.
      final grey = _pixels[i] * 3;
      for (var k = 0; k < 3; k++) {
        final own = _pixels[i + k];
        var value = first == null ? own : first[grey + k];
        if (share > 0) {
          final other = second == null ? own : second[grey + k];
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
