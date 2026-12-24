import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/widgets/studio_texture.dart';
import 'package:ironlog/data/seed/exercise_seed_catalog.dart';
import 'package:ironlog/features/exercises/exercise_detail_screen.dart';

import 'support/open_app.dart';
import 'support/training_seed.dart';

/// The page of an exercise with its 3D demonstration, with the native side replaced by a list of
/// what it was asked to do.
void main() {
  const studio = MethodChannel('com.ironlog.app/studio');
  const view = MethodChannel('com.ironlog.app/studio_7');
  final bench = ExerciseSeedCatalog.exercises.firstWhere((e) => e.name == 'Barbell Bench Press').id;
  late OpenApp app;
  late List<String> studioCalls;
  late List<MethodCall> viewCalls;

  setUp(() {
    app = OpenApp();
    studioCalls = [];
    viewCalls = [];
    StudioTexture.debugSupported = true;
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(studio, (call) async {
      studioCalls.add(call.method);
      return call.method == 'create' ? 7 : null;
    });
    messenger.setMockMethodCallHandler(view, (call) async {
      viewCalls.add(call);
      return null;
    });
    addTearDown(() {
      StudioTexture.debugSupported = null;
      messenger.setMockMethodCallHandler(studio, null);
      messenger.setMockMethodCallHandler(view, null);
    });
  });

  int count(String method) => viewCalls.where((c) => c.method == method).length;
  int created() => studioCalls.where((m) => m == 'create').length;
  Finder stage() => find.byType(StudioTexture);
  ScrollPosition page(WidgetTester tester) => tester
      .state<ScrollableState>(
        find.descendant(of: find.byType(ExerciseDetailScreen), matching: find.byType(Scrollable)).first,
      )
      .position;

  Future<void> openBench(WidgetTester tester, {Size size = const Size(400, 860), int workouts = 6}) => app.open(
    tester,
    '/exercises/$bench',
    size: size,
    seed: () async {
      final now = DateTime.now();
      for (var i = 0; i < workouts; i++) {
        await insertWorkout(
          app.db,
          id: 'w$i',
          start: DateTime(now.year, now.month, now.day - 1 - i * 7, 18),
          name: 'Push $i',
          exercises: {
            bench: [SeedSet(100.0 - i, 5), SeedSet(100.0 - i, 5)],
          },
        );
      }
    },
  );

  testWidgets('touching the demonstration turns it and never moves the page or the section', (tester) async {
    await openBench(tester);
    expect(created(), 1);
    // Large enough to be looked at, and in the shape of the page.
    expect(tester.getSize(stage()).height, greaterThan(300));

    for (final drag in const [Offset(0, -160), Offset(0, 160), Offset(-220, 0), Offset(220, 10)]) {
      final before = count('turn');
      await tester.drag(stage(), drag);
      await tester.pump(const Duration(milliseconds: 400));
      expect(count('turn'), greaterThan(before), reason: '$drag');
      expect(page(tester).pixels, 0, reason: '$drag');
      expect(find.byType(ExerciseDetailScreen), findsOneWidget);
      expect(find.text('Push 0'), findsNothing, reason: 'the history is only opened with its button');
    }
    await app.close(tester);
  });

  testWidgets('scrolling keeps the demonstration in view, smaller, and loads nothing again', (tester) async {
    await openBench(tester);
    final full = tester.getSize(stage()).height;
    // Below the demonstration and its sections.
    await tester.dragFrom(const Offset(200, 820), const Offset(0, -500));
    await app.settle(tester);
    expect(page(tester).pixels, greaterThan(200));
    final folded = tester.getRect(stage());
    expect(folded.height, inInclusiveRange(100, full * 0.6));
    expect(tester.getTopLeft(stage()).dy, greaterThanOrEqualTo(0));

    // The sections share it.
    for (final section in ['Progress', 'History', 'How to']) {
      await tester.tap(find.text(section));
      await app.settle(tester);
      expect(stage(), findsOneWidget, reason: section);
      expect(tester.takeException(), isNull, reason: section);
    }
    expect(created(), 1);
    expect(studioCalls, isNot(contains('dispose')));
    await app.close(tester);
  });

  testWidgets('the demonstration rests in the background and is let go with the page', (tester) async {
    await openBench(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tester.pump();
    expect(viewCalls.lastWhere((c) => c.method == 'setActive').arguments, false);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(viewCalls.lastWhere((c) => c.method == 'setActive').arguments, true);

    app.router.pop();
    await app.settle(tester);
    expect(studioCalls.where((m) => m == 'dispose'), hasLength(created()), reason: '$studioCalls');
    await app.close(tester);
  });

  testWidgets('without the native side the picture of the exercise is shown', (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      studio,
      (call) async => throw PlatformException(code: 'none'),
    );
    await openBench(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(Texture), findsNothing);
    await tester.dragFrom(const Offset(200, 820), const Offset(0, -500));
    await app.settle(tester);
    expect(find.text('Recommended Target'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('the history is complete, and says so when there is none', (tester) async {
    await openBench(tester, size: const Size(400, 3000));
    await tester.tap(find.text('History'));
    await app.settle(tester);
    for (var i = 0; i < 6; i++) {
      expect(find.textContaining('Push $i'), findsOneWidget);
    }
    expect(find.text('100 kg × 5'), findsNWidgets(2));
    await app.close(tester);

    app = OpenApp();
    await openBench(tester, workouts: 0);
    await tester.tap(find.text('History'));
    await app.settle(tester);
    expect(find.text('Not Done Yet'), findsOneWidget);
    await app.close(tester);
  });

  for (final (name, size) in const [
    ('a small phone', Size(320, 568)),
    ('a phone on its side', Size(740, 360)),
    ('a tablet', Size(1280, 800)),
  ]) {
    testWidgets('the demonstration has room on $name', (tester) async {
      await openBench(tester, size: size);
      expect(tester.takeException(), isNull);
      final shown = tester.getRect(stage());
      expect(shown.height, greaterThan(size.height * 0.3));
      expect((Offset.zero & size).contains(shown.center), isTrue);
      for (final section in ['Progress', 'History']) {
        await tester.tap(find.text(section));
        await app.settle(tester);
        expect(tester.takeException(), isNull, reason: section);
      }
      await app.close(tester);
    });
  }
}
