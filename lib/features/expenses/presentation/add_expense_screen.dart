import 'package:drift/drift.dart' show OrderingTerm;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/database_providers.dart';
import '../../../core/database/app_database.dart' show CreditCard, Transaction;
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/numeric_input_formatters.dart';
import '../../../shared/widgets/finarc/finarc_widgets.dart';
import '../../accounts/data/wallet_types.dart';
import '../../alerts/data/alerts_providers.dart';
import '../../cards/data/billing_service.dart';
import '../../cards/data/cards_providers.dart';
import '../data/expenses_providers.dart';
import '../data/transaction_engine.dart';
import '../models/cashback_destination_types.dart';
import '../models/transaction_types.dart';
import 'entry_date_time_utils.dart';
import 'payment_source_selector_support.dart';

class AddExpenseScreen extends ConsumerStatefulWidget {
  const AddExpenseScreen({
    super.key,
    this.isIncome = false,
    this.initialDateTime,
    this.startForOthers = false,
  });

  final bool isIncome;
  final DateTime? initialDateTime;

  /// Opens with "Paid for someone else" already switched on.
  final bool startForOthers;

  @override
  ConsumerState<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends ConsumerState<AddExpenseScreen> {
  static const _sameSourceCashbackDestination = '_sameSource';
  static const _bottomBarHeight = 46 + 2 * AppSpacing.xs;
  static const _paymentModes = [
    FinarcPaymentModeOption(
      value: PaymentSourceType.cash,
      label: 'Cash',
      icon: Icons.payments_rounded,
    ),
    FinarcPaymentModeOption(
      value: PaymentSourceType.upi,
      label: 'UPI',
      icon: Icons.qr_code_scanner_rounded,
    ),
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
  ];

  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _title = TextEditingController();
  final _category = TextEditingController(text: 'General');
  final _cashback = TextEditingController(text: '0');
  final _recoverableParty = TextEditingController();
  final _theirShare = TextEditingController();
  final _notes = TextEditingController();
  final _dateController = TextEditingController();
  final _amountFocus = FocusNode();
  final _scroll = ScrollController();

  String _paymentMode = PaymentSourceType.cash;
  int? _sourceId;
  String _cashbackDestinationType = CashbackDestinationType.unknown;
  int? _cashbackDestinationId;
  late DateTime _date;
  late bool _forOthersOpen;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _forOthersOpen = widget.startForOthers;
    _date = widget.initialDateTime ?? DateTime.now();
    _dateController.text = _dateText(_date);
  }

  @override
  void dispose() {
    _amount.dispose();
    _title.dispose();
    _category.dispose();
    _cashback.dispose();
    _recoverableParty.dispose();
    _theirShare.dispose();
    _notes.dispose();
    _dateController.dispose();
    _amountFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sourceState = ref.watch(paymentSourcesProvider);
    final amount = double.tryParse(_amount.text.trim()) ?? 0;
    final recoverableParty = _recoverableParty.text.trim();
    final recoverableSuggestions = ref.watch(
      recoverablePartySuggestionsProvider,
    );
    final recentTemplates =
        ref.watch(recentExpenseTemplatesProvider).valueOrNull ?? const [];

    return FinarcScaffold(
      appBar: const FinarcAppBar(title: 'Add Expense'),
      body: sourceState.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (sources) {
          final cashbackSupported = _supportsCashback(sources);
          final cashback = cashbackSupported
              ? (double.tryParse(_cashback.text.trim()) ?? 0)
              : 0.0;
          final forOthers = _forOthersOpen && recoverableParty.isNotEmpty;
          final recoverable = forOthers
              ? _recoverableBase(amount, cashback)
              : 0.0;
          final myCost = (amount - cashback - recoverable)
              .clamp(0, double.infinity)
              .toDouble();
          final sourceConfig = sourceConfigForMode(
            sources,
            _resolvedPaymentMode,
          );
          _syncSourceSelection(sourceConfig.options);
          _syncCashbackDestinationSelection(sources);
          final emptyState = sourceConfig.options.isEmpty
              ? FinarcPaymentSourceEmptyState(
                  message: sourceConfig.emptyMessage!,
                  ctaLabel: sourceConfig.emptyCtaLabel!,
                  onTap: () => context.push(sourceConfig.emptyCtaRoute!),
                )
              : null;
          return Column(
            children: [
              Expanded(
                child: Form(
                  key: _formKey,
                  child: ListView(
                    controller: _scroll,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.md,
                      AppSpacing.md,
                      AppSpacing.sm,
                    ),
                    children: [
                      FinarcCard(
                        padding: const EdgeInsets.all(AppSpacing.xs),
                        child: SegmentedButton<String>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment<String>(
                              value: 'expense',
                              label: Text('Expense'),
                            ),
                            ButtonSegment<String>(
                              value: 'income',
                              label: Text('Income'),
                            ),
                          ],
                          selected: const {'expense'},
                          onSelectionChanged: (selection) {
                            if (selection.first == 'income') {
                              context.go('/income/add');
                            }
                          },
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      FinarcCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FinarcAmountText(
                              inr(amount),
                              style: AppTextStyles.amountStyle(
                                color: Theme.of(context).colorScheme.onSurface,
                                size: 33,
                                weight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            TextFormField(
                              controller: _amount,
                              focusNode: _amountFocus,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              textInputAction: TextInputAction.next,
                              inputFormatters: [StripLeadingZeroFormatter()],
                              onChanged: (_) => setState(() {}),
                              style: AppTextStyles.amountStyle(
                                color: Theme.of(context).colorScheme.onSurface,
                                size: 40,
                                weight: FontWeight.w800,
                              ),
                              decoration: const InputDecoration(
                                labelText: 'Enter amount',
                                prefixText: '₹ ',
                              ),
                              validator: (v) {
                                final amt = double.tryParse(v ?? '');
                                if (amt == null || amt <= 0) {
                                  return 'Amount must be greater than 0';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            FinarcTextField(
                              controller: _title,
                              label: 'Merchant / Title (optional)',
                              prefixIcon: const Icon(
                                Icons.storefront_rounded,
                                size: 18,
                              ),
                            ),
                            if (recentTemplates.isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.sm),
                              _recentTemplatesRow(context, recentTemplates),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      _forOthersCard(
                        context,
                        recoverableParty: recoverableParty,
                        suggestions:
                            recoverableSuggestions.valueOrNull ?? const [],
                        amount: amount,
                        cashback: cashback,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      FinarcCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FinarcPaymentSelector(
                              title: 'Payment Mode',
                              selectedMode: _paymentMode,
                              modes: _paymentModes,
                              onModeChanged: (mode) => setState(() {
                                _paymentMode = mode;
                                _sourceId = null;
                              }),
                              sources: sourceConfig.options,
                              selectedSourceId: _sourceId,
                              onSourceChanged: (v) =>
                                  setState(() => _sourceId = v),
                              sourceLabel: sourceConfig.fieldLabel,
                              singleSourcePrefix: sourceConfig.singlePrefix,
                              emptyState: emptyState,
                              compactModeTiles: true,
                              useSourceCardPicker: true,
                              modeTestPrefix: 'expense-mode',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      FinarcCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const FinarcSectionHeader(title: 'Category'),
                            const SizedBox(height: AppSpacing.xs),
                            FinarcTextField(
                              controller: _category,
                              hint: 'Type or choose category',
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Wrap(
                              spacing: AppSpacing.xs,
                              runSpacing: AppSpacing.xs,
                              children:
                                  [
                                        'Food',
                                        'Groceries',
                                        'Bills',
                                        'Travel',
                                        'Health',
                                      ]
                                      .map(
                                        (c) => FinarcActionChip(
                                          label: c,
                                          selected:
                                              _category.text
                                                  .trim()
                                                  .toLowerCase() ==
                                              c.toLowerCase(),
                                          onTap: () => setState(
                                            () => _category.text = c,
                                          ),
                                        ),
                                      )
                                      .toList(),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      FinarcCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FinarcTextField(
                              controller: _dateController,
                              label: 'Transaction date',
                              readOnly: true,
                              suffixIcon: const Icon(
                                Icons.calendar_month_outlined,
                              ),
                              onTap: () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: _date,
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime(2100),
                                );
                                if (picked != null) {
                                  setState(() {
                                    _date = mergeDateWithExistingTime(
                                      pickedDate: picked,
                                      existing: _date,
                                    );
                                    _dateController.text = _dateText(_date);
                                  });
                                }
                              },
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Wrap(
                              spacing: AppSpacing.xs,
                              children: [
                                FinarcActionChip(
                                  label: 'Today',
                                  selected: _isSameDay(_date, DateTime.now()),
                                  onTap: () => _setQuickDate(0),
                                ),
                                FinarcActionChip(
                                  label: 'Yesterday',
                                  selected: _isSameDay(
                                    _date,
                                    DateTime.now().subtract(
                                      const Duration(days: 1),
                                    ),
                                  ),
                                  onTap: () => _setQuickDate(1),
                                ),
                              ],
                            ),
                            if (_isPastDatedWithoutBalanceChange) ...[
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                'Past date: this is added to your history and '
                                "won't change your current balance.",
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (cashbackSupported) ...[
                        const SizedBox(height: AppSpacing.sm),
                        FinarcCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              FinarcTextField(
                                controller: _cashback,
                                label: 'Cashback amount',
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                inputFormatters: [StripLeadingZeroFormatter()],
                                onChanged: (_) => setState(() {}),
                                validator: (v) {
                                  if (v == null || v.trim().isEmpty) {
                                    return null;
                                  }
                                  final value = double.tryParse(v.trim());
                                  if (value == null || value < 0) {
                                    return 'Enter valid cashback';
                                  }
                                  final enteredAmount =
                                      double.tryParse(_amount.text.trim()) ?? 0;
                                  if (value > enteredAmount &&
                                      enteredAmount > 0) {
                                    return 'Cashback cannot exceed amount';
                                  }
                                  return null;
                                },
                              ),
                              if (amount > 0) ...[
                                const SizedBox(height: AppSpacing.xs),
                                Wrap(
                                  spacing: AppSpacing.xs,
                                  runSpacing: AppSpacing.xs,
                                  children: [
                                    for (final pct in const [1, 2, 5, 10])
                                      FinarcActionChip(
                                        label: '$pct%',
                                        selected:
                                            cashback > 0 &&
                                            (cashback - amount * pct / 100)
                                                    .abs() <
                                                0.005,
                                        onTap: () => setState(
                                          () => _cashback.text =
                                              (amount * pct / 100)
                                                  .toStringAsFixed(2),
                                        ),
                                      ),
                                    if (cashback > 0)
                                      FinarcActionChip(
                                        label: 'Clear',
                                        onTap: () => setState(
                                          () => _cashback.text = '0',
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                              if (cashback > 0) ...[
                                const SizedBox(height: AppSpacing.sm),
                                DropdownButtonFormField<String>(
                                  isExpanded: true,
                                  initialValue: _cashbackDestinationType,
                                  decoration: const InputDecoration(
                                    labelText: 'Cashback destination',
                                  ),
                                  items: _cashbackDestinationMenuItems(sources),
                                  onChanged: (value) => setState(() {
                                    _cashbackDestinationType =
                                        value ??
                                        CashbackDestinationType.unknown;
                                    _cashbackDestinationId = null;
                                  }),
                                ),
                                if (_shouldShowCashbackDestinationSourcePicker)
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      top: AppSpacing.sm,
                                    ),
                                    child: DropdownButtonFormField<int>(
                                      isExpanded: true,
                                      initialValue: _cashbackDestinationId,
                                      decoration: InputDecoration(
                                        labelText:
                                            _cashbackDestinationSourceLabel,
                                      ),
                                      items: _cashbackDestinationSourceItems(
                                        sources,
                                      ),
                                      onChanged: (value) => setState(
                                        () => _cashbackDestinationId = value,
                                      ),
                                      validator: (value) {
                                        if (cashback <= 0 ||
                                            !_shouldShowCashbackDestinationSourcePicker) {
                                          return null;
                                        }
                                        return value == null
                                            ? 'Destination required'
                                            : null;
                                      },
                                    ),
                                  ),
                              ],
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.sm),
                      FinarcCard(
                        child: FinarcTextField(
                          controller: _notes,
                          label: 'Notes',
                          maxLines: 2,
                          textInputAction: TextInputAction.done,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      FinarcCard(
                        key: const Key('expense-summary'),
                        child: Column(
                          children: [
                            _summaryRow(context, 'Total paid', inr(amount)),
                            if (cashback > 0)
                              _summaryRow(
                                context,
                                'Cashback',
                                '− ${inr(cashback)}',
                              ),
                            if (forOthers)
                              _summaryRow(
                                context,
                                '$recoverableParty owes you',
                                inr(recoverable),
                                color: AppColors.darkAccent,
                              ),
                            const Divider(height: AppSpacing.md),
                            _summaryRow(
                              context,
                              forOthers ? 'Your cost' : 'Net cost',
                              inr(forOthers ? myCost : (amount - cashback)),
                              bold: true,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              _bottomActionBar(context),
            ],
          );
        },
      ),
    );
  }

  /// "Recent" chips: one tap re-fills merchant, category and payment source
  /// from a recent expense (and the amount, if none is typed yet).
  Widget _recentTemplatesRow(BuildContext context, List<Transaction> recent) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Recent', style: Theme.of(context).textTheme.labelMedium),
        const SizedBox(height: AppSpacing.xxs),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            for (final t in recent)
              FinarcActionChip(
                key: Key('expense-recent-${t.id}'),
                icon: Icons.history_rounded,
                label: t.title,
                detail: inr(t.amount),
                selected:
                    _title.text.trim().toLowerCase() ==
                    t.title.trim().toLowerCase(),
                onTap: () => _applyTemplate(t),
              ),
          ],
        ),
      ],
    );
  }

  void _applyTemplate(Transaction t) {
    setState(() {
      _title.text = t.title;
      _category.text = t.category;
      if ((double.tryParse(_amount.text.trim()) ?? 0) <= 0) {
        _amount.text = t.amount == t.amount.roundToDouble()
            ? t.amount.toStringAsFixed(0)
            : t.amount.toStringAsFixed(2);
      }
      if (_paymentModes.any((m) => m.value == t.paymentSourceType)) {
        _paymentMode = t.paymentSourceType;
        _sourceId = t.paymentSourceId;
      }
    });
  }

  Widget _forOthersCard(
    BuildContext context, {
    required String recoverableParty,
    required List<String> suggestions,
    required double amount,
    required double cashback,
  }) {
    final muted = Theme.of(
      context,
    ).colorScheme.onSurface.withValues(alpha: 0.6);
    final theirShare = double.tryParse(_theirShare.text.trim());
    final shareBase = amount - cashback;
    return FinarcCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            key: const Key('expense-for-others-toggle'),
            borderRadius: BorderRadius.circular(8),
            onTap: () => _setForOthers(!_forOthersOpen),
            child: Row(
              children: [
                const Icon(Icons.group_outlined, size: 20),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Paid for someone else',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'Finarc tracks what they owe you.',
                        style: Theme.of(
                          context,
                        ).textTheme.bodySmall?.copyWith(color: muted),
                      ),
                    ],
                  ),
                ),
                Switch(value: _forOthersOpen, onChanged: _setForOthers),
              ],
            ),
          ),
          if (_forOthersOpen) ...[
            if (suggestions.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final name in suggestions.take(2))
                    FinarcActionChip(
                      key: Key('expense-recent-person-$name'),
                      icon: Icons.person_outline_rounded,
                      label: name,
                      selected:
                          recoverableParty.toLowerCase() == name.toLowerCase(),
                      onTap: () =>
                          setState(() => _recoverableParty.text = name),
                    ),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            TextFormField(
              key: const Key('expense-for-others-person'),
              controller: _recoverableParty,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: suggestions.isEmpty
                    ? 'Person name'
                    : 'Or type a name',
                prefixIcon: const Icon(Icons.person_outline_rounded, size: 18),
                suffixIcon: recoverableParty.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear person',
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () => setState(() {
                          _recoverableParty.clear();
                          _theirShare.clear();
                        }),
                      ),
              ),
              onChanged: (_) => setState(() {}),
            ),
            if (recoverableParty.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                key: const Key('expense-their-share'),
                controller: _theirShare,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [StripLeadingZeroFormatter()],
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Their share (optional)',
                  helperText: 'Leave empty if they owe the full amount',
                  prefixText: '₹ ',
                ),
                validator: (v) {
                  final text = v?.trim() ?? '';
                  if (text.isEmpty) return null;
                  final value = double.tryParse(text);
                  if (value == null || value <= 0) {
                    return 'Enter an amount above 0';
                  }
                  final cap = shareBase.clamp(0, double.infinity).toDouble();
                  if (amount > 0 && value > cap + 0.005) {
                    return 'Cannot exceed ${inr(cap)}';
                  }
                  return null;
                },
              ),
              if (amount > 0) ...[
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    FinarcActionChip(
                      label: 'Full amount',
                      selected: _theirShare.text.trim().isEmpty,
                      onTap: () => setState(_theirShare.clear),
                    ),
                    FinarcActionChip(
                      label: 'Half',
                      selected:
                          theirShare != null &&
                          (theirShare - shareBase / 2).abs() < 0.005,
                      onTap: () => setState(
                        () => _theirShare.text = (shareBase / 2)
                            .toStringAsFixed(2),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ],
        ],
      ),
    );
  }

  void _setForOthers(bool value) {
    setState(() {
      _forOthersOpen = value;
      if (!value) {
        _recoverableParty.clear();
        _theirShare.clear();
      }
    });
  }

  Widget _bottomActionBar(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: FinarcSecondaryButton(
                onPressed: () => _submit(addAnother: true),
                label: 'Save & Add Another',
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: FinarcPrimaryButton(
                onPressed: _submit,
                label: 'Save Expense',
                icon: Icons.check_circle_outline,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryRow(
    BuildContext context,
    String label,
    String value, {
    bool bold = false,
    Color? color,
  }) {
    final style = Theme.of(context).textTheme.bodyMedium?.copyWith(
      fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
      color: color,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(value, style: style),
        ],
      ),
    );
  }

  /// What others owe for this expense: the explicit share when entered,
  /// otherwise the whole amount net of cashback.
  double _recoverableBase(double amount, double cashback) {
    final cap = (amount - cashback).clamp(0, amount).toDouble();
    final raw = double.tryParse(_theirShare.text.trim());
    if (raw == null) return cap;
    return raw.clamp(0, cap).toDouble();
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  void _setQuickDate(int daysAgo) {
    final target = DateTime.now().subtract(Duration(days: daysAgo));
    setState(() {
      _date = mergeDateWithExistingTime(pickedDate: target, existing: _date);
      _dateController.text = _dateText(_date);
    });
  }

  String _dateText(DateTime dt) {
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }

  void _syncSourceSelection(List<FinarcPaymentSourceOption> options) {
    final next = resolveAutoSelectedSourceId(_sourceId, options);
    if (next == _sourceId) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _sourceId = next);
    });
  }

  /// Cash, UPI and bank expenses dated before today are kept as history only.
  /// Card expenses depend on the billing cycle instead.
  bool get _isPastDatedWithoutBalanceChange =>
      _resolvedPaymentMode != PaymentSourceType.creditCard &&
      _dateOnly(_date).isBefore(_dateOnlyNow());

  Future<void> _submit({bool addAnother = false}) async {
    if (_saving) return; // A second tap must not save the expense twice.
    _saving = true;
    try {
      await _save(addAnother: addAnother);
    } finally {
      _saving = false;
    }
  }

  /// Clears what differs between expenses. The date and payment source stay,
  /// so a run of old expenses only needs an amount and a name each.
  void _startNextEntry({required String savedTitle, required double amount}) {
    setState(() {
      _amount.clear();
      _title.clear();
      _category.text = 'General';
      _cashback.text = '0';
      _cashbackDestinationType = CashbackDestinationType.unknown;
      _cashbackDestinationId = null;
      _recoverableParty.clear();
      _theirShare.clear();
      _notes.clear();
      _forOthersOpen = widget.startForOthers;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _amountFocus.requestFocus();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Saved $savedTitle, ${inr(amount)}. Date and payment source kept.',
          ),
          duration: const Duration(seconds: 2),
          // Sits above the save buttons, so the next entry isn't held up.
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            _bottomBarHeight + AppSpacing.xs,
          ),
        ),
      );
  }

  Future<void> _save({required bool addAnother}) async {
    if (!_formKey.currentState!.validate()) return;

    final sources = ref.read(paymentSourcesProvider).valueOrNull;
    final config = sourceConfigForMode(
      sources ??
          const PaymentSourcesData(banks: [], cards: [], cashWallets: []),
      _resolvedPaymentMode,
    );
    final sourceId = resolveAutoSelectedSourceId(_sourceId, config.options);
    if (sourceId == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(config.emptyMessage ?? 'Select payment source')),
      );
      return;
    }
    _sourceId = sourceId;

    final amount = double.parse(_amount.text.trim());
    final cashback =
        _supportsCashback(
          sources ??
              const PaymentSourcesData(banks: [], cards: [], cashWallets: []),
        )
        ? (double.tryParse(_cashback.text.trim()) ?? 0)
        : 0.0;
    final recoverableParty = _recoverableParty.text.trim();
    final forOthers = _forOthersOpen && recoverableParty.isNotEmpty;
    final recoverableBase = forOthers
        ? _recoverableBase(amount, cashback)
        : 0.0;
    final explicitShare = forOthers && _theirShare.text.trim().isNotEmpty;
    const recovered = 0.0;
    if (cashback > amount) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cashback cannot exceed amount')),
      );
      return;
    }

    final type = widget.isIncome
        ? TransactionType.income
        : _resolvedPaymentMode == PaymentSourceType.creditCard
        ? TransactionType.creditCard
        : _resolvedPaymentMode;
    final category = _category.text.trim();
    final title = _title.text.trim().isEmpty
        ? ((category.isEmpty || category.toLowerCase() == 'general')
              ? 'General Expense'
              : '$category Expense')
        : _title.text.trim();
    final selectedCard = _resolvedPaymentMode == PaymentSourceType.creditCard
        ? _cardById(sources?.cards ?? const [], sourceId)
        : null;
    final transactionImpactType =
        _resolvedPaymentMode == PaymentSourceType.creditCard &&
            selectedCard != null
        ? creditCardTransactionImpactTypeForDate(
            card: selectedCard,
            transactionDate: _date,
            now: DateTime.now(),
            transactionType: type,
          )
        : _isPastDatedWithoutBalanceChange
        ? TransactionImpactType.historicalNoBalance
        : null;

    try {
      await ref
          .read(transactionEngineProvider)
          .addTransaction(
            AddTransactionInput(
              type: type,
              amount: amount,
              title: title,
              category: category.isEmpty ? 'General' : category,
              notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
              transactionDate: _date,
              paymentSourceType: _resolvedPaymentMode,
              paymentSourceId: _sourceId,
              cashbackAmount: cashback,
              cashbackDestinationType: _resolvedCashbackDestinationType(
                sources ??
                    const PaymentSourcesData(
                      banks: [],
                      cards: [],
                      cashWallets: [],
                    ),
              ),
              cashbackDestinationId: _resolvedCashbackDestinationId(
                sources ??
                    const PaymentSourcesData(
                      banks: [],
                      cards: [],
                      cashWallets: [],
                    ),
              ),
              isForOthers: forOthers,
              recoverableAmount: forOthers
                  ? (recoverableBase - recovered)
                        .clamp(0, recoverableBase)
                        .toDouble()
                  : null,
              recoverableShareAmount: explicitShare ? recoverableBase : null,
              recoveredAmount: recovered,
              recoverablePartyName: forOthers ? recoverableParty : null,
              transactionImpactType: transactionImpactType,
            ),
          );

      final db = ref.read(appDatabaseProvider);
      final latest =
          await (db.select(db.transactions)
                ..orderBy([(t) => OrderingTerm.desc(t.id)])
                ..limit(1))
              .getSingleOrNull();
      if (latest != null) {
        await ref
            .read(alertEvaluationActionsProvider)
            .evaluateAfterTransaction(latest);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Unable to save transaction: $e')));
      return;
    }

    ref.invalidate(expenseListProvider);
    ref.invalidate(cardsOverviewProvider);
    ref.invalidate(paymentSourcesProvider); // Its labels show balances.
    if (!mounted) return;
    if (addAnother) {
      ref.invalidate(recentExpenseTemplatesProvider);
      ref.invalidate(recoverablePartySuggestionsProvider);
      _startNextEntry(savedTitle: title, amount: amount);
    } else {
      Navigator.of(context).maybePop();
    }
  }

  DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  DateTime _dateOnlyNow() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  CreditCard? _cardById(List<CreditCard> cards, int cardId) {
    for (final card in cards) {
      if (card.id == cardId) return card;
    }
    return null;
  }

  String get _resolvedPaymentMode => _paymentMode;

  bool _supportsCashback(PaymentSourcesData sources) {
    if (_resolvedPaymentMode != PaymentSourceType.cash) return true;
    final walletId = resolveAutoSelectedSourceId(
      _sourceId,
      sourceConfigForMode(sources, _resolvedPaymentMode).options,
    );
    if (walletId == null) return false;
    for (final wallet in sources.cashWallets) {
      if (wallet.id == walletId) {
        return !WalletType.matches(wallet, WalletType.cash);
      }
    }
    return false;
  }

  void _syncCashbackDestinationSelection(PaymentSourcesData sources) {
    if (!_shouldShowCashbackDestinationSourcePicker) return;
    final items = _cashbackDestinationSourceItems(sources);
    final exists = items.any((item) => item.value == _cashbackDestinationId);
    if (exists || items.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _cashbackDestinationId = items.first.value);
    });
  }

  List<DropdownMenuItem<String>> _cashbackDestinationMenuItems(
    PaymentSourcesData sources,
  ) {
    final items = <DropdownMenuItem<String>>[
      const DropdownMenuItem(
        value: CashbackDestinationType.unknown,
        child: Text('Unknown / not received yet'),
      ),
    ];
    if (_sourceId != null) {
      items.add(
        const DropdownMenuItem(
          value: _sameSourceCashbackDestination,
          child: Text('Same source'),
        ),
      );
    }
    items.addAll(const [
      DropdownMenuItem(
        value: CashbackDestinationType.bank,
        child: Text('Bank account'),
      ),
      DropdownMenuItem(
        value: CashbackDestinationType.cash,
        child: Text('Cash wallet'),
      ),
      DropdownMenuItem(
        value: CashbackDestinationType.amazonPay,
        child: Text('Amazon Pay wallet'),
      ),
      DropdownMenuItem(
        value: CashbackDestinationType.otherWallet,
        child: Text('Other wallet'),
      ),
    ]);
    if (_resolvedPaymentMode == PaymentSourceType.creditCard &&
        _sourceId != null) {
      items.add(
        const DropdownMenuItem(
          value: CashbackDestinationType.creditCard,
          child: Text('Same credit card'),
        ),
      );
    }
    return items;
  }

  List<DropdownMenuItem<int>> _cashbackDestinationSourceItems(
    PaymentSourcesData sources,
  ) {
    switch (_cashbackDestinationType) {
      case CashbackDestinationType.bank:
        return sources.banks
            .map(
              (bank) => DropdownMenuItem(
                value: bank.id,
                child: Text('${bank.accountName} • ${bank.bankName}'),
              ),
            )
            .toList(growable: false);
      case CashbackDestinationType.cash:
      case CashbackDestinationType.amazonPay:
      case CashbackDestinationType.otherWallet:
        return sources.cashWallets
            .where((wallet) {
              if (_cashbackDestinationType == CashbackDestinationType.cash) {
                return WalletType.matches(wallet, WalletType.cash);
              }
              if (_cashbackDestinationType ==
                  CashbackDestinationType.amazonPay) {
                return WalletType.matches(wallet, WalletType.amazonPay);
              }
              return WalletType.matches(wallet, WalletType.otherWallet);
            })
            .map(
              (wallet) => DropdownMenuItem(
                value: wallet.id,
                child: Text(WalletType.displayName(wallet)),
              ),
            )
            .toList(growable: false);
      case CashbackDestinationType.creditCard:
        return const [];
      case CashbackDestinationType.unknown:
      case _sameSourceCashbackDestination:
      default:
        return const [];
    }
  }

  bool get _shouldShowCashbackDestinationSourcePicker {
    return _cashbackDestinationType != CashbackDestinationType.unknown &&
        _cashbackDestinationType != CashbackDestinationType.creditCard &&
        _cashbackDestinationType != _sameSourceCashbackDestination;
  }

  String get _cashbackDestinationSourceLabel {
    switch (_cashbackDestinationType) {
      case CashbackDestinationType.bank:
        return 'Select bank account';
      case CashbackDestinationType.cash:
        return 'Select cash wallet';
      case CashbackDestinationType.amazonPay:
        return 'Select Amazon Pay wallet';
      case CashbackDestinationType.otherWallet:
        return 'Select other wallet';
      default:
        return 'Select destination';
    }
  }

  String? _resolvedCashbackDestinationType(PaymentSourcesData sources) {
    final cashback = double.tryParse(_cashback.text.trim()) ?? 0;
    if (cashback <= 0) return null;
    if (_cashbackDestinationType == _sameSourceCashbackDestination) {
      if (_resolvedPaymentMode == PaymentSourceType.bank ||
          _resolvedPaymentMode == PaymentSourceType.upi) {
        return CashbackDestinationType.bank;
      }
      if (_resolvedPaymentMode == PaymentSourceType.creditCard) {
        return CashbackDestinationType.creditCard;
      }
      for (final wallet in sources.cashWallets) {
        if (wallet.id == _sourceId) {
          return switch (WalletType.normalize(wallet.walletType)) {
            WalletType.amazonPay => CashbackDestinationType.amazonPay,
            WalletType.otherWallet => CashbackDestinationType.otherWallet,
            _ => CashbackDestinationType.cash,
          };
        }
      }
      return CashbackDestinationType.unknown;
    }
    return _cashbackDestinationType == CashbackDestinationType.unknown
        ? CashbackDestinationType.unknown
        : _cashbackDestinationType;
  }

  int? _resolvedCashbackDestinationId(PaymentSourcesData sources) {
    final type = _resolvedCashbackDestinationType(sources);
    if (type == null || type == CashbackDestinationType.unknown) return null;
    if (type == CashbackDestinationType.creditCard ||
        _cashbackDestinationType == _sameSourceCashbackDestination) {
      return _sourceId;
    }
    return _cashbackDestinationId;
  }
}
