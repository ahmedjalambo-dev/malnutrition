import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:malnutrition/main.dart';
import 'package:malnutrition/settings/language_store.dart';
import 'package:malnutrition_zscore/malnutrition_calculator.dart';

import 'helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Proves loadCalculator() finds the package assets when used from the app
  // (keys are prefixed with packages/malnutrition_zscore/).
  test('loadCalculator() loads the bundled tables from the app', () async {
    final calc = await loadCalculator();
    final r = calc.assess(AssessmentInput(
      sex: Sex.male,
      birthDate: DateTime(2016, 3, 1),
      measureDate: DateTime(2026, 6, 1),
      weightKg: 25,
      heightCm: 135,
      muacMm: 165,
    ));
    expect(r.ageMonths, 123);
    expect(r.bmi, 13.7);
    expect(r.bmiStatus, NutritionStatus.mam);
  });

  // Regression: the app once loaded the tables before Flutter had started
  // and opened on the error screen. Start the app exactly as main() does,
  // with the real default loader.
  testWidgets('the app starts on the input screen with the real tables',
      (tester) async {
    useTallScreen(tester);
    await tester.runAsync(() async {
      await tester.pumpWidget(MalnutritionApp(languageStore: MemoryLanguageStore()));
      await Future<void>.delayed(const Duration(seconds: 2));
    });
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('loadError')), findsNothing);
    expect(find.byKey(const Key('calculateButton')), findsOneWidget);
  });

  testWidgets('a failed load shows the Arabic error screen', (tester) async {
    await tester.pumpWidget(
        MalnutritionApp(
            loader: () => Future.error(StateError('missing')),
            languageStore: MemoryLanguageStore('ar')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('loadError')), findsOneWidget);
    expect(find.textContaining('تعذّر تحميل جداول الدليل'), findsOneWidget);
  });
}
