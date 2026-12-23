import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

/// A tap on the 3D view together with the camera at that moment.
@immutable
class AnatomyTap {
  const AnatomyTap({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.touchRadius,
    required this.yaw,
    required this.pitch,
    required this.distance,
    required this.focus,
    required this.fovY,
  });

  factory AnatomyTap.fromMap(Map<dynamic, dynamic> map) {
    double number(String key) => (map[key] as num).toDouble();
    return AnatomyTap(
      x: number('x'),
      y: number('y'),
      width: number('width'),
      height: number('height'),
      touchRadius: number('touchRadius'),
      yaw: number('yaw'),
      pitch: number('pitch'),
      distance: number('distance'),
      focus: [number('focusX'), number('focusY'), number('focusZ')],
      fovY: number('fovY'),
    );
  }

  /// Position in the view, from the top left, in the same unit as its size.
  final double x;
  final double y;
  final double width;
  final double height;

  /// How far around the finger a muscle still counts.
  final double touchRadius;

  /// Camera angles in degrees and its distance to the point it looks at.
  final double yaw;
  final double pitch;
  final double distance;
  final List<double> focus;

  /// Vertical opening angle of the camera in degrees.
  final double fovY;
}

/// A light copy of the 3D body that knows the muscle of every triangle. It finds
/// the muscle under the finger without asking the graphics driver.
class AnatomyTouchModel {
  AnatomyTouchModel._(
    this._names,
    this._positions,
    this._corners,
    this._regions,
  );

  static final Map<String, Future<AnatomyTouchModel?>> _loading = {};

  static Future<AnatomyTouchModel?> load(String bodyModel) {
    final name = bodyModel == 'female' ? 'female' : 'male';
    return _loading.putIfAbsent(name, () async {
      try {
        return AnatomyTouchModel.parse(
          await rootBundle.load('assets/anatomy/${name}_touch.bin'),
        );
      } catch (_) {
        _loading.removeWhere((key, _) => key == name);
        return null;
      }
    });
  }

  factory AnatomyTouchModel.parse(ByteData data) {
    if (data.getUint32(0) != 0x4941544D || // "IATM"
        data.getUint16(4, Endian.little) != 1) {
      throw const FormatException('Not an anatomy touch model');
    }
    final nameCount = data.getUint16(6, Endian.little);
    final pointCount = data.getUint32(8, Endian.little);
    final triangleCount = data.getUint32(12, Endian.little);
    final origin = [
      for (var i = 0; i < 3; i++) data.getFloat32(16 + i * 4, Endian.little),
    ];
    final scale = data.getFloat32(28, Endian.little);
    var at = 32;
    final names = <String>[];
    for (var i = 0; i < nameCount; i++) {
      final length = data.getUint8(at);
      names.add(
        ascii.decode(
          data.buffer.asUint8List(data.offsetInBytes + at + 1, length),
        ),
      );
      at += 1 + length;
    }
    final positions = Float64List(pointCount * 3);
    for (var i = 0; i < positions.length; i++, at += 2) {
      positions[i] = origin[i % 3] + data.getUint16(at, Endian.little) * scale;
    }
    final corners = Uint16List(triangleCount * 3);
    for (var i = 0; i < corners.length; i++, at += 2) {
      corners[i] = data.getUint16(at, Endian.little);
    }
    final regions = Uint8List.fromList(
      data.buffer.asUint8List(data.offsetInBytes + at, triangleCount),
    );
    return AnatomyTouchModel._(names, positions, corners, regions);
  }

  final List<String> _names;
  final Float64List _positions;
  final Uint16List _corners;
  final Uint8List _regions;

  Set<String> get muscles => {
    for (final r in _regions)
      if (r > 0) _names[r - 1],
  };

  /// The muscle under the finger, or null for the head, hands, feet and background.
  String? muscleAt(AnatomyTap tap) {
    final centre = _regionAt(tap, 0, 0);
    if (centre > 0) return _names[centre - 1];
    if (centre == 0) return null; // on the body, but not on a muscle
    // Just beside the body: take the closest muscle within the finger's width.
    for (final part in const [0.5, 1.0]) {
      for (var i = 0; i < 8; i++) {
        final angle = i * math.pi / 4;
        final region = _regionAt(
          tap,
          math.cos(angle) * tap.touchRadius * part,
          math.sin(angle) * tap.touchRadius * part,
        );
        if (region > 0) return _names[region - 1];
      }
    }
    return null;
  }

  /// Region of the closest surface seen at the tap plus an offset, or -1.
  int _regionAt(AnatomyTap tap, double dx, double dy) {
    final yaw = tap.yaw * math.pi / 180;
    final pitch = tap.pitch * math.pi / 180;
    final sy = math.sin(yaw), cy = math.cos(yaw);
    final sp = math.sin(pitch), cp = math.cos(pitch);
    // Towards the viewer, to the right and up, in the space of the model.
    final view = [sy * cp, sp, cy * cp];
    final right = [cy, 0.0, -sy];
    final up = [-sy * sp, cp, -cy * sp];
    final half = math.tan(tap.fovY * math.pi / 360);
    final u =
        (2 * (tap.x + dx) / tap.width - 1) * half * tap.width / tap.height;
    final v = (1 - 2 * (tap.y + dy) / tap.height) * half;

    final ox = tap.focus[0] + tap.distance * view[0];
    final oy = tap.focus[1] + tap.distance * view[1];
    final oz = tap.focus[2] + tap.distance * view[2];
    final rx = -view[0] + right[0] * u + up[0] * v;
    final ry = -view[1] + right[1] * u + up[1] * v;
    final rz = -view[2] + right[2] * u + up[2] * v;

    var best = double.infinity;
    var region = -1;
    final p = _positions;
    for (var t = 0; t < _regions.length; t++) {
      final a = _corners[t * 3] * 3;
      final b = _corners[t * 3 + 1] * 3;
      final c = _corners[t * 3 + 2] * 3;
      final ax = p[a], ay = p[a + 1], az = p[a + 2];
      final e1x = p[b] - ax, e1y = p[b + 1] - ay, e1z = p[b + 2] - az;
      final e2x = p[c] - ax, e2y = p[c + 1] - ay, e2z = p[c + 2] - az;
      final hx = ry * e2z - rz * e2y;
      final hy = rz * e2x - rx * e2z;
      final hz = rx * e2y - ry * e2x;
      final det = e1x * hx + e1y * hy + e1z * hz;
      if (det.abs() < 1e-14) continue;
      final inv = 1 / det;
      final sx = ox - ax, sy2 = oy - ay, sz = oz - az;
      final s = (sx * hx + sy2 * hy + sz * hz) * inv;
      if (s < 0 || s > 1) continue;
      final qx = sy2 * e1z - sz * e1y;
      final qy = sz * e1x - sx * e1z;
      final qz = sx * e1y - sy2 * e1x;
      final w = (rx * qx + ry * qy + rz * qz) * inv;
      if (w < 0 || s + w > 1) continue;
      final distance = (e2x * qx + e2y * qy + e2z * qz) * inv;
      if (distance > 0 && distance < best) {
        best = distance;
        region = _regions[t];
      }
    }
    return region;
  }
}
