import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:malnutrition/l10n/strings.dart';
import 'package:malnutrition/main.dart';
import 'package:malnutrition/settings/language_store.dart';

import 'helpers.dart';

const ar = AppStrings(true);

void main() {
  final calc = buildCalculator();
  late ValueNotifier<bool> ready;
  late int reloads;

  Future<void> start(WidgetTester tester) async {
    useTallScreen(tester);
    ready = ValueNotifier(false);
    reloads = 0;
    await tester.pumpWidget(MalnutritionApp(
      loader: () async => calc,
      languageStore: MemoryLanguageStore('ar'),
      updateReady: ready,
      reload: () => reloads++,
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('no bar until a new version is ready', (tester) async {
    await start(tester);
    expect(find.byKey(const Key('updateBanner')), findsNothing);
    ready.value = true;
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('updateBanner')), findsOneWidget);
    expect(find.text(ar.updateReady), findsOneWidget);
  });

  testWidgets('empty form: "Update" reloads at once', (tester) async {
    await start(tester);
    ready.value = true;
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('updateNow')));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(reloads, 1);
  });

  testWidgets('form with data: asks first; Cancel keeps it, Update reloads',
      (tester) async {
    await start(tester);
    await tester.enterText(find.byKey(const Key('weightField')), '25');
    ready.value = true;
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('updateNow')));
    await tester.pumpAndSettle();
    expect(find.text(ar.updateConfirmTitle), findsOneWidget);
    await tester.tap(find.text(ar.cancel));
    await tester.pumpAndSettle();
    expect(reloads, 0);
    expect(find.text('25'), findsOneWidget);

    await tester.tap(find.byKey(const Key('updateNow')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirmUpdate')));
    await tester.pumpAndSettle();
    expect(reloads, 1);
  });

  testWidgets('Android app (no update signal): no bar', (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(MalnutritionApp(
        loader: () async => calc, languageStore: MemoryLanguageStore()));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('updateBanner')), findsNothing);
  });
}
