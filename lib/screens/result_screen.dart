import 'package:flutter/material.dart';
import 'package:malnutrition_zscore/malnutrition_calculator.dart';

import '../input_parsing.dart';
import '../l10n/strings.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/status.dart';

/// Shows the package's AssessmentResult. Every category, flag and notice
/// comes from the package; this screen only displays them.
class ResultScreen extends StatelessWidget {
  final AssessmentResult result;
  final Sex sex;
  final DateTime measureDate;

  /// Null when not measured.
  final double? weightEnteredKg;
  final double? heightCm;
  final int? muacMm;

  const ResultScreen({
    super.key,
    required this.result,
    required this.sex,
    required this.measureDate,
    this.weightEnteredKg,
    this.heightCm,
    this.muacMm,
  });

  static const _oedemaNotices = {
    Notice.oedemaReferInpatient,
    Notice.severeOedemaComplication,
  };

  static const _warnings = {
    Notice.borderlineMuacBoy14Plus,
    Notice.weightHeightNotMeasured,
  };

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final t = Theme.of(context).textTheme;
    final r = result;
    final otherNotices =
        r.notices.where((n) => !_oedemaNotices.contains(n)).toList();
    final clothes = r.notices.contains(Notice.clothesCorrectionApplied);
    final at60 = r.notices.contains(Notice.bmiStartsAt61Months);

    // Only what was measured; MUAC is shown with the indicators.
    final entered = weightEnteredKg, used = r.weightUsedKg, bmi = r.bmi;
    final height = heightCm;
    final measured = [
      if (clothes && entered != null)
        _ValueRow(s.weightEntered, '${formatOneDecimal(entered)} ${s.kg}'),
      if (used != null)
        _ValueRow(s.weightUsed, '${formatOneDecimal(used)} ${s.kg}',
            key: const Key('weightUsed')),
      if (height != null)
        _ValueRow(s.heightLabel, '${formatOneDecimal(height)} ${s.cm}',
            key: const Key('heightUsed')),
      if (bmi != null)
        _ValueRow(s.bmi, formatOneDecimal(bmi),
            key: const Key('bmi'), emphasis: true),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(s.resultTitle, style: t.titleLarge),
        actions: const [LanguageButton()],
      ),
      bottomNavigationBar:
          const BottomActionBar(children: [Expanded(child: _ResultActions())]),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(Space.lg, Space.sm, Space.lg, 0),
          children: [
            MaxWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (r.referInpatient) ...[
                    ReferBanner(lines: [
                      for (final n in r.notices)
                        if (_oedemaNotices.contains(n)) s.notice(n),
                    ]),
                    const SizedBox(height: Space.md),
                  ],
                  ResultHero(status: r.overall, eligible: r.eligible),
                  const SizedBox(height: Space.md),
                  _ChildSummary(sex: sex, ageMonths: r.ageMonths, date: measureDate),
                  const SizedBox(height: Space.xl),
                  Section(
                    title: s.indicators,
                    icon: Icons.insights_rounded,
                    gap: 0,
                    children: [
                      _IndicatorRow(
                        key: const Key('bmiForAge'),
                        title: s.bmiForAge,
                        detail: r.bmiZ == null
                            ? (at60 ? s.notCalculated60 : s.notMeasured)
                            : '${s.zScore}  ${formatZ(r.bmiZ!)}',
                        status: r.bmiStatus,
                      ),
                      const Divider(height: Space.xl),
                      _IndicatorRow(
                        key: const Key('weightForAge'),
                        title: s.weightForAge,
                        detail: r.wfaZ == null
                            ? (at60
                                ? s.notCalculated60
                                : r.ageMonths > kWfaMaxAgeMonths
                                    ? s.wfaNotApplicable
                                    : s.notMeasured)
                            : '${s.zScore}  ${formatZ(r.wfaZ!)}',
                        status: r.wfaStatus,
                      ),
                      const Divider(height: Space.xl),
                      _IndicatorRow(
                        key: const Key('muac'),
                        title: s.muacTable2,
                        detail: muacMm == null
                            ? s.notMeasured
                            : '${ltr('$muacMm')} ${s.mm}',
                        status: r.muacStatus,
                      ),
                    ],
                  ),
                  if (measured.isNotEmpty)
                    Section(
                      title: s.measurements,
                      icon: Icons.straighten_rounded,
                      gap: Space.md,
                      children: measured,
                    ),
                  if (otherNotices.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: Space.xl),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsetsDirectional.only(
                                start: Space.xs, bottom: Space.sm),
                            child: Row(children: [
                              const Icon(Icons.notifications_none_rounded,
                                  size: 18, color: AppColors.primary),
                              const SizedBox(width: Space.sm),
                              Text(s.notes, style: t.titleSmall),
                            ]),
                          ),
                          for (final n in otherNotices) ...[
                            NoticeCallout(
                              text: s.notice(n),
                              tone: _warnings.contains(n)
                                  ? NoticeTone.warning
                                  : NoticeTone.info,
                            ),
                            const SizedBox(height: Space.sm),
                          ],
                        ],
                      ),
                    ),
                  const AppFooter(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChildSummary extends StatelessWidget {
  final Sex sex;
  final int ageMonths;
  final DateTime date;
  const _ChildSummary(
      {required this.sex, required this.ageMonths, required this.date});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final boy = sex == Sex.male;
    return Row(children: [
      Icon(boy ? Icons.boy_rounded : Icons.girl_rounded,
          size: 22, color: AppColors.textMuted),
      const SizedBox(width: Space.xs),
      Expanded(
        child: Text(
          '${boy ? s.boy : s.girl} · ${s.ageValue(ageMonths)} · ${s.date(date)}',
          key: const Key('childSummary'),
          style: const TextStyle(
              fontSize: 14, color: AppColors.textMuted, height: 1.45),
        ),
      ),
    ]);
  }
}

class _IndicatorRow extends StatelessWidget {
  final String title;
  final String detail;
  final NutritionStatus status;

  const _IndicatorRow({
    super.key,
    required this.title,
    required this.detail,
    required this.status,
  });

  @override
  Widget build(BuildContext context) {
    final na = status == NutritionStatus.notApplicable;
    return Row(children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w600, height: 1.4)),
            const SizedBox(height: 2),
            Text(detail,
                style: TextStyle(
                  fontSize: na ? 13 : 15,
                  height: 1.45,
                  fontWeight: na ? FontWeight.w400 : FontWeight.w500,
                  color: na ? AppColors.textMuted : AppColors.text,
                )),
          ],
        ),
      ),
      if (!na) ...[
        const SizedBox(width: Space.md),
        StatusPill(status),
      ],
    ]);
  }
}

class _ValueRow extends StatelessWidget {
  final String label, value;
  final bool emphasis;
  const _ValueRow(this.label, this.value, {super.key, this.emphasis = false});

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(label,
                style: const TextStyle(
                    fontSize: 15, color: AppColors.textMuted, height: 1.45)),
          ),
          const SizedBox(width: Space.md),
          Text(value,
              style: TextStyle(
                  fontSize: emphasis ? 17 : 15,
                  fontWeight: emphasis ? FontWeight.w700 : FontWeight.w600,
                  height: 1.45)),
        ],
      );
}

/// "Edit details" and "New child": side by side, or one above the other when
/// a label does not fit in half the width (large text on a small phone).
class _ResultActions extends StatelessWidget {
  const _ResultActions();

  static const _padding = 12.0, _iconSize = 22.0, _iconGap = 8.0;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    const padding =
        WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: _padding));
    final edit = OutlinedButton.icon(
      key: const Key('editButton'),
      style: const ButtonStyle(padding: padding),
      onPressed: () => Navigator.of(context).pop(false),
      icon: const Icon(Icons.edit_outlined, size: 20),
      label: Text(s.editDetails, textAlign: TextAlign.center),
    );
    final newChild = FilledButton.icon(
      key: const Key('newChildButton'),
      style: const ButtonStyle(padding: padding),
      onPressed: () => Navigator.of(context).pop(true),
      icon: const Icon(Icons.person_add_alt_1_rounded, size: _iconSize),
      label: Text(s.newChild, textAlign: TextAlign.center),
    );

    bool fits(String label, ButtonStyle? style, double width) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: style?.textStyle?.resolve({})),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      final needed = painter.width + _iconSize + _iconGap + 2 * _padding;
      painter.dispose();
      return needed <= width;
    }

    return LayoutBuilder(builder: (context, box) {
      final half = (box.maxWidth - Space.md) / 2;
      final sideBySide =
          fits(s.editDetails, theme.outlinedButtonTheme.style, half) &&
              fits(s.newChild, theme.filledButtonTheme.style, half);
      if (sideBySide) {
        return Row(children: [
          Expanded(child: edit),
          const SizedBox(width: Space.md),
          Expanded(child: newChild),
        ]);
      }
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [edit, const SizedBox(height: Space.sm), newChild],
      );
    });
  }
}
