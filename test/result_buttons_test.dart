import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:malnutrition/screens/result_screen.dart';
import 'package:malnutrition_zscore/malnutrition_calculator.dart';

import 'helpers.dart';

/// The result screen's two buttons always show their whole label. Uses the
/// app's real fonts, because the default test font is much wider.
void main() {
  final calc = buildCalculator();

  setUpAll(() async {
    for (final (family, file) in const [
      ('Inter', 'Inter/Inter-SemiBold.ttf'),
      ('Vazirmatn', 'Vazirmatn/Vazirmatn-NL-SemiBold.ttf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load('assets/fonts/$file')))
          .load();
    }
  });

  for (final lang in ['ar', 'en']) {
    for (final (scale, stacked) in [(1.0, false), (1.3, true), (2.0, true)]) {
      testWidgets('$lang, text x$scale: ${stacked ? 'stacked' : 'side by side'}',
          (tester) async {
        useSmallPhone(tester);
        final i = AssessmentInput(
            sex: Sex.female,
            birthDate: DateTime(2016, 6, 1),
            measureDate: DateTime(2026, 6, 1),
            weightKg: 25,
            heightCm: 130);
        await tester.pumpWidget(wrap(
            ResultScreen(
                result: calc.assess(i),
                sex: i.sex,
                measureDate: i.measureDate,
                weightEnteredKg: 25,
                heightCm: 130),
            locale: Locale(lang),
            textScale: scale));

        final edit = find.byKey(const Key('editButton'));
        final newChild = find.byKey(const Key('newChildButton'));
        expect(tester.getTopLeft(newChild).dy > tester.getTopLeft(edit).dy,
            stacked);
        for (final button in [edit, newChild]) {
          final label = tester.renderObject<RenderParagraph>(find.descendant(
              of: find.descendant(of: button, matching: find.byType(Text)),
              matching: find.byType(RichText)));
          // Full label on one line: as wide as it wants to be.
          expect(label.size.width,
              greaterThanOrEqualTo(label.getMaxIntrinsicWidth(double.infinity)));
        }
        expect(tester.takeException(), isNull);
      });
    }
  }
}
