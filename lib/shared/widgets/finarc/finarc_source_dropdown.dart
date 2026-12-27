import 'package:flutter/material.dart';

import 'glass.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';

class FinarcSourceDropdownOption<T> {
  const FinarcSourceDropdownOption({required this.value, required this.label});

  final T value;
  final String label;
}

class FinarcSourceDropdown<T> extends StatelessWidget {
  const FinarcSourceDropdown({
    super.key,
    required this.label,
    required this.placeholder,
    required this.options,
    required this.value,
    required this.onChanged,
    this.validator,
    this.enabled = true,
    this.icon = Icons.account_balance_wallet_outlined,
    this.emptyText = 'No sources available',
  });

  final String label;
  final String placeholder;
  final List<FinarcSourceDropdownOption<T>> options;
  final T? value;
  final ValueChanged<T?> onChanged;
  final FormFieldValidator<T>? validator;
  final bool enabled;
  final IconData icon;
  final String emptyText;

  static const double _iconsAndPadding = 116;

  /// Labels end in a balance or card number ("Salary Account • ₹84,250.50").
  /// The field would cut that end off and show a wrong-looking amount, so
  /// shorten the name instead, or leave the amount out if nothing else fits.
  static String _shortenName(
    String label, {
    required double maxWidth,
    required TextStyle? style,
    required TextScaler textScaler,
  }) {
    bool fits(String text) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width <= maxWidth;
    }

    if (fits(label)) return label;
    final split = label.lastIndexOf(' • ');
    final name = split < 0 ? label : label.substring(0, split);
    final end = split < 0 ? '' : label.substring(split);
    String? shorten(String end) {
      for (var length = name.length - 1; length >= 4; length--) {
        final short = '${name.substring(0, length).trimRight()}…$end';
        if (fits(short)) return short;
      }
      return null;
    }

    return shorten(end) ?? (fits(name) ? name : shorten('') ?? name);
  }

  @override
  Widget build(BuildContext context) {
    return FormField<T>(
      initialValue: value,
      validator: validator,
      builder: (field) {
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        final selectedValue = options.any((option) => option.value == value)
            ? value
            : null;
        final displayText = selectedValue == null
            ? placeholder
            : options
                  .firstWhere((option) => option.value == selectedValue)
                  .label;
        final menuBackground = Glass.inset(
          isDark ? Brightness.dark : Brightness.light,
        );
        final borderColor = isDark
            ? AppColors.darkBorder
            : AppColors.lightBorder;
        final menuTextStyle = theme.textTheme.bodyLarge?.copyWith(
          fontWeight: FontWeight.w600,
          color: theme.colorScheme.onSurface,
        );
        final placeholderStyle = menuTextStyle?.copyWith(
          color: theme.colorScheme.onSurface.withValues(alpha: 0.68),
        );

        return LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.hasBoundedWidth
                ? constraints.maxWidth
                : null;
            final fieldStyle = theme.textTheme.bodyLarge;
            String fitLabel(String text) => width == null
                ? text
                : _shortenName(
                    text,
                    maxWidth: width - _iconsAndPadding,
                    style: fieldStyle,
                    textScaler: MediaQuery.textScalerOf(context),
                  );

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownMenu<T?>(
                  // The field only reads its text once, so start it afresh when
                  // it changes: a save alters the balance, or the phone is
                  // turned and there is room for more.
                  key: ValueKey(fitLabel(displayText)),
                  enabled: enabled && options.isNotEmpty,
                  initialSelection: selectedValue,
                  width: width,
                  expandedInsets: EdgeInsets.zero,
                  requestFocusOnTap: false,
                  menuHeight: 360,
                  leadingIcon: Icon(
                    icon,
                    color: isDark
                        ? AppColors.darkAccent
                        : AppColors.lightAccent,
                  ),
                  textStyle: fieldStyle,
                  label: Text(label),
                  hintText: options.isEmpty ? emptyText : displayText,
                  menuStyle: MenuStyle(
                    backgroundColor: WidgetStatePropertyAll(menuBackground),
                    surfaceTintColor: const WidgetStatePropertyAll(
                      Colors.transparent,
                    ),
                    elevation: const WidgetStatePropertyAll(8),
                    shadowColor: WidgetStatePropertyAll(
                      Colors.black.withValues(alpha: isDark ? 0.32 : 0.12),
                    ),
                    padding: const WidgetStatePropertyAll(
                      EdgeInsets.symmetric(vertical: AppSpacing.xs),
                    ),
                    side: WidgetStatePropertyAll(
                      BorderSide(color: borderColor),
                    ),
                    shape: WidgetStatePropertyAll(
                      RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                      ),
                    ),
                  ),
                  dropdownMenuEntries: [
                    DropdownMenuEntry<T?>(
                      value: null,
                      label: placeholder,
                      style: ButtonStyle(
                        textStyle: WidgetStatePropertyAll(placeholderStyle),
                        foregroundColor: WidgetStatePropertyAll(
                          theme.colorScheme.onSurface.withValues(alpha: 0.7),
                        ),
                        padding: const WidgetStatePropertyAll(
                          EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.sm,
                          ),
                        ),
                        overlayColor: WidgetStatePropertyAll(
                          theme.colorScheme.onSurface.withValues(alpha: 0.06),
                        ),
                      ),
                    ),
                    ...options.map(
                      (option) => DropdownMenuEntry<T?>(
                        value: option.value,
                        label: fitLabel(option.label),
                        labelWidget: Text(option.label),
                        style: ButtonStyle(
                          textStyle: WidgetStatePropertyAll(menuTextStyle),
                          padding: const WidgetStatePropertyAll(
                            EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.sm,
                            ),
                          ),
                          overlayColor: WidgetStatePropertyAll(
                            theme.colorScheme.onSurface.withValues(alpha: 0.06),
                          ),
                        ),
                      ),
                    ),
                  ],
                  onSelected: enabled
                      ? (selected) {
                          field.didChange(selected);
                          onChanged(selected);
                        }
                      : null,
                ),
                if (field.hasError) ...[
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: Text(
                      field.errorText!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        );
      },
    );
  }
}
