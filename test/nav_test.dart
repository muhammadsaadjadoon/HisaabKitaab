import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab_kitaab/data.dart';
import 'package:hisaab_kitaab/main.dart';
import 'package:hisaab_kitaab/ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Reproduces the reported defect: Hamburger menu → Settings → About,
/// then Back must return to Settings (not Home). Also covers drawer
/// back-close, tab back-to-Home, and editor back-to-origin.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('hisaab_kitaab/native'),
          (call) async => null,
        );
  });

  Future<void> pumpShell(WidgetTester tester) async {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final db = AppDb()
      ..onboarded = true
      ..profile['name'] = 'Test User';
    final controller = AppController(db, DbStore());
    await tester.pumpWidget(
      MaterialApp(
        theme: hkTheme(Brightness.light),
        home: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => Shell(controller: controller),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> systemBack(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  testWidgets('About returns to Settings on back, Settings to Dashboard', (
    tester,
  ) async {
    await pumpShell(tester);
    expect(find.text('Recent Activity'), findsOneWidget);

    // Open the hamburger (right) drawer and go to Settings.
    await tester.tap(find.byIcon(Icons.menu_rounded));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Settings'),
      120,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Preferences'), findsOneWidget);

    // Settings → About Hisaab Kitaab (scroll it into view first).
    await tester.scrollUntilVisible(
      find.text('About Hisaab Kitaab'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('About Hisaab Kitaab'));
    await tester.pumpAndSettle();
    expect(find.text('What it does'), findsOneWidget);

    // Back (button / swipe gesture both arrive here) → Settings again.
    await systemBack(tester);
    expect(find.text('Preferences'), findsOneWidget);
    expect(find.text('What it does'), findsNothing);

    // Back again → Dashboard (where Settings was opened from).
    await systemBack(tester);
    expect(find.text('Recent Activity'), findsOneWidget);
  });

  testWidgets('back closes the drawer without leaving the page', (
    tester,
  ) async {
    await pumpShell(tester);
    await tester.tap(find.byIcon(Icons.menu_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Monthly Records'), findsOneWidget);

    await systemBack(tester);
    expect(find.text('Monthly Records'), findsNothing);
    expect(find.text('Recent Activity'), findsOneWidget);
  });

  testWidgets('back from a tab goes Home; editor returns to its origin', (
    tester,
  ) async {
    await pumpShell(tester);

    // Go to Records tab, open the editor, back → Records.
    await tester.tap(find.text('Records'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Transactions —'), findsOneWidget);
    await tester.tap(find.text('Add Entry'));
    await tester.pumpAndSettle();
    expect(find.text('Add Expense'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Save Entry'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Save Entry'), findsOneWidget);
    await systemBack(tester);
    expect(find.textContaining('Transactions —'), findsOneWidget);

    // Back from Records tab → Home.
    await systemBack(tester);
    expect(find.text('Recent Activity'), findsOneWidget);
  });
}
