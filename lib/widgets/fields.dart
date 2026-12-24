import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../input_parsing.dart';
import '../theme.dart';

/// Label that stays above the field, with an optional "Optional" tag.
class FieldLabel extends StatelessWidget {
  final String text;
  final String? tag;
  const FieldLabel(this.text, {super.key, this.tag});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: Space.sm),
        child: Wrap(
          spacing: Space.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(text, style: Theme.of(context).textTheme.labelMedium),
            if (tag != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: Space.sm, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.neutralTint,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(tag!,
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textMuted)),
              ),
          ],
        ),
      );
}

/// Inline error under a non-text control (sex tiles, date).
class InlineError extends StatelessWidget {
  final String? text;
  const InlineError(this.text, {super.key});

  @override
  Widget build(BuildContext context) => text == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: Space.sm),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.error_outline, size: 18, color: AppColors.sam),
            const SizedBox(width: 6),
            Expanded(
              child: Text(text!,
                  style: const TextStyle(
                      color: AppColors.sam, fontSize: 13, height: 1.4)),
            ),
          ]),
        );
}

/// Number input with a persistent label above and the unit as a suffix.
class NumberField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode? focusNode;
  final String label;
  final String unit;
  final String? tag;
  final String? error;
  final bool decimal;
  final TextInputAction action;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback onChanged;

  const NumberField({
    super.key,
    required this.controller,
    required this.label,
    required this.unit,
    required this.decimal,
    required this.onChanged,
    this.focusNode,
    this.tag,
    this.error,
    this.action = TextInputAction.next,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(label, tag: tag),
        TextField(
          controller: controller,
          focusNode: focusNode,
          keyboardType: TextInputType.numberWithOptions(decimal: decimal),
          textInputAction: action,
          onSubmitted: onSubmitted,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp('[0-9٠-٩۰-۹.,٫]')),
          ],
          // Digits are typed left to right, aligned with the label.
          textDirection: TextDirection.ltr,
          textAlign: rtl ? TextAlign.right : TextAlign.left,
          style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w500,
              fontFeatures: tabularDigits),
          onChanged: (_) => onChanged(),
          decoration: InputDecoration(
            errorText: error,
            // Unit always visible (suffixText hides it until focus).
            suffixIcon: Padding(
              padding: const EdgeInsetsDirectional.only(end: Space.lg, start: Space.sm),
              child: Text(unit,
                  style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textMuted)),
            ),
            suffixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
          ),
        ),
      ],
    );
  }
}

/// Date typed directly as dd/mm/yyyy (slashes added automatically), with a
/// calendar button for those who prefer to pick.
class DateTextField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode? focusNode;
  final String label;
  final String hint;
  final String calendarTooltip;
  final String? error;
  final VoidCallback onChanged;
  final VoidCallback onCalendar;
  final ValueChanged<String>? onSubmitted;

  const DateTextField({
    super.key,
    required this.controller,
    required this.label,
    required this.hint,
    required this.calendarTooltip,
    required this.onChanged,
    required this.onCalendar,
    this.focusNode,
    this.error,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(label),
        TextField(
          controller: controller,
          focusNode: focusNode,
          // Number pad that also offers "/" on most phones.
          keyboardType: TextInputType.datetime,
          textInputAction: TextInputAction.next,
          onSubmitted: onSubmitted,
          inputFormatters: [DateInputFormatter(rtl: rtl)],
          // Typed the way the language reads: Arabic from the right
          // (day on the right, year on the left), English from the left.
          // Matches the hint "يوم/شهر/سنة" / "dd/mm/yyyy".
          textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
          textAlign: TextAlign.start,
          style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w500,
              fontFeatures: tabularDigits),
          onChanged: (_) => onChanged(),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(
                fontSize: 17, fontWeight: FontWeight.w400, color: Color(0xFFA9B1B1)),
            errorText: error,
            suffixIcon: IconButton(
              key: const Key('birthCalendarButton'),
              tooltip: calendarTooltip,
              onPressed: onCalendar,
              icon: const Icon(Icons.calendar_month_outlined,
                  color: AppColors.primary),
            ),
          ),
        ),
      ],
    );
  }
}
