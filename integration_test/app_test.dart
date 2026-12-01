import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ironlog/core/providers/app_providers.dart';
import 'package:ironlog/core/router/app_router.dart';
import 'package:ironlog/data/database/app_database.dart';
import 'package:ironlog/main.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Full end-to-end IRONLOG offline launch, onboarding, and workout flow',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      await tester.runAsync(() => db.select(db.muscleGroups).get());

      final router = createIronLogRouter(initialLocation: '/onboarding');
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: IronLogApp(routerOverride: router),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('IRONLOG'), findsWidgets);

      await tester.tap(find.text('Skip'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Athlete Profile'), findsOneWidget);

      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.tap(find.text('Enter IRONLOG'));
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Start Empty Workout'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.runAsync(db.close);
    },
  );
}
