import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:malnutrition_zscore/src/assessment.dart';
import 'package:malnutrition_zscore/src/guideline_table.dart';
import 'package:malnutrition_zscore/src/lms.dart';

Map<String, dynamic> _json(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

LmsTable _table(String name) => LmsTable.fromJson(_json('assets/who/$name.json'));
GuidelineTable _guide(String name) =>
    GuidelineTable.fromJson(_json('assets/guideline/$name.json'));

MalnutritionCalculator _calc() => MalnutritionCalculator(
      tableBmiBoys: _guide('bmi_boys'),
      tableBmiGirls: _guide('bmi_girls'),
      tableWfaBoys: _guide('wfa_boys'),
      tableWfaGirls: _guide('wfa_girls'),
      bmiBoys: _table('bmi_boys'),
      bmiGirls: _table('bmi_girls'),
      wfaBoys: _table('wfa_boys'),
      wfaGirls: _table('wfa_girls'),
      muacCutoffs: [
        for (final r in _json('assets/muac_cutoffs.json')['rows'] as List)
          MuacCutoff.fromJson(r as Map<String, dynamic>)
      ],
    );

void main() {
  // 1) The equation must reproduce every printed value in the guideline.
  //    WHO printed the tables from unrounded parameters, so a value that
  //    sits right on a rounding edge (e.g. 12.9496) may print one decimal
  //    higher. Allowed difference: 0.05 + 0.001.
  const zs = [-3.0, -2.0, -1.0, 0.0, 1.0, 2.0, 3.0];
  for (final name in ['bmi_boys', 'bmi_girls', 'wfa_boys', 'wfa_girls']) {
    final pair = [name, name];
    test('LMS reproduces guideline table $name', () {
      final table = _table(pair[1]);
      final rows = _json('assets/guideline/${pair[0]}.json')['rows'] as List;
      expect(rows, isNotEmpty);
      for (final r in rows) {
        final v = (r as List).map((e) => (e as num).toDouble()).toList();
        final row = table.rowFor(v[0].toInt())!;
        for (var k = 0; k < 7; k++) {
          final calc = row.valueAtZ(zs[k]);
          expect((calc - v[k + 1]).abs(), lessThanOrEqualTo(0.051),
              reason: '${pair[0]} month ${v[0]} z ${zs[k]}: $calc vs ${v[k + 1]}');
        }
      }
    });
  }

  test('z-score round trip', () {
    for (final t in ['bmi_boys', 'bmi_girls', 'wfa_boys', 'wfa_girls']) {
      for (final row in _table(t).rows) {
        for (final z in [-2.5, -2.0, -1.0, 0.0, 1.5, 2.9]) {
          expect(row.zScore(row.valueAtZ(z)), closeTo(z, 1e-9));
        }
      }
    }
  });

  test('reference values (cross-checked with a separate Python version)', () {
    final bb = _table('bmi_boys'), bg = _table('bmi_girls');
    final wb = _table('wfa_boys'), wg = _table('wfa_girls');
    expect(bb.rowFor(123)!.zScore(25 / (1.35 * 1.35)), closeTo(-2.0856, 1e-4));
    expect(bb.rowFor(61)!.zScore(11.0), closeTo(-4.2237, 1e-4)); // below -3
    expect(bg.rowFor(200)!.zScore(30.0), closeTo(2.1415, 1e-4));
    expect(bg.rowFor(100)!.zScore(16.5), closeTo(0.3636, 1e-4));
    expect(wb.rowFor(90)!.zScore(17.0), closeTo(-2.7318, 1e-4));
    expect(wg.rowFor(108)!.zScore(20.0), closeTo(-2.2704, 1e-4));
  });

  test('completed months', () {
    expect(completedMonths(DateTime(2016, 3, 15), DateTime(2026, 6, 14)), 122);
    expect(completedMonths(DateTime(2016, 3, 15), DateTime(2026, 6, 15)), 123);
    expect(completedMonths(DateTime(2021, 1, 10), DateTime(2026, 2, 10)), 61);
  });

  test('MUAC classification, age 10 (Table 2: SAM <160, MAM 160-<170)', () {
    final c = _calc();
    expect(c.muacStatus(10, 159), NutritionStatus.sam);
    expect(c.muacStatus(10, 160), NutritionStatus.mam);
    expect(c.muacStatus(10, 169), NutritionStatus.mam);
    expect(c.muacStatus(10, 170), NutritionStatus.normal);
  });

  test('worked example: boy 10y3m, 25 kg, 135 cm, MUAC 165', () {
    final r = _calc().assess(AssessmentInput(
      sex: Sex.male,
      birthDate: DateTime(2016, 3, 1),
      measureDate: DateTime(2026, 6, 1),
      weightKg: 25,
      heightCm: 135,
      muacMm: 165,
    ));
    expect(r.ageMonths, 123);
    expect(r.bmi, 13.7); // 13.717 rounded to one decimal, like the table
    expect(r.bmiZ, closeTo(-2.1021, 1e-4));
    expect(r.bmiStatus, NutritionStatus.mam);
    expect(r.wfaStatus, NutritionStatus.notApplicable); // over 120 months
    expect(r.muacStatus, NutritionStatus.mam);
    expect(r.overall, NutritionStatus.mam);
    expect(r.eligible, isTrue);
  });

  test('winter clothes correction: 300 g under 10, 400 g from 10', () {
    final c = _calc();
    AssessmentResult run(DateTime birth) => c.assess(AssessmentInput(
        sex: Sex.female,
        birthDate: birth,
        measureDate: DateTime(2026, 12, 1),
        weightKg: 25,
        heightCm: 130,
        winterClothes: true));
    expect(run(DateTime(2017, 6, 1)).weightUsedKg, closeTo(24.7, 1e-9));
    expect(run(DateTime(2016, 6, 1)).weightUsedKg, closeTo(24.6, 1e-9));
  });

  test('oedema forces referral and SAM', () {
    final r = _calc().assess(AssessmentInput(
        sex: Sex.female,
        birthDate: DateTime(2018, 1, 1),
        measureDate: DateTime(2026, 12, 1),
        weightKg: 28,
        heightCm: 135,
        oedema: Oedema.plus1));
    expect(r.referInpatient, isTrue);
    expect(r.overall, NutritionStatus.sam);
  });

  test('age 60 months: MUAC only, no BMI-for-age', () {
    final r = _calc().assess(AssessmentInput(
        sex: Sex.male,
        birthDate: DateTime(2021, 12, 1),
        measureDate: DateTime(2026, 12, 1),
        weightKg: 17,
        heightCm: 108,
        muacMm: 128));
    expect(r.ageMonths, 60);
    expect(r.bmiStatus, NutritionStatus.notApplicable);
    expect(r.notices, contains(Notice.bmiStartsAt61Months));
    expect(r.muacStatus, NutritionStatus.sam); // age 5: SAM < 130
  });

  test('outside 5-17 years is rejected', () {
    expect(
        () => _calc().assess(AssessmentInput(
            sex: Sex.male,
            birthDate: DateTime(2008, 1, 1),
            measureDate: DateTime(2026, 12, 1),
            weightKg: 50,
            heightCm: 170)),
        throwsRangeError);
  });

  test('guideline tables hold the printed values (spot check, pages 7, 8, 11, 15, 18)', () {
    expect(_guide('bmi_boys').rowFor(61)!.sd,
        [12.1, 13.0, 14.1, 15.3, 16.6, 18.3, 20.2]);
    expect(_guide('bmi_boys').rowFor(123)!.sd,
        [12.8, 13.8, 15.0, 16.6, 18.6, 21.7, 26.6]);
    expect(_guide('bmi_girls').rowFor(61)!.sd,
        [11.8, 12.7, 13.9, 15.2, 16.9, 18.9, 21.3]);
    expect(_guide('wfa_boys').rowFor(61)!.sd,
        [12.7, 14.4, 16.3, 18.5, 21.1, 24.2, 27.8]);
    expect(_guide('wfa_girls').rowFor(120)!.sd,
        [20.3, 23.3, 27.0, 31.9, 38.2, 46.9, 59.2]);
  });

  test('the table decides on the cut-off line', () {
    // Boy 61 months: printed -2 SD = 13.0, equation gives 13.03.
    // BMI 13.0 is NOT below the printed 13.0, so the table says normal.
    final r = _calc().assess(AssessmentInput(
        sex: Sex.male,
        birthDate: DateTime(2021, 11, 1),
        measureDate: DateTime(2026, 12, 1),
        weightKg: 15.7,
        heightCm: 110));
    expect(r.ageMonths, 61);
    expect(r.bmi, 13.0);
    expect(r.bmiStatus, NutritionStatus.normal);
    expect(r.bmiZ, closeTo(-2.0317, 1e-4));
    expect(r.notices, contains(Notice.onCutoffLine));
  });
}
