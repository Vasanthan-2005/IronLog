import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Asynchronous GPU texture cache for 3D-sculpted Front & Back anatomical atlas images.
abstract final class ExerciseSpriteAtlas {
  static final Map<String, ui.Image> _images = {};
  static final ValueNotifier<int> readyVersion = ValueNotifier<int>(0);
  static Future<void>? _loadingFuture;
  static bool _loaded = false;

  static const Map<String, String> _assetMap = {
    'body_front': 'assets/anatomy/body_front.png',
    'body_back': 'assets/anatomy/body_back.png',
    'body_front_female': 'assets/anatomy/body_front_female.png',
    'body_back_female': 'assets/anatomy/body_back_female.png',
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
