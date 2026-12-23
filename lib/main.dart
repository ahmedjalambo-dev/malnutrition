import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:malnutrition_zscore/malnutrition_calculator.dart';

import 'install/install_info.dart';
import 'l10n/strings.dart';
import 'screens/input_screen.dart';
import 'screens/install_guide_screen.dart';
import 'licenses.dart';
import 'settings/language_store.dart';
import 'update/update_signal.dart';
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

  /// Device/browser facts for the web "Add to Home Screen" guide, and where
  /// "guide seen" is remembered. Defaults read the real browser (web) or
  /// turn the guide off (Android).
  final InstallInfo? install;
  final InstallStore? installStore;

  /// Where the chosen language is remembered (tests pass their own).
  final LanguageStore? languageStore;

  /// Web: becomes true when a new version has downloaded in the background.
  /// [reload] shows it. Tests pass their own; on Android it never fires.
  final ValueNotifier<bool>? updateReady;
  final VoidCallback? reload;

  const MalnutritionApp({
    super.key,
    this.loader = loadCalculator,
    this.clock = DateTime.now,
    this.install,
    this.installStore,
    this.languageStore,
    this.updateReady,
    this.reload,
  });

  @override
  State<MalnutritionApp> createState() => _MalnutritionAppState();
}

class _MalnutritionAppState extends State<MalnutritionApp> {
  // English by default; the last language the user picked is remembered
  // (one setting on the device, no children's data).
  Locale _locale = const Locale('en');
  late final LanguageStore _languageStore;
  late final Future<MalnutritionCalculator> _calculator;
  late final InstallInfo _install;
  late final InstallStore _installStore;
  late final ValueNotifier<bool> _updateReady;

  @override
  void initState() {
    super.initState();
    _updateReady = widget.updateReady ?? ValueNotifier(false);
    if (widget.updateReady == null) {
      listenForUpdate(() => _updateReady.value = true);
    }
    _languageStore = widget.languageStore ?? createLanguageStore();
    _install = widget.install ?? detectInstallInfo();
    _installStore = widget.installStore ?? createInstallStore();
    _calculator = _start();
  }

  /// Loads the tables and the saved language together, so the first screen
  /// already shows in the right language (no English flash before Arabic).
  Future<MalnutritionCalculator> _start() async {
    // ignore(): a fast failure is not reported as unhandled while the
    // language is read; the error still reaches the loading screen below.
    final calculator = widget.loader()..ignore();
    String? saved;
    try {
      saved = await _languageStore.load();
    } catch (_) {}
    if (saved == 'ar' && mounted) {
      setState(() => _locale = const Locale('ar'));
    }
    return calculator;
  }

  void _toggle() {
    final next = _locale.languageCode == 'ar' ? 'en' : 'ar';
    setState(() => _locale = Locale(next));
    _languageStore.save(next);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      onGenerateTitle: (c) => AppStrings.of(c).appTitle,
      locale: _locale,
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) =>
          LanguageScope(toggle: _toggle, child: child!),
      theme: buildTheme(_locale),
      home: FutureBuilder<MalnutritionCalculator>(
        future: _calculator,
        builder: (context, snap) {
          final s = AppStrings.of(context);
          if (snap.hasData) {
            return _AppHome(
              calculator: snap.data!,
              clock: widget.clock,
              install: _install,
              store: _installStore,
              updateReady: _updateReady,
              reload: widget.reload ?? reloadApp,
            );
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

/// First screen after loading: on iPhone in a browser, the install guide the
/// first time; afterwards the input screen (with a reminder bar while the app
/// is still not installed).
class _AppHome extends StatefulWidget {
  final MalnutritionCalculator calculator;
  final DateTime Function() clock;
  final InstallInfo install;
  final InstallStore store;
  final ValueNotifier<bool> updateReady;
  final VoidCallback reload;

  const _AppHome({
    required this.calculator,
    required this.clock,
    required this.install,
    required this.store,
    required this.updateReady,
    required this.reload,
  });

  @override
  State<_AppHome> createState() => _AppHomeState();
}

class _AppHomeState extends State<_AppHome> {
  late bool _showGuide;
  late final bool _remind;

  @override
  void initState() {
    super.initState();
    final due = widget.install.showIosGuide;
    _showGuide = due && !widget.store.guideSeen;
    // The reminder is for later visits, not right after the guide.
    _remind = due && widget.store.guideSeen;
  }

  @override
  Widget build(BuildContext context) {
    if (_showGuide) {
      return InstallGuideScreen(
        isSafari: widget.install.isSafari,
        onDone: () {
          widget.store.markGuideSeen();
          setState(() => _showGuide = false);
        },
      );
    }
    return InputScreen(
      calculator: widget.calculator,
      clock: widget.clock,
      install: widget.install,
      showInstallReminder: _remind,
      updateReady: widget.updateReady,
      onReload: widget.reload,
    );
  }
}
