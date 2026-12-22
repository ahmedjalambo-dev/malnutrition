/// Offline z-score calculator for the Gaza outpatient acute malnutrition
/// guideline (children 5-17 years, May 2026).
library;

import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import 'src/assessment.dart';
import 'src/guideline_table.dart';
import 'src/lms.dart';

export 'src/assessment.dart';
export 'src/guideline_table.dart';
export 'src/lms.dart';

/// Asset keys of a package dependency are prefixed with `packages/<name>/`.
const String _assetPrefix = 'packages/malnutrition_zscore/';

/// Loads the bundled WHO tables and MUAC cut-offs. Works without internet:
/// everything is read from the app's own assets.
Future<MalnutritionCalculator> loadCalculator({AssetBundle? bundle}) async {
  final b = bundle ?? rootBundle;
  Future<Map<String, dynamic>> read(String path) async =>
      jsonDecode(await b.loadString('$_assetPrefix$path'))
          as Map<String, dynamic>;

  final muacJson = await read('assets/muac_cutoffs.json');
  return MalnutritionCalculator(
    tableBmiBoys:
        GuidelineTable.fromJson(await read('assets/guideline/bmi_boys.json')),
    tableBmiGirls:
        GuidelineTable.fromJson(await read('assets/guideline/bmi_girls.json')),
    tableWfaBoys:
        GuidelineTable.fromJson(await read('assets/guideline/wfa_boys.json')),
    tableWfaGirls:
        GuidelineTable.fromJson(await read('assets/guideline/wfa_girls.json')),
    bmiBoys: LmsTable.fromJson(await read('assets/who/bmi_boys.json')),
    bmiGirls: LmsTable.fromJson(await read('assets/who/bmi_girls.json')),
    wfaBoys: LmsTable.fromJson(await read('assets/who/wfa_boys.json')),
    wfaGirls: LmsTable.fromJson(await read('assets/who/wfa_girls.json')),
    muacCutoffs: [
      for (final r in muacJson['rows'] as List)
        MuacCutoff.fromJson(r as Map<String, dynamic>)
    ],
  );
}
