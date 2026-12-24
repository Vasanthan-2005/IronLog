import 'package:ironlog/domain/entities/activity_models.dart';

/// The values of an entry that depend on each other.
enum ActivityInput { duration, distance, rate, laps }

/// Works out what follows from the values typed so far: of duration, distance and
/// pace (or speed) any two give the third, and pool lengths give the distance.
///
/// Typed values are remembered in the order they were typed. When more is typed
/// than needed the latest counts; clearing a field brings the earlier value back.
class ActivityCalculator {
  ActivityCalculator(this._type);

  /// Half a metre: stored distances are whole metres, pools may be in yards.
  static const _toleranceMeters = 0.5;

  ActivityType _type;
  double? _poolMeters;
  final _typed = <ActivityInput, double>{};
  final _result = <ActivityInput, double>{};
  Set<ActivityInput> _used = const {};

  double? get seconds => _result[ActivityInput.duration];
  double? get meters => _result[ActivityInput.distance];
  double? get metersPerSecond => _result[ActivityInput.rate];
  int? get laps => _result[ActivityInput.laps]?.round();
  double? get poolMeters => _poolMeters;

  /// Whether the app worked this value out, instead of the user typing it.
  bool isCalculated(ActivityInput input) => _result.containsKey(input) && !_used.contains(input);

  /// Whether the distance comes from counted pool lengths.
  bool get isDistanceFromLaps => isCalculated(ActivityInput.distance) && _used.contains(ActivityInput.laps);

  void changeType(ActivityType type) {
    _type = type;
    _solve();
  }

  void changePool(double? meters) {
    _poolMeters = meters;
    _solve();
  }

  /// [value] in seconds, metres, metres per second or lengths; null when the field
  /// was cleared.
  void enter(ActivityInput input, double? value) {
    _typed.remove(input);
    if (value != null && value > 0 && value.isFinite) _typed[input] = value;
    _solve();
  }

  bool _fits(ActivityInput input) => switch (input) {
    ActivityInput.duration => true,
    ActivityInput.distance => _type.has(ActivityField.distance),
    ActivityInput.rate => _type.has(ActivityField.distance) && _type.profile.rates.isNotEmpty,
    ActivityInput.laps => _type.has(ActivityField.laps),
  };

  void _solve() {
    // Oldest first: the map keeps the order of typing.
    final typed = {
      for (final MapEntry(:key, :value) in _typed.entries)
        if (_fits(key)) key: value,
    };
    final pool = _type.has(ActivityField.poolLength) ? _poolMeters : null;

    // Lengths and distance say the same thing: the later one counts.
    if (pool != null && typed.containsKey(ActivityInput.laps) && typed.containsKey(ActivityInput.distance)) {
      final order = typed.keys.toList();
      typed.remove(
        order.indexOf(ActivityInput.laps) > order.indexOf(ActivityInput.distance)
            ? ActivityInput.distance
            : ActivityInput.laps,
      );
    }
    final distanceInput = pool != null && typed.containsKey(ActivityInput.laps)
        ? ActivityInput.laps
        : ActivityInput.distance;

    // Three of the three are one too many: the oldest gives way, but never the
    // lengths someone counted.
    final linked = [
      for (final input in typed.keys)
        if (input == ActivityInput.duration || input == ActivityInput.rate || input == distanceInput) input,
    ];
    if (linked.length == 3) typed.remove(linked.firstWhere((i) => i != ActivityInput.laps));

    var seconds = typed[ActivityInput.duration];
    var speed = typed[ActivityInput.rate];
    var meters = distanceInput == ActivityInput.laps
        ? typed[ActivityInput.laps]! * pool!
        : typed[ActivityInput.distance];
    if (meters == null && seconds != null && speed != null) {
      meters = seconds * speed;
    } else if (seconds == null && meters != null && speed != null) {
      seconds = meters / speed;
    } else if (speed == null && meters != null && seconds != null && _fits(ActivityInput.rate)) {
      speed = meters / seconds;
    }
    var laps = typed[ActivityInput.laps];
    if (laps == null && pool != null && meters != null && _fits(ActivityInput.laps)) {
      // Only when it comes out even: half a length is no answer.
      final whole = (meters / pool).roundToDouble();
      if (whole >= 1 && (whole * pool - meters).abs() <= _toleranceMeters) laps = whole;
    }

    _used = typed.keys.toSet();
    _result
      ..clear()
      ..addAll({
        ActivityInput.duration: ?seconds,
        ActivityInput.distance: ?meters,
        ActivityInput.rate: ?speed,
        ActivityInput.laps: ?laps,
      });
  }
}
