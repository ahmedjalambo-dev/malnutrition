import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:malnutrition_zscore/malnutrition_calculator.dart';

import '../input_parsing.dart';
import '../l10n/strings.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/fields.dart';
import '../widgets/selectors.dart';
import '../install/install_info.dart';
import 'install_guide_screen.dart';
import 'result_screen.dart';

/// An error message that follows the current language.
typedef Msg = String Function(AppStrings s);

class InputScreen extends StatefulWidget {
  final MalnutritionCalculator calculator;
  final DateTime Function() clock;

  /// Pre-filled date of birth (tests only).
  final DateTime? initialBirthDate;

  /// Web on iPhone: shows the "how to install" button while not installed.
  final InstallInfo install;

  /// Show the small "add to Home Screen" bar (later visits, not installed).
  final bool showInstallReminder;

  /// Web: true when a new version is ready; [onReload] shows it.
  final ValueListenable<bool>? updateReady;
  final VoidCallback? onReload;

  const InputScreen({
    super.key,
    required this.calculator,
    this.clock = DateTime.now,
    this.initialBirthDate,
    this.install = InstallInfo.none,
    this.showInstallReminder = false,
    this.updateReady,
    this.onReload,
  });

  @override
  State<InputScreen> createState() => _InputScreenState();
}

class _InputScreenState extends State<InputScreen> {
  final _weight = TextEditingController();
  final _height = TextEditingController();
  final _muac = TextEditingController();
  final _birthCtrl = TextEditingController();
  final _weightFocus = FocusNode();
  final _heightFocus = FocusNode();
  final _muacFocus = FocusNode();
  final _scroll = ScrollController();

  // Anchors used to scroll to the first field with an error.
  final _sexKey = GlobalKey();
  final _birthKey = GlobalKey();
  final _weightKey = GlobalKey();
  final _muacKey = GlobalKey();

  Sex? _sex;
  late DateTime _measure;
  Oedema _oedema = Oedema.none;
  bool _clothes = false;

  /// Weight or height cannot be measured: both optional, MUAC required.
  bool _notMeasurable = false;
  bool _reminderClosed = false;

  Msg? _sexErr, _birthErr, _weightErr, _heightErr, _muacErr;

  DateTime get _today => DateUtils.dateOnly(widget.clock());

  /// The typed date of birth, or null while it is empty, incomplete or
  /// not a real date.
  DateTime? get _birth => parseDmy(_birthCtrl.text).date;

  /// Format problem of the typed date (not the age), or null.
  Msg? _birthFormatError() {
    final text = _birthCtrl.text.trim();
    if (text.isEmpty) return (s) => s.errBirthDate;
    return switch (parseDmy(text).error) {
      DateError.incomplete => (s) => s.errDateIncomplete,
      DateError.invalid => (s) => s.errDateInvalid,
      null => null,
    };
  }

  @override
  void initState() {
    super.initState();
    _measure = _today;
    final b = widget.initialBirthDate;
    if (b != null) _birthCtrl.text = formatDate(b);
  }

  bool? _dateRtl;

  /// Keeps the typed date in the reading order of the current language
  /// (also when the language is switched with a date already typed).
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final rtl = AppStrings.of(context).ar;
    if (_dateRtl == rtl) return;
    _dateRtl = rtl;
    final t = DateInputFormatter.format(_birthCtrl.text, rtl: rtl);
    if (t != _birthCtrl.text) {
      _birthCtrl.value = TextEditingValue(
          text: t, selection: TextSelection.collapsed(offset: t.length));
    }
  }

  @override
  void dispose() {
    _weight.dispose();
    _height.dispose();
    _muac.dispose();
    _birthCtrl.dispose();
    _weightFocus.dispose();
    _heightFocus.dispose();
    _muacFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  bool get _isEmpty =>
      _sex == null &&
      _birthCtrl.text.isEmpty &&
      _weight.text.isEmpty &&
      _height.text.isEmpty &&
      _muac.text.isEmpty &&
      _oedema == Oedema.none &&
      !_clothes &&
      !_notMeasurable &&
      _measure == _today;

  void _clear() {
    FocusScope.of(context).unfocus();
    setState(() {
      _sex = null;
      _birthCtrl.clear();
      _measure = _today;
      _oedema = Oedema.none;
      _clothes = false;
      _notMeasurable = false;
      _weight.clear();
      _height.clear();
      _muac.clear();
      _sexErr = _birthErr = _weightErr = _heightErr = _muacErr = null;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _confirmClear() async {
    if (_isEmpty) return;
    final s = AppStrings.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(s.clearConfirmTitle),
        content: Text(s.clearConfirmBody),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false), child: Text(s.cancel)),
          TextButton(
            key: const Key('confirmClear'),
            onPressed: () => Navigator.pop(c, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.sam),
            child: Text(s.clear),
          ),
        ],
      ),
    );
    if (ok == true) _clear();
  }

  /// Age problem for the chosen dates, or null when the age is usable.
  Msg? _ageProblem() {
    final b = _birth;
    if (b == null) return null;
    if (b.isAfter(_measure)) return (s) => s.errBirthAfterMeasure;
    final m = completedMonths(b, _measure);
    if (m < kMinAgeMonths || m > kMaxAgeMonths) return (s) => s.errAgeRange;
    return null;
  }

  Msg? _checkDecimal(TextEditingController c, String example, double min,
      double max, Msg range) {
    if (_notMeasurable && c.text.trim().isEmpty) return null;
    final p = parseOneDecimal(c.text);
    if (!p.ok) return (s) => s.numberError(p.error!, example);
    if (p.value! < min || p.value! > max) return range;
    return null;
  }

  void _scrollTo(GlobalKey key) {
    final c = key.currentContext;
    if (c != null) {
      Scrollable.ensureVisible(c,
          alignment: 0.1, duration: const Duration(milliseconds: 250));
    }
  }

  Future<void> _calculate() async {
    FocusScope.of(context).unfocus();
    final s = AppStrings.of(context);
    Msg? muacErr;
    // With both weight and height filled in, MUAC stays optional.
    final muacRequired = _notMeasurable &&
        (_weight.text.trim().isEmpty || _height.text.trim().isEmpty);
    if (_muac.text.trim().isEmpty) {
      if (muacRequired) muacErr = (s) => s.errMuacRequired;
    } else {
      final p = parseWhole(_muac.text);
      if (!p.ok) {
        muacErr = (s) => s.numberError(p.error!, '165');
      } else if (p.value! < kMuacMinMm || p.value! > kMuacMaxMm) {
        muacErr = (s) => s.rangeMuac();
      }
    }
    setState(() {
      _sexErr = _sex == null ? (s) => s.errSex : null;
      _birthErr = _birthFormatError() ?? _ageProblem();
      _weightErr = _checkDecimal(_weight, '25.4', kWeightMinKg, kWeightMaxKg,
          (s) => s.rangeWeight());
      _heightErr = _checkDecimal(_height, '135.2', kHeightMinCm, kHeightMaxCm,
          (s) => s.rangeHeight());
      _muacErr = muacErr;
    });
    final firstError = [
      (_sexErr, _sexKey),
      (_birthErr, _birthKey),
      (_weightErr, _weightKey),
      (_heightErr, _weightKey),
      (_muacErr, _muacKey),
    ].where((e) => e.$1 != null).map((e) => e.$2).firstOrNull;
    if (firstError != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollTo(firstError));
      return;
    }

    // Null when left empty (only allowed with "cannot be measured").
    final weight = parseOneDecimal(_weight.text).value;
    final height = parseOneDecimal(_height.text).value;
    final muacText = _muac.text.trim();
    final muac = muacText.isEmpty ? null : parseWhole(muacText).value!.toInt();

    final AssessmentResult result;
    try {
      result = widget.calculator.assess(AssessmentInput(
        sex: _sex!,
        birthDate: _birth!,
        measureDate: _measure,
        weightKg: weight,
        heightCm: height,
        muacMm: muac,
        oedema: _oedema,
        winterClothes: _clothes,
      ));
    } on ArgumentError {
      // Backstop: the package rejected a value the form let through.
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.errCalculation)));
      return;
    }

    final newChild = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => ResultScreen(
        result: result,
        sex: _sex!,
        measureDate: _measure,
        weightEnteredKg: weight,
        heightCm: height,
        muacMm: muac,
      ),
    ));
    if (newChild == true) _clear();
  }

  Future<void> _pickBirth() async {
    final first = DateTime(_measure.year - 19, _measure.month, _measure.day);
    var initial = _birth ?? DateTime(_measure.year - 8, _measure.month, 1);
    if (initial.isAfter(_measure)) initial = _measure;
    if (initial.isBefore(first)) initial = first;
    final d = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: _measure,
      initialDatePickerMode: DatePickerMode.year,
      // Calendar only: Flutter's typed mode rejects dates in Arabic.
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      helpText: AppStrings.of(context).birthDate,
    );
    if (d != null) {
      setState(() {
        _birthCtrl.text = AppStrings.of(context).date(d);
        _birthErr = null;
      });
    }
  }

  Future<void> _pickMeasure() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _measure,
      firstDate: DateTime(2020),
      lastDate: _today,
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      helpText: AppStrings.of(context).measureDate,
    );
    if (d != null) setState(() => _measure = d);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final t = Theme.of(context).textTheme;
    final ageProblem = _ageProblem();

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.appTitle, style: t.titleLarge),
            Text(s.appSubtitle, style: t.bodySmall),
          ],
        ),
        actions: [
          if (widget.install.showIosGuide)
            IconButton(
              key: const Key('installButton'),
              tooltip: s.installHow,
              onPressed: _openGuide,
              icon: const Icon(Icons.install_mobile_outlined,
                  color: AppColors.primary),
            ),
          const LanguageButton(),
        ],
      ),
      bottomNavigationBar: BottomActionBar(children: [
        Expanded(
          child: FilledButton(
            key: const Key('calculateButton'),
            onPressed: _calculate,
            child: Text(s.calculate),
          ),
        ),
        const SizedBox(width: Space.md),
        Tooltip(
          message: s.clearForm,
          child: OutlinedButton(
            key: const Key('clearButton'),
            onPressed: _confirmClear,
            style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
            child: Icon(Icons.restart_alt_rounded,
                semanticLabel: s.clearForm, size: 26),
          ),
        ),
      ]),
      body: SafeArea(
        bottom: false,
        child: ListView(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(Space.lg, Space.sm, Space.lg, 0),
          children: [
            MaxWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.updateReady != null)
                    ValueListenableBuilder<bool>(
                      valueListenable: widget.updateReady!,
                      builder: (context, ready, _) =>
                          ready ? _updateBanner(s) : const SizedBox.shrink(),
                    ),
                  if (widget.showInstallReminder && !_reminderClosed)
                    _installReminder(s),
                  _childSection(s, ageProblem),
                  _measurementsSection(s),
                  _clinicalSection(s),
                  const AppFooter(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmReload() async {
    if (!_isEmpty) {
      final s = AppStrings.of(context);
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(s.updateConfirmTitle),
          content: Text(s.updateConfirmBody),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, false), child: Text(s.cancel)),
            TextButton(
              key: const Key('confirmUpdate'),
              onPressed: () => Navigator.pop(c, true),
              child: Text(s.updateNow),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    widget.onReload?.call();
  }

  Widget _updateBanner(AppStrings s) => Container(
        key: const Key('updateBanner'),
        margin: const EdgeInsets.only(bottom: Space.lg),
        padding: const EdgeInsetsDirectional.fromSTEB(Space.md, Space.xs, Space.xs, Space.xs),
        decoration: BoxDecoration(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(Radii.field),
        ),
        child: Row(children: [
          const Icon(Icons.system_update_alt_rounded, size: 20, color: Colors.white),
          const SizedBox(width: Space.sm),
          Expanded(
            child: Text(s.updateReady,
                style: const TextStyle(fontSize: 13.5, height: 1.45, color: Colors.white)),
          ),
          TextButton(
            key: const Key('updateNow'),
            onPressed: _confirmReload,
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            child: Text(s.updateNow),
          ),
        ]),
      );

  void _openGuide() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (c) => InstallGuideScreen(
        isSafari: widget.install.isSafari,
        onDone: () => Navigator.of(c).pop(),
      ),
    ));
  }

  Widget _installReminder(AppStrings s) => Container(
        key: const Key('installReminder'),
        margin: const EdgeInsets.only(bottom: Space.lg),
        padding: const EdgeInsetsDirectional.fromSTEB(Space.md, Space.xs, Space.xs, Space.xs),
        decoration: BoxDecoration(
          color: AppColors.primaryTint,
          borderRadius: BorderRadius.circular(Radii.field),
        ),
        child: Row(children: [
          const Icon(Icons.install_mobile_outlined, size: 20, color: AppColors.primary),
          const SizedBox(width: Space.sm),
          Expanded(
            child: Text(s.installReminder,
                style: const TextStyle(fontSize: 13.5, height: 1.45, color: AppColors.text)),
          ),
          TextButton(
            key: const Key('installReminderHow'),
            onPressed: _openGuide,
            child: Text(s.installReminderHow),
          ),
          IconButton(
            key: const Key('installReminderClose'),
            tooltip: s.close,
            onPressed: () => setState(() => _reminderClosed = true),
            icon: const Icon(Icons.close, size: 20, color: AppColors.textMuted),
          ),
        ]),
      );

  Widget _childSection(AppStrings s, Msg? ageProblem) {
    final ageOk = ageProblem == null;
    final showAge = _birth != null && !_birth!.isAfter(_measure);
    return Section(
      title: s.sectionChild,
      icon: Icons.person_outline_rounded,
      children: [
        Column(
          key: _sexKey,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FieldLabel(s.sex),
            SexSelector(
              key: const Key('sexField'),
              value: _sex,
              hasError: _sexErr != null,
              onChanged: (v) => setState(() {
                _sex = v;
                _sexErr = null;
              }),
            ),
            InlineError(_sexErr?.call(s)),
          ],
        ),
        Column(
          key: _birthKey,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DateTextField(
              key: const Key('birthDateField'),
              controller: _birthCtrl,
              label: s.birthDate,
              hint: s.dateHint,
              calendarTooltip: s.pickFromCalendar,
              // Format errors here; age problems once, under the age line.
              // A complete but impossible date (31/02) is flagged at once.
              error: _birth == null
                  ? (_birthErr ??
                          (stripMarks(_birthCtrl.text).length == 10
                              ? _birthFormatError()
                              : null))
                      ?.call(s)
                  : null,
              onChanged: () => setState(() => _birthErr = null),
              onCalendar: _pickBirth,
              onSubmitted: (_) => _weightFocus.requestFocus(),
            ),
            if (showAge)
              Container(
                margin: const EdgeInsets.only(top: Space.sm),
                padding: const EdgeInsets.symmetric(
                    horizontal: Space.md, vertical: Space.sm),
                decoration: BoxDecoration(
                  color: ageOk ? AppColors.primaryTint : AppColors.samTint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(ageOk ? Icons.cake_outlined : Icons.error_outline,
                      size: 18,
                      color: ageOk ? AppColors.primary : AppColors.sam),
                  const SizedBox(width: Space.sm),
                  Expanded(
                    child: Text(
                      s.ageLine(completedMonths(_birth!, _measure)),
                      key: const Key('ageLine'),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        height: 1.45,
                        color: ageOk ? AppColors.primary : AppColors.sam,
                      ),
                    ),
                  ),
                ]),
              ),
            if (!ageOk) InlineError(ageProblem(s)),
          ],
        ),
        _measureDateRow(s),
      ],
    );
  }

  Widget _measureDateRow(AppStrings s) {
    final isToday = _measure == _today;
    return InkWell(
      key: const Key('measureDateField'),
      onTap: _pickMeasure,
      borderRadius: BorderRadius.circular(Radii.field),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.xs),
        child: Row(children: [
          const Icon(Icons.event_available_outlined,
              size: 20, color: AppColors.textMuted),
          const SizedBox(width: Space.sm),
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(
                    text: '${s.measureDate}: ',
                    style: const TextStyle(color: AppColors.textMuted)),
                if (isToday)
                  TextSpan(
                      text: '${s.today} · ',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                TextSpan(
                    text: s.date(_measure),
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ]),
              style: const TextStyle(fontSize: 15, color: AppColors.text),
            ),
          ),
          Text(s.change,
              style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary)),
        ]),
      ),
    );
  }

  Widget _measurementsSection(AppStrings s) => Section(
        title: s.sectionMeasurements,
        icon: Icons.straighten_rounded,
        children: [
          Row(
            key: _weightKey,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: NumberField(
                  key: const Key('weightField'),
                  controller: _weight,
                  focusNode: _weightFocus,
                  label: s.weight,
                  tag: _notMeasurable ? s.optional : null,
                  unit: s.kg,
                  decimal: true,
                  error: _weightErr?.call(s),
                  onSubmitted: (_) => _heightFocus.requestFocus(),
                  onChanged: () {
                    if (_weightErr != null) setState(() => _weightErr = null);
                  },
                ),
              ),
              const SizedBox(width: Space.md),
              Expanded(
                child: NumberField(
                  key: const Key('heightField'),
                  controller: _height,
                  focusNode: _heightFocus,
                  label: s.height,
                  tag: _notMeasurable ? s.optional : null,
                  unit: s.cm,
                  decimal: true,
                  error: _heightErr?.call(s),
                  onSubmitted: (_) => _muacFocus.requestFocus(),
                  onChanged: () {
                    if (_heightErr != null) setState(() => _heightErr = null);
                  },
                ),
              ),
            ],
          ),
          KeyedSubtree(
            key: _muacKey,
            child: NumberField(
              key: const Key('muacField'),
              controller: _muac,
              focusNode: _muacFocus,
              label: s.muac,
              tag: _notMeasurable ? null : s.optional,
              unit: s.mm,
              decimal: false,
              action: TextInputAction.done,
              error: _muacErr?.call(s),
              onChanged: () {
                if (_muacErr != null) setState(() => _muacErr = null);
              },
            ),
          ),
          SwitchRow(
            key: const Key('notMeasurableField'),
            title: s.notMeasurable,
            subtitle: s.notMeasurableHint,
            value: _notMeasurable,
            // The required fields change, so old messages no longer apply.
            onChanged: (v) => setState(() {
              _notMeasurable = v;
              _weightErr = _heightErr = _muacErr = null;
            }),
          ),
        ],
      );

  Widget _clinicalSection(AppStrings s) => Section(
        title: s.sectionClinical,
        icon: Icons.medical_services_outlined,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FieldLabel(s.oedema),
              OedemaSelector(
                key: const Key('oedemaField'),
                value: _oedema,
                onChanged: (v) => setState(() => _oedema = v),
              ),
            ],
          ),
          const Divider(),
          SwitchRow(
            key: const Key('clothesField'),
            title: s.winterClothes,
            subtitle: s.winterClothesHint,
            value: _clothes,
            onChanged: (v) => setState(() => _clothes = v),
          ),
        ],
      );
}
