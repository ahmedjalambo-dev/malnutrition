import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:malnutrition/input_parsing.dart';
import 'package:malnutrition/l10n/strings.dart';
import 'package:malnutrition/main.dart';
import 'package:malnutrition/screens/input_screen.dart';
import 'package:malnutrition/settings/language_store.dart';
import 'package:malnutrition/widgets/selectors.dart';
import 'package:malnutrition_zscore/malnutrition_calculator.dart';

import 'helpers.dart';

const ar = AppStrings(true);
const en = AppStrings(false);

void main() {
  final calc = buildCalculator();
  DateTime june2026() => DateTime(2026, 6, 1);

  TextDirection direction(WidgetTester tester) =>
      Directionality.of(tester.element(find.byKey(const Key('calculateButton'))));

  testWidgets('opens in English (left-to-right) when nothing is saved',
      (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(MalnutritionApp(
        loader: () async => calc, languageStore: MemoryLanguageStore()));
    await tester.pumpAndSettle();

    expect(find.text(en.appTitle), findsOneWidget);
    expect(find.text(en.calculate), findsOneWidget);
    expect(find.byKey(const Key('footer')), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(direction(tester), TextDirection.ltr);
  });

  testWidgets('language toggle switches to Arabic (RTL) and back, and is saved',
      (tester) async {
    useTallScreen(tester);
    final store = MemoryLanguageStore();
    await tester.pumpWidget(
        MalnutritionApp(loader: () async => calc, languageStore: store));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('languageToggle')));
    await tester.pumpAndSettle();
    expect(find.text(ar.calculate), findsOneWidget);
    expect(find.text(ar.boy), findsOneWidget);
    expect(direction(tester), TextDirection.rtl);
    expect(store.saved, 'ar');

    await tester.tap(find.byKey(const Key('languageToggle')));
    await tester.pumpAndSettle();
    expect(find.text(en.calculate), findsOneWidget);
    expect(store.saved, 'en');
  });

  testWidgets('remembered Arabic: opens straight in Arabic (RTL)',
      (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(MalnutritionApp(
        loader: () async => calc, languageStore: MemoryLanguageStore('ar')));
    // No English input screen is ever shown before Arabic.
    await tester.pump();
    expect(find.text(en.calculate), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text(ar.calculate), findsOneWidget);
    expect(direction(tester), TextDirection.rtl);
  });

  testWidgets('empty form shows clear Arabic errors; MUAC is optional',
      (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(wrap(InputScreen(calculator: calc)));
    await tester.tap(find.byKey(const Key('calculateButton')));
    await tester.pumpAndSettle();

    expect(find.text(ar.errSex), findsOneWidget);
    expect(find.text(ar.errBirthDate), findsOneWidget);
    // Weight and height required; MUAC is not.
    expect(find.text('هذا الحقل مطلوب.'), findsNWidgets(2));
    expect(textIn('muacField', 'مطلوب'), findsNothing);
    expect(find.byKey(const Key('overallCard')), findsNothing);
  });

  testWidgets('age line under date of birth: 10 years 3 months = 123',
      (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(wrap(InputScreen(
        calculator: calc,
        clock: june2026,
        initialBirthDate: DateTime(2016, 3, 1))));

    final line = tester.widget<Text>(find.byKey(const Key('ageLine'))).data!;
    expect(line, contains('10 سنوات و3 أشهر'));
    expect(line, contains('123 شهراً'));
    expect(textIn('measureDateField', '01‏/06‏/2026'), findsOneWidget);
  });

  for (final (label, birth) in [
    ('over 17 years', DateTime(2008, 1, 1)),
    ('under 5 years', DateTime(2022, 1, 1)),
  ]) {
    testWidgets('age $label: says the guideline covers 5-17 years only',
        (tester) async {
      useTallScreen(tester);
      await tester.pumpWidget(wrap(InputScreen(
          calculator: calc, clock: june2026, initialBirthDate: birth)));
      expect(find.text(ar.errAgeRange), findsOneWidget);

      await tester.tap(find.text(ar.boy));
      await tester.enterText(find.byKey(const Key('weightField')), '30');
      await tester.enterText(find.byKey(const Key('heightField')), '140');
      await tester.tap(find.byKey(const Key('calculateButton')));
      await tester.pumpAndSettle();
      expect(find.text(ar.errAgeRange), findsOneWidget);
      expect(find.byKey(const Key('overallCard')), findsNothing);
    });
  }

  testWidgets('number format: one decimal, whole MUAC, plausible ranges',
      (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(wrap(InputScreen(
        calculator: calc,
        clock: june2026,
        initialBirthDate: DateTime(2016, 3, 1))));
    await tester.tap(find.text(ar.boy));
    await tester.enterText(find.byKey(const Key('weightField')), '25.45');
    await tester.enterText(find.byKey(const Key('heightField')), '300');
    await tester.enterText(find.byKey(const Key('muacField')), '16.5');
    await tester.tap(find.byKey(const Key('calculateButton')));
    await tester.pumpAndSettle();

    expect(textIn('weightField', 'رقم عشري واحد فقط'), findsOneWidget);
    expect(textIn('heightField', ar.rangeHeight()), findsOneWidget);
    expect(textIn('muacField', 'بدون كسور'), findsOneWidget);
    expect(find.byKey(const Key('overallCard')), findsNothing);
  });

  testWidgets('MUAC in cm by mistake is caught', (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(wrap(InputScreen(
        calculator: calc,
        clock: june2026,
        initialBirthDate: DateTime(2016, 3, 1))));
    await tester.tap(find.text(ar.boy));
    await tester.enterText(find.byKey(const Key('weightField')), '25');
    await tester.enterText(find.byKey(const Key('heightField')), '135');
    await tester.enterText(find.byKey(const Key('muacField')), '16');
    await tester.tap(find.byKey(const Key('calculateButton')));
    await tester.pumpAndSettle();
    expect(textIn('muacField', ar.rangeMuac()), findsOneWidget);
  });

  testWidgets('sex tiles select one sex at a time', (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(wrap(InputScreen(calculator: calc)));
    Sex? selected() =>
        tester.widget<SexSelector>(find.byKey(const Key('sexField'))).value;
    expect(selected(), isNull);
    await tester.tap(find.byKey(const Key('sexFemale')));
    await tester.pump();
    expect(selected(), Sex.female);
    await tester.tap(find.byKey(const Key('sexMale')));
    await tester.pump();
    expect(selected(), Sex.male);
  });

  testWidgets('clear button asks first, then empties the form', (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(wrap(InputScreen(
        calculator: calc,
        clock: june2026,
        initialBirthDate: DateTime(2016, 3, 1))));
    await tester.enterText(find.byKey(const Key('weightField')), '25');

    // Cancel keeps the data.
    await tester.tap(find.byKey(const Key('clearButton')));
    await tester.pumpAndSettle();
    expect(find.text(ar.clearConfirmTitle), findsOneWidget);
    await tester.tap(find.text(ar.cancel));
    await tester.pumpAndSettle();
    expect(find.text('25'), findsOneWidget);

    // Confirm clears it.
    await tester.tap(find.byKey(const Key('clearButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirmClear')));
    await tester.pumpAndSettle();
    expect(find.text('25'), findsNothing);
    expect(find.byKey(const Key('ageLine')), findsNothing);
  });

  testWidgets('empty form: clear button does nothing (no dialog)',
      (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(wrap(InputScreen(calculator: calc)));
    await tester.tap(find.byKey(const Key('clearButton')));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('calculate button is visible on a small phone without scrolling',
      (tester) async {
    useSmallPhone(tester);
    await tester.pumpWidget(wrap(InputScreen(calculator: calc)));
    final r = tester.getRect(find.byKey(const Key('calculateButton')));
    expect(r.bottom, lessThanOrEqualTo(740));
    expect(r.top, greaterThan(600));
  });

  group('typed date of birth', () {
    Future<void> typeBirth(WidgetTester tester, String text) async {
      await tester.enterText(find.byKey(const Key('birthDateField')), text);
      await tester.pump();
    }

    String fieldText(WidgetTester tester) => tester
        .widget<TextField>(find.descendant(
            of: find.byKey(const Key('birthDateField')),
            matching: find.byType(TextField)))
        .controller!
        .text;

    testWidgets('8 digits in Arabic -> 01/03/2016 and the age shows',
        (tester) async {
      useTallScreen(tester);
      await tester.pumpWidget(
          wrap(InputScreen(calculator: calc, clock: june2026)));
      await typeBirth(tester, '01032016');
      // Arabic: day on the right, so the RTL marks are in the text.
      expect(fieldText(tester), '01‏/03‏/2016');
      expect(stripMarks(fieldText(tester)), '01/03/2016');
      final line = tester.widget<Text>(find.byKey(const Key('ageLine'))).data!;
      expect(line, contains('10 سنوات و3 أشهر'));
      expect(line, contains('123 شهراً'));
    });

    testWidgets('Arabic-Indic digits work the same', (tester) async {
      useTallScreen(tester);
      await tester.pumpWidget(
          wrap(InputScreen(calculator: calc, clock: june2026)));
      await typeBirth(tester, '٠١٠٣٢٠١٦');
      expect(stripMarks(fieldText(tester)), '01/03/2016');
      expect(find.byKey(const Key('ageLine')), findsOneWidget);
    });

    testWidgets('English works the same', (tester) async {
      useTallScreen(tester);
      await tester.pumpWidget(wrap(
          InputScreen(calculator: calc, clock: june2026),
          locale: const Locale('en')));
      await typeBirth(tester, '1/3/2016');
      expect(fieldText(tester), '01/03/2016');
      expect(tester.widget<Text>(find.byKey(const Key('ageLine'))).data,
          contains('10 years 3 months'));
    });

    testWidgets('31/02/2016 is flagged at once as a date that does not exist',
        (tester) async {
      useTallScreen(tester);
      await tester.pumpWidget(
          wrap(InputScreen(calculator: calc, clock: june2026)));
      await typeBirth(tester, '31022016');
      expect(find.text(ar.errDateInvalid), findsOneWidget);
      expect(find.byKey(const Key('ageLine')), findsNothing);
    });

    testWidgets('incomplete date: "complete the date" on Calculate',
        (tester) async {
      useTallScreen(tester);
      await tester.pumpWidget(
          wrap(InputScreen(calculator: calc, clock: june2026)));
      await typeBirth(tester, '0103');
      expect(find.text(ar.errDateIncomplete), findsNothing); // not while typing
      await tester.tap(find.byKey(const Key('calculateButton')));
      await tester.pumpAndSettle();
      expect(find.text(ar.errDateIncomplete), findsOneWidget);
    });

    testWidgets('calendar button opens the calendar without the pencil',
        (tester) async {
      useTallScreen(tester);
      await tester.pumpWidget(
          wrap(InputScreen(calculator: calc, clock: june2026)));
      await tester.tap(find.byKey(const Key('birthCalendarButton')));
      await tester.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsOneWidget);
      expect(find.byIcon(Icons.edit_outlined), findsNothing);
      expect(find.byIcon(Icons.edit), findsNothing);
    });

    testWidgets('date field reads right-to-left in Arabic, left-to-right in English',
        (tester) async {
      useTallScreen(tester);
      await tester.pumpWidget(
          wrap(InputScreen(calculator: calc, clock: june2026)));
      TextField field() => tester.widget<TextField>(find.descendant(
          of: find.byKey(const Key('birthDateField')),
          matching: find.byType(TextField)));
      expect(field().textDirection, TextDirection.rtl);

      await tester.pumpWidget(wrap(
          InputScreen(calculator: calc, clock: june2026),
          locale: const Locale('en')));
      await tester.pumpAndSettle();
      expect(field().textDirection, TextDirection.ltr);
    });

    testWidgets('switching language keeps the typed date, re-ordered',
        (tester) async {
      useTallScreen(tester);
      await tester.pumpWidget(MalnutritionApp(
          loader: () async => calc,
          clock: june2026,
          languageStore: MemoryLanguageStore('ar')));
      await tester.pumpAndSettle();
      await typeBirth(tester, '15122016');
      expect(fieldText(tester), '15‏/12‏/2016');

      await tester.tap(find.byKey(const Key('languageToggle')));
      await tester.pumpAndSettle();
      expect(fieldText(tester), '15/12/2016');
      expect(find.byKey(const Key('ageLine')), findsOneWidget);

      await tester.tap(find.byKey(const Key('languageToggle')));
      await tester.pumpAndSettle();
      expect(fieldText(tester), '15‏/12‏/2016');
    });
  });
}
