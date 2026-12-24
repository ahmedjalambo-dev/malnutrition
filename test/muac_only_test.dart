import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:malnutrition/input_parsing.dart';
import 'package:malnutrition/l10n/strings.dart';
import 'package:malnutrition/screens/input_screen.dart';
import 'package:malnutrition/screens/result_screen.dart';
import 'package:malnutrition/widgets/fields.dart';
import 'package:malnutrition/widgets/selectors.dart';
import 'package:malnutrition_zscore/malnutrition_calculator.dart';

import 'helpers.dart';

/// "Weight or height cannot be measured": the child is assessed on MUAC only
/// (guideline page 3).
void main() {
  final calc = buildCalculator();
  const ar = AppStrings(true);
  const en = AppStrings(false);

  // 8 years 0 months: MUAC SAM < 150, MAM < 155.
  Future<void> openForm(WidgetTester tester, {String lang = 'ar'}) async {
    await tester.pumpWidget(wrap(
        InputScreen(
            calculator: calc,
            clock: () => DateTime(2026, 6, 1),
            initialBirthDate: DateTime(2018, 6, 1)),
        locale: Locale(lang)));
    await tester.tap(find.text(AppStrings(lang == 'ar').boy));
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String key, String text) =>
      tester.enterText(find.byKey(Key(key)), text);

  String? tagOf(WidgetTester tester, String key) =>
      tester.widget<NumberField>(find.byKey(Key(key))).tag;

  testWidgets('switch off: weight and height stay required', (tester) async {
    useTallScreen(tester);
    await openForm(tester);
    await type(tester, 'muacField', '152');
    await tapKey(tester, 'calculateButton');
    expect(find.byType(ResultScreen), findsNothing);
    expect(find.text(ar.numberError(NumberError.empty, '')), findsNWidgets(2));
  });

  testWidgets('switch on: the "Optional" tag moves and MUAC is required',
      (tester) async {
    useTallScreen(tester);
    await openForm(tester);
    expect(tagOf(tester, 'muacField'), ar.optional);
    expect(tagOf(tester, 'weightField'), isNull);

    await tapKey(tester, 'notMeasurableField');
    expect(tagOf(tester, 'muacField'), isNull);
    expect(tagOf(tester, 'weightField'), ar.optional);
    expect(tagOf(tester, 'heightField'), ar.optional);

    await tapKey(tester, 'calculateButton');
    expect(find.byType(ResultScreen), findsNothing);
    expect(find.text(ar.errMuacRequired), findsOneWidget);

    // A typed value is still checked.
    await type(tester, 'muacField', '152');
    await type(tester, 'weightField', '2');
    await tapKey(tester, 'calculateButton');
    expect(find.text(ar.rangeWeight()), findsOneWidget);
  });

  for (final (lang, s) in [('ar', ar), ('en', en)]) {
    testWidgets('MUAC only result ($lang), then "New child" resets the switch',
        (tester) async {
      useTallScreen(tester);
      await openForm(tester, lang: lang);
      await tapKey(tester, 'notMeasurableField');
      await type(tester, 'muacField', '152');
      await tapKey(tester, 'calculateButton');

      expect(find.byType(ResultScreen), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const Key('overallText'))).data,
          s.statusName(NutritionStatus.mam));
      expect(textIn('bmiForAge', s.notMeasured), findsOneWidget);
      expect(textIn('weightForAge', s.notMeasured), findsOneWidget);
      expect(textIn('muac', '152'), findsOneWidget);
      expect(find.text(s.notice(Notice.weightHeightNotMeasured)),
          findsOneWidget);
      for (final k in ['weightUsed', 'heightUsed', 'bmi']) {
        expect(find.byKey(Key(k)), findsNothing);
      }
      expect(find.text(s.measurements), findsNothing);

      await tapKey(tester, 'newChildButton');
      expect(
          tester
              .widget<SwitchRow>(find.byKey(const Key('notMeasurableField')))
              .value,
          isFalse);
    });
  }

  testWidgets('weight without height: weight-for-age is shown and counts',
      (tester) async {
    useTallScreen(tester);
    await openForm(tester);
    await tapKey(tester, 'notMeasurableField');
    await type(tester, 'weightField', '19.4');
    await type(tester, 'muacField', '160');
    await tapKey(tester, 'calculateButton');
    expect(textIn('weightForAge', 'z-score'), findsOneWidget);
    expect(textIn('bmiForAge', ar.notMeasured), findsOneWidget);
    expect(textIn('weightUsed', '19.4'), findsOneWidget);
    expect(find.byKey(const Key('heightUsed')), findsNothing);
    expect(tester.widget<Text>(find.byKey(const Key('overallText'))).data,
        ar.statusName(NutritionStatus.mam));
  });

  testWidgets('switch on but everything measured: normal full assessment',
      (tester) async {
    useTallScreen(tester);
    await openForm(tester);
    await tapKey(tester, 'notMeasurableField');
    await type(tester, 'weightField', '25');
    await type(tester, 'heightField', '125');
    await tapKey(tester, 'calculateButton');
    expect(textIn('bmi', '16.0'), findsOneWidget);
    expect(find.text(ar.notice(Notice.weightHeightNotMeasured)), findsNothing);
  });

  for (final lang in ['ar', 'en']) {
    testWidgets('fits a small phone with large text ($lang)', (tester) async {
      useSmallPhone(tester);
      final s = AppStrings(lang == 'ar');
      await tester.pumpWidget(wrap(
          InputScreen(
              calculator: calc,
              clock: () => DateTime(2026, 6, 1),
              initialBirthDate: DateTime(2018, 6, 1)),
          locale: Locale(lang),
          textScale: 1.3));
      final toggle = find.text(s.notMeasurable);
      await tester.scrollUntilVisible(toggle, 200,
          scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(wrap(
          ResultScreen(
              key: UniqueKey(),
              result: calc.assess(AssessmentInput(
                  sex: Sex.male,
                  birthDate: DateTime(2018, 6, 1),
                  measureDate: DateTime(2026, 6, 1),
                  muacMm: 152)),
              sex: Sex.male,
              measureDate: DateTime(2026, 6, 1),
              muacMm: 152),
          locale: Locale(lang),
          textScale: 1.3));
      await tester.pumpAndSettle();
      for (var i = 0; i < 5; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -400));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    });
  }
}
