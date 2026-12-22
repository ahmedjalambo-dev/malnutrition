import 'package:flutter/material.dart';

import '../l10n/strings.dart';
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
        child: Text(
          AppStrings.of(context).footer,
          key: const Key('footer'),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      );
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
