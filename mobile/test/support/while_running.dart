import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

/// Does [work] while the app goes on: the app reads the same database as soon as something is
/// written, and needs frames to finish that.
Future<void> whileRunning(WidgetTester tester, Future<void> Function() work) async {
  var isDone = false;
  unawaited(work().whenComplete(() => isDone = true));
  while (!isDone) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    await tester.pump();
  }
}
