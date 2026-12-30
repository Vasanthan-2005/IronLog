import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/router/app_router.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/data/services/cloud_auth_sync_service.dart';
import 'package:ironlog/main.dart';
import 'package:path/path.dart' as p;

/// The Roboto that belongs to this Flutter, so that widths are those of a phone.
Future<void> loadPhoneFonts() async {
  final dir = p.join(p.dirname(Platform.resolvedExecutable), '..', '..', 'material_fonts');
  final roboto = FontLoader('Roboto');
  // Spelled as in Flutter's own package: Linux tells upper and lower case apart.
  for (final name in ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf', 'Roboto-Black.ttf']) {
    roboto.addFont(Future.value(ByteData.sublistView(File(p.join(dir, name)).readAsBytesSync())));
  }
  await roboto.load();
}

/// The whole app with a database in memory, for tests that use it like a person does.
class OpenApp {
  OpenApp() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    sync = CloudAuthSyncService(db, enableBackgroundTimers: false);
  }

  late final AppDatabase db;
  late final CloudAuthSyncService sync;
  late GoRouter router;

  /// Lets the database answer and the animations end.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  Future<T> run<T>(WidgetTester tester, Future<T> Function() work) async => (await tester.runAsync(work)) as T;

  /// Opens [location] on top of a start page, after [seed] has filled the database.
  Future<void> open(
    WidgetTester tester,
    String location, {
    Size size = const Size(400, 860),
    Future<void> Function()? seed,
    List<Override> overrides = const [],
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await db.select(db.muscleGroups).get();
      await seed?.call();
    });
    final isTab = const ['/home', '/workouts', '/history', '/statistics', '/profile'].contains(location);
    router = createIronLogRouter(initialLocation: isTab ? location : '/home');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          cloudAuthSyncServiceProvider.overrideWithValue(sync),
          ...overrides,
        ],
        child: IronLogApp(routerOverride: router),
      ),
    );
    await settle(tester);
    if (isTab) return;
    unawaited(router.push(location));
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await settle(tester);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(db.close);
    router.dispose();
  }
}
