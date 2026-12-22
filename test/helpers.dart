import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:malnutrition/theme.dart';
import 'package:malnutrition/widgets/common.dart';
import 'package:malnutrition_zscore/malnutrition_calculator.dart';

const _assets = 'packages/malnutrition_zscore/assets';

Map<String, dynamic> _json(String path) =>
    jsonDecode(File('$_assets/$path').readAsStringSync()) as Map<String, dynamic>;

/// The real calculator, built from the package's JSON files (same data the
/// app bundles), without going through the asset bundle.
MalnutritionCalculator buildCalculator() => MalnutritionCalculator(
      tableBmiBoys: GuidelineTable.fromJson(_json('guideline/bmi_boys.json')),
      tableBmiGirls: GuidelineTable.fromJson(_json('guideline/bmi_girls.json')),
      tableWfaBoys: GuidelineTable.fromJson(_json('guideline/wfa_boys.json')),
      tableWfaGirls: GuidelineTable.fromJson(_json('guideline/wfa_girls.json')),
      bmiBoys: LmsTable.fromJson(_json('who/bmi_boys.json')),
      bmiGirls: LmsTable.fromJson(_json('who/bmi_girls.json')),
      wfaBoys: LmsTable.fromJson(_json('who/wfa_boys.json')),
      wfaGirls: LmsTable.fromJson(_json('who/wfa_girls.json')),
      muacCutoffs: [
        for (final r in _json('muac_cutoffs.json')['rows'] as List)
          MuacCutoff.fromJson(r as Map<String, dynamic>)
      ],
    );

/// Wraps a screen the way the app does (Arabic, RTL, Material texts).
Widget wrap(Widget home,
        {Locale locale = const Locale('ar'), double textScale = 1.0}) =>
    MaterialApp(
      locale: locale,
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: buildTheme(locale),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: LanguageScope(toggle: () {}, child: child!),
      ),
      home: home,
    );

/// A small phone (360 x 740 logical pixels).
void useSmallPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(720, 1480);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.reset);
}

/// A tall phone-like screen so the whole form is built.
void useTallScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 4000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

/// Text inside the widget with [key] that contains [text].
Finder textIn(String key, String text) => find.descendant(
    of: find.byKey(Key(key)), matching: find.textContaining(text));
