import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:malnutrition/screens/input_screen.dart';
import 'package:malnutrition/screens/result_screen.dart';
import 'package:malnutrition_zscore/malnutrition_calculator.dart';

import 'helpers.dart';

/// No layout overflow on a small phone with large text, in both languages.
void main() {
  final calc = buildCalculator();

  for (final locale in const [Locale('ar'), Locale('en')]) {
    testWidgets('input screen fits a small phone (${locale.languageCode})',
        (tester) async {
      useSmallPhone(tester);
      await tester.pumpWidget(wrap(
          InputScreen(
              calculator: calc,
              clock: () => DateTime(2026, 6, 1),
              initialBirthDate: DateTime(2008, 1, 1)),
          locale: locale,
          textScale: 1.3));
      await tester.tap(find.byKey(const Key('calculateButton')));
      await tester.pumpAndSettle();
      for (var i = 0; i < 6; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -500));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('result screen fits a small phone (${locale.languageCode})',
        (tester) async {
      useSmallPhone(tester);
      final i = AssessmentInput(
          sex: Sex.female,
          birthDate: DateTime(2016, 6, 1),
          measureDate: DateTime(2026, 12, 1),
          weightKg: 25,
          heightCm: 130,
          muacMm: 165,
          oedema: Oedema.plus3,
          winterClothes: true);
      await tester.pumpWidget(wrap(
          ResultScreen(
              result: calc.assess(i),
              sex: i.sex,
              measureDate: i.measureDate,
              weightEnteredKg: 25,
              heightCm: 130,
              muacMm: 165),
          locale: locale,
          textScale: 1.3));
      for (var k = 0; k < 8; k++) {
        await tester.drag(find.byType(ListView), const Offset(0, -500));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    });
  }
}
