import 'dart:math' as math;

/// One row of a WHO LMS reference table (one month of age).
class LmsRow {
  final int month;
  final double l;
  final double m;
  final double s;

  const LmsRow(this.month, this.l, this.m, this.s);

  /// Measurement value (BMI or weight) that sits exactly at z-score [z].
  /// This is how the printed tables (-3 SD ... +3 SD) are produced.
  double valueAtZ(double z) {
    if (l.abs() < 1e-12) return m * math.exp(s * z);
    return m * math.pow(1 + l * s * z, 1 / l).toDouble();
  }

  /// WHO LMS z-score with the WHO 2007 restriction for |z| > 3.
  /// Applies to BMI-for-age and weight-for-age (not height-for-age).
  /// Source: WHO, "Computation of centiles and z-scores" (5-19 years).
  double zScore(double x) {
    double z;
    if (l.abs() < 1e-12) {
      z = math.log(x / m) / s;
    } else {
      z = (math.pow(x / m, l).toDouble() - 1) / (l * s);
    }
    if (z > 3) {
      final sd3 = valueAtZ(3);
      final sd23 = sd3 - valueAtZ(2);
      z = 3 + (x - sd3) / sd23;
    } else if (z < -3) {
      final sd3 = valueAtZ(-3);
      final sd23 = valueAtZ(-2) - sd3;
      z = -3 + (x - sd3) / sd23;
    }
    return z;
  }
}

/// A whole reference table for one indicator and one sex.
class LmsTable {
  final String indicator; // "bmi-for-age" or "weight-for-age"
  final String sex; // "male" or "female"
  final int minMonth;
  final int maxMonth;
  final Map<int, LmsRow> _rows;

  LmsTable._(this.indicator, this.sex, this.minMonth, this.maxMonth, this._rows);

  /// Builds a table from the JSON files in assets/who/.
  factory LmsTable.fromJson(Map<String, dynamic> json) {
    final rows = <int, LmsRow>{};
    for (final r in (json['rows'] as List)) {
      final list = (r as List).map((e) => (e as num).toDouble()).toList();
      final month = list[0].toInt();
      rows[month] = LmsRow(month, list[1], list[2], list[3]);
    }
    return LmsTable._(
      json['indicator'] as String,
      json['sex'] as String,
      json['minMonth'] as int,
      json['maxMonth'] as int,
      rows,
    );
  }

  bool covers(int ageMonths) => ageMonths >= minMonth && ageMonths <= maxMonth;

  /// Row for an age in completed months, or null when outside the table.
  LmsRow? rowFor(int ageMonths) => _rows[ageMonths];

  Iterable<LmsRow> get rows => _rows.values;
}
