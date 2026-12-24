import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:malnutrition/developer.dart';
import 'package:malnutrition/l10n/strings.dart';
import 'package:malnutrition/version.dart';
import 'package:malnutrition/widgets/common.dart';

import 'helpers.dart';

const ar = AppStrings(true);
const en = AppStrings(false);

Widget footer({Locale locale = const Locale('ar'), double textScale = 1.0}) =>
    wrap(const Scaffold(body: SingleChildScrollView(child: AppFooter())),
        locale: locale, textScale: textScale);

String creditText(WidgetTester tester) => tester
    .widget<RichText>(find.descendant(
        of: find.byKey(const Key('developerCredit')),
        matching: find.byType(RichText)).first)
    .text
    .toPlainText();

void main() {
  late List<Uri> opened;
  late bool succeed;
  final original = openExternalUrl;

  setUp(() {
    opened = [];
    succeed = true;
    openExternalUrl = (url) async {
      opened.add(url);
      return succeed;
    };
  });
  tearDown(() => openExternalUrl = original);

  testWidgets('Arabic: "من تطوير أحمد جلمبو" under the disclaimer',
      (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(footer());
    expect(find.text(ar.footer), findsOneWidget);
    final t = creditText(tester);
    expect(t, contains(ar.developedBy));
    expect(t, contains('أحمد جلمبو'));
    expect(t, isNot(contains('Ahmed Jalambo')));
  });

  testWidgets('English: "Developed by Ahmed Jalambo"', (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(footer(locale: const Locale('en')));
    expect(creditText(tester), contains('Developed by'));
    expect(creditText(tester), contains('Ahmed Jalambo'));
    expect(creditText(tester), isNot(contains('أحمد جلمبو')));
  });

  testWidgets('seven icons in priority order, each opens its own link',
      (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(footer());
    const expected = {
      'linkedin': 'https://www.linkedin.com/in/ahmed-jalambo/',
      'email': 'mailto:ahmedjalambo.dev@gmail.com',
      'whatsapp': 'https://wa.me/970567450493',
      'telegram': 'https://t.me/ahmedjalambo_dev',
      'github': 'https://github.com/ahmedjalambo-dev',
      'facebook': 'https://www.facebook.com/ahmedjalambo.dev',
      'instagram': 'https://www.instagram.com/jalambo_ahmed/',
    };
    expect(developerLinks.map((l) => l.id).toList(), expected.keys.toList());
    // Shown left to right in the same order (English layout).
    await tester.pumpWidget(footer(locale: const Locale('en')));
    final xs = [
      for (final id in expected.keys)
        tester.getCenter(find.byKey(Key('link_$id'))).dx
    ];
    expect(xs, [...xs]..sort());
    for (final e in expected.entries) {
      await tester.tap(find.byKey(Key('link_${e.key}')));
      await tester.pump();
    }
    expect(opened.map((u) => u.toString()).toList(), expected.values.toList());
  });

  testWidgets('version number under the icons', (tester) async {
    useTallScreen(tester);
    await tester.pumpWidget(footer());
    expect(find.text('v$appVersion'), findsOneWidget);
  });

  test('the test version is marked DEV, the normal one is not', () {
    expect(isDevBuild, isFalse);
    expect(versionLabel(), 'v$appVersion');
    expect(versionLabel(dev: true), 'v$appVersion DEV');
  });

  test('footer version matches pubspec.yaml', () {
    final line = File('pubspec.yaml')
        .readAsLinesSync()
        .firstWhere((l) => l.startsWith('version:'));
    final version = line.split(':')[1].trim().split('+').first;
    expect(appVersion, version);
  });

  testWidgets('a link that cannot open shows a short message', (tester) async {
    useTallScreen(tester);
    succeed = false;
    await tester.pumpWidget(footer());
    await tester.tap(find.byKey(const Key('link_github')));
    await tester.pumpAndSettle();
    expect(find.text(ar.linkOpenFailed), findsOneWidget);
  });

  for (final locale in const [Locale('ar'), Locale('en')]) {
    testWidgets('fits a small phone with large text (${locale.languageCode})',
        (tester) async {
      useSmallPhone(tester);
      await tester.pumpWidget(footer(locale: locale, textScale: 1.3));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('link_github')), findsOneWidget);
    });
  }
}
