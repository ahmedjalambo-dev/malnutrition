import 'package:flutter/material.dart';
import 'package:malnutrition_zscore/malnutrition_calculator.dart';

import '../l10n/strings.dart';
import '../theme.dart';

/// Colour + icon for each category. Colour is never the only signal:
/// every use also shows the icon and the text.
class StatusStyle {
  final Color fg;
  final Color bg;
  final IconData icon;
  const StatusStyle(this.fg, this.bg, this.icon);

  factory StatusStyle.of(NutritionStatus s) => switch (s) {
        NutritionStatus.sam =>
          const StatusStyle(AppColors.sam, AppColors.samTint, Icons.report_rounded),
        NutritionStatus.mam => const StatusStyle(
            AppColors.mam, AppColors.mamTint, Icons.warning_amber_rounded),
        NutritionStatus.normal => const StatusStyle(
            AppColors.normal, AppColors.normalTint, Icons.check_circle_rounded),
        NutritionStatus.notApplicable => const StatusStyle(
            AppColors.na, AppColors.naTint, Icons.remove_circle_outline),
      };
}

/// Small rounded label: "SAM", "MAM", "طبيعي".
class StatusPill extends StatelessWidget {
  final NutritionStatus status;
  const StatusPill(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final st = StatusStyle.of(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: st.bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(st.icon, size: 16, color: st.fg),
        const SizedBox(width: 4),
        Text(AppStrings.of(context).statusShort(status),
            style: TextStyle(
                fontSize: 13, fontWeight: FontWeight.w700, color: st.fg)),
      ]),
    );
  }
}

/// The overall result: category in big type and programme eligibility.
class ResultHero extends StatelessWidget {
  final NutritionStatus status;
  final bool eligible;

  const ResultHero({super.key, required this.status, required this.eligible});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final st = StatusStyle.of(status);
    final na = status == NutritionStatus.notApplicable;
    return Container(
      key: const Key('overallCard'),
      decoration: BoxDecoration(
        color: st.bg,
        borderRadius: BorderRadius.circular(Radii.hero),
        border: Border.all(color: st.fg.withValues(alpha: 0.35), width: 1.5),
      ),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.all(Space.xl - 4),
          child: Row(children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(color: st.fg, shape: BoxShape.circle),
              child: Icon(st.icon, color: Colors.white, size: 32),
            ),
            const SizedBox(width: Space.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.overallResult,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: st.fg.withValues(alpha: 0.85))),
                  const SizedBox(height: 2),
                  Text(na ? s.noClassification : s.statusName(status),
                      key: const Key('overallText'),
                      style: TextStyle(
                          fontSize: na ? 18 : 22,
                          fontWeight: FontWeight.w700,
                          height: 1.3,
                          color: st.fg)),
                  if (status == NutritionStatus.sam ||
                      status == NutritionStatus.mam) ...[
                    const SizedBox(height: Space.xs),
                    Text(s.statusShort(status),
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1,
                            color: st.fg)),
                  ],
                ],
              ),
            ),
          ]),
        ),
        Divider(height: 1, color: st.fg.withValues(alpha: 0.2)),
        Padding(
          key: const Key('eligible'),
          padding: const EdgeInsets.symmetric(
              horizontal: Space.xl - 4, vertical: Space.md + 2),
          child: Row(children: [
            Expanded(
              child: Text(s.eligible,
                  style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.text)),
            ),
            Icon(eligible ? Icons.check_circle_rounded : Icons.cancel_rounded,
                size: 20, color: eligible ? st.fg : AppColors.textMuted),
            const SizedBox(width: 6),
            Text(eligible ? s.yes : s.no,
                key: const Key('eligibleValue'),
                style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: eligible ? st.fg : AppColors.textMuted)),
          ]),
        ),
      ]),
    );
  }
}

/// Strong red banner: refer to inpatient care (oedema).
class ReferBanner extends StatelessWidget {
  final List<String> lines;
  const ReferBanner({super.key, required this.lines});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Container(
      key: const Key('referBanner'),
      padding: const EdgeInsets.all(Space.lg),
      decoration: BoxDecoration(
        color: AppColors.sam,
        borderRadius: BorderRadius.circular(Radii.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.local_hospital_rounded, color: Colors.white, size: 28),
            const SizedBox(width: Space.md),
            Expanded(
              child: Text(s.referInpatientBanner,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      height: 1.35,
                      fontWeight: FontWeight.w700)),
            ),
          ]),
          for (final l in lines)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: Space.sm, start: 40),
              child: Text(l,
                  style: const TextStyle(
                      color: Colors.white, fontSize: 14, height: 1.5)),
            ),
        ],
      ),
    );
  }
}

enum NoticeTone { info, warning }

/// Tinted callout for a package notice.
class NoticeCallout extends StatelessWidget {
  final String text;
  final NoticeTone tone;
  const NoticeCallout({super.key, required this.text, required this.tone});

  @override
  Widget build(BuildContext context) {
    final warn = tone == NoticeTone.warning;
    final fg = warn ? AppColors.mam : AppColors.primary;
    return Container(
      padding: const EdgeInsets.all(Space.md + 2),
      decoration: BoxDecoration(
        color: warn ? AppColors.mamTint : AppColors.primaryTint,
        borderRadius: BorderRadius.circular(Radii.field),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(warn ? Icons.warning_amber_rounded : Icons.info_outline_rounded,
            size: 20, color: fg),
        const SizedBox(width: Space.md),
        Expanded(
          child: Text(text,
              style: const TextStyle(
                  fontSize: 14, height: 1.55, color: AppColors.text)),
        ),
      ]),
    );
  }
}
