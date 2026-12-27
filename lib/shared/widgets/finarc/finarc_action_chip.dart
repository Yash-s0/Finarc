import 'package:flutter/material.dart';

import 'glass.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';

class FinarcActionChip extends StatelessWidget {
  const FinarcActionChip({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.detail,
    this.selected = false,
  });

  final String label;

  /// Shown after [label], and kept whole when [label] has to be shortened.
  final String? detail;
  final VoidCallback onTap;
  final IconData? icon;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = selected
        ? Colors.white
        : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.82);

    return ActionChip(
      onPressed: onTap,
      avatar: icon == null
          ? null
          : Container(
              height: 18,
              width: 18,
              decoration: BoxDecoration(
                color: selected
                    ? Colors.white.withValues(alpha: 0.2)
                    : (isDark
                              ? AppColors.darkPrimarySoft
                              : AppColors.lightPrimarySoft)
                          .withValues(alpha: 0.95),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Icon(
                icon,
                size: 12,
                color: selected
                    ? Colors.white
                    : (isDark ? AppColors.darkAccent : AppColors.lightAccent),
              ),
            ),
      label: detail == null
          ? Text(label)
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(' · $detail'),
              ],
            ),
      labelStyle: Theme.of(
        context,
      ).textTheme.labelMedium?.copyWith(color: fg, fontWeight: FontWeight.w700),
      backgroundColor: selected
          ? (isDark ? AppColors.darkPrimary : AppColors.lightPrimary)
          : (Glass.inset(isDark ? Brightness.dark : Brightness.light)),
      side: BorderSide(
        color: selected
            ? (isDark ? AppColors.darkAccent : AppColors.lightAccent)
                  .withValues(alpha: 0.9)
            : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
      ),
      elevation: 0,
      pressElevation: 0,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
    );
  }
}
