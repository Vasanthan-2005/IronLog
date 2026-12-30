// Sharing a finished workout, from the page after it and from the history.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/utils/training_text.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/repositories/personal_record_repository_impl.dart';
import 'package:ironlog/data/repositories/workout_repository_impl.dart';
import 'package:ironlog/domain/enums/workout_enums.dart';
import 'package:ironlog/features/history/share_workout_screen.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import 'support/open_app.dart';
import 'support/training_seed.dart';

void main() {
  late OpenApp app;
  late WorkoutRepositoryImpl workouts;
  late List<ShareParams> shared;
  late Directory folder;
  Object? failure;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('ironlog_share_');
    addTearDown(() => folder.deleteSync(recursive: true));
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => folder.path,
    );
    app = OpenApp();
    workouts = WorkoutRepositoryImpl(app.db, PersonalRecordRepositoryImpl(app.db));
    shared = [];
    failure = null;
  });

  Future<void> seed() async {
    final db = app.db;
    await insertWorkout(
      db,
      id: 'w1',
      name: 'Push Day',
      start: DateTime(2026, 12, 23, 18),
      minutes: 52,
      exercises: {
        await exerciseIdOf(db, 'Barbell Bench Press'): const [
          SeedSet(30, 10, type: 'warmup'),
          SeedSet(60, 8),
          SeedSet(62.5, 6),
          SeedSet(65, 5, isCompleted: false),
        ],
        await exerciseIdOf(db, 'Forearm Plank'): const [SeedSet(null, null, seconds: 90)],
        await exerciseIdOf(db, 'Triceps Pushdown'): const [SeedSet(25, 12, isCompleted: false)],
      },
    );
    await db.customStatement("UPDATE workouts SET notes = 'Shoulder hurts'");
    await PersonalRecordRepositoryImpl(db).recalculateAllRecords();
  }

  Future<void> open(WidgetTester tester, String location, {Size size = const Size(400, 860)}) => app.open(
    tester,
    location,
    size: size,
    seed: seed,
    overrides: [
      shareProvider.overrideWithValue((params) async {
        shared.add(params);
        if (failure case final failure?) throw failure;
      }),
    ],
  );

  test('the text has every finished set and no private notes', () async {
    await app.db.select(app.db.muscleGroups).get();
    await seed();
    final detail = await workouts.getWorkoutDetail('w1');
    final summary = await workouts.getWorkoutSummary('w1');
    final text = SharedWorkout(detail, summary, defaultUnits).text;
    expect(text, startsWith('Push Day\nWednesday, December 23, 2026\nDuration: 52:00 · Volume: '));
    expect(text, contains('\nBarbell Bench Press 🏆\n30 kg × 10 (warm-up), 60 kg × 8, 62.5 kg × 6\n'));
    expect(text, contains('\nForearm Plank 🏆\n1:30 min\n'));
    expect(text, contains('new personal records'));
    expect(text, isNot(contains('65 kg')));
    expect(text, isNot(contains('Triceps')));
    expect(text, isNot(contains('Shoulder')));
    expect(text, endsWith('\n\nLogged with IRONLOG'));

    final pounds = SharedWorkout(detail, summary, (weight: WeightUnit.lb, distance: DistanceUnit.mi)).text;
    expect(pounds, contains(' lb × 8'));
    expect(pounds, isNot(contains('kg')));
    await app.db.close();
  });

  testWidgets('a workout in the history is shared as text', (tester) async {
    await open(tester, '/history/w1');
    await tester.tap(find.byTooltip('Share Workout'));
    await app.settle(tester);
    expect(find.textContaining('62.5\u00A0kg\u00A0×\u00A06'), findsOneWidget);
    await tester.tap(find.text('Share as Text'));
    await app.settle(tester);
    expect(shared.single.text, contains('Push Day'));
    expect(shared.single.files, isNull);
    await app.close(tester);
  });

  testWidgets('a workout is shared as a picture right after it', (tester) async {
    await open(tester, '/home');
    final summary = await app.run(tester, () => workouts.getWorkoutSummary('w1'));
    app.router.go('/workout/summary', extra: summary);
    await app.settle(tester);
    // The celebration of a record is in front.
    for (var i = 0; i < 20 && find.text('Share').hitTestable().evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(find.text('Done'), findsOneWidget);
    await tester.tap(find.text('Share'));
    await app.settle(tester);
    await tester.tap(find.text('Share Picture'));
    await app.settle(tester);
    final file = shared.single.files!.single;
    expect(file.mimeType, 'image/png');
    final picture = await app.run(tester, () async {
      final codec = await ui.instantiateImageCodec(await File(file.path).readAsBytes());
      return (await codec.getNextFrame()).image;
    });
    expect(picture.width, 1080);
    expect(picture.height, greaterThan(900));
    // Not empty: more than the background is drawn.
    final pixels = (await app.run(tester, picture.toByteData))!.buffer.asUint32List();
    expect(pixels.toSet().length, greaterThan(20));
    await tester.pageBack();
    await app.settle(tester);
    expect(find.text('Workout Complete'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('says when it did not work, and can be tried again', (tester) async {
    await open(tester, '/history/w1/share');
    failure = StateError('no app');
    await tester.tap(find.text('Share Picture'));
    await app.settle(tester);
    expect(find.text('The workout could not be shared.'), findsOneWidget);
    failure = null;
    await tester.tap(find.text('Share Picture'));
    await app.settle(tester);
    expect(shared, hasLength(2));
    await app.close(tester);
  });

  test('signing out deletes the pictures, also the copy the share menu got', () async {
    final db = app.db;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db
        .into(db.authSessions)
        .insert(
          AuthSessionsCompanion.insert(
            id: AppDatabase.currentSessionId,
            userId: 'usr_1',
            email: 'a@b.io',
            displayName: 'A',
            accessToken: 't',
            refreshToken: 'r',
            expiresAtMs: now + 86400000,
            signedInAtMs: now,
            updatedAtMs: now,
          ),
        );
    final picture = File(p.join(folder.path, 'ironlog_workout.png'))..createSync();
    final copy = File(p.join(folder.path, 'share_plus', 'ironlog_workout.png'))..createSync(recursive: true);
    final other = File(p.join(folder.path, 'other.txt'))..createSync();
    final outcome = await app.sync.attemptSignOutSafely(forceOfflinePreserve: true);
    expect((outcome.signedOut, outcome.pendingPreservedCount), (true, 0));
    expect(picture.existsSync(), isFalse);
    expect(copy.parent.existsSync(), isFalse);
    expect(other.existsSync(), isTrue);
    await db.close();
  });

  testWidgets('fits a small phone with large text', (tester) async {
    await tester.runAsync(loadPhoneFonts);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, '/history/w1/share', size: const Size(320, 568));
    expect(tester.takeException(), isNull);
    expect(find.text('Share Picture').hitTestable(), findsOneWidget);
    expect(find.text('Share as Text').hitTestable(), findsOneWidget);
    await app.close(tester);
  });
}
