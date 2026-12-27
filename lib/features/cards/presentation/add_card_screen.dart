import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../shared/widgets/finarc/finarc_widgets.dart';
import '../data/card_network_detector.dart';
import '../data/cards_providers.dart';
import '../data/nfc_card_service.dart';
import 'tap_card_sheet.dart';

class AddCardScreen extends ConsumerStatefulWidget {
  const AddCardScreen({super.key, this.editId});

  final int? editId;

  @override
  ConsumerState<AddCardScreen> createState() => _AddCardScreenState();
}

class _AddCardScreenState extends ConsumerState<AddCardScreen> {
  final _formKey = GlobalKey<FormState>();
  final _bank = TextEditingController();
  final _nick = TextEditingController();
  final _bin = TextEditingController();
  final _last4 = TextEditingController();
  final _billing = TextEditingController();
  final _due = TextEditingController();
  final _limit = TextEditingController();
  final _outstanding = TextEditingController(text: '0');
  String _network = CardNetwork.visa;

  /// Where [_network] came from, when the user didn't pick it.
  String? _networkHint;
  TappedCard? _tapped;
  bool _didLoadEditValues = false;
  final _bankFocus = FocusNode();
  final _nickFocus = FocusNode();
  final _binFocus = FocusNode();
  final _last4Focus = FocusNode();
  final _billingFocus = FocusNode();
  final _dueFocus = FocusNode();
  final _limitFocus = FocusNode();
  final _outstandingFocus = FocusNode();

  bool get _isEditing => widget.editId != null && widget.editId! > 0;

  @override
  void dispose() {
    _bank.dispose();
    _nick.dispose();
    _bin.dispose();
    _last4.dispose();
    _billing.dispose();
    _due.dispose();
    _limit.dispose();
    _outstanding.dispose();
    _bankFocus.dispose();
    _nickFocus.dispose();
    _binFocus.dispose();
    _last4Focus.dispose();
    _billingFocus.dispose();
    _dueFocus.dispose();
    _limitFocus.dispose();
    _outstandingFocus.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final creditLimit = double.parse(_limit.text.trim());
    final outstanding = double.parse(_outstanding.text.trim());
    if (outstanding > creditLimit) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Current outstanding cannot exceed credit limit'),
        ),
      );
      return;
    }

    final payload = AddCardPayload(
      bankName: _bank.text.trim(),
      nickname: _nick.text.trim(),
      last4: _last4.text.trim(),
      network: _network,
      billingDay: int.parse(_billing.text.trim()),
      dueDay: int.parse(_due.text.trim()),
      creditLimit: creditLimit,
      currentOutstanding: outstanding,
    );
    if (_isEditing) {
      await ref.read(updateCardProvider)(widget.editId!, payload);
    } else {
      await ref.read(addCardProvider)(payload);
    }
    if (mounted) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    if (_isEditing) {
      final editState = ref.watch(cardEditorProvider(widget.editId!));
      return editState.when(
        loading: () => const FinarcScaffold(
          appBar: FinarcAppBar(title: 'Edit Card'),
          body: Center(child: CircularProgressIndicator()),
        ),
        error: (error, _) => FinarcScaffold(
          appBar: const FinarcAppBar(title: 'Edit Card'),
          body: Center(child: Text('Error: $error')),
        ),
        data: (card) {
          _hydrateFromCard(card);
          return _buildScaffold(context);
        },
      );
    }
    return _buildScaffold(context);
  }

  Widget _buildScaffold(BuildContext context) {
    return FinarcScaffold(
      appBar: FinarcAppBar(title: _isEditing ? 'Edit Card' : 'Add Card'),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            Text(
              'Manual card tracking only',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              'Store only masked card data. Expiry and CVV are never captured.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            if (_canTapCard) ...[
              _tapCardPrompt(context),
              const SizedBox(height: AppSpacing.sm),
            ],
            FinarcCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FinarcSectionHeader(title: 'Card Basics'),
                  const SizedBox(height: AppSpacing.sm),
                  _field(
                    _bank,
                    'Bank name',
                    focusNode: _bankFocus,
                    nextFocusNode: _nickFocus,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _field(
                    _nick,
                    'Card nickname',
                    focusNode: _nickFocus,
                    nextFocusNode: _binFocus,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _field(
                    _bin,
                    'First 6 digits (optional)',
                    focusNode: _binFocus,
                    nextFocusNode: _last4Focus,
                    maxLength: 8,
                    keyboardType: TextInputType.number,
                    onChanged: _onBinChanged,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) return null;
                      final v = value.trim();
                      if (v.length < 6 || v.length > 8) {
                        return 'Enter 6 to 8 digits';
                      }
                      if (int.tryParse(v) == null) {
                        return 'Enter numbers only';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _field(
                    _last4,
                    'Last 4 digits',
                    focusNode: _last4Focus,
                    nextFocusNode: _billingFocus,
                    maxLength: 4,
                    keyboardType: TextInputType.number,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Required';
                      }
                      if (value.trim().length != 4) {
                        return 'Enter exactly 4 digits';
                      }
                      if (int.tryParse(value.trim()) == null) {
                        return 'Enter numbers only';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _network,
                    decoration: InputDecoration(
                      labelText: 'Card type',
                      prefixIcon: const Icon(Icons.credit_card_rounded),
                      helperText: _networkHint,
                    ),
                    items: CardNetwork.values
                        .map(
                          (network) => DropdownMenuItem(
                            value: network,
                            child: Text(CardNetwork.label(network)),
                          ),
                        )
                        .toList(growable: false),
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() {
                        _network = value;
                        _networkHint = null;
                      });
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            FinarcCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FinarcSectionHeader(title: 'Billing Setup'),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: _field(
                          _billing,
                          'Billing day',
                          focusNode: _billingFocus,
                          nextFocusNode: _dueFocus,
                          keyboardType: TextInputType.number,
                          validator: _dayValidator,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: _field(
                          _due,
                          'Due day',
                          focusNode: _dueFocus,
                          nextFocusNode: _limitFocus,
                          keyboardType: TextInputType.number,
                          validator: _dayValidator,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _field(
                    _limit,
                    'Credit limit',
                    focusNode: _limitFocus,
                    nextFocusNode: _outstandingFocus,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    validator: _positiveAmountValidator,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _field(
                    _outstanding,
                    'Current outstanding (optional)',
                    focusNode: _outstandingFocus,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textInputAction: TextInputAction.done,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) return null;
                      final parsed = double.tryParse(value.trim());
                      if (parsed == null || parsed < 0) {
                        return 'Enter valid amount';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            FinarcCard(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const CircleAvatar(
                    radius: 14,
                    backgroundColor: AppColors.darkPrimarySoft,
                    child: Icon(Icons.privacy_tip_outlined, size: 14),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Finarc tracks only masked number + last 4 digits for '
                      'privacy-safe offline record keeping. First 6 digits '
                      'are used only to suggest card type and are not saved.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            FinarcPrimaryButton(
              onPressed: _save,
              label: _isEditing ? 'Save Changes' : 'Save Card',
              icon: Icons.check_circle_outline,
            ),
          ],
        ),
      ),
    );
  }

  void _hydrateFromCard(CreditCard card) {
    if (_didLoadEditValues) return;
    _didLoadEditValues = true;
    _bank.text = card.bankName;
    _nick.text = card.nickname;
    _last4.text = card.last4;
    _billing.text = card.billingDay.toString();
    _due.text = card.dueDay.toString();
    _limit.text = card.creditLimit.toString();
    _outstanding.text = card.currentOutstanding.toString();
    _network = card.network;
  }

  void _onBinChanged(String value) {
    final cleaned = value.trim();
    if (cleaned.length >= 6) {
      final detected = detectCardNetwork(cleaned);
      if (detected != null) {
        setState(() {
          _network = detected;
          _networkHint = 'Auto-detected from BIN';
        });
        return;
      }
    }
    if (_networkHint != null) {
      setState(() => _networkHint = null);
    }
  }

  bool get _canTapCard {
    if (_isEditing) return false;
    final status = ref.watch(nfcStatusProvider).valueOrNull;
    return status != null && status != NfcStatus.unsupported;
  }

  Widget _tapCardPrompt(BuildContext context) {
    final tapped = _tapped;
    final message = tapped == null
        ? 'Fill in the card number and type by holding a contactless card to '
              'your phone.'
        : tapped.isDebit
        ? 'Read •••• ${tapped.last4}. This looks like a debit card. This page '
              'is for credit cards; add debit cards as a bank account.'
        : 'Read •••• ${tapped.last4}. Now add the bank name and bill details '
              'below.';
    return FinarcCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: AppSpacing.sm),
          FinarcSecondaryButton(
            onPressed: _tapCard,
            icon: Icons.contactless_outlined,
            label: tapped == null ? 'Tap Card to Fill' : 'Tap Again',
          ),
        ],
      ),
    );
  }

  Future<void> _tapCard() async {
    FocusScope.of(context).unfocus();
    final card = await showTapCardSheet(
      context,
      ref.read(nfcCardServiceProvider),
    );
    if (card == null || !mounted) return;
    final network = card.network ?? detectCardNetwork(card.first6);
    setState(() {
      _tapped = card;
      _bin.text = card.first6;
      _last4.text = card.last4;
      if (network != null) _network = network;
      _networkHint = network == null ? null : 'Read from your card';
    });
    if (!card.isDebit && _bank.text.trim().isEmpty) _bankFocus.requestFocus();
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    TextInputType? keyboardType,
    int? maxLength,
    String? Function(String?)? validator,
    TextInputAction? textInputAction,
    FocusNode? focusNode,
    FocusNode? nextFocusNode,
    ValueChanged<String>? onChanged,
  }) {
    return FinarcTextField(
      controller: controller,
      label: label,
      focusNode: focusNode,
      nextFocusNode: nextFocusNode,
      keyboardType: keyboardType,
      maxLength: maxLength,
      textInputAction: textInputAction,
      onChanged: onChanged,
      validator:
          validator ??
          (value) {
            if (value == null || value.trim().isEmpty) return 'Required';
            return null;
          },
    );
  }

  String? _dayValidator(String? value) {
    if (value == null || value.trim().isEmpty) return 'Required';
    final day = int.tryParse(value.trim());
    if (day == null || day < 1 || day > 31) return 'Use 1 to 31';
    return null;
  }

  String? _positiveAmountValidator(String? value) {
    if (value == null || value.trim().isEmpty) return 'Required';
    final amount = double.tryParse(value.trim());
    if (amount == null || amount <= 0) return 'Enter amount > 0';
    return null;
  }
}
