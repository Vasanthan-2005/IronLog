import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Asynchronous GPU texture cache for 3D-sculpted anatomical atlas & limb sprites.
abstract final class ExerciseSpriteAtlas {
  static final Map<String, ui.Image> _images = {};
  static final ValueNotifier<int> readyVersion = ValueNotifier<int>(0);
  static Future<void>? _loadingFuture;
  static bool _loaded = false;

  static const Map<String, String> _assetMap = {
    'body_front': 'assets/anatomy/body_front.png',
    'body_back': 'assets/anatomy/body_back.png',
    'f_head': 'assets/anatomy/sprites/f_head.png',
    'f_torso': 'assets/anatomy/sprites/f_torso.png',
    'f_shorts': 'assets/anatomy/sprites/f_shorts.png',
    'f_upper_arm': 'assets/anatomy/sprites/f_upper_arm.png',
    'f_forearm': 'assets/anatomy/sprites/f_forearm.png',
    'f_thigh': 'assets/anatomy/sprites/f_thigh.png',
    'f_calf': 'assets/anatomy/sprites/f_calf.png',
    'b_head': 'assets/anatomy/sprites/b_head.png',
    'b_torso': 'assets/anatomy/sprites/b_torso.png',
    'b_shorts': 'assets/anatomy/sprites/b_shorts.png',
    'b_upper_arm': 'assets/anatomy/sprites/b_upper_arm.png',
    'b_forearm': 'assets/anatomy/sprites/b_forearm.png',
    'b_thigh': 'assets/anatomy/sprites/b_thigh.png',
    'b_calf': 'assets/anatomy/sprites/b_calf.png',
    's_head': 'assets/anatomy/sprites/s_head.png',
    's_torso': 'assets/anatomy/sprites/s_torso.png',
    's_shorts': 'assets/anatomy/sprites/s_shorts.png',
    's_upper_arm': 'assets/anatomy/sprites/s_upper_arm.png',
    's_forearm': 'assets/anatomy/sprites/s_forearm.png',
    's_thigh': 'assets/anatomy/sprites/s_thigh.png',
    's_calf': 'assets/anatomy/sprites/s_calf.png',
  };

  static bool get isLoaded => _loaded && _images.isNotEmpty;

  static ui.Image? get(String key) => _images[key];

  static Future<void> preload() {
    if (_loaded) return Future.value();
    return _loadingFuture ??= _loadAll();
  }

  static Future<void> _loadAll() async {
    try {
      await Future.wait(
        _assetMap.entries.map((entry) async {
          if (_images.containsKey(entry.key)) return;
          try {
            final data = await rootBundle.load(entry.value);
            final codec = await ui.instantiateImageCodec(
              data.buffer.asUint8List(),
            );
            final frame = await codec.getNextFrame();
            _images[entry.key] = frame.image;
            codec.dispose();
          } catch (_) {
            // Gracefully fall back to procedural vector rendering if an asset is absent in isolated tests.
          }
        }),
      );
      _loaded = true;
      readyVersion.value++;
    } finally {
      _loadingFuture = null;
    }
  }
}
