import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/main.dart';

void main() {
  testWidgets(
    'IRONLOG boots with Material 3 dark theme and supports theme toggle',
    (WidgetTester tester) async {
      await tester.pumpWidget(const ProviderScope(child: IronLogApp()));
      await tester.pumpAndSettle();

      expect(find.text('IRONLOG'), findsWidgets);

      final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(materialApp.themeMode, ThemeMode.dark);
      expect(materialApp.darkTheme?.useMaterial3, isTrue);
      expect(materialApp.theme?.useMaterial3, isTrue);

      await tester.tap(find.byIcon(Icons.light_mode));
      await tester.pumpAndSettle();

      final updatedApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(updatedApp.themeMode, ThemeMode.light);
    },
  );
}
