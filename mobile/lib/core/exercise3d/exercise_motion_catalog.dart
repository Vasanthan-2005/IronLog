import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// A short instruction and the moment (0..1 within one repetition) from which it applies.
@immutable
class MotionCue {
  const MotionCue(this.from, this.text);

  final double from;
  final String text;
}

/// The recording of a movement for one athlete.
@immutable
class MotionTake {
  const MotionTake({required this.offset, required this.view, required this.ground});

  /// Where the recording starts in `motions.bin`.
  final int offset;

  /// What the camera has to show: middle x y z, half size x y z, in metres.
  final Float64List view;

  /// Height of the surface that carries the contact shadows, e.g. the top of a mat.
  final double ground;
}

/// The 3D demonstration of one exercise or activity: clock, instructions, camera
/// and where the recorded movement is stored.
@immutable
class ExerciseMotion {
  const ExerciseMotion({
    required this.key,
    required this.name,
    required this.equipment,
    required this.primaryMuscle,
    required this.secondaryMuscles,
    required this.yaw,
    required this.pitch,
    required this.timing,
    required this.loopSeconds,
    required this.cues,
    required this.takes,
    this.isBarefoot = false,
  });

  factory ExerciseMotion.fromJson(String key, Map<String, dynamic> json) {
    List<double> numbers(Object? raw) => [for (final v in raw as List) (v as num).toDouble()];
    final loop = (json['loop'] as num?)?.toDouble() ?? 0;
    final timing = loop > 0 ? const <double>[] : numbers(json['t']);
    final labels = json['labels'] as List;
    final cues = <MotionCue>[];
    if (loop > 0) {
      for (final label in labels.cast<List<dynamic>>()) {
        cues.add(MotionCue((label[0] as num).toDouble(), label[1] as String));
      }
    } else {
      final seconds = timing.fold(0.0, (a, b) => a + b);
      var from = 0.0;
      for (var i = 0; i < labels.length; i++) {
        cues.add(MotionCue(from / seconds, labels[i] as String));
        from += timing[i];
      }
    }
    MotionTake take(Map<String, dynamic> raw) {
      final zoom = raw['zoom'] == null ? null : numbers(raw['zoom']);
      return MotionTake(
        offset: raw['o'] as int,
        // A close-up gives its middle and half its height
        view: Float64List.fromList(
          zoom == null
              ? numbers(raw['box'])
              : [zoom[0], zoom[1], zoom[2], zoom[3] * 0.45, zoom[3], zoom[3] * 0.45],
        ),
        ground: (raw['ground'] as num?)?.toDouble() ?? 0,
      );
    }

    final muscles = (json['mus'] as List? ?? const []).cast<String>();
    return ExerciseMotion(
      key: key,
      name: json['name'] as String,
      equipment: json['eq'] as String? ?? '',
      primaryMuscle: muscles.isEmpty ? '' : muscles.first,
      secondaryMuscles: muscles.length < 2 ? const [] : List.unmodifiable(muscles.sublist(1)),
      yaw: (json['cam'] as num).toDouble(),
      pitch: (json['pitch'] as num).toDouble(),
      timing: List.unmodifiable(timing),
      loopSeconds: loop,
      cues: List.unmodifiable(cues),
      isBarefoot: json['barefoot'] == true,
      takes: {
        for (final model in const ['male', 'female'])
          model: take(json[model] as Map<String, dynamic>),
      },
    );
  }

  /// Number in the exercise catalogue ('1', '22' …) or the name of an activity ('swimming').
  final String key;
  final String name;
  final String equipment;
  final String primaryMuscle;
  final List<String> secondaryMuscles;

  /// Direction of the default camera in degrees: 0 in front of the athlete, 90 from the
  /// athlete's left, 180 behind; [pitch] is the height of the camera.
  final double yaw;
  final double pitch;

  /// Seconds to hold the start, move, hold the end and return; empty for endless movements.
  final List<double> timing;

  /// Length of one round of an endless movement such as running; 0 for repetitions.
  final double loopSeconds;
  final List<MotionCue> cues;
  final Map<String, MotionTake> takes;

  /// Swimming: the athlete wears no shoes.
  final bool isBarefoot;

  bool get isLoop => loopSeconds > 0;

  double get seconds => isLoop ? loopSeconds : timing.fold(0, (a, b) => a + b);

  /// Position (0..1 within one repetition) at which the end position is reached.
  double get endMark => isLoop ? 0.5 : (timing[0] + timing[1]) / seconds;

  /// Phase of the movement at a position within one repetition: 0 start … 1 end position.
  /// The native player uses the same clock.
  double phaseAt(double position) {
    if (isLoop) return position - position.floorToDouble();
    var t = position.clamp(0.0, 1.0) * seconds;
    if (t < timing[0]) return 0;
    t -= timing[0];
    if (t < timing[1]) return _ease(t / timing[1]);
    t -= timing[1];
    if (t < timing[2]) return 1;
    t -= timing[2];
    return 1 - _ease(math.min(1, t / timing[3]));
  }

  static double _ease(double x) => x * x * (3 - 2 * x);

  /// Number of the instruction that applies at a position.
  int cueIndexAt(double position) {
    var index = 0;
    for (var i = 0; i < cues.length; i++) {
      if (position + 1e-9 >= cues[i].from) index = i;
    }
    return index;
  }

  MotionTake takeFor(String bodyModel) => takes[bodyModel] ?? takes['male']!;

  /// Pictures of the start (left half) and the end position (right half).
  String pictureAsset(String bodyModel) =>
      '${ExerciseMotionCatalog.folder}/pictures/${key}_${bodyModel == 'female' ? 'f' : 'm'}.webp';
}

/// All recorded movements, read once from `motions.json` (see `tools/exercise3d`).
class ExerciseMotionCatalog {
  ExerciseMotionCatalog._({
    required this.joints,
    required this.pieces,
    required this.pieceBoxes,
    required this.motions,
  });

  factory ExerciseMotionCatalog.fromJson(Map<String, dynamic> json) {
    return ExerciseMotionCatalog._(
      joints: List.unmodifiable((json['joints'] as List).cast<String>()),
      pieces: List.unmodifiable((json['pieces'] as List).cast<String>()),
      pieceBoxes: {
        for (final e in (json['boxes'] as Map<String, dynamic>).entries)
          e.key: Float64List.fromList([
            for (final v in e.value as List) (v as num).toDouble(),
          ]),
      },
      motions: {
        for (final e in (json['moves'] as Map<String, dynamic>).entries)
          e.key: ExerciseMotion.fromJson(e.key, e.value as Map<String, dynamic>),
      },
    );
  }

  static const folder = 'assets/exercise3d';

  static ExerciseMotionCatalog? _loaded;
  static Future<ExerciseMotionCatalog>? _loading;

  /// The catalogue if it has been read already.
  static ExerciseMotionCatalog? get loaded => _loaded;

  static Future<ExerciseMotionCatalog> load() {
    final ready = _loaded;
    if (ready != null) return SynchronousFuture(ready);
    return _loading ??= _read();
  }

  static Future<ExerciseMotionCatalog> _read() async {
    try {
      final text = await rootBundle.loadString('$folder/motions.json', cache: false);
      return _loaded = ExerciseMotionCatalog.fromJson(jsonDecode(text) as Map<String, dynamic>);
    } finally {
      _loading = null;
    }
  }

  @visibleForTesting
  static set loaded(ExerciseMotionCatalog? value) => _loaded = value;

  /// Names of the athlete's joints in the order of the recordings.
  final List<String> joints;

  /// Names of the pieces of equipment, as numbered in the recordings.
  final List<String> pieces;

  /// Lowest and highest corner of every piece that darkens the ground.
  final Map<String, Float64List> pieceBoxes;
  final Map<String, ExerciseMotion> motions;

  static final _catalogueId = RegExp(r'^10000000-0000-4000-8000-(\d{12})$');

  /// The key of a built-in exercise, or null for an exercise the user made.
  static String? keyForExerciseId(String? exerciseId) {
    final match = exerciseId == null ? null : _catalogueId.firstMatch(exerciseId);
    return match == null ? null : int.parse(match.group(1)!).toString();
  }

  ExerciseMotion? forExerciseId(String? exerciseId) => motions[keyForExerciseId(exerciseId)];
}
