import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/finarc/finarc_widgets.dart';
import '../data/cards_providers.dart';

class CardDetailScreen extends ConsumerWidget {
  const CardDetailScreen({super.key, required this.cardId});

  static const int _recentTransactionLimit = 20;

  final int cardId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (cardId <= 0) {
      return FinarcScaffold(
        appBar: const FinarcAppBar(title: 'Card Detail'),
        body: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            FinarcEmptyState(
              title: 'Invalid card route',
              subtitle: 'This card link is invalid.',
              icon: Icons.error_outline,
            ),
            const SizedBox(height: AppSpacing.sm),
            FinarcPrimaryButton(
              onPressed: () => context.go('/cards'),
              icon: Icons.arrow_back_rounded,
              label: 'Back to Cards',
            ),
          ],
        ),
      );
    }

    final state = ref.watch(cardDetailProvider(cardId));

    return state.when(
      loading: () => const FinarcScaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => FinarcScaffold(
        appBar: const FinarcAppBar(title: 'Card Detail'),
        body: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            FinarcEmptyState(
              title: 'Card not found',
              subtitle: 'This card may have been deleted after reset.',
              icon: Icons.credit_card_off_outlined,
            ),
            const SizedBox(height: AppSpacing.sm),
            FinarcPrimaryButton(
              onPressed: () => context.go('/cards'),
              icon: Icons.arrow_back_rounded,
              label: 'Back to Cards',
            ),
          ],
        ),
      ),
      data: (vm) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final card = vm.card;
        final dueLabel = _dueLabel(vm.dueCountdownDays);
        final tone = _toneForStatus(vm.billStatus);
        final paidAmount = vm.currentBill?.paidAmount ?? 0;
        final remainingDue = vm.currentDueAmount;
        final hasActiveBill = vm.currentBill != null;
        final canRecordPayment = hasActiveBill && remainingDue > 0.009;
        final statementPeriod = vm.currentBill == null
            ? null
            : _statementPeriodText(vm.currentBill!);
        final unbilledPeriodStart = vm.currentBill?.cycleEndDate.add(
          const Duration(days: 1),
        );

        return DefaultTabController(
          length: 4,
          child: FinarcScaffold(
            appBar: FinarcAppBar(
              title: '${card.bankName} • ${card.nickname}',
              actions: [
                IconButton(
                  tooltip: 'Edit card details',
                  onPressed: () => context.push('/cards/add?editId=$cardId'),
                  icon: const Icon(Icons.edit_outlined),
                ),
              ],
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(52),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    0,
                    AppSpacing.md,
                    AppSpacing.xs,
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.darkSurfaceLow
                          : AppColors.lightSurfaceHigh,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(
                        color: isDark
                            ? AppColors.darkBorder
                            : AppColors.lightBorder,
                      ),
                    ),
                    child: TabBar(
                      dividerColor: Colors.transparent,
                      indicatorSize: TabBarIndicatorSize.tab,
                      indicator: BoxDecoration(
                        color: isDark
                            ? AppColors.darkPrimarySoft
                            : AppColors.lightPrimarySoft,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        border: Border.all(
                          color:
                              (isDark
                                      ? AppColors.darkAccent
                                      : AppColors.lightAccent)
                                  .withValues(alpha: 0.42),
                        ),
                      ),
                      indicatorPadding: const EdgeInsets.all(4),
                      labelStyle: Theme.of(context).textTheme.labelMedium
                          ?.copyWith(
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                      unselectedLabelStyle: Theme.of(
                        context,
                      ).textTheme.labelMedium,
                      tabs: const [
                        Tab(text: 'Overview'),
                        Tab(text: 'Unbilled'),
                        Tab(text: 'Billed'),
                        Tab(text: 'History'),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            body: TabBarView(
              children: [
                RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(cardDetailProvider(cardId));
                    await ref.read(cardDetailProvider(cardId).future);
                  },
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(AppSpacing.md),
                    children: [
                      FinarcCardPreview(
                        bank: card.bankName,
                        nickname: card.nickname,
                        maskedNumber: card.maskedNumber,
                        outstanding: inr(vm.totalOutstanding),
                        utilization: vm.utilization,
                        dueLabel: dueLabel,
                        dueTone: tone,
                        footer: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Last 4: ${card.last4}',
                                style: Theme.of(context).textTheme.labelMedium,
                              ),
                            ),
                            FinarcStatusBadge(
                              label: vm.billStatus.toUpperCase(),
                              tone: tone,
                              compact: true,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      GridView(
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisExtent: FinarcMetricCard.gridRowHeight,
                              crossAxisSpacing: AppSpacing.xs,
                              mainAxisSpacing: AppSpacing.xs,
                            ),
                        shrinkWrap: true,
                        padding: EdgeInsets.zero,
                        physics: const NeverScrollableScrollPhysics(),
                        children: [
                          FinarcMetricCard(
                            title: 'Available Limit',
                            value: inr(vm.availableLimit),
                          ),
                          FinarcMetricCard(
                            title: 'Total Outstanding',
                            value: inr(vm.totalOutstanding),
                          ),
                          FinarcMetricCard(
                            title: 'Utilization',
                            value:
                                '${(vm.utilization * 100).toStringAsFixed(1)}%',
                          ),
                          FinarcMetricCard(
                            title: 'Due Countdown',
                            value: vm.dueCountdownDays >= 0
                                ? '${vm.dueCountdownDays} days'
                                : '${vm.dueCountdownDays.abs()} days ago',
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      const FinarcSectionHeader(title: 'Current Statement'),
                      const SizedBox(height: AppSpacing.xs),
                      FinarcCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    vm.currentBill == null
                                        ? 'Statement not generated'
                                        : 'Statement Date: ${_dateText(vm.currentBill!.billingDate)}',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.labelMedium,
                                  ),
                                ),
                                FinarcStatusBadge(
                                  label: vm.billStatus.toUpperCase(),
                                  tone: tone,
                                ),
                              ],
                            ),
                            if (statementPeriod != null) ...[
                              const SizedBox(height: AppSpacing.xxs),
                              Text(
                                'Statement Period: $statementPeriod',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                            if (unbilledPeriodStart != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                'Unbilled starts ${_dateText(unbilledPeriodStart)}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                            const SizedBox(height: AppSpacing.sm),
                            Row(
                              children: [
                                Expanded(
                                  child: _amountBlock(
                                    context,
                                    'Current Due',
                                    inr(vm.currentDueAmount),
                                    isDark
                                        ? AppColors.darkWarning
                                        : AppColors.lightWarning,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: _amountBlock(
                                    context,
                                    'Unbilled Spends',
                                    inr(vm.unbilledAmount),
                                    isDark
                                        ? AppColors.darkAccent
                                        : AppColors.lightAccent,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              'Total Outstanding: ${inr(vm.totalOutstanding)}',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              vm.currentBill == null
                                  ? 'Next statement will be generated automatically.'
                                  : paidAmount > 0
                                  ? 'Paid ${inr(paidAmount)} • Remaining ${inr(remainingDue)}'
                                  : 'Due on ${_dateText(vm.currentBill!.dueDate)}',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            if (vm.currentBill != null) ...[
                              const SizedBox(height: AppSpacing.sm),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: canRecordPayment
                                    ? FinarcPrimaryButton(
                                        onPressed: () => context.push(
                                          '/cards/$cardId/bills/${vm.currentBill!.id}',
                                        ),
                                        label: 'Record Payment',
                                        icon: Icons.payments_outlined,
                                        expand: false,
                                      )
                                    : FinarcSecondaryButton(
                                        onPressed: () => context.push(
                                          '/cards/$cardId/bills/${vm.currentBill!.id}',
                                        ),
                                        label: remainingDue <= 0.009
                                            ? 'Paid'
                                            : 'Bill Detail',
                                        icon: remainingDue <= 0.009
                                            ? Icons.check_circle_outline
                                            : Icons.receipt_long_outlined,
                                      ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      FinarcCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const FinarcSectionHeader(
                              title: 'Recent Transactions',
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            FinarcContainedList(
                              itemCount: math.min(
                                vm.recentTransactions.length,
                                _recentTransactionLimit,
                              ),
                              showAll: true,
                              emptyState: FinarcEmptyState(
                                title: 'No transactions yet',
                                subtitle:
                                    'Card spends will appear here once recorded.',
                                icon: Icons.receipt_long_outlined,
                              ),
                              itemBuilder: (context, index) {
                                final t = vm.recentTransactions[index];
                                final billed = t.cardBillId != null;
                                final isRefund = t.type == 'refund';
                                return FinarcTransactionTile(
                                  title: t.title,
                                  subtitle: t.category,
                                  meta: FinarcTransactionPresentation.meta(
                                    date: t.transactionDate,
                                    source: billed && t.cardBillId != null
                                        ? 'Card • Statement #${t.cardBillId}'
                                        : 'Card',
                                  ),
                                  amount:
                                      '${isRefund ? '+' : '-'}${inr(t.amount)}',
                                  amountColor: isRefund
                                      ? (isDark
                                            ? AppColors.darkSuccess
                                            : AppColors.lightSuccess)
                                      : (isDark
                                            ? AppColors.darkError
                                            : AppColors.lightError),
                                  amountMeta: billed && t.cardBillId != null
                                      ? 'Stmt #${t.cardBillId}'
                                      : null,
                                  badges: [
                                    FinarcTransactionPresentation.billedBadge(
                                      billed: billed,
                                    ),
                                  ],
                                  prefix: CircleAvatar(
                                    radius: 16,
                                    backgroundColor: isDark
                                        ? AppColors.darkPrimarySoft
                                        : AppColors.lightPrimarySoft,
                                    child: const Icon(
                                      Icons.credit_card,
                                      size: 15,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                _transactionTab(
                  ref,
                  context,
                  vm.unbilledTransactions,
                  cardId: cardId,
                  forceBilledState: false,
                  emptyTitle: 'No unbilled spends',
                  emptySubtitle:
                      'New card expenses after statement date appear here.',
                ),
                _transactionTab(
                  ref,
                  context,
                  vm.billedTransactions,
                  cardId: cardId,
                  forceBilledState: true,
                  emptyTitle: 'No billed transactions',
                  emptySubtitle:
                      'Generated statement transactions appear here.',
                ),
                _transactionTab(
                  ref,
                  context,
                  vm.recentTransactions,
                  cardId: cardId,
                  forceBilledState: null,
                  emptyTitle: 'No transaction history',
                  emptySubtitle:
                      'Card history will appear here once you start using this card.',
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static Widget _amountBlock(
    BuildContext context,
    String label,
    String amount,
    Color accent,
  ) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? AppColors.darkSurfaceLow
            : AppColors.lightSurfaceHigh,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: Theme.of(context).brightness == Brightness.dark
              ? AppColors.darkBorder
              : AppColors.lightBorder,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: AppSpacing.xxs),
            FinarcAmountText(
              amount,
              style: AppTextStyles.amountStyle(
                color: accent,
                size: 16,
                weight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _transactionTab(
    WidgetRef ref,
    BuildContext context,
    List<Transaction> transactions, {
    required int cardId,
    required bool? forceBilledState,
    required String emptyTitle,
    required String emptySubtitle,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(cardDetailProvider(cardId));
        await ref.read(cardDetailProvider(cardId).future);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          if (transactions.isEmpty)
            FinarcEmptyState(
              title: emptyTitle,
              subtitle: emptySubtitle,
              icon: Icons.list_alt_outlined,
            )
          else
            ...transactions.map((t) {
              final billed = forceBilledState ?? (t.cardBillId != null);
              final isRefund = t.type == 'refund';
              return FinarcTransactionTile(
                title: t.title,
                subtitle: t.category,
                meta: FinarcTransactionPresentation.meta(
                  date: t.transactionDate,
                  source: billed && t.cardBillId != null
                      ? 'Card • Statement #${t.cardBillId}'
                      : 'Card',
                ),
                amount: '${isRefund ? '+' : '-'}${inr(t.amount)}',
                amountColor: isRefund
                    ? (isDark ? AppColors.darkSuccess : AppColors.lightSuccess)
                    : (isDark ? AppColors.darkError : AppColors.lightError),
                amountMeta: billed && t.cardBillId != null
                    ? 'Stmt #${t.cardBillId}'
                    : null,
                badges: [
                  FinarcTransactionPresentation.billedBadge(billed: billed),
                ],
                prefix: CircleAvatar(
                  radius: 16,
                  backgroundColor: isDark
                      ? AppColors.darkPrimarySoft
                      : AppColors.lightPrimarySoft,
                  child: const Icon(Icons.receipt_long_outlined, size: 15),
                ),
              );
            }),
        ],
      ),
    );
  }

  static FinarcStatusTone _toneForStatus(String status) {
    switch (status.toLowerCase()) {
      case 'paid':
        return FinarcStatusTone.success;
      case 'overdue':
        return FinarcStatusTone.error;
      case 'duesoon':
      case 'due soon':
        return FinarcStatusTone.warning;
      case 'billed':
      case 'upcoming':
      default:
        return FinarcStatusTone.info;
    }
  }

  static String _dueLabel(int days) {
    if (days < 0) return 'Overdue ${days.abs()}d';
    if (days == 0) return 'Due today';
    if (days == 1) return 'Due tomorrow';
    return 'Due in ${days}d';
  }

  static String _dateText(DateTime date) {
    final d = date.toLocal();
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  static String _statementPeriodText(CardBill bill) {
    return '${_dateText(bill.cycleStartDate)} - ${_dateText(bill.cycleEndDate)}';
  }
}
