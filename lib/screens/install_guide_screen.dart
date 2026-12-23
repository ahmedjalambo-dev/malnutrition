import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Web on iPhone: how to add the app to the Home Screen so it works offline.
class InstallGuideScreen extends StatelessWidget {
  /// Safari can add to the Home Screen; other browsers get an extra step.
  final bool isSafari;
  final VoidCallback onDone;

  const InstallGuideScreen({
    super.key,
    required this.isSafari,
    required this.onDone,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final t = Theme.of(context).textTheme;
    final steps = <(IconData, String, String)>[
      if (!isSafari) (Icons.explore_outlined, s.guideStepSafari, s.guideStepSafariHint),
      (Icons.ios_share, s.guideStepShare, s.guideStepShareHint),
      (Icons.add_box_outlined, s.guideStepAdd, s.guideStepAddHint),
      (Icons.touch_app_outlined, s.guideStepOpen, s.guideStepOpenHint),
    ];

    return Scaffold(
      key: const Key('installGuide'),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(s.installHow, style: t.titleLarge),
        actions: const [LanguageButton()],
      ),
      bottomNavigationBar: BottomActionBar(children: [
        Expanded(
          child: FilledButton(
            key: const Key('guideDone'),
            onPressed: onDone,
            child: Text(s.guideGotIt),
          ),
        ),
      ]),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(Space.lg, Space.sm, Space.lg, Space.lg),
          children: [
            MaxWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Image.asset('assets/brand/logo.png',
                          width: 84, height: 84, excludeFromSemantics: true),
                    ),
                  ),
                  const SizedBox(height: Space.lg),
                  Text(s.guideTitle,
                      textAlign: TextAlign.center, style: t.headlineSmall),
                  const SizedBox(height: Space.xs),
                  Text(s.guideSubtitle,
                      textAlign: TextAlign.center,
                      style: t.bodyLarge?.copyWith(color: AppColors.textMuted)),
                  const SizedBox(height: Space.xl),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(Space.lg),
                      child: Column(children: [
                        for (var i = 0; i < steps.length; i++) ...[
                          if (i > 0) const Divider(height: Space.xl),
                          _Step(
                            key: Key('guideStep$i'),
                            number: i + 1,
                            icon: steps[i].$1,
                            title: steps[i].$2,
                            hint: steps[i].$3,
                          ),
                        ],
                      ]),
                    ),
                  ),
                  const SizedBox(height: Space.lg),
                  Container(
                    padding: const EdgeInsets.all(Space.md + 2),
                    decoration: BoxDecoration(
                      color: AppColors.normalTint,
                      borderRadius: BorderRadius.circular(Radii.field),
                    ),
                    child: Row(children: [
                      const Icon(Icons.wifi_off_rounded, color: AppColors.normal),
                      const SizedBox(width: Space.md),
                      Expanded(
                        child: Text(s.guideDone,
                            style: const TextStyle(
                                fontSize: 15,
                                height: 1.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.normal)),
                      ),
                    ]),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  final int number;
  final IconData icon;
  final String title;
  final String hint;

  const _Step({
    super.key,
    required this.number,
    required this.icon,
    required this.title,
    required this.hint,
  });

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
                color: AppColors.primary, shape: BoxShape.circle),
            child: Text('$number',
                style: const TextStyle(
                    color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: Space.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w600, height: 1.45)),
                const SizedBox(height: 2),
                Text(hint,
                    style: const TextStyle(
                        fontSize: 13.5, height: 1.5, color: AppColors.textMuted)),
              ],
            ),
          ),
          const SizedBox(width: Space.sm),
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.primaryTint,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: AppColors.primary, size: 24),
          ),
        ],
      );
}
