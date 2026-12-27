import 'package:flutter/material.dart';

import 'glass.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/formatters.dart';
import 'finarc_status_badge.dart';

class FinarcTransactionTile extends StatelessWidget {
  const FinarcTransactionTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.amount,
    this.prefix,
    this.badges = const [],
    this.amountColor,
    this.onTap,
    this.meta,
    this.amountMeta,
    this.statusLabel,
    this.statusTone = FinarcStatusTone.neutral,
    this.compact = false,
    this.date,
    this.source,
  });

  final String title;
  final String subtitle;
  final String amount;
  final Widget? prefix;
  final List<Widget> badges;
  final Color? amountColor;
  final VoidCallback? onTap;
  final String? meta;
  final String? amountMeta;
  final String? statusLabel;
  final FinarcStatusTone statusTone;
  final bool compact;
  final DateTime? date;
  final String? source;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final iconGap = compact ? AppSpacing.xs : AppSpacing.sm;
    final titleStyle = compact
        ? Theme.of(context).textTheme.labelLarge
        : Theme.of(context).textTheme.titleSmall;
    final resolvedMeta =
        meta ??
        (date == null
            ? null
            : transactionMetaLabel(date!, sourceLabel: source));
    final content = Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : AppSpacing.md,
        vertical: compact ? 7 : 10,
      ),
      decoration: BoxDecoration(
        color: Glass.inset(isDark ? Brightness.dark : Brightness.light),
        borderRadius: BorderRadius.circular(
          compact ? AppRadius.md : AppRadius.lg,
        ),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (prefix != null) ...[prefix!, SizedBox(width: iconGap)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: titleStyle,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (resolvedMeta != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        resolvedMeta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: compact ? 112 : 124),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        amount,
                        textAlign: TextAlign.end,
                        maxLines: 1,
                        style: AppTextStyles.amountStyle(
                          color:
                              amountColor ??
                              Theme.of(context).colorScheme.onSurface,
                          size: compact ? 13.5 : 14.5,
                          weight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (amountMeta != null) ...[
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          amountMeta!,
                          textAlign: TextAlign.end,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                    if (statusLabel != null) ...[
                      const SizedBox(height: 4),
                      FinarcStatusBadge(
                        label: statusLabel!,
                        tone: statusTone,
                        compact: true,
                      ),
                    ],
                  ],
                ),
              ),
              if (onTap != null) ...[
                const SizedBox(width: AppSpacing.xs),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 16,
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.5),
                ),
              ],
            ],
          ),
          if (badges.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(
                top: 3,
                left: prefix == null ? 0 : (compact ? 36 : 42),
              ),
              child: Wrap(spacing: 5, runSpacing: 4, children: badges),
            ),
        ],
      ),
    );

    if (onTap == null) return content;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: content,
    );
  }
}
