import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:malnutrition/input_parsing.dart';

void main() {
  group('DateInputFormatter.format', () {
    String f(String s) => DateInputFormatter.format(s);

    test('adds slashes while typing', () {
      expect(f('0'), '0');
      expect(f('01'), '01');
      expect(f('010'), '01/0');
      expect(f('0103'), '01/03');
      expect(f('01032'), '01/03/2');
      expect(f('01032016'), '01/03/2016');
    });
    test('at most 8 digits', () => expect(f('010320169'), '01/03/2016'));
    test('Arabic-Indic digits', () => expect(f('٠١٠٣٢٠١٦'), '01/03/2016'));
    test('typed separators pad single digits', () {
      expect(f('1/'), '01/');
      expect(f('1/3/2016'), '01/03/2016');
      expect(f('1.3.2016'), '01/03/2016');
    });
    test('already formatted text stays the same (backspace works)', () {
      expect(f('01/03/2016'), '01/03/2016');
      expect(f('01/03/201'), '01/03/201');
      expect(f('01/'), '01/');
      expect(f('01'), '01');
    });
  });

  group('parseDmy', () {
    test('valid date', () {
      final r = parseDmy('01/03/2016');
      expect(r.date, DateTime(2016, 3, 1));
      expect(r.error, isNull);
    });
    test('incomplete', () {
      expect(parseDmy('').error, DateError.incomplete);
      expect(parseDmy('01/03').error, DateError.incomplete);
      expect(parseDmy('01/03/201').error, DateError.incomplete);
    });
    test('dates that do not exist', () {
      expect(parseDmy('31/02/2016').error, DateError.invalid);
      expect(parseDmy('29/02/2015').error, DateError.invalid);
      expect(parseDmy('01/13/2016').error, DateError.invalid);
      expect(parseDmy('00/03/2016').error, DateError.invalid);
    });
    test('29 February in a leap year is fine', () {
      expect(parseDmy('29/02/2016').date, DateTime(2016, 2, 29));
    });
  });

  group('Arabic date order on screen', () {
    test('formatter with rtl adds the marks; parse ignores them', () {
      final t = DateInputFormatter.format('15122026', rtl: true);
      expect(t, '15‏/12‏/2026');
      expect(parseDmy(t).date, DateTime(2026, 12, 15));
      // Backspace over the slash still works.
      expect(DateInputFormatter.format('15‏', rtl: true), '15');
      expect(formatDate(DateTime(2026, 12, 15), rtl: true), t);
    });

    // Lays the text out like the screen does and checks where the day and
    // the year end up: Arabic day on the right, English day on the left.
    double left(String text, TextDirection dir, int from, int to) {
      final p = TextPainter(
          text: TextSpan(text: text, style: const TextStyle(fontSize: 20)),
          textDirection: dir)
        ..layout();
      return p
          .getBoxesForSelection(TextSelection(baseOffset: from, extentOffset: to))
          .first
          .left;
    }

    test('Arabic: 15 on the right, 2026 on the left', () {
      final t = DateInputFormatter.format('15122026', rtl: true);
      final day = left(t, TextDirection.rtl, 0, 2);
      final year = left(t, TextDirection.rtl, t.length - 4, t.length);
      expect(day, greaterThan(year));
    });

    test('English: 15 on the left, 2026 on the right', () {
      const t = '15/12/2026';
      final day = left(t, TextDirection.ltr, 0, 2);
      final year = left(t, TextDirection.ltr, 6, 10);
      expect(day, lessThan(year));
    });
  });
}
