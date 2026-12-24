import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:malnutrition/install/install_info.dart';
import 'package:malnutrition/l10n/strings.dart';
import 'package:malnutrition/main.dart';
import 'package:malnutrition/screens/install_guide_screen.dart';
import 'package:malnutrition/settings/language_store.dart';

import 'helpers.dart';

const ar = AppStrings(true);
const en = AppStrings(false);

const iphoneSafari =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 18_1 like Mac OS X) AppleWebKit/605.1.15 '
    '(KHTML, like Gecko) Version/18.1 Mobile/15E148 Safari/604.1';
const iphoneChrome =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 18_1 like Mac OS X) AppleWebKit/605.1.15 '
    '(KHTML, like Gecko) CriOS/131.0.6778.73 Mobile/15E148 Safari/604.1';
const iphoneInstagram =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 18_1 like Mac OS X) AppleWebKit/605.1.15 '
    '(KHTML, like Gecko) Mobile/15E148 Instagram 360.0.0.30.109';
const macSafari =
    'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 '
    '(KHTML, like Gecko) Version/18.1 Safari/605.1.15';
const androidChrome =
    'Mozilla/5.0 (Linux; Android 15; Pixel 8) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36';

InstallInfo browser(String ua, {bool standalone = false, int touch = 5}) =>
    InstallInfo.fromBrowser(userAgent: ua, standalone: standalone, maxTouchPoints: touch);

void main() {
  group('device detection', () {
    test('iPhone Safari, not installed: guide applies', () {
      final i = browser(iphoneSafari);
      expect(i.isIos, isTrue);
      expect(i.isSafari, isTrue);
      expect(i.showIosGuide, isTrue);
    });
    test('iPhone Safari opened from the Home Screen: no guide', () {
      expect(browser(iphoneSafari, standalone: true).showIosGuide, isFalse);
    });
    test('Chrome and in-app browsers on iPhone are not Safari', () {
      expect(browser(iphoneChrome).isSafari, isFalse);
      expect(browser(iphoneChrome).showIosGuide, isTrue);
      expect(browser(iphoneInstagram).isSafari, isFalse);
    });
    test('iPad presenting as a Mac (touch screen) counts as iOS', () {
      expect(browser(macSafari, touch: 5).isIos, isTrue);
      expect(browser(macSafari, touch: 5).isSafari, isTrue);
    });
    test('a real Mac, Android and the Android app: no guide', () {
      expect(browser(macSafari, touch: 0).showIosGuide, isFalse);
      expect(browser(androidChrome, touch: 5).showIosGuide, isFalse);
      expect(InstallInfo.none.showIosGuide, isFalse);
    });
  });

  // On iPhone the guide is shown by web/index.html before the download, so
  // its texts, rules and "seen" flag must stay the same as the app's.
  group('guide in web/index.html', () {
    final html = File('web/index.html').readAsStringSync();

    test('same texts, Arabic and English', () {
      for (final s in [ar, en]) {
        final lang = identical(s, ar) ? 'ar' : 'en';
        for (final text in [
          s.installHow,
          s.guideTitle,
          s.guideSubtitle,
          s.guideStepSafari,
          s.guideStepSafariHint,
          s.guideStepShare,
          s.guideStepShareHint,
          s.guideStepAdd,
          s.guideStepAddHint,
          s.guideStepOpen,
          s.guideStepOpenHint,
          s.guideDone,
        ]) {
          expect(html, contains('<span lang="$lang">$text</span>'));
        }
      }
    });

    test('same browser rules and "seen" flag', () {
      final info = File('lib/install/install_info.dart').readAsStringSync();
      final store = File('lib/install/install_platform_web.dart').readAsStringSync();
      final rules = RegExp(r"RegExp\('([^']+)'\)").allMatches(info).map((m) => m[1]!);
      expect(rules, hasLength(2));
      for (final rule in rules) {
        expect(html, contains('/${rule.replaceAll('/', r'\/')}/.test(ua)'));
      }
      final key = RegExp(r"_key = '([^']+)'").firstMatch(store)![1]!;
      expect(html, contains("GUIDE_SEEN = '$key'"));
    });
  });

  group('guide and reminder', () {
    final calc = buildCalculator();

    Future<void> start(WidgetTester tester, InstallInfo install,
        InstallStore store) async {
      useTallScreen(tester);
      // Arabic is saved, so these checks read the Arabic texts.
      await tester.pumpWidget(MalnutritionApp(
          loader: () async => calc,
          install: install,
          installStore: store,
          languageStore: MemoryLanguageStore('ar')));
      await tester.pumpAndSettle();
    }

    testWidgets('first time on iPhone Safari: full guide, then the form',
        (tester) async {
      final store = MemoryInstallStore();
      await start(tester, browser(iphoneSafari), store);
      expect(find.byKey(const Key('installGuide')), findsOneWidget);
      expect(find.text(ar.guideTitle), findsOneWidget);
      expect(find.byKey(const Key('guideStep2')), findsOneWidget);
      expect(find.byKey(const Key('guideStep3')), findsNothing); // 3 steps
      expect(find.text(ar.guideStepSafari), findsNothing);

      await tester.tap(find.byKey(const Key('guideDone')));
      await tester.pumpAndSettle();
      expect(store.guideSeen, isTrue);
      expect(find.byKey(const Key('calculateButton')), findsOneWidget);
      // No reminder right after the guide.
      expect(find.byKey(const Key('installReminder')), findsNothing);
      expect(find.byKey(const Key('installButton')), findsOneWidget);
    });

    testWidgets('later visit, still not installed: reminder bar', (tester) async {
      await start(tester, browser(iphoneSafari), MemoryInstallStore(guideSeen: true));
      expect(find.byKey(const Key('installGuide')), findsNothing);
      expect(find.byKey(const Key('installReminder')), findsOneWidget);

      await tester.tap(find.byKey(const Key('installReminderHow')));
      await tester.pumpAndSettle();
      expect(find.byType(InstallGuideScreen), findsOneWidget);
      await tester.tap(find.byKey(const Key('guideDone')));
      await tester.pumpAndSettle();
      expect(find.byType(InstallGuideScreen), findsNothing);

      await tester.tap(find.byKey(const Key('installReminderClose')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('installReminder')), findsNothing);
    });

    testWidgets('install button reopens the guide', (tester) async {
      await start(tester, browser(iphoneSafari), MemoryInstallStore(guideSeen: true));
      await tester.tap(find.byKey(const Key('installButton')));
      await tester.pumpAndSettle();
      expect(find.byType(InstallGuideScreen), findsOneWidget);
    });

    testWidgets('other iPhone browser: first step is "open in Safari"',
        (tester) async {
      await start(tester, browser(iphoneChrome), MemoryInstallStore());
      expect(find.byKey(const Key('guideStep3')), findsOneWidget); // 4 steps
      expect(
          find.descendant(
              of: find.byKey(const Key('guideStep0')),
              matching: find.text(ar.guideStepSafari)),
          findsOneWidget);
    });

    for (final (label, install) in [
      ('installed (opened from the icon)', browser(iphoneSafari, standalone: true)),
      ('Android browser', browser(androidChrome)),
      ('Android app', InstallInfo.none),
    ]) {
      testWidgets('$label: no guide, no reminder, no button', (tester) async {
        await start(tester, install, MemoryInstallStore(guideSeen: true));
        expect(find.byKey(const Key('installGuide')), findsNothing);
        expect(find.byKey(const Key('installReminder')), findsNothing);
        expect(find.byKey(const Key('installButton')), findsNothing);
        expect(find.byKey(const Key('calculateButton')), findsOneWidget);
      });
    }

    testWidgets('guide in English', (tester) async {
      await start(tester, browser(iphoneSafari), MemoryInstallStore());
      await tester.tap(find.byKey(const Key('languageToggle')));
      await tester.pumpAndSettle();
      expect(find.text(en.guideTitle), findsOneWidget);
      expect(find.text(en.guideGotIt), findsOneWidget);
    });
  });

  for (final locale in const [Locale('ar'), Locale('en')]) {
    testWidgets('guide fits a small phone with large text (${locale.languageCode})',
        (tester) async {
      useSmallPhone(tester);
      await tester.pumpWidget(wrap(
          InstallGuideScreen(isSafari: false, onDone: () {}),
          locale: locale,
          textScale: 1.3));
      await tester.pumpAndSettle();
      for (var i = 0; i < 4; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -400));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    });
  }
}
