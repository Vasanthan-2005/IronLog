import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The pictures of the front and the back on the 2D body map.
final bodyPictures = find.byWidgetPredicate(
  (w) => w is CustomPaint && '${w.painter.runtimeType}' == '_BodyPainter',
  description: 'pictures of the body',
);

/// They are read and painted outside of the test's own clock.
Future<void> bodyIsPainted(WidgetTester tester) async {
  for (var i = 0; i < 400 && bodyPictures.evaluate().length < 2; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
    await tester.pump();
  }
  expect(bodyPictures, findsNWidgets(2));
  await tester.pump(const Duration(milliseconds: 200));
}
