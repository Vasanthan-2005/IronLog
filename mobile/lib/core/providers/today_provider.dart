import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The current day. It moves on at midnight, and when the app comes back after one, so that
/// "today" and "this week" are never those of yesterday.
final todayProvider = NotifierProvider<TodayNotifier, DateTime>(TodayNotifier.new);

class TodayNotifier extends Notifier<DateTime> {
  Timer? _midnight;

  @override
  DateTime build() {
    final lifecycle = AppLifecycleListener(onResume: _refresh);
    ref.onDispose(() {
      lifecycle.dispose();
      _midnight?.cancel();
    });
    return _start();
  }

  DateTime _start() {
    final now = DateTime.now();
    _midnight?.cancel();
    _midnight = Timer(
      DateTime(now.year, now.month, now.day + 1).difference(now) + const Duration(seconds: 1),
      _refresh,
    );
    return DateTime(now.year, now.month, now.day);
  }

  void _refresh() => state = _start();
}
