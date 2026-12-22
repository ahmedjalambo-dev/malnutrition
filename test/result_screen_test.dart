import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:malnutrition/l10n/strings.dart';
import 'package:malnutrition/screens/input_screen.dart';
import 'package:malnutrition/screens/result_screen.dart';
import 'package:malnutrition/widgets/selectors.dart';
import 'package:malnutrition_zscore/malnutrition_calculator.dart';

import 'helpers.dart';

const ar = AppStrings(true);

void main() {
  final calc = buildCalculator();

  Future<void> showResult(WidgetTester tester, AssessmentInput i) async {
    useTallScreen(tester);
    await tester.pumpWidget(wrap(ResultScreen(
      result: calc.assess(i),
      sex: i.sex,
      measureDate: i.measureDate,
      weightEnteredKg: i.weightKg,
      heightCm: i.heightCm,
      muacMm: i.muacMm,
    )));
  }

  String overall(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const Key('overallText'))).data!;
  String eligible(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const Key('eligibleValue'))).data!;

  testWidgets(
      'case 1 end to end: boy 10:3, 25 kg, 135 cm, MUAC 165 -> MAM; '
      '"New child" clears the form', (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(wrap(InputScreen(
        calculator: calc,
        clock: () => DateTime(2026, 6, 1),
        initialBirthDate: DateTime(2016, 3, 1))));
    await tester.tap(find.text(ar.boy));
    // Arabic-Indic digits are accepted too.
    await tester.enterText(find.byKey(const Key('weightField')), '٢٥');
    await tester.enterText(find.byKey(const Key('heightField')), '135');
    await tester.enterText(find.byKey(const Key('muacField')), '165');
    await tester.tap(find.byKey(const Key('calculateButton')));
    await tester.pumpAndSettle();

    expect(find.byType(ResultScreen), findsOneWidget);
    expect(textIn('bmi', '13.7'), findsOneWidget);
    expect(textIn('bmiForAge', '-2.10'), findsOneWidget);
    expect(textIn('bmiForAge', ar.statusShort(NutritionStatus.mam)), findsOneWidget);
    expect(textIn('weightForAge', ar.wfaNotApplicable), findsOneWidget);
    expect(textIn('muac', ar.statusShort(NutritionStatus.mam)), findsOneWidget);
    expect(overall(tester), ar.statusName(NutritionStatus.mam));
    expect(eligible(tester), ar.yes);
    expect(find.byKey(const Key('referBanner')), findsNothing);
    expect(find.text(ar.footer), findsOneWidget);
    // The age 10:3 = 123 months.
    expect(find.textContaining('123'), findsWidgets);

    await tester.tap(find.byKey(const Key('newChildButton')));
    await tester.pumpAndSettle();
    expect(find.byType(ResultScreen), findsNothing);
    expect(find.byKey(const Key('ageLine')), findsNothing);
    for (final k in ['birthDateField', 'weightField', 'heightField', 'muacField']) {
      final field = tester.widget<TextField>(find.descendant(
          of: find.byKey(Key(k)), matching: find.byType(TextField)));
      expect(field.controller!.text, '');
    }
    expect(
        tester.widget<SexSelector>(find.byKey(const Key('sexField'))).value,
        isNull);
  });

  testWidgets('case 2: boy 5:1, 15.7 kg, 110 cm -> BMI 13.0 normal, on the '
      'cut-off line notice', (tester) async {
    await showResult(
        tester,
        AssessmentInput(
            sex: Sex.male,
            birthDate: DateTime(2021, 11, 1),
            measureDate: DateTime(2026, 12, 1),
            weightKg: 15.7,
            heightCm: 110));
    expect(textIn('bmi', '13.0'), findsOneWidget);
    expect(textIn('bmiForAge', '-2.03'), findsOneWidget);
    expect(textIn('bmiForAge', ar.statusShort(NutritionStatus.normal)), findsOneWidget);
    expect(overall(tester), ar.statusName(NutritionStatus.normal));
    expect(eligible(tester), ar.no);
    expect(find.text(ar.notice(Notice.onCutoffLine)), findsOneWidget);
    expect(textIn('muac', ar.muacNotMeasured), findsOneWidget);
  });

  testWidgets('case 3: girl 8:11, 28 kg, 135 cm, oedema + -> red inpatient '
      'banner on top, SAM, eligible yes', (tester) async {
    await showResult(
        tester,
        AssessmentInput(
            sex: Sex.female,
            birthDate: DateTime(2018, 1, 1),
            measureDate: DateTime(2026, 12, 1),
            weightKg: 28,
            heightCm: 135,
            oedema: Oedema.plus1));
    final banner = find.byKey(const Key('referBanner'));
    expect(banner, findsOneWidget);
    expect(tester.getTopLeft(banner).dy,
        lessThan(tester.getTopLeft(find.byKey(const Key('overallCard'))).dy));
    expect(find.descendant(
            of: banner, matching: find.text(ar.referInpatientBanner)),
        findsOneWidget);
    expect(find.descendant(
            of: banner,
            matching: find.text(ar.notice(Notice.oedemaReferInpatient))),
        findsOneWidget);
    expect(overall(tester), ar.statusName(NutritionStatus.sam));
    expect(eligible(tester), ar.yes);
    expect(textIn('bmi', '15.4'), findsOneWidget);
    expect(textIn('bmiForAge', ar.statusShort(NutritionStatus.normal)), findsOneWidget);
    expect(find.text(ar.notice(Notice.severeOedemaComplication)), findsNothing);
  });

  testWidgets('oedema +++ shows the complication notice in the banner',
      (tester) async {
    await showResult(
        tester,
        AssessmentInput(
            sex: Sex.female,
            birthDate: DateTime(2018, 1, 1),
            measureDate: DateTime(2026, 12, 1),
            weightKg: 28,
            heightCm: 135,
            oedema: Oedema.plus3));
    expect(
        find.descendant(
            of: find.byKey(const Key('referBanner')),
            matching: find.text(ar.notice(Notice.severeOedemaComplication))),
        findsOneWidget);
  });

  testWidgets('winter clothes: shows entered and used weight and the notice',
      (tester) async {
    await showResult(
        tester,
        AssessmentInput(
            sex: Sex.female,
            birthDate: DateTime(2016, 6, 1),
            measureDate: DateTime(2026, 12, 1),
            weightKg: 25,
            heightCm: 130,
            winterClothes: true));
    expect(textIn('weightUsed', '24.6'), findsOneWidget);
    expect(find.text(ar.weightEntered), findsOneWidget);
    expect(find.text(ar.notice(Notice.clothesCorrectionApplied)), findsOneWidget);
  });

  testWidgets('age 60 months: MUAC only notice, indicators not calculated',
      (tester) async {
    await showResult(
        tester,
        AssessmentInput(
            sex: Sex.male,
            birthDate: DateTime(2021, 12, 1),
            measureDate: DateTime(2026, 12, 1),
            weightKg: 17,
            heightCm: 108,
            muacMm: 128));
    expect(find.text(ar.notice(Notice.bmiStartsAt61Months)), findsOneWidget);
    expect(textIn('bmiForAge', ar.notCalculated60), findsOneWidget);
    expect(textIn('weightForAge', ar.notCalculated60), findsOneWidget);
    expect(overall(tester), ar.statusName(NutritionStatus.sam));
  });

  testWidgets('weight-for-age shown for 5-10 years', (tester) async {
    await showResult(
        tester,
        AssessmentInput(
            sex: Sex.female,
            birthDate: DateTime(2018, 1, 1),
            measureDate: DateTime(2026, 12, 1),
            weightKg: 28,
            heightCm: 135));
    expect(textIn('weightForAge', 'z-score'), findsOneWidget);
    expect(textIn('weightForAge', ar.wfaNotApplicable), findsNothing);
  });

  testWidgets('boy 14+ with MUAC just above the cut-off: borderline notice',
      (tester) async {
    await showResult(
        tester,
        AssessmentInput(
            sex: Sex.male,
            birthDate: DateTime(2012, 1, 1),
            measureDate: DateTime(2026, 12, 1),
            weightKg: 50,
            heightCm: 165,
            muacMm: 202));
    expect(find.text(ar.notice(Notice.borderlineMuacBoy14Plus)), findsOneWidget);
  });

  testWidgets('"Edit details" goes back with the form intact', (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(wrap(InputScreen(
        calculator: calc,
        clock: () => DateTime(2026, 6, 1),
        initialBirthDate: DateTime(2016, 3, 1))));
    await tester.tap(find.byKey(const Key('sexMale')));
    await tester.enterText(find.byKey(const Key('weightField')), '25');
    await tester.enterText(find.byKey(const Key('heightField')), '135');
    await tester.tap(find.byKey(const Key('calculateButton')));
    await tester.pumpAndSettle();
    expect(find.byType(ResultScreen), findsOneWidget);

    await tester.tap(find.byKey(const Key('editButton')));
    await tester.pumpAndSettle();
    expect(find.byType(ResultScreen), findsNothing);
    expect(find.text('25'), findsOneWidget);
    expect(find.text('135'), findsOneWidget);
    expect(find.byKey(const Key('ageLine')), findsOneWidget);
  });

  testWidgets('child summary: sex, age and measurement date', (tester) async {
    await showResult(
        tester,
        AssessmentInput(
            sex: Sex.female,
            birthDate: DateTime(2018, 1, 1),
            measureDate: DateTime(2026, 12, 1),
            weightKg: 28,
            heightCm: 135));
    final t = tester.widget<Text>(find.byKey(const Key('childSummary'))).data!;
    expect(t, contains(ar.girl));
    expect(t, contains('8 سنوات و11 شهراً'));
    expect(t, contains('01‏/12‏/2026'));
  });
}
