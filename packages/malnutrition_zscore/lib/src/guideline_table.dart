/// The z-score tables exactly as printed in the guideline
/// (Annex 1 pages 7-14 for BMI-for-age, Annex 2 pages 15-18 for
/// weight-for-age). These tables DECIDE the classification.
class GuidelineRow {
  final int month;

  /// Values at -3, -2, -1, 0 (median), +1, +2, +3 SD, as printed.
  final List<double> sd;

  const GuidelineRow(this.month, this.sd);

  double get minus3 => sd[0];
  double get minus2 => sd[1];
}

class GuidelineTable {
  final String indicator;
  final String sex;
  final int minMonth;
  final int maxMonth;
  final Map<int, GuidelineRow> _rows;

  GuidelineTable._(
      this.indicator, this.sex, this.minMonth, this.maxMonth, this._rows);

  factory GuidelineTable.fromJson(Map<String, dynamic> json) {
    final rows = <int, GuidelineRow>{};
    for (final r in (json['rows'] as List)) {
      final list = (r as List).map((e) => (e as num).toDouble()).toList();
      final month = list[0].toInt();
      rows[month] = GuidelineRow(month, list.sublist(1));
    }
    return GuidelineTable._(
      json['indicator'] as String,
      json['sex'] as String,
      json['minMonth'] as int,
      json['maxMonth'] as int,
      rows,
    );
  }

  GuidelineRow? rowFor(int ageMonths) => _rows[ageMonths];

  Iterable<GuidelineRow> get rows => _rows.values;
}
