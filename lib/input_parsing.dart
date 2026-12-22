// UI helpers only: number parsing, date and age formatting.
// No clinical logic lives here; classification is done by the
// malnutrition_zscore package.

import 'package:flutter/services.dart';

/// Plausibility ranges. They mirror the checks in
/// MalnutritionCalculator.assess so the form can show a clear message
/// next to the field instead of failing on submit.
const double kWeightMinKg = 5;
const double kWeightMaxKg = 150;
const double kHeightMinCm = 70;
const double kHeightMaxCm = 220;
const int kMuacMinMm = 70;
const int kMuacMaxMm = 400;

enum NumberError { empty, invalid, tooManyDecimals, notWhole }

class ParsedNumber {
  final double? value;
  final NumberError? error;
  const ParsedNumber.ok(double this.value) : error = null;
  const ParsedNumber.fail(NumberError this.error) : value = null;
  bool get ok => error == null;
}

/// Converts Arabic-Indic and Persian digits to 0-9 and the Arabic
/// decimal mark or a comma to a dot.
String normalizeNumber(String raw) {
  final b = StringBuffer();
  for (final r in raw.trim().runes) {
    if (r >= 0x0660 && r <= 0x0669) {
      b.writeCharCode(0x30 + r - 0x0660);
    } else if (r >= 0x06F0 && r <= 0x06F9) {
      b.writeCharCode(0x30 + r - 0x06F0);
    } else if (r == 0x066B || r == 0x2C) {
      b.write('.');
    } else {
      b.writeCharCode(r);
    }
  }
  return b.toString();
}

final _oneDecimal = RegExp(r'^\d+(\.\d)?$');
final _anyDecimal = RegExp(r'^\d+(\.\d*)?$|^\.\d+$');
final _whole = RegExp(r'^\d+$');

/// A number with at most one decimal (weight, height).
ParsedNumber parseOneDecimal(String raw) {
  final s = normalizeNumber(raw);
  if (s.isEmpty) return const ParsedNumber.fail(NumberError.empty);
  if (_oneDecimal.hasMatch(s)) return ParsedNumber.ok(double.parse(s));
  if (_anyDecimal.hasMatch(s)) {
    return const ParsedNumber.fail(NumberError.tooManyDecimals);
  }
  return const ParsedNumber.fail(NumberError.invalid);
}

/// A whole number (MUAC in mm).
ParsedNumber parseWhole(String raw) {
  final s = normalizeNumber(raw);
  if (s.isEmpty) return const ParsedNumber.fail(NumberError.empty);
  if (_whole.hasMatch(s)) return ParsedNumber.ok(double.parse(s));
  if (_anyDecimal.hasMatch(s)) {
    return const ParsedNumber.fail(NumberError.notWhole);
  }
  return const ParsedNumber.fail(NumberError.invalid);
}

String two(int n) => n.toString().padLeft(2, '0');

/// Right-to-left mark. Placed after the day and the month so an Arabic
/// date reads from the right: day on the right, year on the left
/// (the same trick Flutter's own Arabic date format uses).
const String rlm = '‏';

/// dd/MM/yyyy. With [rtl] the day sits on the right in Arabic text.
String formatDate(DateTime d, {bool rtl = false}) {
  final sep = rtl ? '$rlm/' : '/';
  return '${two(d.day)}$sep${two(d.month)}$sep${d.year}';
}

/// Removes the invisible direction marks (for parsing and tests).
String stripMarks(String s) => s.replaceAll(RegExp('[‎‏]'), '');

/// Left-to-right mark: keeps "-2.10" from showing as "2.10-" inside
/// right-to-left Arabic text.
const String lrm = '‎';

String ltr(String s) => '$lrm$s$lrm';

/// z-score with 2 decimals, e.g. "-2.10".
String formatZ(double z) => ltr(z.toStringAsFixed(2));

/// One decimal, e.g. "13.7".
String formatOneDecimal(double x) => ltr(x.toStringAsFixed(1));

// ---- Typed dates (dd/mm/yyyy) ----

/// Formats a typed date as dd/mm/yyyy while the nurse types:
/// "01032016" -> "01/03/2016". Arabic-Indic digits are accepted, and a
/// typed separator after a single digit pads it ("1/3/2016" -> "01/03/2016").
class DateInputFormatter extends TextInputFormatter {
  /// Arabic: keep the day on the right while typing.
  final bool rtl;
  DateInputFormatter({this.rtl = false});

  static String format(String raw, {bool rtl = false}) {
    final segs = <String>[''];
    for (final ch in normalizeNumber(raw).split('')) {
      if (RegExp(r'\d').hasMatch(ch)) {
        final max = segs.length < 3 ? 2 : 4;
        if (segs.last.length == max) {
          if (segs.length == 3) continue; // year full: ignore extra digits
          segs.add('');
        }
        segs[segs.length - 1] += ch;
      } else if ('/.-'.contains(ch)) {
        if (segs.length < 3 && segs.last.isNotEmpty) {
          segs[segs.length - 1] = segs.last.padLeft(2, '0');
          segs.add('');
        }
      }
    }
    return segs.join(rtl ? '$rlm/' : '/');
  }

  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    final text = format(newValue.text, rtl: rtl);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

enum DateError { incomplete, invalid }

/// Reads dd/mm/yyyy. Catches dates that do not exist (31/02, month 13).
({DateTime? date, DateError? error}) parseDmy(String raw) {
  final m = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$')
      .firstMatch(normalizeNumber(stripMarks(raw)));
  if (m == null) return (date: null, error: DateError.incomplete);
  final d = int.parse(m[1]!), mo = int.parse(m[2]!), y = int.parse(m[3]!);
  if (y < 1900 || mo < 1 || mo > 12 || d < 1) {
    return (date: null, error: DateError.invalid);
  }
  final date = DateTime(y, mo, d);
  if (date.day != d || date.month != mo) {
    return (date: null, error: DateError.invalid);
  }
  return (date: date, error: null);
}
