import 'package:flutter/material.dart';
import 'package:malnutrition_zscore/malnutrition_calculator.dart';

import '../l10n/strings.dart';
import '../theme.dart';

/// Two large tiles: boy / girl.
class SexSelector extends StatelessWidget {
  final Sex? value;
  final ValueChanged<Sex> onChanged;
  final bool hasError;

  const SexSelector({
    super.key,
    required this.value,
    required this.onChanged,
    this.hasError = false,
  });

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Row(children: [
      Expanded(
        child: _ChoiceTile(
          key: const Key('sexMale'),
          icon: Icons.boy_rounded,
          label: s.boy,
          selected: value == Sex.male,
          hasError: hasError,
          onTap: () => onChanged(Sex.male),
        ),
      ),
      const SizedBox(width: Space.md),
      Expanded(
        child: _ChoiceTile(
          key: const Key('sexFemale'),
          icon: Icons.girl_rounded,
          label: s.girl,
          selected: value == Sex.female,
          hasError: hasError,
          onTap: () => onChanged(Sex.female),
        ),
      ),
    ]);
  }
}

class _ChoiceTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final bool hasError;
  final VoidCallback onTap;

  const _ChoiceTile({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.hasError,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor = selected
        ? AppColors.primary
        : hasError
            ? AppColors.sam
            : AppColors.borderStrong;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: selected ? AppColors.primaryTint : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.field),
          side: BorderSide(color: borderColor, width: selected ? 2 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 60,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon,
                    size: 28,
                    color: selected ? AppColors.primary : AppColors.textMuted),
                const SizedBox(width: Space.sm),
                Flexible(
                  child: Text(label,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                        color: selected ? AppColors.primary : AppColors.text,
                      )),
                ),
                if (selected) ...[
                  const SizedBox(width: Space.sm),
                  const Icon(Icons.check_circle, size: 20, color: AppColors.primary),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Segmented control for oedema. Any grade is shown in red: it is serious.
class OedemaSelector extends StatelessWidget {
  final Oedema value;
  final ValueChanged<Oedema> onChanged;

  const OedemaSelector({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final items = [
      (Oedema.none, s.oedemaNone),
      (Oedema.plus1, '+'),
      (Oedema.plus2, '++'),
      (Oedema.plus3, '+++'),
    ];
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(Radii.field),
        border: Border.all(color: AppColors.borderStrong),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const VerticalDivider(width: 1, color: AppColors.border),
          Expanded(
            flex: i == 0 ? 3 : 2,
            child: _Segment(
              key: Key('oedema_${items[i].$1.name}'),
              label: items[i].$2,
              selected: value == items[i].$1,
              danger: items[i].$1 != Oedema.none,
              onTap: () => onChanged(items[i].$1),
            ),
          ),
        ],
      ]),
    );
  }
}

class _Segment extends StatelessWidget {
  final String label;
  final bool selected;
  final bool danger;
  final VoidCallback onTap;

  const _Segment({
    super.key,
    required this.label,
    required this.selected,
    required this.danger,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = danger ? AppColors.sam : AppColors.primary;
    final bg = danger ? AppColors.samTint : AppColors.primaryTint;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? bg : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Center(
            child: Text(
              label,
              textDirection: TextDirection.ltr,
              style: TextStyle(
                fontSize: label.startsWith('+') ? 18 : 15,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? fg : AppColors.text,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A whole-row switch with a helper line.
class SwitchRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const SwitchRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return MergeSemantics(
      child: InkWell(
        onTap: () => onChanged(!value),
        borderRadius: BorderRadius.circular(Radii.field),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.xs),
          child: Row(children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: t.labelMedium),
                  const SizedBox(height: 2),
                  Text(subtitle, style: t.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: Space.md),
            Switch(value: value, onChanged: onChanged),
          ]),
        ),
      ),
    );
  }
}
