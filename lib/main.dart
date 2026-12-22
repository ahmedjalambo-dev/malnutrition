import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:malnutrition_zscore/malnutrition_calculator.dart';

import 'l10n/strings.dart';
import 'screens/input_screen.dart';
import 'licenses.dart';
import 'theme.dart';
import 'widgets/common.dart';

void main() {
  // The asset bundle (guideline tables) needs the binding before any read.
  WidgetsFlutterBinding.ensureInitialized();
  registerFontLicenses();
  runApp(const MalnutritionApp());
}

class MalnutritionApp extends StatefulWidget {
  /// Loads the calculator from the malnutrition_zscore package. All
  /// clinical logic lives there; the app only shows its results.
  /// Called once, after the app has started (tests pass their own).
  final Future<MalnutritionCalculator> Function() loader;

  /// Used by tests to fix "today".
  final DateTime Function() clock;

  const MalnutritionApp({
    super.key,
    this.loader = loadCalculator,
    this.clock = DateTime.now,
  });

  @override
  State<MalnutritionApp> createState() => _MalnutritionAppState();
}

class _MalnutritionAppState extends State<MalnutritionApp> {
  // Always starts in Arabic; the choice is not saved (nothing is stored).
  Locale _locale = const Locale('ar');
  late final Future<MalnutritionCalculator> _calculator;

  @override
  void initState() {
    super.initState();
    _calculator = widget.loader();
  }

  void _toggle() => setState(
    () => _locale = _locale.languageCode == 'ar'
        ? const Locale('en')
        : const Locale('ar'),
  );

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      onGenerateTitle: (c) => AppStrings.of(c).appTitle,
      locale: _locale,
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) =>
          LanguageScope(toggle: _toggle, child: child!),
      theme: buildTheme(_locale),
      home: FutureBuilder<MalnutritionCalculator>(
        future: _calculator,
        builder: (context, snap) {
          final s = AppStrings.of(context);
          if (snap.hasData) {
            return InputScreen(calculator: snap.data!, clock: widget.clock);
          }
          return Scaffold(
            body: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: snap.hasError
                      ? Column(
                          key: const Key('loadError'),
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.error_outline,
                              size: 56,
                              color: AppColors.sam,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              s.loadFailed,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: AppColors.sam,
                              ),
                            ),
                            const SizedBox(height: 24),
                            // Technical detail, small, for support.
                            Text(
                              '${snap.error}',
                              textAlign: TextAlign.center,
                              textDirection: TextDirection.ltr,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        )
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const CircularProgressIndicator(),
                            const SizedBox(height: 16),
                            Text(s.loading),
                          ],
                        ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
