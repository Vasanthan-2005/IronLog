import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Color;

import 'package:ironlog/core/anatomy/anatomy_catalog.dart';

/// How a highlight colour is mixed with the grey anatomy underneath.
///
/// A highlight consists of three layers over the grey: the hue, a fill and a
/// glaze. The 2D map mixes them for every pixel ([onPicture]). The 3D body has to
/// look the same, so [bodyMaterials] turns that mix into the two numbers per
/// colour channel that the 3D engine needs: a factor for the lit surface and a
/// constant glow.
abstract final class AnatomyTint {
  /// The surface texture stores brightness divided by this number, so that the
  /// white tendons keep their detail.
  static const double textureRange = 1.6;

  /// Colour of the body where nothing is trained: a natural, slightly warm white.
  static const List<double> naturalWhite = [1.0, 0.985, 0.962];

  /// Brightness of everything else while one muscle is selected.
  static const double _unselectedShade = 0.42;
  static const double _selectedShade = 1.1;

  /// Muscles that lie completely under clothing colour the fabric fully. The
  /// others only shine through, because most of the muscle is visible below it.
  static const Set<String> _coveredGroups = {'glutes', 'chest'};
  static const double _shineThrough = 0.4;

  static const List<String> _ownColours = ['prop_hair', 'prop_eyes', 'prop_shoes'];

  /// Opacity of the three layers that make up a highlight.
  static ({double hue, double fill, double glaze}) layers(Color overlay) {
    return (
      hue: (overlay.a * 1.42 + 0.22).clamp(0.72, 1.0),
      fill: (overlay.a * 0.68 + 0.16).clamp(0.32, 0.72),
      glaze: (overlay.a * 0.54).clamp(0.20, 0.46),
    );
  }

  /// What a highlight makes of a spot of the brightness [grey] (0..1).
  static List<double> onGrey(Color overlay, double grey) {
    final c = [overlay.r, overlay.g, overlay.b];
    final alpha = layers(overlay);
    final hue = _withLuminosity(c, grey);
    return [
      for (var i = 0; i < 3; i++)
        () {
          var v = grey + (hue[i] - grey) * alpha.hue;
          v += (c[i] - v) * alpha.fill;
          final glaze = v <= 0.5 ? 2 * v * c[i] : 1 - 2 * (1 - v) * (1 - c[i]);
          return (v + (glaze - v) * alpha.glaze).clamp(0.0, 1.0);
        }(),
    ];
  }

  /// The same for one spot of the picture, with or without clothing above the
  /// muscle. [group] is the muscle group. The 3D body follows this rule too.
  static List<double> onPicture(
    Color overlay,
    double grey, {
    required String group,
    bool fabric = false,
  }) {
    final colour = onGrey(overlay, grey);
    if (!fabric || _coveredGroups.contains(group)) return colour;
    final own = toLinear(grey) * (1 - _shineThrough);
    return [for (final c in colour) toSrgb(own + toLinear(c) * _shineThrough)];
  }

  /// The colour as it appears on the body, for legends and dots.
  static Color swatch(Color overlay) {
    final c = onGrey(overlay, 0.57);
    return Color.from(alpha: 1, red: c[0], green: c[1], blue: c[2]);
  }

  /// Values for every material of the 3D body: linear red, green and blue factor,
  /// then linear red, green and blue glow.
  static Map<String, Float64List> bodyMaterials({
    required Color? Function(String subKey) colorOf,
    String? selectedSubKey,
  }) {
    final rest = selectedSubKey == null ? 1.0 : _unselectedShade;
    final out = <String, Float64List>{
      'body_mat_base': _plain(rest),
      'cloth_mat_base': _plain(rest),
      // Hair, eyes and shoes keep their own colours.
      for (final part in _ownColours) part: Float64List(6)..fillRange(0, 3, rest),
    };
    for (final spec in AnatomyCatalog.subMuscles) {
      final key = spec.subKey;
      final shade = selectedSubKey == key ? _selectedShade : rest;
      final overlay = colorOf(key);
      if (overlay == null) {
        out['muscle_mat_$key'] = _plain(shade);
        out['cloth_mat_$key'] = _plain(shade);
        continue;
      }
      // A trained muscle keeps its exact colour when it is selected.
      final colourShade = math.min(shade, 1.0);
      // Brightness between which most of the skin and of the fabric lies.
      out['muscle_mat_$key'] = _tinted(overlay, colourShade, 0.45, 0.65, 1.0);
      out['cloth_mat_$key'] = _tinted(
        overlay,
        colourShade,
        0.15,
        0.30,
        _coveredGroups.contains(spec.parentSlug) ? 1.0 : _shineThrough,
      );
    }
    return out;
  }

  static Float64List _plain(double shade) {
    final out = Float64List(6);
    for (var i = 0; i < 3; i++) {
      out[i] = naturalWhite[i] * textureRange * shade;
    }
    return out;
  }

  /// Fits factor and glow so that a dark and a bright spot of the surface get
  /// the same colour as in the 2D map.
  static Float64List _tinted(
    Color overlay,
    double shade,
    double dark,
    double bright,
    double amount,
  ) {
    final atDark = onGrey(overlay, dark);
    final atBright = onGrey(overlay, bright);
    final x0 = toLinear(dark);
    final x1 = toLinear(bright);
    final out = Float64List(6);
    for (var i = 0; i < 3; i++) {
      final y0 = toLinear(atDark[i]);
      final y1 = toLinear(atBright[i]);
      final factor = math.max(0.0, (y1 - y0) / (x1 - x0));
      final glow = math.max(0.0, y0 - factor * x0);
      out[i] = (1 - amount + factor * amount) * textureRange * shade;
      out[i + 3] = glow * amount * shade;
    }
    return out;
  }

  static double toLinear(double c) =>
      c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

  static double toSrgb(double c) => c <= 0.0031308
      ? c * 12.92
      : (1.055 * math.pow(c, 1 / 2.4) - 0.055).clamp(0.0, 1.0);

  static double _luminosity(List<double> c) =>
      0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2];

  /// The "color" blend mode: hue and saturation of [c] with another brightness.
  static List<double> _withLuminosity(List<double> c, double luminosity) {
    final shift = luminosity - _luminosity(c);
    final v = [for (final x in c) x + shift];
    final low = v.reduce(math.min);
    final high = v.reduce(math.max);
    if (low < 0) {
      for (var i = 0; i < 3; i++) {
        v[i] =
            luminosity + (v[i] - luminosity) * luminosity / (luminosity - low);
      }
    }
    if (high > 1) {
      for (var i = 0; i < 3; i++) {
        v[i] =
            luminosity +
            (v[i] - luminosity) * (1 - luminosity) / (high - luminosity);
      }
    }
    return v;
  }
}
