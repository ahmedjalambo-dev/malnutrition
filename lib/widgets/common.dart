import 'package:flutter/material.dart';

import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../developer.dart';
import '../input_parsing.dart';
import '../l10n/strings.dart';
import '../version.dart';
import '../theme.dart';

/// Gives every screen access to the Arabic/English switch.
class LanguageScope extends InheritedWidget {
  final VoidCallback toggle;
  const LanguageScope({super.key, required this.toggle, required super.child});

  static LanguageScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LanguageScope>();

  @override
  bool updateShouldNotify(LanguageScope oldWidget) => toggle != oldWidget.toggle;
}

/// Compact "EN" / "ع" pill in the app bar.
class LanguageButton extends StatelessWidget {
  const LanguageButton({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: Space.md),
      child: Tooltip(
        message: s.languageTooltip,
        child: OutlinedButton(
          key: const Key('languageToggle'),
          onPressed: LanguageScope.maybeOf(context)?.toggle,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(52, 40),
            padding: const EdgeInsets.symmetric(horizontal: Space.md),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            backgroundColor: AppColors.surface,
          ),
          child: Text(s.languageToggle,
              semanticsLabel: s.languageTooltip,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        ),
      ),
    );
  }
}

/// Section heading outside a white card, iOS "grouped list" style.
class Section extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;
  final double gap;

  const Section({
    super.key,
    required this.title,
    required this.icon,
    required this.children,
    this.gap = Space.lg,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(
                start: Space.xs, bottom: Space.sm),
            child: Row(children: [
              Icon(icon, size: 18, color: AppColors.primary),
              const SizedBox(width: Space.sm),
              Expanded(child: Text(title, style: t.titleSmall)),
            ]),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(Space.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < children.length; i++) ...[
                    if (i > 0) SizedBox(height: gap),
                    children[i],
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// White bar fixed at the bottom with the screen's main actions.
class BottomActionBar extends StatelessWidget {
  final List<Widget> children;
  const BottomActionBar({super.key, required this.children});

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
                Space.lg, Space.md, Space.lg, Space.md),
            child: Row(children: children),
          ),
        ),
      );
}

class AppFooter extends StatelessWidget {
  const AppFooter({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(Space.sm, 0, Space.sm, Space.lg),
        child: Column(
          children: [
            Text(
              AppStrings.of(context).footer,
              key: const Key('footer'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: Space.lg),
            const Divider(indent: Space.xxl, endIndent: Space.xxl),
            const SizedBox(height: Space.lg),
            const DeveloperCredit(),
          ],
        ),
      );
}

/// "Developed by Ahmed Jalambo" and the profile links (lib/developer.dart).
class DeveloperCredit extends StatelessWidget {
  const DeveloperCredit({super.key});

  Future<void> _open(BuildContext context, DeveloperLink link) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final failed = AppStrings.of(context).linkOpenFailed;
    bool ok;
    try {
      ok = await openExternalUrl(Uri.parse(link.url));
    } catch (_) {
      ok = false;
    }
    if (!ok) messenger?.showSnackBar(SnackBar(content: Text(failed)));
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Column(
      key: const Key('developerCredit'),
      children: [
        Text.rich(
          TextSpan(children: [
            TextSpan(text: '${s.developedBy} '),
            // Arabic name in Arabic; the English name kept left-to-right.
            TextSpan(
              text: s.ar ? developerName(true) : ltr(developerName(false)),
              style: const TextStyle(
                  fontWeight: FontWeight.w700, color: AppColors.text),
            ),
          ]),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, color: AppColors.textMuted),
        ),
        const SizedBox(height: Space.xs),
        // Small grey icons in the footer's text colour; each keeps a
        // 40x40 invisible tap area so it stays easy to press.
        Wrap(
          alignment: WrapAlignment.center,
          spacing: Space.xs,
          children: [
            for (final link in developerLinks)
              IconButton(
                key: Key('link_${link.id}'),
                tooltip: link.label,
                onPressed: () => _open(context, link),
                constraints: const BoxConstraints.tightFor(width: 40, height: 40),
                padding: EdgeInsets.zero,
                style: IconButton.styleFrom(
                  foregroundColor: AppColors.textMuted,
                  highlightColor: AppColors.neutralTint,
                ),
                icon: FaIcon(link.icon,
                    size: 16,
                    color: AppColors.textMuted,
                    semanticLabel: link.label),
              ),
          ],
        ),
        const SizedBox(height: Space.xs),
        Text(
          'v$appVersion',
          key: const Key('appVersion'),
          textDirection: TextDirection.ltr,
          style: const TextStyle(fontSize: 12, color: Color(0xFF8A9494)),
        ),
      ],
    );
  }
}

/// Keeps content readable on tablets.
class MaxWidth extends StatelessWidget {
  final Widget child;
  const MaxWidth({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: child,
        ),
      );
}
