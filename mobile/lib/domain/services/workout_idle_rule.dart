import 'dart:math';

/// When a workout nobody finished counts as over, and what its times are then.
///
/// Everything is worked out from stored timestamps (UTC milliseconds), never from a running
/// timer: the result is the same whether the app was open, in the background or closed, and
/// neither midnight nor another time zone changes it.
abstract final class WorkoutIdleRule {
  /// Without a new entry for this long, the workout is over.
  static const Duration limit = Duration(minutes: 25);

  /// What is added to the last entry to get the end: the last sets still take a moment.
  static const Duration grace = Duration(minutes: 5);

  static int deadlineMs(int lastEntryMs) => lastEntryMs + limit.inMilliseconds;

  static int endMs(int lastEntryMs) => lastEntryMs + grace.inMilliseconds;

  /// False as well while the last entry lies in the future: the phone's clock was set back.
  static bool isOver({required int lastEntryMs, required int nowMs}) => nowMs >= deadlineMs(lastEntryMs);

  /// The training time in seconds between [startedAtMs] and [endedAtMs], at least one.
  ///
  /// [pausedMs] is everything the workout was paused for so far, [pauses] are the single
  /// pauses as far as they are known. The part of a pause after the end is not taken off.
  /// [openPauseAtMs] is when a pause began that is still running.
  static int activeSeconds({
    required int startedAtMs,
    required int endedAtMs,
    int pausedMs = 0,
    List<({int fromMs, int toMs})> pauses = const [],
    int? openPauseAtMs,
  }) {
    var counted = pausedMs;
    for (final pause in pauses) {
      counted -= max(0, pause.toMs - max(pause.fromMs, endedAtMs));
    }
    final end = openPauseAtMs == null ? endedAtMs : min(endedAtMs, openPauseAtMs);
    return max(1, (end - startedAtMs - max(0, counted)) ~/ 1000);
  }
}
