import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import 'finarc_card.dart';
import 'finarc_status_badge.dart';

class FinarcBalanceCard extends StatelessWidget {
  const FinarcBalanceCard({
    super.key,
    required this.label,
    required this.value,
    this.subtitle,
    this.statusLabel,
    this.trendLabel,
    this.isHero = false,
    this.leading,
  });

  final String label;
  final String value;
  final String? subtitle;
  final String? statusLabel;
  final String? trendLabel;
  final bool isHero;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return FinarcCard(
      padding: EdgeInsets.all(isHero ? AppSpacing.lg : AppSpacing.md),
      gradient: isHero
          ? LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? [
                      AppColors.darkHeroGradientStart.withValues(alpha: 0.95),
                      AppColors.darkHeroGradientEnd,
                    ]
                  : [
                      AppColors.lightHeroGradientStart,
                      AppColors.lightHeroGradientEnd,
                    ],
            )
          : null,
      borderColor: isHero
          ? (isDark
                ? AppColors.darkAccent.withValues(alpha: 0.35)
                : AppColors.lightPrimary.withValues(alpha: 0.22))
          : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: AppSpacing.xs),
              ],
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
              if (statusLabel != null)
                FinarcStatusBadge(
                  label: statusLabel!,
                  tone: isHero
                      ? FinarcStatusTone.info
                      : FinarcStatusTone.success,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: AppTextStyles.amountStyle(
                color: Theme.of(context).colorScheme.onSurface,
                size: isHero ? 30 : 24,
                weight: FontWeight.w800,
              ),
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(subtitle!, style: Theme.of(context).textTheme.labelMedium),
          ],
          if (trendLabel != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Icon(
                  Icons.trending_up_rounded,
                  size: 14,
                  color: isDark
                      ? AppColors.darkSuccess
                      : AppColors.lightSuccess,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    trendLabel!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: isDark
                          ? AppColors.darkSuccess
                          : AppColors.lightSuccess,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
