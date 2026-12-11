import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/numeric_input_formatters.dart';
import '../../../shared/widgets/finarc/finarc_widgets.dart';
import '../../dashboard/data/dashboard_providers.dart';
import '../../expenses/data/expenses_providers.dart';
import '../../expenses/models/transaction_types.dart';
import '../../expenses/presentation/payment_source_selector_support.dart';
import '../data/recoverables_service.dart';

class RecoverablePersonDetailScreen extends ConsumerStatefulWidget {
  const RecoverablePersonDetailScreen({super.key, required this.partyName});

  final String partyName;

  @override
  ConsumerState<RecoverablePersonDetailScreen> createState() =>
      _RecoverablePersonDetailScreenState();
}

class _RecoverablePersonDetailScreenState
    extends ConsumerState<RecoverablePersonDetailScreen> {
  static const double _embeddedTransactionHeight = 320;
  static const double _embeddedTransactionEstimate = 84;

  String _filter = RecoverableSourceFilter.all;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(recoverablesSnapshotProvider);

    return FinarcScaffold(
      appBar: FinarcAppBar(title: widget.partyName),
      body: state.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (data) {
          final group = data.groups
              .where(
                (group) =>
                    RecoverablesService.partyKey(group.partyName) ==
                    RecoverablesService.partyKey(widget.partyName),
              )
              .cast<RecoverablePartyGroup?>()
              .firstWhere((group) => group != null, orElse: () => null);
          if (group == null) {
            return const Center(
              child: FinarcEmptyState(
                title: 'Nothing open here',
                subtitle: 'This person has no open recoverables right now.',
                icon: Icons.check_circle_outline_rounded,
              ),
            );
          }

          final filteredItems = group.itemsForFilter(_filter);
          final dueDate = group.nearestDueDate;

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(recoverablesSnapshotProvider);
              await ref.read(recoverablesSnapshotProvider.future);
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                FinarcBalanceCard(
                  label: 'Remaining',
                  value: inr(group.remainingTotal),
                  subtitle:
                      '${group.transactionCount} transactions • Base ${inr(group.originalTotal)} • Recovered ${inr(group.recoveredTotal)}',
                  trendLabel: dueDate == null
                      ? null
                      : 'Nearest due ${transactionDateLabel(dueDate, includeTimeForToday: false)}',
                  statusLabel: group.remainingTotal > 0 ? 'Open' : 'Clear',
                ),
                const SizedBox(height: AppSpacing.sm),
                FinarcPrimaryButton(
                  label: 'Record Recovery',
                  onPressed: group.actionableTotal > 0.009
                      ? () => _openRecordRecoveryDialog(group)
                      : null,
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _FilterChip(
                      label: 'All',
                      selected: _filter == RecoverableSourceFilter.all,
                      onTap: () => setState(() {
                        _filter = RecoverableSourceFilter.all;
                      }),
                    ),
                    _FilterChip(
                      label: 'Card',
                      selected: _filter == RecoverableSourceFilter.card,
                      onTap: () => setState(() {
                        _filter = RecoverableSourceFilter.card;
                      }),
                    ),
                    _FilterChip(
                      label: 'Bank / UPI',
                      selected: _filter == RecoverableSourceFilter.bankUpi,
                      onTap: () => setState(() {
                        _filter = RecoverableSourceFilter.bankUpi;
                      }),
                    ),
                    _FilterChip(
                      label: 'Cash wallet',
                      selected: _filter == RecoverableSourceFilter.cash,
                      onTap: () => setState(() {
                        _filter = RecoverableSourceFilter.cash;
                      }),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                FinarcCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const FinarcSectionHeader(title: 'Transactions'),
                      const SizedBox(height: AppSpacing.xs),
                      FinarcContainedList(
                        itemCount: filteredItems.length,
                        itemExtentEstimate: _embeddedTransactionEstimate,
                        maxHeight: _embeddedTransactionHeight,
                        emptyState: FinarcEmptyState(
                          title: 'No items for this filter',
                          subtitle: 'Try another source tab.',
                          icon: Icons.filter_alt_off_rounded,
                        ),
                        itemBuilder: (context, index) =>
                            _RecoverableItemCard(item: filteredItems[index]),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _openRecordRecoveryDialog(RecoverablePartyGroup group) async {
    final result = await showDialog<RecordRecoveryResult>(
      context: context,
      builder: (context) => _RecordRecoveryDialog(group: group),
    );
    if (result == null || !mounted) return;

    ref.invalidate(recoverablesSnapshotProvider);
    ref.invalidate(dashboardProvider);

    final message = result.clamped
        ? 'Recorded ${inr(result.appliedAmount)} for ${result.partyName}. Entered amount was clamped to remaining ${inr(result.openBefore)}.'
        : 'Recorded ${inr(result.appliedAmount)} for ${result.partyName}. Remaining ${inr(result.remainingAfter)}.';
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FinarcActionChip(label: label, selected: selected, onTap: onTap);
  }
}

class _RecoverableItemCard extends StatelessWidget {
  const _RecoverableItemCard({required this.item});

  final RecoverableTransactionItem item;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: FinarcTransactionTile(
        onTap: () => context.push('/expenses/transaction/${item.id}'),
        title: item.title,
        subtitle: item.category,
        meta:
            '${transactionDateLabel(item.transactionDate, includeTimeForToday: false)} • ${_sourceLabel(item)}',
        amount: inr(item.remainingRecoverableAmount),
        amountMeta:
            'Base ${inr(item.recoverableBaseAmount)} • Recovered ${inr(item.recoveredAmount)}',
        badges: [
          FinarcTransactionPresentation.recoverableStatusBadge(item.status),
          ..._billingBadges(item),
        ],
      ),
    );
  }

  String _sourceLabel(RecoverableTransactionItem item) {
    switch (item.sourceFilter) {
      case RecoverableSourceFilter.card:
        return 'Card';
      case RecoverableSourceFilter.cash:
        return 'Cash wallet';
      case RecoverableSourceFilter.bankUpi:
      default:
        return item.paymentSourceType == 'upi' ? 'UPI' : 'Bank';
    }
  }

  List<Widget> _billingBadges(RecoverableTransactionItem item) {
    if (item.sourceFilter != RecoverableSourceFilter.card) {
      return const [];
    }

    switch (item.billingState) {
      case RecoverableBillingState.unbilled:
        return [
          FinarcStatusBadge(
            label: 'Unbilled',
            tone: FinarcStatusTone.warning,
            compact: true,
          ),
        ];
      case RecoverableBillingState.billed:
        return [
          FinarcStatusBadge(
            label: item.dueDate == null
                ? 'Billed'
                : 'Due ${transactionDateLabel(item.dueDate!, includeTimeForToday: false)}',
            tone: FinarcStatusTone.info,
            compact: true,
          ),
        ];
      case RecoverableBillingState.paid:
        return const [
          FinarcStatusBadge(
            label: 'Bill Paid',
            tone: FinarcStatusTone.success,
            compact: true,
          ),
        ];
      case RecoverableBillingState.needsReview:
        return [
          FinarcStatusBadge(
            label: item.dueDate == null
                ? 'Needs review'
                : 'Needs review • ${transactionDateLabel(item.dueDate!, includeTimeForToday: false)}',
            tone: FinarcStatusTone.warning,
            compact: true,
          ),
        ];
      default:
        return const [];
    }
  }
}

class _RecordRecoveryDialog extends ConsumerStatefulWidget {
  const _RecordRecoveryDialog({required this.group});

  final RecoverablePartyGroup group;

  @override
  ConsumerState<_RecordRecoveryDialog> createState() =>
      _RecordRecoveryDialogState();
}

class _RecordRecoveryDialogState extends ConsumerState<_RecordRecoveryDialog> {
  static const _destinationModes = [
    FinarcPaymentModeOption(
      value: PaymentSourceType.creditCard,
      label: 'Card',
      icon: Icons.credit_card_rounded,
    ),
    FinarcPaymentModeOption(
      value: PaymentSourceType.bank,
      label: 'Bank',
      icon: Icons.account_balance_rounded,
    ),
    FinarcPaymentModeOption(
      value: PaymentSourceType.cash,
      label: 'Cash',
      icon: Icons.payments_rounded,
    ),
  ];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountController;
  String _destinationType = PaymentSourceType.creditCard;
  int? _destinationId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(
      text: moneyInput(widget.group.actionableTotal),
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sourcesState = ref.watch(paymentSourcesProvider);
    return AlertDialog(
      title: const Text('Record Recovery'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${widget.group.partyName} • Actionable ${inr(widget.group.actionableTotal)}',
                ),
                const SizedBox(height: AppSpacing.sm),
                FinarcTextField(
                  controller: _amountController,
                  label: 'Amount received',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                      RegExp(r'^\d*\.?\d{0,2}$'),
                    ),
                    StripLeadingZeroFormatter(),
                  ],
                  validator: (value) {
                    final parsed = double.tryParse(value ?? '');
                    if (parsed == null || parsed <= 0) {
                      return 'Enter an amount greater than 0';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Where did the recovered amount go?',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                sourcesState.when(
                  loading: () => const Center(
                    child: Padding(
                      padding: EdgeInsets.all(AppSpacing.sm),
                      child: CircularProgressIndicator(),
                    ),
                  ),
                  error: (error, _) => Text('Unable to load accounts: $error'),
                  data: (sources) {
                    final config = sourceConfigForMode(
                      sources,
                      _destinationType,
                      destination: true,
                    );
                    _syncDestination(config.options);
                    return FinarcPaymentSelector(
                      title: 'Recovery destination',
                      selectedMode: _destinationType,
                      modes: _destinationModes,
                      onModeChanged: (value) => setState(() {
                        _destinationType = value;
                        _destinationId = null;
                      }),
                      sources: config.options,
                      selectedSourceId: _destinationId,
                      onSourceChanged: (value) =>
                          setState(() => _destinationId = value),
                      sourceLabel: config.fieldLabel,
                      singleSourcePrefix: config.singlePrefix,
                      emptyState: config.options.isEmpty
                          ? FinarcPaymentSourceEmptyState(
                              message: config.emptyMessage!,
                              ctaLabel: config.emptyCtaLabel!,
                              onTap: () => context.push(config.emptyCtaRoute!),
                            )
                          : null,
                      sourceValidator: (value) => value == null
                          ? 'Choose where the recovered amount went'
                          : null,
                      compactModeTiles: true,
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'This records an incoming recovery and settles billed or unbilled card, bank/UPI, and cash recoverables.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _saving ? null : _submit,
          child: Text(_saving ? 'Saving...' : 'Save'),
        ),
      ],
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final amount = double.parse(_amountController.text);

    setState(() => _saving = true);
    try {
      final destinationId = _destinationId;
      if (destinationId == null) {
        setState(() => _saving = false);
        return;
      }
      final result = await ref
          .read(recoverablesServiceProvider)
          .recordRecovery(
            partyName: widget.group.partyName,
            amount: amount,
            destinationSourceType: _destinationType,
            destinationSourceId: destinationId,
          );
      if (!mounted) return;
      Navigator.of(context).pop(result);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Unable to record recovery: $e')));
    }
  }

  void _syncDestination(List<FinarcPaymentSourceOption> options) {
    final next = resolveAutoSelectedSourceId(_destinationId, options);
    if (next == _destinationId) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _destinationId = next);
    });
  }
}
