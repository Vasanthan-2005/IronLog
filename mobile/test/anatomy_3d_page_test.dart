// The page with the 3D body: the body stands still while the text scrolls, a finger on it always
// turns it, and it is neither loaded nor drawn again without a reason.
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/anatomy/anatomy_catalog.dart';
import 'package:ironlog/core/widgets/anatomical_3d_viewer.dart';
import 'package:ironlog/core/widgets/studio_texture.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const studio = MethodChannel('com.ironlog.app/studio');
  const scene = MethodChannel('com.ironlog.app/studio_7');

  /// Everything that was sent to the native side.
  late List<MethodCall> calls;
  Iterable<MethodCall> sent(String method) => calls.where((c) => c.method == method);

  setUp(() {
    calls = [];
    StudioTexture.debugSupported = true;
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(studio, (call) async {
      calls.add(call);
      return call.method == 'create' ? 7 : null;
    });
    messenger.setMockMethodCallHandler(scene, (call) async {
      calls.add(call);
      return null;
    });
  });
  tearDown(() {
    StudioTexture.debugSupported = null;
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(studio, null);
    messenger.setMockMethodCallHandler(scene, null);
  });

  final profile = AnatomyCatalog.buildWorkoutProfile(const [
    AnatomyExerciseInput(
      exerciseId: 'bench',
      exerciseName: 'Barbell Bench Press',
      equipment: EquipmentType.barbell,
      primaryMuscleSlug: 'chest',
      secondaryMuscleSlugs: ['triceps', 'shoulders'],
      completedSets: 4,
      totalVolumeGramReps: 3200000,
    ),
  ]);

  Future<void> open(WidgetTester tester, {Size size = const Size(360, 700), double slop = 8}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        // What an Android phone calls a drag
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(gestureSettings: DeviceGestureSettings(touchSlop: slop)),
          child: child!,
        ),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showAnatomical3DModal(context, profile: profile, initialSelectedSubKey: 'chest_mid'),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    // Until the scene is there, the page shows the picture of the body in its place.
    expect(find.byKey(const ValueKey('still')), findsOneWidget);
    expect(find.text('Loading the 3D body…'), findsOneWidget);
    // The native side says that the body is there
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      scene.name,
      scene.codec.encodeMethodCall(const MethodCall('onModelLoaded')),
      null,
    );
    await tester.pumpAndSettle();
    expect(find.byType(Texture), findsOneWidget);
    expect(find.byKey(const ValueKey('still')), findsNothing);
    expect(sent('create'), hasLength(1), reason: 'the scene is loaded once');
    expect(find.text('Open'), findsNothing, reason: 'nothing behind the page is drawn');
  }

  ScrollPosition details(WidgetTester tester) => tester
      .stateList<ScrollableState>(find.byType(Scrollable))
      .map((s) => s.position)
      .firstWhere((p) => p.axis == Axis.vertical && p.maxScrollExtent > 0);

  /// Moves like a finger, a few pixels at a time.
  Future<void> finger(WidgetTester tester, Offset from, Offset by, {int steps = 40, int frameMs = 16}) async {
    final gesture = await tester.startGesture(from);
    // With the time of every movement: that is where its speed comes from.
    for (var i = 1; i <= steps; i++) {
      await gesture.moveBy(by / steps.toDouble(), timeStamp: Duration(milliseconds: i * frameMs));
      await tester.pump(Duration(milliseconds: frameMs));
    }
    await gesture.up(timeStamp: Duration(milliseconds: steps * frameMs));
    await tester.pumpAndSettle();
  }

  for (final slop in [8.0, 18.0]) {
    testWidgets('a finger on the body turns it in every direction and nothing scrolls (slop $slop)', (tester) async {
      await open(tester, slop: slop);
      final stage = tester.getRect(find.byType(Texture));
      for (final by in const [Offset(0, -160), Offset(0, 160), Offset(110, -110), Offset(120, 0)]) {
        calls.clear();
        await finger(tester, stage.center, by);
        final turned = sent('turn').fold(
          Offset.zero,
          (sum, c) =>
              sum + Offset((c.arguments as Map)['dx'] as double, (c.arguments as Map)['dy'] as double) * stage.height,
        );
        expect(turned.direction, closeTo(by.direction, 0.05), reason: '$by');
        // As far as the finger went after the drag was recognized: no jump at the start.
        expect(turned.distance, inInclusiveRange(by.distance - slop - 6, by.distance), reason: '$by');
        expect(details(tester).pixels, 0);
        expect(tester.getRect(find.byType(Texture)), stage);
        // The movement goes on after the finger left.
        expect({for (final c in calls) c.method}..remove('hold'), {
          'turn',
          'swipe',
        }, reason: 'a finger stops the last one');
        final swipe = sent('swipe').single.arguments as Map;
        expect(Offset(swipe['dx'] as double, swipe['dy'] as double).direction, closeTo(by.direction, 0.2));
      }
    });
  }

  testWidgets('a finger stops the body that still turns, and a slow one leaves it where it is', (tester) async {
    await open(tester);
    final middle = tester.getRect(find.byType(Texture)).center;
    await finger(tester, middle, const Offset(120, 0));
    expect(sent('swipe'), hasLength(1));
    calls.clear();
    final touch = await tester.startGesture(middle);
    await tester.pump(const Duration(milliseconds: 16));
    expect({for (final c in calls) c.method}, {'hold'});
    await touch.up();
    await tester.pumpAndSettle();
    calls.clear();
    await finger(tester, middle, const Offset(80, 0), frameMs: 50);
    expect(sent('turn'), isNotEmpty);
    expect(sent('swipe'), isEmpty);
  });

  testWidgets('scrolling the text leaves the body alone', (tester) async {
    await open(tester, size: const Size(360, 560));
    final stage = tester.getRect(find.byType(Texture));
    calls.clear();
    final page = find.ancestor(of: find.textContaining('Barbell Bench Press').last, matching: find.byType(Scrollable));
    await finger(tester, tester.getRect(page.first).bottomCenter - const Offset(0, 20), const Offset(0, -120));
    expect(details(tester).pixels, greaterThan(40));
    await tester.fling(page.first, const Offset(0, 300), 2000);
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byType(Texture)), stage);
    expect(calls, isEmpty);
  });

  testWidgets('the colors are sent once for a change and not for anything else', (tester) async {
    await open(tester);
    expect(sent('create'), hasLength(1));
    expect(sent('setState'), hasLength(1));
    calls.clear();
    final chip = find.byType(FilterChip).at(1);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(sent('setState'), hasLength(1));
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(sent('setState'), hasLength(1), reason: 'only the camera moves');
    expect(sent('setCameraPreset'), hasLength(1));
    expect([...sent('create'), ...sent('resize'), ...sent('dispose')], isEmpty);
  });

  testWidgets('turned to the side, the same view goes on; closed, it is given back', (tester) async {
    await open(tester);
    calls.clear();
    tester.view.physicalSize = const Size(800, 360);
    await tester.pumpAndSettle(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);
    expect([...sent('create'), ...sent('dispose')], isEmpty);
    expect(sent('resize'), hasLength(1));
    expect(find.byType(Texture), findsOneWidget);

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(sent('dispose').single.arguments, 7);
  });
}
