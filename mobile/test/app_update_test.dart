// Where the app mentions a new version, and that it never does so during a workout.
import 'dart:convert';
import 'dart:io';

import 'package:app_updater/app_updater.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/core/providers/app_updater_provider.dart';
import 'package:ironlog/data/repositories/personal_record_repository_impl.dart';
import 'package:ironlog/data/repositories/workout_repository_impl.dart';

import 'support/open_app.dart';

const _downloads = 'https://github.com/Vasanthan-2005/IronLog/releases/download';

/// Android as the updater sees it: an old version, and a newer one that was found before.
void _fakeAndroid(Directory folder) {
  const release = '$_downloads/v9.0.0/App-v9.0.0.apk';
  final state = jsonEncode({
    'lastChecked': DateTime.now().millisecondsSinceEpoch,
    'available': {
      'appName': 'App',
      'packageName': 'com.ironlog.app',
      'versionName': '9.0.0',
      'versionCode': 99999,
      'releaseTag': 'v9.0.0',
      'releaseNotes': '- Something new',
      'apkUrl': release,
      'apkSize': 1000,
      'sha256': 'a' * 64,
      'signerSha256': 'b' * 64,
      'releaseDate': '2027-01-01T00:00:00.000Z',
    },
  });
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('com.myverse.app_updater'),
    (call) async => switch (call.method) {
      'installed' => {'packageName': 'com.ironlog.app', 'versionName': '1.1.0', 'versionCode': 10001},
      'readState' => state,
      'updatesFolder' => folder.path,
      _ => null,
    },
  );
}

void main() {
  late Directory folder;
  setUp(() => _fakeAndroid(folder = Directory.systemTemp.createTempSync('ironlog_update')));
  tearDown(() => folder.deleteSync(recursive: true));

  test('only IronLog releases are ever downloaded', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(appUpdaterProvider).config.downloadPrefix, '$_downloads/');
  });

  testWidgets('a new version is told once by itself, then one line on the main pages, and complete in the settings', (
    tester,
  ) async {
    final app = OpenApp();
    await app.open(tester, '/home');
    expect(find.byType(AlertDialog), findsOneWidget, reason: 'it opens without a tap');
    expect(find.text('- Something new'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5)); // beside the dialog
    await app.settle(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('New Update Available · 9.0.0'), findsOneWidget);
    await app.tap(tester, find.text('Update'));
    expect(find.text("What's new"), findsOneWidget);
    await app.tap(tester, find.text('Later'));
    expect(find.text('New Update Available · 9.0.0'), findsNothing);
    app.router.go('/settings/category/about');
    await app.settle(tester);
    expect(find.text('App Updates'), findsOneWidget);
    expect(find.text('Version 1.1.0'), findsOneWidget);
    expect(find.text('Check for Updates'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Update Now')).onPressed, isNotNull);
    await app.close(tester);
  });

  testWidgets('during a workout there is no line, and nothing can be installed', (tester) async {
    final app = OpenApp();
    final workouts = WorkoutRepositoryImpl(app.db, PersonalRecordRepositoryImpl(app.db));
    await app.open(tester, '/home', seed: () async => workouts.startEmptyWorkout(name: 'Push'));
    expect(find.text('Push'), findsWidgets);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(UpdateBanner), findsOneWidget);
    expect(find.text('New Update Available · 9.0.0'), findsNothing);
    app.router.go('/settings/category/about');
    await app.settle(tester);
    expect(find.textContaining('Finish your workout first'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Update Now')).onPressed, isNull);
    await app.close(tester);
  });
}
